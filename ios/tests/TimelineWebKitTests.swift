#if os(iOS)
import UIKit
#else
import AppKit
#endif
import WebKit

// Real WKContentWorld boundaries and real reply-handler calls. Only the two site documents,
// the cache reply and the network/power policy use fixtures. No network, no account, no posting.
@MainActor
private final class Bridge: NSObject, WKScriptMessageHandlerWithReply {
    #if os(iOS)
    let store = ReadingStore()
    var reader: HomeReader { store.reader }
    #else
    let reader = HomeReader()
    #endif
    var requests = 0
    var responses = 0
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard let body = message.body as? [String: Any], let action = body["action"] as? String,
              let page = message.webView, message.frameInfo.isMainFrame,
              message.frameInfo.securityOrigin.host == "x.com" else { replyHandler(false,nil); return }
        #if os(iOS)
        if action == "sample" { requests += 1 }
        if action == "received" { responses += 1 }
        store.userContentController(controller, didReceive: message, replyHandler: replyHandler)
        #else
        if action == "sample", let owner = body["owner"] as? String {
            requests += 1
            Task { @MainActor in
                let sample = await reader.sample(owner: owner, extended: false)
                replyHandler(sample,nil)
            }
        } else if action == "received", let owner = body["owner"] as? String {
            Task { @MainActor in
                let result = await TimelineRuntime.received(in: page, owner: owner)
                if result != nil { self.responses += 1 }
                replyHandler(result,nil)
            }
        } else { replyHandler(false,nil) }
        #endif
    }
}

#if os(iOS)
@main
final class FixtureApplication: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private var opening = false
    private var shouldOpen: Bool { ProcessInfo.processInfo.arguments.contains("--open-composer") }
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UIViewController()
        self.window = window
        window.makeKeyAndVisible()
        if shouldOpen { return true }
        Task { @MainActor in
            do {
                try await TimelineWebKitTests.verify()
                report("PASS")
            } catch { report("ERROR \(error)") }
        }
        return true
    }

    // A real second application opens the registered scheme through UIKit.
    // The first and third delivery must cross the process boundary.
    func applicationDidBecomeActive(_ application: UIApplication) {
        guard shouldOpen && !opening else { return }
        opening = true
        report("Opening widget URL from fixture")
        application.open(URL(string: "espeluncatwitter://compose/widget/write")!, options: [:]) { accepted in
            report("UIKit accepted external URL \(accepted)")
        }
    }
}
private func report(_ message: String) {
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("fixture.log")
    let prior = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    try? (prior + message + "\n").write(to: url, atomically: true, encoding: .utf8)
}
#else
private func report(_ message: String) { print(message) }
@main
enum MacApplication {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in
            do { try await TimelineWebKitTests.verify(); exit(0) }
            catch { print("WebKit integration failure",error); exit(1) }
        }
        app.run()
    }
}
#endif

enum TimelineWebKitTests {
    private enum Failure: Error { case indicatorPropagation }
    @MainActor
    static func verify() async throws {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let bridge = Bridge()
        let controller = config.userContentController
        controller.addScriptMessageHandler(bridge, contentWorld: .defaultClient, name: "reading")
        TimelineRuntime.install(on: controller, options: "{preferFollowing:true}")
        let frame = CGRect(x: 0, y: 0, width: 390, height: 720)
        let page = WKWebView(frame: frame, configuration: config)
        #if os(iOS)
        bridge.store.view = page
        let app = UIApplication.shared.delegate as! FixtureApplication
        app.window!.rootViewController!.view.addSubview(page)
        #else
        let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = page
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        #endif
        let shell = """
        <!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><style>body{margin:0}header{height:48px}article{height:190px}</style>
        <header role="banner"><a data-testid="AppTabBar_Profile_Link" href="/reader">Perfil</a>
        <a href="/home" data-testid="AppTabBar_Logo_Link">X</a></header><main>
        <div role="tablist"><button role="tab">For you</button>
        <button role="tab" aria-selected="true" aria-haspopup="menu" onclick="window.menu=true">Following</button></div>
        """
        let initial = (1...9).reversed().map { i in
            "<article id='r\(i)'><a href='/sample/status/\(i)'><time datetime='2025-01-0\(i)T12:00:00Z'></time></a><div data-testid='tweetText'>Old \(i)</div></article>"
        }.joined()
        // The auxiliary site reads a genuine Response object but never renders any tweet.
        // Its URL is only a label for the existing passive hook.
        let request = URLRequest(url: URL(string: "https://x.com/home")!)
        let start = Date()
        bridge.reader.localDocument = shell + """
        </main><script>
        const entries=[10,11,12,12].map(i=>({entryId:'tweet-'+i,content:{itemContent:{tweet_results:{result:{
          rest_id:String(i),legacy:{full_text:'Item '+i,created_at:'2025-01-'+i+'T12:00:00Z'},
          core:{user_results:{result:{core:{screen_name:'who',name:'Author'}}}}
        }}}}}));
        const response=new Response(JSON.stringify({instructions:[{entries}]}));
        Object.defineProperty(response,'url',{value:'https://x.com/fixture/HomeLatestTimeline'});
        response.json();
        </script>
        """
        // Install page-world handlers before documentEnd. The production listener
        // runs in defaultClient, so this also tests propagation across worlds.
        let portal = """
        </main><div id="portal"></div><script>
        window.siteScrolls = 0;
        for (const event of ['pointerdown','touchstart','touchend','click']) {
          window.addEventListener(event, e => {
            if (e.target.closest?.('#portal button')) {
              window.siteScrolls++;
              requestAnimationFrame(() => window.scrollTo(0,0));
            }
          }, true);
        }
        </script>
        """
        page.loadSimulatedRequest(request, responseHTML: shell + initial + portal)
        var firstY: Double?
        var last = ""
        var sent = false
        for _ in 0..<110 {
            try await Task.sleep(nanoseconds: 500_000_000)
            guard !page.isLoading else { continue }
            let code = """
            (() => {
              const r=document.getElementById('r9');
              return JSON.stringify({state:document.documentElement.dataset.classicFeed,hidden:document.hidden,
                y:r?.getBoundingClientRect().top,boot:!!window.classicReading,brand:!!document.querySelector('#classic-bird'),
                logo:document.querySelector('[data-testid=AppTabBar_Logo_Link]')?.getBoundingClientRect().height,
                original:getComputedStyle(document.querySelector('[data-testid=AppTabBar_Logo_Link]')).visibility,
                ids:[...document.querySelectorAll('main [data-classic-id]')].map(x=>x.dataset.classicId)});
            })()
            """
            let result: Any? = await withCheckedContinuation { continuation in
                page.evaluateJavaScript(code, in: nil, in: .defaultClient) {
                    continuation.resume(returning: try? $0.get())
                }
            }
            guard let string = result as? String, let record = try JSONSerialization.jsonObject(with: Data(string.utf8)) as? [String: Any],
                  let y = record["y"] as? Double, let ids = record["ids"] as? [String] else { continue }
            last = string
            if ids.count == 9 && firstY == nil { firstY = y }
            if ids.count == 12, let firstY, !sent {
                precondition(ids == (1...12).reversed().map { String($0) })
                precondition(abs(y-firstY)<1)
                precondition(record["brand"] as? Bool == true && record["original"] as? String == "hidden")
                precondition(bridge.requests == 1)
                report("WKWebView automatic sample, separate worlds, 9 + 3, anchor \(firstY) -> \(y), elapsed \(Date().timeIntervalSince(start)) s")
                sent = true
                let next = """
                (() => {
                  const entries = [13,13].map(i=>({entryId:'tweet-'+i,content:{itemContent:{tweet_results:{result:{
                    rest_id:String(i),legacy:{full_text:'Visible '+i,created_at:'2025-01-13T12:00:00Z'},
                    core:{user_results:{result:{core:{screen_name:'who',name:'Author'}}}}
                  }}}}}));
                  const value = new Response(JSON.stringify({instructions:[{entries}]}));
                  Object.defineProperty(value,'url',{value:'https://x.com/fixture/HomeLatestTimeline'});
                  value.json();
                  return true;
                })()
                """
                _ = try await page.evaluateJavaScript(next)
            } else if ids.count == 13, let firstY, sent {
                precondition(ids == (1...13).reversed().map { String($0) })
                precondition(abs(y-firstY)<1 && bridge.requests == 1 && bridge.responses == 1)
                report("WKWebView main response + 1, anchor \(firstY) -> \(y)")
                let press = """
                (() => {
                  const button=document.createElement('button');
                  button.textContent='Ver 4 novos posts';
                  document.getElementById('portal').appendChild(button);
                  for (const event of ['pointerdown','touchstart','touchend','click']) {
                    button.dispatchEvent(new Event(event,{bubbles:true,cancelable:true}));
                  }
                  return button.hasAttribute('data-classic-live-count') && window.siteScrolls === 0 && !window.menu;
                })()
                """
                let caught = try await page.evaluateJavaScript(press)
                try await Task.sleep(nanoseconds: 200_000_000)
                let state = try await page.evaluateJavaScript("""
                    [window.siteScrolls, document.getElementById('r9').getBoundingClientRect().top,
                     document.querySelectorAll('main [data-classic-id]').length]
                    """)
                guard caught as? Bool == true, let values = state as? [NSNumber], values.count == 3,
                      values[0].intValue == 0, abs(values[1].doubleValue-firstY) < 1,
                      values[2].intValue == 13 else {
                    report("ERROR indicator propagation \(String(describing: caught)) \(String(describing: state))")
                    throw Failure.indicatorPropagation
                }
                report("WKWebView indicator captured, site scroll calls 0, rows 13, anchor 9 \(y) -> \(values[1])")
                return
            }
        }
        report("No automatic merge after \(bridge.requests) requests. Last fixture state \(last)")
        fatalError("No automatic merge after \(bridge.requests) requests. Last fixture state \(last)")
    }
}

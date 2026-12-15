#if os(iOS)
import UIKit
#endif
import WebKit

/// Never reload or drive controls on the visible page. Only visit the regular home document.
@MainActor
final class HomeReader: NSObject, WKNavigationDelegate {
    private var active: WKWebView?
    private var earliest = Date.distantPast
    private var wait: TimeInterval = 45
    #if os(iOS) && !(targetEnvironment(simulator) && TIMELINE_FIXTURE)
    weak var policy: PreloadPolicy?
    private var allowed: Bool { policy?.mayRead == true && UIApplication.shared.applicationState == .active }
    private var fast: Bool { policy?.fastConnection == true }
    #else
    var localDocument = ""
    private var allowed: Bool { !localDocument.isEmpty }
    private let fast = true
    #endif

    func stop() {
        active?.stopLoading()
        active = nil
    }

    func sample(owner: String, extended: Bool) async -> Any {
        let now = Date()
        guard active == nil, allowed, now >= earliest else {
            #if DEBUG
            print("[Timeline] deferred busy=\(active != nil) allowed=\(allowed) cooldown=\(now < earliest)")
            #endif
            return ["retry": max(now.addingTimeInterval(45), earliest).timeIntervalSince1970 * 1000]
        }
        earliest = now.addingTimeInterval(30)
        let config = WKWebViewConfiguration()
        #if os(iOS) && !(targetEnvironment(simulator) && TIMELINE_FIXTURE)
        config.websiteDataStore = .default()
        #else
        config.websiteDataStore = .nonPersistent()
        #endif
        config.mediaTypesRequiringUserActionForPlayback = .all
        if #available(iOS 17.0, macOS 14.0, *) { config.preferences.inactiveSchedulingPolicy = .throttle }
        let controller = config.userContentController
        controller.addUserScript(WKUserScript(source: TimelineScript.source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.addUserScript(WKUserScript(source: ClassicPageScript.source, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        controller.addUserScript(WKUserScript(source: BatchScript.source, injectionTime: .atDocumentEnd,
                                              forMainFrameOnly: true, in: .defaultClient))
        let page = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: extended ? 6200 : 2400), configuration: config)
        active = page
        defer { if active === page { stop() } }
        page.navigationDelegate = self
        page.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        let request = URLRequest(url: URL(string: "https://x.com/home")!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 14)
        #if DEBUG
        print("[Timeline] home requested")
        #endif
        #if os(iOS) && !(targetEnvironment(simulator) && TIMELINE_FIXTURE)
        page.load(request)
        #else
        page.loadSimulatedRequest(request, responseHTML: localDocument)
        #endif
        var previous: [String] = []
        for _ in 0..<10 {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard active === page, !Task.isCancelled, allowed else { return false }
            guard page.url?.host == "x.com", page.url?.path == "/home" else { continue }
            let result: Any? = await withCheckedContinuation { continuation in
                page.evaluateJavaScript("window.classicBatch?.extract() ?? null", in: nil, in: .defaultClient) {
                    continuation.resume(returning: try? $0.get())
                }
            }
            let dom = result as? [String: Any]
            if let retry = dom?["retry"] as? Double, retry.isFinite {
                #if DEBUG
                print("[Timeline] server backoff, seconds=\(max(0, retry / 1000 - Date().timeIntervalSince1970))")
                #endif
                earliest = max(earliest, Date(timeIntervalSince1970: retry / 1000))
                break
            }
            let received = await TimelineRuntime.received(in: page, owner: owner)
            guard active === page, allowed else { return false }
            let latest = received?["tweets"] as? [[String: Any]] ?? []
            guard var sample = latest.isEmpty ? dom : received else { continue }
            guard sample["owner"] as? String == owner else { return false }
            guard let tweets = sample["tweets"] as? [[String: Any]], (1...250).contains(tweets.count) else { continue }
            let ids = tweets.compactMap { $0["id"] as? String }
            if latest.isEmpty && ids != previous { previous = ids; continue }
            wait = fast ? 45 : 120
            sample["interval"] = wait * 1000
            #if DEBUG
            print("[Timeline] home returned \(tweets.count) rows")
            #endif
            return sample
        }
        #if DEBUG
        print("[Timeline] no usable recent batch or retry requested")
        #endif
        wait = min(900, wait * 2)
        earliest = max(earliest, Date().addingTimeInterval(wait))
        return ["retry": earliest.timeIntervalSince1970 * 1000]
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = action.request.url
        let allowed = url?.scheme == "https" && url?.host == "x.com" && url?.port == nil &&
            url?.path == "/home" && action.targetFrame?.isMainFrame == true
        decisionHandler(allowed ? .allow : .cancel)
    }
}

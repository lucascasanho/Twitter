import UIKit
import WebKit

/// Never reload or drive controls on the visible page. Only visit the regular home document.
@MainActor
final class HomeReader: NSObject, WKNavigationDelegate {
    private var active: WKWebView?
    private var earliest = Date.distantPast
    private var wait: TimeInterval = 90
    weak var policy: PreloadPolicy?

    func stop() {
        active?.stopLoading()
        active = nil
    }

    func sample(owner: String, extended: Bool) async -> Any {
        let now = Date()
        guard active == nil, policy?.mayRead == true, now >= earliest,
              UIApplication.shared.applicationState == .active else {
            return ["retry": max(now.addingTimeInterval(45), earliest).timeIntervalSince1970 * 1000]
        }
        earliest = now.addingTimeInterval(30)
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.mediaTypesRequiringUserActionForPlayback = .all
        if #available(iOS 17.0, *) { config.preferences.inactiveSchedulingPolicy = .throttle }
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
        page.load(URLRequest(url: URL(string: "https://x.com/home")!, timeoutInterval: 14))
        var lastCount = 0
        for _ in 0..<10 {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard active === page, !Task.isCancelled, policy?.mayRead == true,
                  UIApplication.shared.applicationState == .active else { return false }
            guard page.url?.host == "x.com", page.url?.path == "/home" else { continue }
            let result: Any? = await withCheckedContinuation { continuation in
                page.evaluateJavaScript("window.classicBatch?.extract() ?? null", in: nil, in: .defaultClient) {
                    continuation.resume(returning: try? $0.get())
                }
            }
            guard var sample = result as? [String: Any] else { continue }
            if let retry = sample["retry"] as? Double, retry.isFinite {
                earliest = max(earliest, Date(timeIntervalSince1970: retry / 1000))
                break
            }
            guard sample["owner"] as? String == owner, let tweets = sample["tweets"] as? [[String: Any]],
                  (1...250).contains(tweets.count) else { return false }
            if tweets.count != lastCount { lastCount = tweets.count; continue }
            wait = policy?.fastConnection == true ? 90 : 240
            sample["interval"] = wait * 1000
            return sample
        }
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

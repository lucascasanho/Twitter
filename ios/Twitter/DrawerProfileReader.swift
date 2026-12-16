import UIKit
import WebKit

/// Reads the account's ordinary profile page in the same WebKit session.
@MainActor
final class DrawerProfileReader: NSObject, WKNavigationDelegate {
    private var page: WKWebView?
    private var profileURL: URL?
    private var nextAttempt = Date.distantPast
    private var nextForOwner: [String: Date] = [:]

    func stop() {
        page?.stopLoading()
        page = nil
        profileURL = nil
    }

    func updateCounts(for owner: String, in source: WKWebView) async {
        guard page == nil, Date() >= nextAttempt,
              Date() >= (nextForOwner[owner] ?? .distantPast),
              owner.range(of: #"^[a-z0-9_]{1,15}$"#, options: .regularExpression) != nil,
              UIApplication.shared.applicationState == .active, source.window != nil,
              let originURL = source.url, originURL.scheme == "https", originURL.port == nil,
              let url = URL(string: "https://x.com/" + owner) else { return }

        nextAttempt = Date().addingTimeInterval(30)
        let requested = try? await source.callAsyncJavaScript("return window.__TWITTER_CLASSIC__?.drawerOwner() || ''",
                                                               arguments: [:], in: nil, contentWorld: .page)
        guard requested as? String == owner, source.url == originURL, UIApplication.shared.applicationState == .active else { return }

        if nextForOwner.count >= 3, let oldest = nextForOwner.min(by: { $0.value < $1.value })?.key {
            nextForOwner.removeValue(forKey: oldest)
        }
        nextForOwner[owner] = Date().addingTimeInterval(300)

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        let controller = configuration.userContentController
        controller.addUserScript(WKUserScript(source: TimelineScript.source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.addUserScript(WKUserScript(source: ClassicPageScript.source, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        let reader = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), configuration: configuration)
        page = reader
        profileURL = url
        reader.navigationDelegate = self
        reader.load(URLRequest(url: url, timeoutInterval: 12))
        defer { if page === reader { stop() } }

        for _ in 0..<12 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled, page === reader, source.url == originURL,
                  UIApplication.shared.applicationState == .active else { return }
            guard reader.url == url else { continue }
            let result = try? await reader.callAsyncJavaScript("""
                return window.__TWITTER_CLASSIC__?.profileCounts(owner) ??
                    window.__classicTimeline?.counts(owner) ?? null;
                """, arguments: ["owner": owner], in: nil, contentWorld: .page)
            guard let counts = result as? [String: Any],
                  let following = counts["following"] as? Int, let followers = counts["followers"] as? Int,
                  following >= 0, followers >= 0 else { continue }
            guard source.url == originURL, page === reader, UIApplication.shared.applicationState == .active else { return }
            _ = try? await source.callAsyncJavaScript("""
                return window.__TWITTER_CLASSIC__?.setDrawerCounts(owner, following, followers);
                """, arguments: ["owner": owner, "following": following, "followers": followers],
                in: nil, contentWorld: .page)
            return
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let allowed = action.targetFrame?.isMainFrame == true && profileURL != nil && action.request.url == profileURL
        decisionHandler(allowed ? .allow : .cancel)
    }
}

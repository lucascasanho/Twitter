import BackgroundTasks
import WebKit

/// A short, optional check of the regular home page. Never open an inbox to
/// check its badge, because that could mark items as read.
@MainActor
final class UnreadRefresh: NSObject, WKNavigationDelegate {
    static let identifier = "social.espelunca.twitter.unread"
    private var task: BGAppRefreshTask?
    private var worker: Task<Void, Never>?
    private var view: WKWebView?

    init(task: BGAppRefreshTask) { self.task = task }

    func start(consume: @escaping (UnreadState) async -> Void) {
        task?.expirationHandler = { [weak self] in
            Task { @MainActor in self?.finish(false) }
        }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.mediaTypesRequiringUserActionForPlayback = .all
        if #available(iOS 17.0, *) { config.preferences.inactiveSchedulingPolicy = .throttle }
        config.userContentController.addUserScript(WKUserScript(
            source: UnreadScript.source, injectionTime: .atDocumentEnd,
            forMainFrameOnly: true, in: .defaultClient))
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: config)
        self.view = view
        view.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        view.navigationDelegate = self
        view.load(URLRequest(url: URL(string: "https://x.com/home")!, timeoutInterval: 15))
        worker = Task {
            var previous: UnreadState?
            for _ in 0..<9 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled else { return }
                guard view.url?.host == "x.com", view.url?.path == "/home" else { continue }
                // The overload with a default completion handler returns Void.
                // Decode the actual WebKit result before resuming the task.
                let snapshot: UnreadState? = await withCheckedContinuation { continuation in
                    view.evaluateJavaScript("window.classicUnread?.read() ?? null", in: nil, in: .defaultClient) { result in
                        continuation.resume(returning: UnreadState(snapshot: try? result.get()))
                    }
                }
                guard !Task.isCancelled else { return }
                guard let snapshot, !snapshot.counts.isEmpty else { continue }
                if snapshot == previous {
                    await consume(snapshot)
                    finish(true)
                    return
                }
                previous = snapshot
            }
            finish(false)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = navigationAction.request.url
        let allowed = url?.scheme == "https" && url?.host == "x.com" &&
            url?.port == nil && url?.path == "/home" && navigationAction.targetFrame?.isMainFrame == true
        decisionHandler(allowed ? .allow : .cancel)
    }

    func finish(_ success: Bool) {
        guard let task else { return }
        self.task = nil
        worker?.cancel()
        worker = nil
        view?.stopLoading()
        view = nil
        task.setTaskCompleted(success: success)
    }
}

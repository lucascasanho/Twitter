import SwiftUI
import WebKit

struct TwitterWebView: UIViewRepresentable {
    let notifications: NotificationService
    let reading: ReadingStore
    let observeUnread: Bool
    let destination: Inbox?
    let downloads: DownloadModel
    let review: ReviewModel
    @Binding var showingSettings: Bool
    let hidePromoted: Bool
    let hideRecommendations: Bool
    let preferFollowing: Bool
    let hidePremium: Bool
    let classicTerms: Bool
    let activationID: UUID
    let diagnosticID: UUID
    @Binding var diagnosticText: String
    @Binding var isLoading: Bool
    @Binding var loadError: String?

    func makeCoordinator() -> Coordinator {
        Coordinator(notifications: notifications, downloads: downloads, review: review, settings: $showingSettings, isLoading: $isLoading, loadError: $loadError, diagnosticText: $diagnosticText)
    }

    func makeUIView(context: Context) -> KeyboardPage {
        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "classic")
        contentController.add(context.coordinator, contentWorld: .defaultClient, name: "unread")
        contentController.add(context.coordinator, contentWorld: .defaultClient, name: "review")
        contentController.addScriptMessageHandler(reading, contentWorld: .defaultClient, name: "reading")
        context.coordinator.observing = observeUnread
        context.coordinator.detailOptions = notifications.preferences.details
        context.coordinator.installScripts(on: contentController, options: optionsScript)

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController
        configuration.websiteDataStore = .default()
        // Require a user gesture for audio/video and prefer inline playback.
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        reading.reader.policy = context.coordinator.preload
        reading.view = webView
        context.coordinator.preload.start(webView)
        context.coordinator.options = optionsScript
        context.coordinator.activationID = activationID
        context.coordinator.diagnosticID = diagnosticID
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground

        let refresh = UIRefreshControl()
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.refresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        webView.scrollView.alwaysBounceVertical = true
        context.coordinator.webView = webView
        let settings = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.openSettings))
        settings.numberOfTouchesRequired = 2
        settings.numberOfTapsRequired = 2
        settings.cancelsTouchesInView = false
        webView.addGestureRecognizer(settings)
        webView.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "Configurações do Twitter") { [weak coordinator = context.coordinator] _ in
                coordinator?.openSettings()
                return true
            }
        ]

        if let destination {
            context.coordinator.open(destination, in: webView)
        } else if let homeURL = URL(string: "https://x.com/home") {
            #if targetEnvironment(simulator) && ROUTING_TESTS
            RoutingProbe.homeLoaded = true
            if RoutingProbe.testsWebReview { RoutingProbe.loadHome(in: webView, url: homeURL) }
            #else
            webView.load(URLRequest(url: homeURL))
            #endif
        } else {
            loadError = "O endereço do feed é inválido."
        }
        return KeyboardPage(webView)
    }

    private var optionsScript: String {
        """
        {hidePromoted: \(hidePromoted), hideRecommendations: \(hideRecommendations),
         hidePremium: \(hidePremium), preferFollowing: \(preferFollowing), classicTerms: \(classicTerms)}
        """
    }

    func updateUIView(_ page: KeyboardPage, context: Context) {
        let webView = page.web
        let reset = context.coordinator.activationID != activationID
        let observationChanged = context.coordinator.observing != observeUnread ||
            context.coordinator.detailOptions != notifications.preferences.details
        let changed = context.coordinator.options != optionsScript || observationChanged
        context.coordinator.observing = observeUnread
        context.coordinator.detailOptions = notifications.preferences.details
        context.coordinator.activationID = activationID
        context.coordinator.options = optionsScript
        if context.coordinator.diagnosticID != diagnosticID {
            context.coordinator.diagnosticID = diagnosticID
            context.coordinator.readDiagnostic(from: webView)
        }
        if changed {
            context.coordinator.installScripts(on: webView.configuration.userContentController, options: optionsScript)
        }
        if let destination, !downloads.presented, !review.presented {
            context.coordinator.open(destination, in: webView)
            return
        }
        if observationChanged || (reset && observeUnread) {
            context.coordinator.watch(in: webView)
        }
        if reset || changed {
            context.coordinator.applyOptions(to: webView, reset: reset)
        }
    }

    static func dismantleUIView(_ page: KeyboardPage, coordinator: Coordinator) {
        let webView = page.web
        coordinator.profileReader.stop()
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "classic")
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "unread", contentWorld: .defaultClient)
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "review", contentWorld: .defaultClient)
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "reading", contentWorld: .defaultClient)
        webView.navigationDelegate = nil
    }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        weak var webView: WKWebView?
        let preload = PreloadPolicy()
        let profileReader = DrawerProfileReader()
        private let notifications: NotificationService
        var observing = false
        var detailOptions = DetailOptions()
        private var watchScript: String {
            UnreadScript.source + "\nwindow.classicUnread?.watch(true,\(detailOptions.preview),\(detailOptions.privatePreview));"
        }
        private var opening = false
        private let downloads: DownloadModel
        private let review: ReviewModel
        private let settings: Binding<Bool>
        private let hosts = ["x.com", "twitter.com", "www.x.com", "www.twitter.com"]

        func installScripts(on controller: WKUserContentController, options: String) {
            controller.removeAllUserScripts()
            TimelineRuntime.install(on: controller, options: options)
            controller.addUserScript(WKUserScript(source: ComposerScript.source, injectionTime: .atDocumentEnd,
                                                   forMainFrameOnly: true, in: .defaultClient))
            if observing {
                controller.addUserScript(WKUserScript(source: watchScript,
                                                       injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient))
            }
        }

        func watch(in webView: WKWebView) {
            let source = observing ? watchScript : "window.classicUnread?.watch(false);"
            webView.evaluateJavaScript(source, in: nil, in: .defaultClient, completionHandler: nil)
        }

        func open(_ inbox: Inbox, in view: WKWebView) {
            guard !opening else { return }
            opening = true
            if let route = notifications.detailRoute {
                if view.url == nil { view.load(URLRequest(url: URL(string: "https://x.com/home")!)) }
                Task { @MainActor in
                    defer { notifications.clearRoute(); finishOpening(inbox) }
                    for _ in 0..<16 {
                        guard notifications.detailRoute?.account == route.account,
                              notifications.detailRoute?.path == route.path, notifications.preferences.enabled else { return }
                        if let url = view.url, url.scheme == "https", hosts.contains(url.host ?? ""), !view.isLoading {
                            let check = """
                            (() => {
                              if (document.querySelector('[role=dialog],[contenteditable=true]:focus,textarea:focus,input:focus')) return '!';
                              return document.documentElement.dataset.classicViewer || '';
                            })()
                            """
                            let user: String = await withCheckedContinuation { continuation in
                                view.evaluateJavaScript(check, in: nil, in: .defaultClient) {
                                    continuation.resume(returning: (try? $0.get() as? String) ?? "")
                                }
                            }
                            if !user.isEmpty {
                                guard view.url == url, Interaction.digest(user) == route.account,
                                      notifications.state.account == route.account,
                                      let target = URL(string: "https://x.com" + route.path) else { return }
                                view.evaluateJavaScript("window.classicReading?.save()", in: nil, in: .defaultClient) { _ in
                                    if view.url == url { view.load(URLRequest(url: target)) }
                                }
                                return
                            }
                        }
                        try? await Task.sleep(nanoseconds: 500_000_000)
                    }
                }
                return
            }
            if view.url == nil {
                view.load(URLRequest(url: inbox.url))
                DispatchQueue.main.async { self.finishOpening(inbox) }
                return
            }
            // Let the site's navigation handle drafts and its current chat route.
            let selector = inbox == .activity
                ? "nav a[href='/notifications'],a[data-testid='AppTabBar_Notifications_Link']"
                : "nav a[href='/i/chat'],nav a[href='/messages'],a[data-testid='AppTabBar_DirectMessage_Link']"
            let script = """
            (() => {
              const tab = document.querySelector("\(selector)");
              if (!tab || tab.origin !== location.origin ||
                  !['/notifications','/messages','/i/chat'].includes(tab.pathname)) return false;
              tab.click();
              return true;
            })()
            """
            guard let url = view.url, url.scheme == "https", hosts.contains(url.host ?? "") else {
                view.load(URLRequest(url: inbox.url))
                DispatchQueue.main.async { self.finishOpening(inbox) }
                return
            }
            view.evaluateJavaScript(script, in: nil, in: .defaultClient) { result in
                if (try? result.get() as? Bool) != true, view.url == url {
                    view.load(URLRequest(url: inbox.url))
                }
                self.finishOpening(inbox)
            }
        }

        private func finishOpening(_ inbox: Inbox) {
            opening = false
            if notifications.destination == inbox { notifications.destination = nil }
        }

        @objc func refresh(_ sender: UIRefreshControl) {
            guard let view = webView, let url = view.url, hosts.contains(url.host ?? ""),
                  !url.path.hasPrefix("/i/flow"), !url.path.hasPrefix("/login"),
                  !url.path.hasPrefix("/compose") else { sender.endRefreshing(); return }
            view.evaluateJavaScript("!!document.querySelector('[role=dialog],[contenteditable=true]:focus,textarea:focus,input:focus')") { value, _ in
                guard value as? Bool == false, view.url == url else {
                    sender.endRefreshing()
                    return
                }
                if url.path == "/home" || url.path == "/home/" {
                    view.evaluateJavaScript("window.classicReading?.refresh()", in: nil, in: .defaultClient) { _ in
                        guard view.url == url else { sender.endRefreshing(); return }
                        view.evaluateJavaScript("window.__TWITTER_CLASSIC__?.refreshHome()") { _, _ in
                            sender.endRefreshing()
                        }
                    }
                } else if view.reload() == nil {
                    sender.endRefreshing()
                }
            }
        }

        @objc func openSettings() {
            if !downloads.presented && !review.presented { settings.wrappedValue = true }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            let origin = message.frameInfo.securityOrigin
            guard message.frameInfo.isMainFrame, origin.protocol == "https", hosts.contains(origin.host),
                  message.webView === webView, webView?.url?.host == origin.host,
                  let body = message.body as? [String: Any] else { return }
            if message.name == "unread" {
                guard observing, origin.port == 0 || origin.port == 443,
                      let snapshot = UnreadState(snapshot: body) else { return }
                notifications.receive(snapshot, events: body["events"] as? [[String: Any]] ?? [], baseline: body["baseline"] as? Bool == true)
                return
            }
            if message.name == "review", let webView, origin.port == 0 || origin.port == 443 {
                review.receive(body, from: webView)
                return
            }
            guard !settings.wrappedValue, !downloads.presented, !review.presented else { return }
            switch body["action"] as? String {
            case "settings": openSettings()
            case "media":
                guard let clips = body["clips"] as? [[String: Any]] else { return }
                downloads.offer(clips.prefix(4).compactMap { MediaClip($0) })
            case "drawerProfile":
                guard let owner = body["owner"] as? String, let webView,
                      origin.port == 0 || origin.port == 443 else { return }
                Task { await profileReader.updateCounts(for: owner, in: webView) }
            default: break
            }
        }

        var options = "{}"
        var activationID: UUID?
        var diagnosticID: UUID?
        private let diagnosticText: Binding<String>

        func readDiagnostic(from webView: WKWebView) {
            guard let url = webView.url, url.scheme == "https", let host = url.host,
                  ["x.com", "twitter.com", "www.x.com", "www.twitter.com"].contains(host) else {
                DispatchQueue.main.async { self.diagnosticText.wrappedValue = "Abra primeiro a timeline do Twitter." }
                return
            }
            webView.evaluateJavaScript("window.__TWITTER_CLASSIC__?.diagnostic() ?? 'Filtro não inicializado'") { value, error in
                DispatchQueue.main.async {
                    self.diagnosticText.wrappedValue = error == nil ? String((value as? String ?? "Sem diagnóstico").prefix(500)) : "Não foi possível consultar o filtro."
                }
            }
        }

        func applyOptions(to webView: WKWebView, reset: Bool = false) {
            guard let url = webView.url, url.scheme == "https", let host = url.host,
                  ["x.com", "twitter.com", "www.x.com", "www.twitter.com"].contains(host) else { return }
            webView.evaluateJavaScript("window.__TWITTER_CLASSIC__?.update(\(options), \(reset));", completionHandler: nil)
        }

        private let isLoading: Binding<Bool>
        private let loadError: Binding<String?>

        init(notifications: NotificationService, downloads: DownloadModel, review: ReviewModel, settings: Binding<Bool>, isLoading: Binding<Bool>, loadError: Binding<String?>, diagnosticText: Binding<String>) {
            self.review = review
            self.notifications = notifications
            self.diagnosticText = diagnosticText
            self.downloads = downloads
            self.settings = settings
            self.isLoading = isLoading
            self.loadError = loadError
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            profileReader.stop()
            review.bind(webView, ready: false)
            isLoading.wrappedValue = true
            loadError.wrappedValue = nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            preload.apply()
            webView.scrollView.refreshControl?.endRefreshing()
            applyOptions(to: webView)
            isLoading.wrappedValue = false
            loadError.wrappedValue = nil
            review.refreshAvailability(in: webView)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            if webView.url?.path == "/home", hosts.contains(webView.url?.host ?? "") {
                webView.reload()
            } else {
                isLoading.wrappedValue = false
                loadError.wrappedValue = "O iOS encerrou a página."
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as? URLError)?.code == .cancelled && !webView.isLoading {
                isLoading.wrappedValue = false
                review.refreshAvailability(in: webView)
                return
            }
            show(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            show(error)
        }

        private func show(_ error: Error) {
            webView?.scrollView.refreshControl?.endRefreshing()
            let nsError = error as NSError
            guard nsError.domain != NSURLErrorDomain || nsError.code != NSURLErrorCancelled else { return }
            isLoading.wrappedValue = false
            loadError.wrappedValue = error.localizedDescription
        }
    }
}

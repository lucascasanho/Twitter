import SwiftUI
import WebKit

struct TwitterWebView: UIViewRepresentable {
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
        Coordinator(isLoading: $isLoading, loadError: $loadError, diagnosticText: $diagnosticText)
    }

    func makeUIView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        contentController.addUserScript(
            WKUserScript(
                source: ClassicPageScript.source,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
        )

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController
        configuration.websiteDataStore = .default()
        // Require a user gesture for audio/video and prefer inline playback.
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        context.coordinator.options = optionsScript
        context.coordinator.activationID = activationID
        context.coordinator.diagnosticID = diagnosticID
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground

        if let homeURL = URL(string: "https://x.com/home") {
            webView.load(URLRequest(url: homeURL))
        } else {
            loadError = "O endereço do feed é inválido."
        }
        return webView
    }

    private var optionsScript: String {
        """
        {hidePromoted: \(hidePromoted), hideRecommendations: \(hideRecommendations),
         hidePremium: \(hidePremium), preferFollowing: \(preferFollowing), classicTerms: \(classicTerms)}
        """
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let reset = context.coordinator.activationID != activationID
        let changed = context.coordinator.options != optionsScript
        context.coordinator.activationID = activationID
        context.coordinator.options = optionsScript
        if context.coordinator.diagnosticID != diagnosticID {
            context.coordinator.diagnosticID = diagnosticID
            context.coordinator.readDiagnostic(from: webView)
        }
        if reset || changed {
            context.coordinator.applyOptions(to: webView, reset: reset)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var options = "{}"
        var activationID: UUID?
        var diagnosticID: UUID?
        private let diagnosticText: Binding<String>

        func readDiagnostic(from webView: WKWebView) {
            guard let url = webView.url, url.scheme == "https", let host = url.host,
                  ["x.com", "twitter.com", "www.x.com", "www.twitter.com"].contains(host) else {
                DispatchQueue.main.async { self.diagnosticText.wrappedValue = "Abra primeiro a timeline do X." }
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

        init(isLoading: Binding<Bool>, loadError: Binding<String?>, diagnosticText: Binding<String>) {
            self.diagnosticText = diagnosticText
            self.isLoading = isLoading
            self.loadError = loadError
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            isLoading.wrappedValue = true
            loadError.wrappedValue = nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            applyOptions(to: webView)
            isLoading.wrappedValue = false
            loadError.wrappedValue = nil
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            show(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            show(error)
        }

        private func show(_ error: Error) {
            let nsError = error as NSError
            guard nsError.domain != NSURLErrorDomain || nsError.code != NSURLErrorCancelled else { return }
            isLoading.wrappedValue = false
            loadError.wrappedValue = error.localizedDescription
        }
    }
}

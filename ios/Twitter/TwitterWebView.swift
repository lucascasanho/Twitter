import SwiftUI
import WebKit

struct TwitterWebView: UIViewRepresentable {
        let hidePromoted: Bool
        let hideRecommendations: Bool
        let preferFollowing: Bool
        @Binding var isLoading: Bool
        @Binding var loadError: String?

        func makeCoordinator() -> Coordinator {
                    Coordinator(isLoading: $isLoading, loadError: $loadError)
        }

        func makeUIView(context: Context) -> WKWebView {
                    let contentController = WKUserContentController()
                    contentController.addUserScript(
                                    WKUserScript(
                                                        source: filterScript,
                                                        injectionTime: .atDocumentEnd,
                                                        forMainFrameOnly: true
                                    )
                    )

                    let configuration = WKWebViewConfiguration()
                    configuration.userContentController = contentController
                    configuration.websiteDataStore = .default()

                    let webView = WKWebView(frame: .zero, configuration: configuration)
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

        func updateUIView(_ webView: WKWebView, context: Context) {
                    let settingsScript = """
                    const options = {
                      hidePromoted: \(hidePromoted ? "true" : "false"),
                      hideRecommendations: \(hideRecommendations ? "true" : "false"),
                      preferFollowing: \(preferFollowing ? "true" : "false")
        };
                    if (!window.__TWITTER_FILTER_OPTIONS__?.preferFollowing && options.preferFollowing) {
                      window.__TWITTER_USER_SELECTED_FEED__ = false;
        }
                    window.__TWITTER_FILTER_OPTIONS__ = options;
                    window.__TWITTER_APPLY_FILTERS__?.();
                    """
                    webView.evaluateJavaScript(settingsScript) { _, error in
                                                                            if let error {
                                                                                                NSLog("Failed to update timeline filters: %@", error.localizedDescription)
                                                                            }
                                                               }
        }

        private var filterScript: String {
                    let promoted = hidePromoted ? "true" : "false"
                    let recommendations = hideRecommendations ? "true" : "false"
                    let followingPreference = preferFollowing ? "true" : "false"

                    return #"""
                    (() => {
                      if (window.__TWITTER_PERSONAL_CLIENT__) return;
                      window.__TWITTER_PERSONAL_CLIENT__ = true;
                      window.__TWITTER_FILTER_OPTIONS__ = {
                        hidePromoted: \#(promoted),
                        hideRecommendations: \#(recommendations),
                        preferFollowing: \#(followingPreference)
        };
                      window.__TWITTER_USER_SELECTED_FEED__ = false;

                      const style = document.createElement('style');
                      style.id = 'twitter-personal-filter';
                      (document.head || document.documentElement).appendChild(style);

                      const normalize = value => (value || '').replace(/\s+/g, ' ').trim().toLowerCase();

                      function selectFollowing() {
                        const tabs = Array.from(document.querySelectorAll('[role="tab"], a[href="/home"]'));
                        const following = tabs.find(element => {
                          const label = normalize(element.innerText || element.getAttribute('aria-label'));
                          return label === 'following' || label === 'seguindo';
        });

                        if (!following || following.getAttribute('aria-selected') === 'true') return;
                        if (window.__TWITTER_USER_SELECTED_FEED__) return;

                        const now = Date.now();
                        const lastClick = window.__TWITTER_FOLLOWING_CLICKED_AT__ || 0;
                        if (now - lastClick > 4000) {
                          window.__TWITTER_FOLLOWING_CLICKED_AT__ = now;
                          following.click();
        }
        }

                      document.addEventListener('click', event => {
                        if (!event.isTrusted || !(event.target instanceof Element)) return;
                        const tab = event.target.closest('[role="tab"], a[href="/home"]');
                        if (!tab) return;
                        const label = normalize(tab.innerText || tab.getAttribute('aria-label'));
                        if (label === 'for you' || label === 'para você' || label === 'following' || label === 'seguindo') {
                          window.__TWITTER_USER_SELECTED_FEED__ = true;
        }
        }, true);

                      function applyFilters() {
                        const options = window.__TWITTER_FILTER_OPTIONS__ || {};
                        style.textContent = [
                          options.hidePromoted
                            ? '[data-testid="placementTracking"], [data-testid="promotedTweet"], [data-testid="PromotedTweet"] { display:none !important; }'
                            : '',
                          options.hideRecommendations
                            ? '[data-testid="whoToFollow"] { display:none !important; }'
                            : '',
                          options.preferFollowing
                            ? '[data-twitter-personal-filter="hide-for-you"] { display:none !important; }'
                            : ''
        ].filter(Boolean).join('\n');

                        document.querySelectorAll('[role="tab"]').forEach(tab => {
                          const label = normalize(tab.innerText || tab.getAttribute('aria-label'));
                          if (options.preferFollowing && (label === 'for you' || label === 'para você')) {
                            tab.setAttribute('data-twitter-personal-filter', 'hide-for-you');
        } else {
                            tab.removeAttribute('data-twitter-personal-filter');
        }
        });

                        if (options.preferFollowing) selectFollowing();
        }

                      window.__TWITTER_APPLY_FILTERS__ = applyFilters;
                      applyFilters();
                      new MutationObserver(applyFilters).observe(document.documentElement, {
                        childList: true,
                        subtree: true
        });
        })();
                    """#
        }

        final class Coordinator: NSObject, WKNavigationDelegate {
                    private let isLoading: Binding<Bool>
                    private let loadError: Binding<String?>

                    init(isLoading: Binding<Bool>, loadError: Binding<String?>) {
                                    self.isLoading = isLoading
                                    self.loadError = loadError
                    }

                    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
                                    isLoading.wrappedValue = true
                                    loadError.wrappedValue = nil
                    }

                    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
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

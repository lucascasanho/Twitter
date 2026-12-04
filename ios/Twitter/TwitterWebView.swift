import SwiftUI
import WebKit

struct TwitterWebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        contentController.addUserScript(
            WKUserScript(
                source: Self.filterScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false
            )
        )

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController
        configuration.websiteDataStore = .default()

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground
        webView.load(URLRequest(url: URL(string: "https://x.com/home")!))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    private static let filterScript = #"""
    (() => {
      if (window.__TWITTER_PERSONAL_CLIENT__) return;
      window.__TWITTER_PERSONAL_CLIENT__ = true;

      const style = document.createElement('style');
      style.id = 'twitter-personal-filter';
      style.textContent = [
        '[data-testid="placementTracking"] { display:none !important; }',
        '[data-testid="promotedTweet"] { display:none !important; }',
        '[data-testid="PromotedTweet"] { display:none !important; }',
        '[data-testid="whoToFollow"] { display:none !important; }'
      ].join('\n');
      (document.head || document.documentElement).appendChild(style);

      const normalize = value => (value || '').replace(/\s+/g, ' ').trim().toLowerCase();

      function selectFollowing() {
        const tabs = Array.from(document.querySelectorAll('[role="tab"], a[href="/home"]'));
        const following = tabs.find(element => {
          const label = normalize(element.innerText || element.getAttribute('aria-label'));
          return label === 'following' || label === 'seguindo';
        });

        if (!following) return;

        const selected = following.getAttribute('aria-selected') === 'true';
        const now = Date.now();
        const lastClick = window.__TWITTER_FOLLOWING_CLICKED_AT__ || 0;
        if (!selected && now - lastClick > 4000) {
          window.__TWITTER_FOLLOWING_CLICKED_AT__ = now;
          following.click();
        }

        tabs.forEach(element => {
          const label = normalize(element.innerText || element.getAttribute('aria-label'));
          if (label === 'for you' || label === 'para você') {
            element.style.setProperty('display', 'none', 'important');
          }
        });
      }

      function applyFilters() {
        selectFollowing();
        document.querySelectorAll(
          '[data-testid="placementTracking"], [data-testid="promotedTweet"], [data-testid="PromotedTweet"], [data-testid="whoToFollow"]'
        ).forEach(element => element.style.setProperty('display', 'none', 'important'));
      }

      applyFilters();
      new MutationObserver(applyFilters).observe(document.documentElement, {
        childList: true,
        subtree: true
      });
      setInterval(applyFilters, 3000);
    })();
    """#

}

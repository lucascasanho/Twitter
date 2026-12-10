enum ClassicPageScript {
    static let source = #"""
(() => {
  'use strict';
  if (location.protocol !== 'https:' || !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname)) return;
  if (window.__TWITTER_CLASSIC__) return;
  const opt = { hidePromoted: true, hideRecommendations: true, hidePremium: true, preferFollowing: true, classicTerms: true };
  const norm = s => (s || '').replace(/\s+/g, ' ').trim().toLowerCase();
  const labels = new Map(Object.entries({
    'post':'Tweet','posts':'Tweets','postar':'Tweetar','publicar':'Tweetar','publicação':'Tweet','publicações':'Tweets',
    'repost':'Retweet','reposts':'Retweets','repostar':'Retweetar','republicar':'Retweetar','republicações':'Retweets',
    'undo repost':'Undo Retweet','desfazer republicação':'Desfazer retweet','desfazer repostagem':'Desfazer retweet',
    'quote post':'Quote Tweet','citar publicação':'Citar tweet','new post':'New Tweet','nova publicação':'Novo tweet'
  }));
  const style = document.createElement('style');
  style.id = 'twitter-classic-local';
  (document.head || document.documentElement).appendChild(style);
  let scheduled = false, lastPath = '', manual = false, attempted = false;
  const adMarker = '[data-testid="promotedTweet"],[data-testid="PromotedTweet"],[data-testid="adLabel"],[data-testid="promotedIndicator"]';
  const tweetSelector = 'article[data-testid="tweet"],article[role="article"],article';
  const cellSelector = 'li[data-index],[data-testid="cellInnerDiv"]';
  const contentSelector = '[data-testid="tweetText"],[data-testid="User-Name"],[data-testid="UserName"],[data-testid="card.wrapper"],[data-testid="quoteTweet"],[data-testid="tweetPhoto"],[data-testid="videoPlayer"],[contenteditable],textarea,input,a,[role="link"],[role="button"],button,[role="group"],[data-testid="socialContext"]';
  const adLabels = new Set(['ad','ads','promoted','sponsored','advertisement','anúncio','anuncio','publicidade','promovido','promovida','patrocinado','patrocinada']);
  const isHome = () => /^\/home\/?$/.test(location.pathname);
  const isAuth = () => /^\/(i\/flow|login|signup|account\/access)(\/|$)/.test(location.pathname);
  const tabLabel = e => norm(e.innerText || e.getAttribute('aria-label'));
  const following = new Set(['following','seguindo']);
  const forYou = new Set(['for you','para você']);
  const controls = '[data-testid="tweetButton"],[data-testid="tweetButtonInline"],[data-testid="SideNav_NewTweet_Button"],[data-testid="retweet"],[data-testid="unretweet"],[data-testid="retweetConfirm"],[data-testid="unretweetConfirm"],[data-testid="quoteTweet"],[role="menuitem"],[role="tab"]';
  const originals = new WeakMap();
  function changeText(el) {
    // Never rewrite posts, user names, profile bios, editable text or login forms.
    if (el.closest('[data-testid="tweetText"],[contenteditable="true"],textarea,input')) return;
    if (el.getAttribute('role') === 'tab' && el.closest('article')) return;
    const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const n = walker.currentNode;
      if (n.parentElement?.closest('[data-testid="tweetText"],[contenteditable="true"],textarea,input')) continue;
      const old = originals.get(n);
      if (!opt.classicTerms) {
        if (old && n.nodeValue === old.replacement) n.nodeValue = old.original;
        originals.delete(n);
        continue;
      }
      const replacement = labels.get(norm(n.nodeValue));
      if (replacement && n.nodeValue !== replacement) {
        originals.set(n,{original:n.nodeValue,replacement});
        n.nodeValue = replacement;
      }
    }
  }
  function adTarget(article) {
    const cell = article.closest(cellSelector);
    if (!cell) return article;
    // A recycled or grouped cell must not hide unrelated tweets.
    return cell.querySelectorAll(tweetSelector).length === 1 ? cell : article;
  }
  function isAd(article) {
    if (article.matches(adMarker) || article.querySelector(adMarker)) return true;
    const cell = adTarget(article);
    if (cell !== article && (cell.matches(adMarker) || cell.querySelector(adMarker))) return true;
    // UI label only: do not match text inside posts, quoted cards, profiles,
    // links, social context, or controls. Match exact localized labels.
    for (const el of article.querySelectorAll('span,div[dir="ltr"],[aria-label]')) {
      if (el.closest(contentSelector) || el.closest('article') !== article) continue;
      const text = el.children.length === 0 ? norm(el.textContent) : '';
      const aria = norm(el.getAttribute('aria-label'));
      if (!adLabels.has(text) && !adLabels.has(aria)) continue;
      // Ignore bare labels outside a tweet header/metadata region when a
      // tweet body is present. The badge can precede or follow username.
      const body = article.querySelector('[data-testid="tweetText"]');
      if (body && !(el.compareDocumentPosition(body) & Node.DOCUMENT_POSITION_FOLLOWING)) continue;
      return true;
    }
    return false;
  }
  function filterAds() {
    const hidden = new Set();
    if (opt.hidePromoted && !isAuth()) {
      document.querySelectorAll(tweetSelector).forEach(article => {
        if (isAd(article)) hidden.add(adTarget(article));
      });
    }
    // Reconcile each pass: X virtualizes/reuses cells, so stale flags must go.
    document.querySelectorAll('[data-classic-ad-hidden]').forEach(el => {
      if (!hidden.has(el)) el.removeAttribute('data-classic-ad-hidden');
    });
    hidden.forEach(el => {
      if (!el.hasAttribute('data-classic-ad-hidden')) el.setAttribute('data-classic-ad-hidden','1');
    });
  }
  function configureVideos() {
    document.querySelectorAll('video').forEach(video => {
      if (video.hasAttribute('autoplay')) video.removeAttribute('autoplay');
      if (!video.hasAttribute('playsinline')) video.setAttribute('playsinline','');
      if (!video.hasAttribute('webkit-playsinline')) video.setAttribute('webkit-playsinline','');
    });
  }
  function setCSS() {
    const rules = [];
    if (!isAuth()) {
      if (opt.hidePromoted) rules.push('[data-classic-ad-hidden="1"]');
      if (opt.hideRecommendations) rules.push('[data-testid="whoToFollow"]');
      if (opt.hidePremium) rules.push('[data-testid="premium-upsell"],[data-testid="premiumUpsell"],[data-testid="subscriptionsUpsell"],[data-testid="super-upsell"],[data-testid="premium-signup"],nav a[href="/i/premium_sign_up"],nav a[href="/i/verified-choose"],nav a[href="/i/premium"],[data-testid="sidebarColumn"] a[href="/i/premium_sign_up"],[data-testid="sidebarColumn"] a[href="/i/verified-choose"],[data-testid="SideNav_Premium_Link"]');
      if (opt.classicTerms) rules.push('header a[data-testid="AppTabBar_Logo_Link"],header a[href="/home"][aria-label="X"]');
    }
    const css = rules.length ? rules.join(',\n') + '{display:none!important}' : '';
    if (style.textContent !== css) style.textContent = css;
  }
  function apply() {
    scheduled = false;
    if (lastPath !== location.pathname) { lastPath = location.pathname; manual = false; attempted = false; }
    setCSS();
    filterAds();
    if (isAuth()) return;
    configureVideos();
    document.querySelectorAll(controls).forEach(changeText);
    if (!opt.preferFollowing || manual || attempted || !isHome()) return;
    // Only act on an actual home tab list containing both feed tabs.
    const list = Array.from(document.querySelectorAll('[role="tablist"]')).find(el => {
      const tabs = Array.from(el.querySelectorAll('[role="tab"]'));
      return tabs.some(e => following.has(tabLabel(e))) && tabs.some(e => forYou.has(tabLabel(e)));
    });
    if (!list || list.closest('article,[role="dialog"]')) return;
    const tab = Array.from(list.querySelectorAll('[role="tab"]')).find(e => following.has(tabLabel(e)));
    if (!tab || tab.getAttribute('aria-selected') === 'true') { attempted = true; return; }
    if (document.querySelector('[role="dialog"],[contenteditable="true"]:focus')) return;
    attempted = true;
    tab.click();
  }
  function schedule() {
    if (scheduled) return;
    scheduled = true;
    setTimeout(apply, 120);
  }
  document.addEventListener('click', e => {
    if (!e.isTrusted || !(e.target instanceof Element) || !isHome()) return;
    const tab = e.target.closest('[role="tab"]');
    if (tab && (following.has(tabLabel(tab)) || forYou.has(tabLabel(tab)))) manual = true;
  }, true);
  window.__TWITTER_CLASSIC__ = {
    update(next, reset) {
      Object.assign(opt,next);
      if (reset) { manual = false; attempted = false; }
      schedule();
    }
  };
  new MutationObserver(schedule).observe(document.documentElement,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['aria-selected','data-testid','href','aria-label','autoplay','playsinline']});
  window.addEventListener('popstate',schedule);
  schedule();
})();
"""#
}

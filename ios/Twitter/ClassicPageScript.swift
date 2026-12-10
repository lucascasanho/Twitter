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
  let scheduled = false, lastPath = '', manual = false, lastClick = 0;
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
  function setCSS() {
    const rules = [];
    if (!isAuth()) {
      if (opt.hidePromoted) rules.push('[data-testid="placementTracking"],[data-testid="promotedTweet"],[data-testid="PromotedTweet"],[data-testid="cellInnerDiv"]:has([data-testid="placementTracking"]),[data-testid="cellInnerDiv"]:has([data-testid="promotedTweet"]),[data-testid="cellInnerDiv"]:has([data-testid="PromotedTweet"])');
      if (opt.hideRecommendations) rules.push('[data-testid="whoToFollow"]');
      if (opt.hidePremium) rules.push('[data-testid="premium-upsell"],[data-testid="premiumUpsell"],[data-testid="subscriptionsUpsell"],[data-testid="super-upsell"],[data-testid="premium-signup"],nav a[href="/i/premium_sign_up"],nav a[href="/i/verified-choose"],nav a[href="/i/premium"],[data-testid="sidebarColumn"] a[href="/i/premium_sign_up"],[data-testid="sidebarColumn"] a[href="/i/verified-choose"],[data-testid="SideNav_Premium_Link"]');
      if (opt.classicTerms) rules.push('header a[data-testid="AppTabBar_Logo_Link"],header a[href="/home"][aria-label="X"]');
    }
    const css = rules.length ? rules.join(',\n') + '{display:none!important}' : '';
    if (style.textContent !== css) style.textContent = css;
  }
  function apply() {
    scheduled = false;
    if (lastPath !== location.pathname) { lastPath = location.pathname; manual = false; lastClick = 0; }
    setCSS();
    if (isAuth()) return;
    document.querySelectorAll(controls).forEach(changeText);
    if (!opt.preferFollowing || manual || !isHome()) return;
    const tab = Array.from(document.querySelectorAll('[role="tab"]')).find(e => following.has(tabLabel(e)));
    if (!tab || tab.getAttribute('aria-selected') === 'true' || Date.now() - lastClick < 4000) return;
    // Do not interrupt an open composer or dialog.
    if (document.querySelector('[role="dialog"],[contenteditable="true"]:focus')) return;
    lastClick = Date.now();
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
      if (reset) { manual = false; lastClick = 0; }
      schedule();
    }
  };
  new MutationObserver(schedule).observe(document.documentElement,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['aria-selected','data-testid','href']});
  window.addEventListener('popstate',schedule);
  schedule();
})();
"""#
}

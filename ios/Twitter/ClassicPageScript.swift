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
  const adMarker = '[data-testid="promotedTweet"],[data-testid="PromotedTweet"],[data-testid="adLabel"],[data-testid="promotedIndicator"],[class*="data-ad-disclosure"],[data-ad-disclosure],svg[data-icon="icon-promoted-square-fill"],[href="#icon-promoted-square-fill"],[href="#icon-promoted-square"]';
  const tweetSelector = 'article[data-testid="tweet"],article[role="article"],article';
  const cellSelector = 'li[data-index],[data-testid="cellInnerDiv"]';
  const contentSelector = '[data-testid="tweetText"],[data-testid="User-Name"],[data-testid="UserName"],[data-testid="card.wrapper"],[data-testid="quoteTweet"],[data-testid="tweetPhoto"],[data-testid="videoPlayer"],[contenteditable],textarea,input,a,[role="link"],[role="button"],button,[role="group"],[data-testid="socialContext"]';
  const protectedContent = '[data-testid="tweetText"],[data-testid="User-Name"],[data-testid="UserName"],[data-testid="quoteTweet"],[contenteditable],textarea,input,[data-testid="socialContext"]';
  const footerLabel = /^(?:ad|advertisement|sponsored|promoted|anúncio|anuncio|publicidade|patrocinado|patrocinada|promovido|promovida)\s+(?:from|by|de|do|da|por)\s+\S/;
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
  const metrics = { articles:0, cells:0, markers:0, labels:0, footer:0, hidden:0 };
  function eligible(el, article) {
    if (el.closest(protectedContent)) return false;
    const owner = el.closest(tweetSelector);
    return !owner || owner === article;
  }
  function primaryArticles(cell) {
    return Array.from(cell.querySelectorAll(tweetSelector)).filter(el => !el.parentElement?.closest(tweetSelector));
  }
  function adTarget(article) {
    const outer = article.closest('li[data-index]');
    if (outer && primaryArticles(outer).length === 1) return outer;
    const cell = article.closest('[data-testid="cellInnerDiv"]');
    return cell && primaryArticles(cell).length === 1 ? cell : article;
  }
  function classify(article) {
    const cell = adTarget(article);
    for (const el of [cell,...cell.querySelectorAll(adMarker)]) {
      if (el.matches(adMarker) && eligible(el,article)) return 'markers';
    }
    for (const el of cell.querySelectorAll('span,div,[aria-label],a,button')) {
      if (!eligible(el,article)) continue;
      const leaf = el.children.length === 0;
      const aria = norm(el.getAttribute('aria-label'));
      const link = el.closest('a,[role="link"]');
      const disclosureLink = link && (link.getAttribute('target') === '_blank' || link.classList.contains('x-link'));
      if (disclosureLink && (leaf || el === link)) {
        const raw = norm(el.textContent);
        if ((raw.length <= 180 && footerLabel.test(raw)) || (aria.length <= 180 && footerLabel.test(aria))) return 'footer';
      }
      if (el.closest(contentSelector)) continue;
      if ((leaf && adLabels.has(norm(el.textContent))) || adLabels.has(aria)) return 'labels';
    }
    return null;
  }
  function filterAds() {
    const hidden = new Set();
    const articles = Array.from(document.querySelectorAll(tweetSelector)).filter(el => !el.parentElement?.closest(tweetSelector));
    const cells = Array.from(document.querySelectorAll(cellSelector));
    Object.assign(metrics,{articles:articles.length,cells:cells.length,markers:0,labels:0,footer:0,hidden:0});
    if (!isAuth()) {
      for (const article of articles) {
        const kind = classify(article);
        if (kind) {
          metrics[kind]++;
          if (opt.hidePromoted) hidden.add(adTarget(article));
        }
      }
      for (const cell of cells) {
        if (cell.querySelector(tweetSelector) || cell.closest(tweetSelector)) continue;
        const marker = Array.from(cell.querySelectorAll(adMarker)).find(el => !el.closest(protectedContent));
        if (marker) {
          metrics.markers++;
          if (opt.hidePromoted) hidden.add(cell);
        }
      }
    }
    document.querySelectorAll('[data-classic-ad-hidden]').forEach(el => {
      if (!hidden.has(el)) el.removeAttribute('data-classic-ad-hidden');
    });
    hidden.forEach(el => {
      if (!el.hasAttribute('data-classic-ad-hidden')) el.setAttribute('data-classic-ad-hidden','1');
    });
    metrics.hidden = hidden.size;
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
    diagnostic() {
      return ['Filtro 0.2.2: ativo','Ocultar anúncios: '+(opt.hidePromoted?'sim':'não'),'Publicações no DOM: '+metrics.articles,'Células: '+metrics.cells,'Marcadores: '+metrics.markers,'Rótulos: '+metrics.labels,'Rodapés: '+metrics.footer,'Ocultos nesta tela: '+metrics.hidden].join('\n');
    },
    update(next, reset) {
      Object.assign(opt,next);
      if (reset) { manual = false; attempted = false; }
      schedule();
    }
  };
  new MutationObserver(schedule).observe(document.documentElement,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['aria-selected','data-testid','href','aria-label','autoplay','playsinline','class','data-ad-disclosure','data-icon','target']});
  window.addEventListener('popstate',schedule);
  schedule();
})();
"""#
}

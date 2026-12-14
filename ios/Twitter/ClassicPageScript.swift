enum ClassicPageScript {
    static let source = #"""
(() => {
  'use strict';
  if (location.protocol !== 'https:' || !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname)) return;
  if (window.__TWITTER_CLASSIC__) return;
  const opt = { hidePromoted: true, hideRecommendations: true, hidePremium: true, preferFollowing: true, classicTerms: true };
  const norm = s => (s || '').replace(/\s+/g, ' ').trim().toLowerCase();
  const labels = new Map(Object.entries({
    'post':'Tweet','posts':'Tweets','postar':'Tweet','publicar':'Tweet','publicação':'Tweet','publicações':'Tweets',
    'repost':'Retweet','reposts':'Retweets','repostar':'Retweet','republicar':'Retweet','republicações':'Retweets',
    'postagens':'Tweets','postagem':'Tweet','repostado':'Retweetado','reposted':'Retweeted','desfazer repost':'Desfazer retweet',
    'republicação':'Retweet','compartilhar post':'Compartilhar tweet','ver post':'Ver tweet',
    'post your reply':'Tweet your reply',
    'publique sua resposta':'Tweete sua resposta','postar resposta':'Tweetar resposta',
    'copiar link do post':'Copiar link do tweet','copy link to post':'Copy link to Tweet',
    'repost this post':'Retweet this Tweet','your posts':'Your Tweets','seus posts':'Seus tweets',
    'suas publicações':'Seus tweets','publicação fixada':'Tweet fixado','nova postagem':'Novo tweet',
    'citar post':'Citar tweet','nova publicação foi enviada':'Novo tweet enviado','repostagem':'Retweet','repostagens':'Retweets','republicado':'Retweetado',
    'your post was sent':'Your Tweet was sent','seu post foi enviado':'Seu tweet foi enviado',
    'sua publicação foi enviada':'Seu tweet foi enviado','sua publicação':'Seu tweet',
    'sua publicação foi excluída':'Seu tweet foi excluído','excluir publicação':'Excluir tweet',
    'ver publicação':'Ver tweet','editar publicação':'Editar tweet','compartilhar publicação':'Compartilhar tweet',
    'copiar link da publicação':'Copiar link do tweet','publicações e respostas':'Tweets e respostas',
    'publicações curtidas':'Tweets curtidos','republicou':'Retweetou','repostou':'Retweetou',
    'undo repost':'Undo Retweet','desfazer republicação':'Desfazer retweet','desfazer repostagem':'Desfazer retweet',
    'quote post':'Quote Tweet','citar publicação':'Citar tweet','new post':'New Tweet','nova publicação':'Novo tweet'
  }));
  const style = document.createElement('style');
  style.id = 'twitter-classic-local';
  (document.head || document.documentElement).appendChild(style);
  let scheduled = false, lastPath = '', manual = false, attempted = false;
  const adMarker = '[data-testid="promotedTrend"],[data-testid="promotedUser"],[data-testid="promotedVideo"],[data-testid="videoAd"],[data-testid="adSlot"],[data-testid="adBanner"],[data-promoted="true"],[data-ad-id]:not([data-ad-id=""]),[data-testid="promotedTweet"],[data-testid="PromotedTweet"],[data-testid="adLabel"],[data-testid="promotedIndicator"],[class*="data-ad-disclosure"],[data-ad-disclosure],svg[data-icon="icon-promoted-square-fill"],[href="#icon-promoted-square-fill"],[href="#icon-promoted-square"]';
  const tweetSelector = 'article[data-testid="tweet"],article[role="article"],article';
  const cellSelector = 'li[data-index],[data-testid="cellInnerDiv"]';
  const contentSelector = '[data-testid="tweetText"],[data-testid="User-Name"],[data-testid="UserName"],[data-testid="card.wrapper"],[data-testid="quoteTweet"],[data-testid="tweetPhoto"],[data-testid="videoPlayer"],[contenteditable],textarea,input,a,[role="link"],[role="button"],button,[role="group"],[data-testid="socialContext"]';
  const protectedContent = '[data-testid="UserDescription"],[data-testid="UserProfileHeader_Items"],[data-testid="messageText"],[data-testid="card.wrapper"],[data-testid="DMComposer"],[data-testid="tweetTextarea_0"],[data-testid="UserCell"] [dir="auto"],[data-testid="tweetText"],[data-testid="User-Name"],[data-testid="UserName"],[data-testid="quoteTweet"],[contenteditable],textarea,input,[data-testid="socialContext"]';
  const footerLabel = /^(?:ad|advertisement|sponsored|promoted|anúncio|anuncio|publicidade|patrocinado|patrocinada|promovido|promovida)\s+(?:from|by|de|do|da|por)\s+\S/;
  const adLabels = new Set(['ad','ads','promoted','sponsored','advertisement','anúncio','anuncio','publicidade','promovido','promovida','patrocinado','patrocinada','impulsionado','impulsionada','boosted']);
  const isHome = () => /^\/home\/?$/.test(location.pathname);
  const isAuth = () => /^\/(i\/flow|login|signup|account\/access)(\/|$)/.test(location.pathname);
  const tabLabel = e => norm(e.innerText || e.getAttribute('aria-label'));
  const following = new Set(['following','seguindo']);
  const forYou = new Set(['for you','para você']);
  const controls = [
    'button','[role="button"]','[role="menuitem"]','[role="tab"]','[role="heading"]',
    '[role="alert"]','[role="status"]','[data-testid="toast"]','[data-testid="notification"]',
    '[data-testid="socialContext"]','[data-testid="tweetButton"]','[data-testid="tweetButtonInline"]',
    '[data-testid="SideNav_NewTweet_Button"]','[data-testid="retweet"]','[data-testid="unretweet"]',
    '[data-testid="retweetConfirm"]','[data-testid="unretweetConfirm"]','[data-testid="quoteTweet"][role="menuitem"]',
    '[data-testid="primaryColumn"] h2','[data-testid="platformName"]','[data-testid="tweetTextarea_0_label"]',
    '[data-testid="confirmationSheetConfirm"]','[data-testid="confirmationSheetCancel"]','[data-testid="confirmationSheetDialog"]',
    '[data-testid="settingsDetail"] a','nav a','[aria-label]','[title]','[placeholder]','[data-text-placeholder]'
  ].join(',');
  const originals = new WeakMap();
  const protectedText = protectedContent.replace(',[data-testid="socialContext"]','')
    .replace(',[data-testid="quoteTweet"]','') + ',[data-testid="quoteTweet"]:not([role="menuitem"]),[data-testid="UserAvatar-Container"],[data-testid="tweetPhoto"],[data-testid="UserBio"],[data-testid="dmConversationEntry"],[data-testid="notification"] [dir="auto"] a,code,pre,script,style';
  function translate(value,el) {
    if (!value || value.length > 220 || /https?:|www\.|[@#\/]|\w\.\w{2,}/i.test(value)) return value;
    const key = norm(value);
    const exact = labels.get(key);
    if (exact) return value.replace(value.trim(),exact);
    if (key === 'x' && el.matches('[data-testid="AppTabBar_Logo_Link"],a[href="/home"],[data-testid="platformName"]')) return 'Twitter';
    // Limit phrases to UI grammar. In particular don't edit arbitrary sender names.
    if (!/^(?:[\d.,\s]+[km]?\s*|(?:new|quote|undo|share|delete|view|edit|send|copy link to|your|see|show|more|pinned|like|reply to|citar|desfazer|novo|ver|editar|excluir|compartilhar|seu|mostrar|mais|curtir|responder ao)\s+)?(?:reposts?|posts?|reposted|repostado|republicações|publicações|postar|repostar|republicar|tweets?)\b|^(?:about|on|join|search|sobre o|no|buscar no|pesquisar no) x$|^(?:publicações|republicações)\s/i.test(key)) return value;
    return value.replace(/\b(?:repostado|reposted|repostar|republicar|postar|republicações|publicações|reposts?|posts?)\b/gi,word=>labels.get(norm(word)) || word)
      .replace(/\bX$/,'Twitter');
  }
  function rewrite(node,key,el) {
    const current = key ? node.getAttribute(key) : node.nodeValue;
    const saved = originals.get(node) || {};
    const old = saved[key];
    if (old && current === old.replacement) {
      if (opt.classicTerms) return;
      if (key) node.setAttribute(key,old.original); else node.nodeValue = old.original;
      delete saved[key];
      return;
    }
    if (!opt.classicTerms) return;
    const replacement = translate(current,el);
    if (replacement === current) return;
    saved[key] = {original:current,replacement};
    originals.set(node,saved);
    if (key) node.setAttribute(key,replacement); else node.nodeValue = replacement;
  }
  function changeText(el) {
    // Only change the placeholder of a composer. Never visit an editor's text.
    if (el.matches('[data-text-placeholder],textarea[placeholder]') && el.closest('[data-testid^="tweetTextarea"],[data-testid="toolBar"]')) {
      for (const key of ['data-text-placeholder','placeholder']) if (el.hasAttribute(key)) rewrite(el,key,el);
      return;
    }
    if (el.closest(protectedText)) return;
    for (const attr of ['aria-label','title','placeholder','data-text-placeholder']) {
      if (el.hasAttribute(attr)) rewrite(el,attr,el);
    }
    if (el.matches('article,[role="group"],[role="region"],[role="dialog"],[role="main"],[role="navigation"]') ||
        !el.matches('button,[role="button"],[role="menuitem"],[role="tab"],[role="heading"],[role="alert"],[role="status"],[data-testid],nav a,[data-testid="settingsDetail"] a,h2')) return;
    const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const n = walker.currentNode;
      if (!n.parentElement?.closest(protectedText)) rewrite(n,'',el);
    }
  }
  let fullScan = true;
  const dirty = new Set();
  function updateLabels() {
    if (fullScan) document.querySelectorAll(controls).forEach(changeText);
    else for (const el of dirty) {
      if (!el.isConnected) continue;
      const owner = el.closest(controls);
      if (owner) changeText(owner);
      el.querySelectorAll(controls).forEach(changeText);
    }
    fullScan = false;
    dirty.clear();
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
  const cached = new WeakMap();
  function filterAds() {
    const hidden = new Set();
    const articles = Array.from(document.querySelectorAll(tweetSelector)).filter(el => !el.parentElement?.closest(tweetSelector));
    const cells = Array.from(document.querySelectorAll(cellSelector));
    Object.assign(metrics,{articles:articles.length,cells:cells.length,markers:0,labels:0,footer:0,hidden:0});
    if (!isAuth()) {
      for (const article of articles) {
        const target = adTarget(article);
        if (!cached.has(target)) cached.set(target,classify(article));
        const kind = cached.get(target);
        if (kind) {
          metrics[kind]++;
          if (opt.hidePromoted) hidden.add(target);
        }
      }
      for (const cell of cells) {
        if (cell.querySelector(tweetSelector) || cell.closest(tweetSelector)) continue;
        if (cell.parentElement?.closest(cellSelector)) continue;
        const marker = cell.matches(adMarker) || Array.from(cell.querySelectorAll(adMarker)).find(el => !el.closest(protectedContent));
        if (marker) {
          metrics.markers++;
          if (opt.hidePromoted) hidden.add(cell);
        }
      }
    }
    if (!isAuth() && opt.hidePromoted) {
      for (const el of document.querySelectorAll(adMarker)) {
        if (!el.closest(cellSelector+','+tweetSelector+','+protectedContent)) hidden.add(el);
      }
    }
    if (!isAuth() && opt.hidePromoted) {
      for (const link of document.querySelectorAll(':is([data-testid="DashDrawer"],nav,[role="menu"]) :is(a,button,[role="menuitem"])')) {
        if (!link.closest('article,[data-testid="UserCell"]') &&
            /^(ads|twitter ads|x ads|ads manager|gerenciador de anúncios|anúncios)$/.test(norm(link.getAttribute('aria-label') || link.textContent))) hidden.add(link);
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
      window.classicPlayback?.protect(video);
      if (video.closest('[data-classic-ad-hidden]') && !video.paused) video.pause();
      if (video.hasAttribute('autoplay')) video.removeAttribute('autoplay');
      if (!video.hasAttribute('playsinline')) video.setAttribute('playsinline','');
      if (!video.hasAttribute('webkit-playsinline')) video.setAttribute('webkit-playsinline','');
    });
  }
  function setCSS() {
    const rules = [];
    if (!isAuth()) {
      if (opt.hidePromoted) rules.push('[data-testid="SideNav_Ads_Link"],[data-testid="adsManager"],:is(nav,[role="menu"],[data-testid="DashDrawer"],[data-testid="sidebarColumn"]) a:is([href^="https://ads.twitter.com/"],[href^="https://ads.x.com/"],[href="/i/ads"],[href="/i/ads_manager"],[href^="/i/ads/"])');
      if (opt.hideRecommendations) rules.push('[data-testid="whoToFollow"]');
      if (opt.hidePremium) rules.push('[data-testid="premiumBanner"],[data-testid="premiumPrompt"],:is([role="menu"],[data-testid="DashDrawer"]) a:is([href^="/i/premium_sign_up"],[href^="/i/verified-choose"],[href="/i/premium"]),[data-testid="premium-upsell"],[data-testid="premiumUpsell"],[data-testid="subscriptionsUpsell"],[data-testid="super-upsell"],[data-testid="premium-signup"],nav a[href="/i/premium_sign_up"],nav a[href="/i/verified-choose"],nav a[href="/i/premium"],[data-testid="sidebarColumn"] a[href="/i/premium_sign_up"],[data-testid="sidebarColumn"] a[href="/i/verified-choose"],[data-testid="SideNav_Premium_Link"]');
      if (opt.classicTerms) rules.push('header a[data-testid="AppTabBar_Logo_Link"],header a[href="/home"]:is([aria-label="X"],[aria-label="Twitter"])');
    }
    let css = rules.length ? rules.join(',\n') + '{display:none!important}' : '';
    // Keep a measurable zero-height box for virtual list ResizeObservers.
    // Don't modify transforms, sibling positions, scroll offsets or React keys.
    if (!isAuth() && opt.hidePromoted) css += '[data-classic-ad-hidden]{list-style:none!important;box-sizing:border-box!important;height:0!important;max-height:0!important;min-height:0!important;overflow:hidden!important;margin:0!important;padding:0!important;border:0!important;visibility:hidden!important;pointer-events:none!important}[data-classic-ad-hidden]>*{display:none!important}';
    if (style.textContent !== css) style.textContent = css;
  }
  function apply() {
    scheduled = false;
    if (lastPath !== location.pathname) { lastPath = location.pathname; fullScan = true; manual = false; attempted = false; }
    setCSS();
    filterAds();
    if (isAuth()) { dirty.clear(); return; }
    configureVideos();
    window.__classicMedia?.refresh();
    updateLabels();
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
      return ['Filtro 0.3.0: ativo','Ocultar anúncios: '+(opt.hidePromoted?'sim':'não'),'Tweets no DOM: '+metrics.articles,'Células: '+metrics.cells,'Marcadores: '+metrics.markers,'Rótulos: '+metrics.labels,'Rodapés: '+metrics.footer,'Ocultos nesta tela: '+metrics.hidden,'Removidos antes do layout: '+(window.__classicTimeline?.stats.removed ?? 0),'Intervalos de vídeo: '+(window.__classicTimeline?.stats.breaks ?? 0)].join('\n');
    },
    update(next, reset) {
      fullScan = true;
      Object.assign(opt,next);
      window.__classicTimeline?.update(next);
      if (reset) { manual = false; attempted = false; }
      schedule();
    }
  };
  new MutationObserver(records=>{
    for (const record of records) {
      const el = record.target.nodeType === 1 ? record.target : record.target.parentElement;
      if (!el) continue;
      if (record.type !== 'childList' || !record.addedNodes.length || record.addedNodes[0].nodeType === 3) dirty.add(el);
      for (const selector of [tweetSelector,'li[data-index]','[data-testid="cellInnerDiv"]']) {
        const target = el.closest(selector);
        if (target) cached.delete(target);
      }
      for (const added of record.addedNodes) {
        if (added.nodeType === 1) {
          dirty.add(added);
          cached.delete(added);
          added.querySelectorAll(cellSelector+','+tweetSelector).forEach(n=>cached.delete(n));
        }
      }
    }
    schedule();
  }).observe(document.documentElement,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['aria-selected','data-testid','href','aria-label','autoplay','playsinline','class','data-ad-disclosure','data-icon','target','data-ad-id','data-promoted','title','placeholder','data-text-placeholder','data-index','src','role']});
  window.addEventListener('popstate',schedule);
  schedule();
})();
"""#
}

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
  let scheduled = false, lastPath = '', manual = false, lastAccount = '';
  const previousRows = new WeakMap();
  const adMarker = '[data-testid="promotedTrend"],[data-testid="promotedUser"],[data-testid="promotedVideo"],[data-testid="videoAd"],[data-testid="adSlot"],[data-testid="adBanner"],[data-promoted="true"],[data-ad-id]:not([data-ad-id=""]),[data-testid="promotedTweet"],[data-testid="PromotedTweet"],[data-testid="adLabel"],[data-testid="promotedIndicator"],[class*="data-ad-disclosure"],[data-ad-disclosure],svg[data-icon="icon-promoted-square-fill"],[href="#icon-promoted-square-fill"],[href="#icon-promoted-square"]';
  const tweetSelector = 'article[data-testid="tweet"],article[role="article"],article';
  const cellSelector = 'li[data-index],[data-testid="cellInnerDiv"]';
  const contentSelector = '[data-testid="tweetText"],[data-testid="User-Name"],[data-testid="UserName"],[data-testid="card.wrapper"],[data-testid="quoteTweet"],[data-testid="tweetPhoto"],[data-testid="videoPlayer"],[contenteditable],textarea,input,a,[role="link"],[role="button"],button,[role="group"],[data-testid="socialContext"]';
  const protectedContent = '[data-testid="UserDescription"],[data-testid="UserProfileHeader_Items"],[data-testid="messageText"],[data-testid="card.wrapper"],[data-testid="DMComposer"],[data-testid="tweetTextarea_0"],[data-testid="UserCell"] [dir="auto"],[data-testid="tweetText"],[data-testid="User-Name"],[data-testid="UserName"],[data-testid="quoteTweet"],[contenteditable],textarea,input,[data-testid="socialContext"]';
  const footerLabel = /^(?:ad|advertisement|sponsored|promoted|anúncio|anuncio|publicidade|patrocinado|patrocinada|promovido|promovida)\s+(?:from|by|de|do|da|por)\s+\S/;
  const adLabels = new Set(['ad','ads','promoted','sponsored','advertisement','anúncio','anuncio','publicidade','promovido','promovida','patrocinado','patrocinada','impulsionado','impulsionada','boosted']);
  const isHome = () => /^\/home\/?$/.test(location.pathname);
  const isAuth = () => /^\/(i\/flow|login|signup|account\/access)(\/|$)/.test(location.pathname);
  const tabLabel = e => {
    const label=norm(e.getAttribute('aria-label') || e.innerText || e.textContent);
    const text=norm(e.innerText || e.textContent);
    if(e.getAttribute('role')==='tab' && /^(?:following|seguindo|for you|para você)$/.test(text)) {
      if(/\bpopular\b/.test(label)) return text+' popular';
      if(/\b(?:recent|latest|recente|recentes)\b/.test(label)) return text+' recent';
      return text;
    }
    return label;
  };
  const following = new Set(['following','seguindo']);
  const forYou = new Set(['for you','para você']);
  const recent = /^(?:recent|latest|most recent|recente|recentes|mais recentes)$/;
  const popular = /^(?:popular|top|most popular|mais populares)$/;
  const selected = el => ['aria-selected','aria-checked','aria-pressed','aria-current'].some(k=>el.getAttribute(k)==='true');
  const isFollowing = el => following.has(tabLabel(el)) || /^(following|seguindo)[\s,:·-]+(recent|latest|recente|popular|mais recentes)$/.test(tabLabel(el));
  const safeControl = el => !el.closest('article,[role="dialog"],[hidden],[aria-hidden="true"],[contenteditable],form');
  const sortControls = '[role="radio"],[role="tab"],button,[role="button"]';
  function sortPair() {
    for (const group of document.querySelectorAll('[role="radiogroup"],[role="tablist"],[data-testid="primaryColumn"] > header')) {
      if (!safeControl(group) || group.closest('[role="menu"],[role="listbox"]')) continue;
      const nodes = [...group.querySelectorAll(sortControls)].filter(safeControl);
      const latest = nodes.find(e=>recent.test(tabLabel(e)));
      const top = nodes.find(e=>popular.test(tabLabel(e)));
      if (latest && top) return {latest,top};
    }
  }
  function resetFeed() {
    manual = false;
  }
  function chooseFeed() {
    if (!opt.preferFollowing || manual) return 'manual';
    const list = [...document.querySelectorAll('[role="tablist"]')].find(el=>{
      const tabs = [...el.querySelectorAll('[role="tab"]')];
      return safeControl(el) && tabs.some(isFollowing) && tabs.some(e=>forYou.has(tabLabel(e)));
    });
    if (!list) return 'unknown';
    const tab = [...list.querySelectorAll('[role="tab"]')].find(isFollowing);
    if (!selected(tab)) return 'waiting';
    const pair = sortPair();
    if ((pair && selected(pair.top)) || /\bpopular$/.test(tabLabel(tab))) return 'popular';
    if ((pair && selected(pair.latest)) || /\b(?:recent|latest|recente|recentes)$/.test(tabLabel(tab))) return 'recent';
    return 'following';
  }
  function account() {
    const profile = [...document.querySelectorAll('a[data-testid="AppTabBar_Profile_Link"],a[data-testid="SideNav_Profile_Link"],[data-testid="DashDrawer"] a[data-testid="profile"],[data-testid="AccountDrawer"] a[data-testid="profile"],nav a:is([aria-label="Profile"],[aria-label="Perfil"])')].find(a=>!a.closest('article,form,[contenteditable]'));
    const handle = profile?.origin === location.origin && profile.pathname.match(/^\/(\w{1,15})\/?$/)?.[1];
    const switcher = document.querySelector('[data-testid="SideNav_AccountSwitcher_Button"],[data-testid="AppTabBar_AccountSwitcher_Button"]');
    const avatar = document.querySelector('[data-testid="TopNavBar"] [data-testid^="UserAvatar-Container-"],header [role="button"] [data-testid^="UserAvatar-Container-"],header button [data-testid^="UserAvatar-Container-"],header [data-testid="AppTabBar_AccountSwitcher_Button"] [data-testid^="UserAvatar-Container-"],[data-testid="SideNav_AccountSwitcher_Button"] [data-testid^="UserAvatar-Container-"]');
    const identity=[...document.querySelectorAll(drawerSelector)].map(drawer=>accountHeading(drawer)).find(Boolean);
    return (handle || switcher?.textContent.match(/@(\w{1,15})\b/)?.[1] ||
      avatar?.dataset.testid.match(/^UserAvatar-Container-(\w{1,15})$/)?.[1] || identity?.pathname.split('/')[1] || '').toLowerCase();
  }
  function accountHeading(drawer,owner) {
    const links = [...drawer.querySelectorAll('a[href]')];
    const identities = links.filter(a => {
      const name=a.pathname.match(/^\/(\w{1,15})\/?$/)?.[1];
      return name && (!owner || name.toLowerCase() === owner) && a.origin===location.origin &&
        !a.closest('article,[data-testid=UserCell],[data-classic-counts],form,[contenteditable]');
    });
    return identities.find(a => a.matches('[data-testid="profile"],[data-testid="SideNav_Profile_Link"],[data-testid="AppTabBar_Profile_Link"],[aria-label="Profile"],[aria-label="Perfil"]')) ||
      identities.find(a => drawer.matches(drawers) && (a.textContent + ' ' + (a.getAttribute('aria-label') || ''))
        .toLowerCase().split(/\s+/).includes('@'+a.pathname.split('/')[1].toLowerCase())) ||
      (owner && drawer.matches(drawers) ? identities[0] : null);
  }
  function identifyRows(active) {
    const seen = new Set(), collapsed = new Set();
    let confirmed = false;
    if (active) for (const row of document.querySelectorAll('main article,[data-testid="primaryColumn"] article')) {
      if (row.parentElement.closest('article,[role="dialog"],[data-testid="sidebarColumn"],[data-classic-ad-hidden]') || row.matches('[data-classic-ad-hidden]')) continue;
      const time = [...row.querySelectorAll('a[href] time')].find(e=>!e.closest('[data-testid="quoteTweet"],[data-testid="card.wrapper"],[data-testid="tweetText"]'));
      const link = time?.closest('a');
      const source = link?.origin === location.origin && link.pathname.match(/^\/\w+\/status\/(\d+)\/?$/)?.[1];
      const context = row.querySelector('[data-testid="socialContext"]');
      const by = (context?.closest('a') || context?.querySelector('a'))?.pathname.match(/^\/(\w+)\/?$/)?.[1]?.toLowerCase();
      const share = by && window.__classicTimeline?.share(source+'@'+by);
      const id = share?.id || source;
      const stamp = share?.time || Date.parse(time?.dateTime);
      if (!id || !Number.isFinite(stamp)) { delete row.dataset.classicId; continue; }
      // During account switching the previous feed can outlive its header.
      const old = previousRows.get(row);
      if (old?.owner && old.id === id && old.owner !== lastAccount) { delete row.dataset.classicId; continue; }
      previousRows.set(row,{id,owner:lastAccount});
      if (window.__classicTimeline?.recent?.(id)) confirmed = true;
      row.dataset.classicId = id;
      row.dataset.classicTime = String(stamp);
      if (seen.has(id)) collapsed.add(adTarget(row));
      seen.add(id);
    }
    document.querySelectorAll('[data-classic-duplicate]').forEach(e=>{
      if (!collapsed.has(e)) delete e.dataset.classicDuplicate;
    });
    collapsed.forEach(e=>e.dataset.classicDuplicate='1');
    return confirmed;
  }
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
    if (['post','postar','publicar'].includes(key) && el.closest('[data-testid="tweetButton"],[data-testid="tweetButtonInline"]')) {
      return value.replace(value.trim(), key === 'post' ? 'Tweet' : 'Tweetar');
    }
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
  const drawers='[data-testid="DashDrawer"],[data-testid="SideNav"],[data-testid="AccountDrawer"]';
  const drawerSelector=drawers+',[role="dialog"][data-testid="sheetDialog"]';
  const profileCounts=new Map(), displayedCounts=new WeakMap(), formatter=new Intl.NumberFormat('pt-BR');
  let nextProfileRequest = 0;
  const socialPath=(owner,kind)=>'/'+owner+'/'+kind;
  function countLink(scope,owner,kind) {
    return [...scope.querySelectorAll('a[href]')].find(a=>a.origin===location.origin &&
      !a.closest('article,[data-classic-counts],[data-testid="UserCell"],[data-testid="tweetText"]') &&
      a.pathname.toLowerCase().replace(/\/$/,'')===socialPath(owner,kind));
  }
  function number(link) {
    if(!link) return;
    for(const value of [link.title,link.getAttribute('aria-label'),link.firstElementChild?.textContent,link.textContent]){
      const normalized = value?.trim().replace(/^(?:followers?|following|seguindo|seguidores?)\s+/i,'')
        .replace(/\s+(?:followers?|following|seguindo|seguidores?)$/i,'');
      const match=normalized?.match(/^(\d{1,3}(?:[.,\s]\d{3})+|\d+)$/);
      if(match) {
        const n=Number(match[1].replace(/\D/g,''));
        if(Number.isSafeInteger(n)) return n;
      }
    }
  }
  function countsFrom(scope,owner) {
    if(!scope) return;
    const following=number(countLink(scope,owner,'following'));
    const followers=number(countLink(scope,owner,'followers'));
    if(following!=null && followers!=null) return {following,followers};
  }
  function readProfile(owner,drawer) {
    const now=Date.now();
    const fresh=window.__classicTimeline?.counts?.(owner);
    let saved=profileCounts.get(owner);
    if(saved && now-saved.at>300000) saved=null;
    if(fresh && (!saved || fresh.at>saved.at)) saved=fresh;
    if(saved && now-saved.at>300000) saved=null;
    const profile=location.pathname.toLowerCase().replace(/\/$/,'')==='/'+owner &&
      document.querySelector('[data-testid="primaryColumn"],main');
    for(const scope of [drawer,profile]) {
      if(!scope) continue;
      const values=countsFrom(scope,owner);
      if(!values) continue;
      const {following,followers}=values;
      // The site can update its own two links without a new viewer response.
      // Don't let unchanged DOM overwrite a newer response on every mutation.
      const last=displayedCounts.get(scope), signature=[owner,following,followers].join('/');
      if(!saved || (last && last.owner===owner && last.signature!==signature) || (!last && scope===profile))
        saved={following,followers,at:now};
      displayedCounts.set(scope,{owner,signature});
    }
    if(!saved) {profileCounts.delete(owner);return;}
    profileCounts.set(owner,saved);
    if(profileCounts.size>3) profileCounts.delete(profileCounts.keys().next().value);
    return saved;
  }
  function activeDrawer(owner) {
    return [...document.querySelectorAll(drawerSelector)].find(drawer => {
      if (drawer.closest('[hidden],[aria-hidden="true"],[inert],article,form,[contenteditable]') ||
          getComputedStyle(drawer).visibility !== 'visible' || !accountHeading(drawer,owner)) return false;
      const rect = drawer.getBoundingClientRect();
      return rect.height > 0 && rect.width > 0 && rect.right > 0 && rect.left < innerWidth;
    });
  }
  function updateDrawer(owner) {
    if(isAuth() || location.pathname==='/logout') {
      profileCounts.clear();
      window.__classicTimeline?.clearCounts?.();
    }
    const open = owner && activeDrawer(owner);
    const data=owner && readProfile(owner,open);
    if(open && !data && nextProfileRequest<=Date.now() && !document.hidden && navigator.onLine) {
      const bridge=window.webkit?.messageHandlers?.classic;
      if(bridge) {
        nextProfileRequest=Date.now()+30000;
        bridge.postMessage({action:'drawerProfile', owner});
      }
    }
    const hidden=new Set();
    for(const drawer of document.querySelectorAll(drawerSelector)) {
      if(drawer.parentElement?.closest(drawerSelector) || drawer.closest('article,form,[contenteditable]')) continue;
      const heading=owner && accountHeading(drawer,owner);
      let block=drawer.querySelector('[data-classic-counts]');
      if(!heading && !drawer.matches(drawers)) {
        block?.remove();
        continue;
      }
      if(!heading || !data || heading.closest('form,[hidden],[aria-hidden=true]')) { block?.remove(); }
      else {
        const signature=[owner,data.following,data.followers].join('/');
        if(block?.dataset.classicCounts!==signature) {
          block?.remove();
          block=document.createElement('div');
          block.dataset.classicCounts=signature;
          block.style.cssText='display:flex;flex-wrap:wrap;gap:6px 14px;padding:6px 16px 12px;font:14px -apple-system,sans-serif;color:inherit';
          for(const [kind,label] of [['following','Seguindo'],['followers','Seguidores']]) {
            const link=document.createElement('a'), value=document.createElement('strong');
            link.href=socialPath(owner,kind);
            link.style.cssText='color:inherit;text-decoration:none;white-space:nowrap;padding:6px 0';
            value.textContent=formatter.format(data[kind]);
            link.append(value,' '+label);
            block.append(link);
          }
        }
        if(heading.nextElementSibling!==block) heading.after(block);
        for(const kind of ['following','followers']) {
          const old=countLink(drawer,owner,kind);
          if(old) hidden.add(old);
        }
      }
      for(const el of drawer.querySelectorAll('a[href],button,[role=button],[role=menuitem],[data-testid="downloadAppBanner"]')) {
        if(el.closest('article,[data-classic-counts],form,[contenteditable],[data-testid=UserCell],[data-testid=tweetText]')) continue;
        const title=norm(el.getAttribute('aria-label')||el.textContent);
        const target=el instanceof HTMLAnchorElement?el:null;
        const install=/^(?:baixe|baixar|instalar|obter|abrir|abrir no|use|usar|install|download|open in|get|open)(?:(?: o| a| the)? (?:aplicativo|app))?(?: (?:do |da |de |the |o )?(?:x|twitter))?(?: app)?$/.test(title) &&
          /\b(app|aplicativo|twitter|x)\b/.test(title);
        const appStore=target?.hostname==='apps.apple.com' && /\/id333903271(?:\/|$)/.test(target.pathname);
        const own=target?.origin===location.origin && /^\/(?:download|i\/download)(?:\/|$)/.test(target.pathname);
        const premium=/^(?:assine|assinar|obtenha|subscribe to|get|upgrade to) (?:o )?(?:x )?premium\+?$/.test(title) ||
          !!el.matches('[data-testid="SideNav_Premium_Link"],a[href^="/i/premium_sign_up"],a[href^="/i/verified-choose"]');
        if(!(opt.hidePromoted && (install || appStore || own || el.matches('[data-testid=SideNav_Ads_Link],[data-testid=downloadAppBanner],a[href^="https://ads.x.com/"]'))) &&
           !(opt.hidePremium && premium)) continue;
        let row=el;
        while(row.parentElement && row.parentElement!==drawer && row.parentElement.children.length===1 &&
              row.parentElement.tagName==='DIV' && !row.parentElement.matches('[role=navigation],'+drawers)) row=row.parentElement;
        hidden.add(row);
        const divider=row.nextElementSibling;
        if(divider?.matches('hr,[role=separator]')) hidden.add(divider);
        else if(row.previousElementSibling?.matches('hr,[role=separator]')) hidden.add(row.previousElementSibling);
      }
    }
    for(const el of document.querySelectorAll('[data-classic-drawer-hidden]')) {
      if(!hidden.has(el)) el.removeAttribute('data-classic-drawer-hidden');
    }
    for(const el of hidden) if(!el.hasAttribute('data-classic-drawer-hidden')) el.setAttribute('data-classic-drawer-hidden','');
  }
  function setCSS() {
    const rules = [];
    if (!isAuth()) {
      if (opt.hidePromoted) rules.push('[data-testid="SideNav_Ads_Link"],[data-testid="adsManager"],:is(nav,[role="menu"],[data-testid="DashDrawer"],[data-testid="sidebarColumn"]) a:is([href^="https://ads.twitter.com/"],[href^="https://ads.x.com/"],[href="/i/ads"],[href="/i/ads_manager"],[href^="/i/ads/"])');
      if (opt.hideRecommendations) rules.push('[data-testid="whoToFollow"]');
      if (opt.hidePremium) rules.push('[data-testid="premiumBanner"],[data-testid="premiumPrompt"],:is([role="menu"],[data-testid="DashDrawer"]) a:is([href^="/i/premium_sign_up"],[href^="/i/verified-choose"],[href="/i/premium"]),[data-testid="premium-upsell"],[data-testid="premiumUpsell"],[data-testid="subscriptionsUpsell"],[data-testid="super-upsell"],[data-testid="premium-signup"],nav a[href="/i/premium_sign_up"],nav a[href="/i/verified-choose"],nav a[href="/i/premium"],[data-testid="sidebarColumn"] a[href="/i/premium_sign_up"],[data-testid="sidebarColumn"] a[href="/i/verified-choose"],[data-testid="SideNav_Premium_Link"]');
      if (opt.hidePromoted) rules.push('[data-testid="promoteTweet"],[data-testid="promoteTweetButton"],[data-testid="promotePost"]');
    }
    let css = rules.length ? rules.join(',\n') + '{display:none!important}' : '';
    // Keep a measurable zero-height box for virtual list ResizeObservers.
    // Don't modify transforms, sibling positions, scroll offsets or React keys.
    if (!isAuth() && opt.hidePromoted) css += '[data-classic-ad-hidden]{list-style:none!important;box-sizing:border-box!important;height:0!important;max-height:0!important;min-height:0!important;overflow:hidden!important;margin:0!important;padding:0!important;border:0!important;visibility:hidden!important;pointer-events:none!important}[data-classic-ad-hidden]>*{display:none!important}';
    css += '[data-classic-drawer-hidden],[data-classic-live-count]{display:none!important}';
    css += '[data-classic-duplicate]{height:0!important;min-height:0!important;max-height:0!important;overflow:hidden!important;margin:0!important;padding:0!important;border:0!important;visibility:hidden!important}[data-classic-duplicate]>*{display:none!important}';
    if (style.textContent !== css) style.textContent = css;
  }
  function apply() {
    scheduled = false;
    if (lastPath !== location.pathname) { lastPath = location.pathname; fullScan = true; resetFeed(); }
    setCSS();
    filterAds();
    const root = document.documentElement;
    const viewer = isAuth() || location.pathname==='/logout' ? '' : account();
    root.dataset.classicViewer = viewer;
    updateDrawer(viewer);
    document.dispatchEvent(new Event('classic-navigation'));
    if (!isHome()) {
      if(root.dataset.classicLatest) window.__classicTimeline?.clearLatest?.();
      if (isAuth() || location.pathname === '/logout') {
        lastAccount='';
        window.__classicTimeline?.clearShares();
      }
      delete root.dataset.classicFeed;
      delete root.dataset.classicAccount;
      identifyRows(false);
      document.dispatchEvent(new Event('classic-feed'));
    }
    if (isAuth()) { dirty.clear(); return; }
    configureVideos();
    window.__classicMedia?.refresh();
    updateLabels();
    if (!isHome()) return;
    const owner = viewer;
    if (owner && lastAccount && owner !== lastAccount) { resetFeed(); window.__classicTimeline?.clearShares(); }
    if (owner) lastAccount = owner;
    root.dataset.classicAccount = owner;
    const state = root.dataset.classicFeed = chooseFeed();
    if(state==='manual' || state==='popular') window.__classicTimeline?.clearLatest?.();
    const verified=identifyRows(['recent','following'].includes(state));
    if(state==='following' && (verified || (root.dataset.classicLatest && window.__classicTimeline?.batch?.()?.tweets?.length))) root.dataset.classicFeed='recent';
    document.dispatchEvent(new Event('classic-feed'));
  }
  function schedule() {
    if (scheduled) return;
    scheduled = true;
    setTimeout(apply, 120);
  }
  document.addEventListener('click', e => {
    if (!e.isTrusted || !(e.target instanceof Element) || !isHome()) return;
    const tab = e.target.closest('[role="tab"]');
    if (tab && safeControl(tab) && forYou.has(tabLabel(tab))) manual = true;
    if (tab && isFollowing(tab)) resetFeed();
    const menuItem = e.target.closest('[role="menuitemradio"],[role="menuitem"],[role="option"]');
    if (menuItem && safeControl(menuItem) && popular.test(tabLabel(menuItem))) manual=true;
    if (menuItem && safeControl(menuItem) && recent.test(tabLabel(menuItem))) resetFeed();
    schedule();
  }, true);
  window.__TWITTER_CLASSIC__ = {
    drawerOwner() {
      if(isAuth() || location.pathname==='/logout' || document.hidden) return '';
      const owner=account();
      const drawer=owner && activeDrawer(owner);
      return drawer && !readProfile(owner,drawer) ? owner : '';
    },
    profileCounts(owner) {
      if(location.pathname.toLowerCase().replace(/\/$/,'') !== '/'+owner) return null;
      return window.__classicTimeline?.counts?.(owner) ||
        countsFrom(document.querySelector('[data-testid="primaryColumn"],main'),owner) || null;
    },
    setDrawerCounts(owner,following,followers) {
      if(isAuth() || location.pathname==='/logout' || owner!==account() ||
          ![following,followers].every(n=>Number.isSafeInteger(n) && n>=0)) return false;
      if(!readProfile(owner,activeDrawer(owner))) {
        profileCounts.set(owner,{following,followers,at:Date.now()});
        if(profileCounts.size>3) profileCounts.delete(profileCounts.keys().next().value);
        schedule();
      }
      return true;
    },
    diagnostic() {
      return ['Filtro 0.3.0: ativo','Ocultar anúncios: '+(opt.hidePromoted?'sim':'não'),'Tweets no DOM: '+metrics.articles,'Células: '+metrics.cells,'Marcadores: '+metrics.markers,'Rótulos: '+metrics.labels,'Rodapés: '+metrics.footer,'Ocultos nesta tela: '+metrics.hidden,'Removidos antes do layout: '+(window.__classicTimeline?.stats.removed ?? 0),'Intervalos de vídeo: '+(window.__classicTimeline?.stats.breaks ?? 0)].join('\n');
    },
    update(next, reset) {
      fullScan = true;
      Object.assign(opt,next);
      window.__classicTimeline?.update(next);
      if (reset) resetFeed();
      schedule();
    },
    refreshHome() { if (isHome()) { resetFeed(); schedule(); } }
  };
  new MutationObserver(records=>{
    if (!window.document) return;
    let relevant = lastPath !== location.pathname;
    for (const record of records) {
      const el = record.target.nodeType === 1 ? record.target : record.target.parentElement;
      if (!el) continue;
      if (el.closest('[data-classic-preview],#classic-reading,[data-classic-batch],#classic-bird')) continue;
      // Numeric engagement changes cannot introduce a disclosure or edit a draft.
      if (record.type==='characterData' && /^[\d.,\s]+$/.test(record.target.data) &&
          el.closest('[data-testid="like"],[data-testid="unlike"],[data-testid="reply"],[data-testid="bookmark"]')) continue;
      relevant = true;
      if (record.type !== 'childList' || !record.addedNodes.length || record.addedNodes[0].nodeType === 3) dirty.add(el);
      for (const selector of [tweetSelector,'li[data-index]','[data-testid="cellInnerDiv"]']) {
        const target = el.closest(selector);
        if (target) cached.delete(target);
      }
      for (const added of record.addedNodes) {
        if (added.nodeType === 1) {
          if(!added.closest('article,[data-classic-batch]') && !isAuth() && (added.matches(drawerSelector) || added.querySelector(drawerSelector))) updateDrawer(account());
          dirty.add(added);
          cached.delete(added);
          added.querySelectorAll(cellSelector+','+tweetSelector).forEach(n=>cached.delete(n));
        }
      }
    }
    if (relevant) schedule();
  }).observe(document.documentElement,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['aria-selected','aria-checked','aria-pressed','aria-current','aria-expanded','aria-hidden','hidden','inert','datetime','data-testid','href','aria-label','autoplay','playsinline','class','data-ad-disclosure','data-icon','target','data-ad-id','data-promoted','title','placeholder','data-text-placeholder','data-index','src','role']});
  document.addEventListener('classic-latest',schedule);
  document.addEventListener('classic-counts',schedule);
  window.addEventListener('popstate',schedule);
  schedule();
})();
"""#
}

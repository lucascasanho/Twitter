enum MediaPageScript {
    static let source = #"""
(() => {
  'use strict';
  if (!window.__classicTimeline || window.__classicMedia) return;
  const blocked = () => /^\/(?:login|signup|account|i\/flow|messages|i\/chat)(?:\/|$)/.test(location.pathname);
  const pt = () => (document.documentElement.lang || navigator.language).startsWith('pt');
  const media = 'video,img[src*=".gif" i],img[src*="format=gif" i]';
  const player = '[data-testid="videoPlayer"],[data-testid="videoComponent"],[data-testid="gifPlayer"],[data-testid="videoPlayerContainer"]';
  const ignore = '[data-classic-ad-hidden],[data-testid="videoAd"],[data-testid="DMComposer"],[contenteditable],[data-testid="tweetTextarea_0"]';
  const timeline = window.__classicTimeline;
  const allowed = url => typeof url === 'string' &&
    /^https:\/\/(?:video|pbs)\.twimg\.com\/[^#]+/i.test(url) &&
    !/\/(?:init|seg(?:ment)?)[_-]?\d*\.|\/(?:pl|aud)\/.*\.mp4(?:\?|$)/i.test(url) &&
    /(?:\.(?:gif|mp4|m3u8)(?:\?|$)|[?&]format=(?:gif|mp4|m3u8)(?:&|$))/i.test(url);
  function statusID(root) {
    const links=[...root.querySelectorAll('a[href*="/status/"]')].filter(link=>
      link.origin===location.origin && targetRoot(link)===root && !link.closest('[data-testid="tweetText"]'));
    const path=links.find(a=>a.querySelector('time'))?.pathname || links[0]?.pathname ||
      (root.matches('[data-testid="quoteTweet"]') ? '' : location.pathname);
    return path.match(/^\/\w+\/status\/(\d+)(?:\/|$)/)?.[1];
  }
  function targetRoot(el) {
    return el.closest('[data-testid="quoteTweet"],article,[role="dialog"]') || el.closest(player) || el.parentElement;
  }
  function resolve(el,root,searchResources) {
    const host = el.closest(player) || el.parentElement;
    const sources = [el.currentSrc,el.src,...Array.from(el.querySelectorAll('source'),s=>s.src)].filter(allowed);
    const key = [el.poster,...sources,host?.querySelector('img')?.src].map(timeline.assetKey).find(Boolean);
    const indexed = timeline.forAsset(key);
    const clips = timeline.lookup(statusID(root)) || [];
    const all = [...new Set([...root.querySelectorAll(player+','+media)]
      .filter(x=>targetRoot(x)===root && !(x.matches(player) && x.querySelector(player)))
      .map(x=>x.closest(player) || x))];
    const index = root.matches('article,[data-testid="quoteTweet"]') ? all.indexOf(el.closest(player) || el)
      : Number(location.pathname.match(/\/video\/(\d+)/)?.[1] || 1)-1;
    const candidate = all.length===clips.length || !root.matches('article,[data-testid="quoteTweet"]') ? clips[index] : null;
    const known = candidate?.urls.map(timeline.assetKey).find(Boolean);
    const match = indexed || (key && known && key !== known ? null : candidate);
    if (searchResources && key && !match) {
      // Match only the asset actually displayed. Never infer from the last video played.
      for (const {name} of (performance.getEntriesByType?.('resource') || []).reverse()) {
        if (timeline.assetKey(name) === key && allowed(name) && !/\/(?:init|seg(?:ment)?)[_-]?\d*\./i.test(name))
          sources.push(name);
      }
    }
    const urls = [...new Set([...(match?.urls || []),...sources].filter(allowed))].slice(0,24);
    if (!urls.length) return null;
    const gif = !!match?.gif || el.matches('img') || !!el.closest('[data-testid="gifPlayer"]') ||
      !!host?.querySelector('[aria-label="GIF"],[data-testid="gifBadge"]') ||
      urls.some(url=>/\/tweet_video\/|\.gif(?:\?|$)|[?&]format=gif/i.test(url));
    return {gif,urls};
  }
  function clipsFor(root,selected) {
    if (selected) return [resolve(selected,root,true)].filter(Boolean);
    const clips = timeline.lookup(statusID(root));
    return clips?.length ? clips : [...root.querySelectorAll(media+','+player)]
      .filter(x=>targetRoot(x)===root && !(x.matches(player) && x.querySelector(player+','+media)))
      .map(x=>resolve(x,root,true)).filter(Boolean);
  }
  function send(clips) {
    if (!blocked()) window.webkit?.messageHandlers.classic?.postMessage({action:'media',clips});
  }
  async function request(host) {
    const root = targetRoot(host) || host;
    const initial = statusID(root);
    const original = host.matches(media) ? host : host.querySelector(media);
    const poster = original?.poster;
    for (let attempt=0;attempt<12;attempt++) {
      if (blocked()) return;
      if (!host.isConnected || statusID(root) !== initial) { send([]); return; }
      const el = host.matches(media) ? host : host.querySelector(media);
      if (poster && el?.poster && el.poster !== poster) { send([]); return; }
      const clips = el ? clipsFor(targetRoot(el),el) : clipsFor(root,host);
      if (clips?.length) { send(clips); return; }
      await new Promise(r=>setTimeout(r,250));
    }
    if (host.isConnected && statusID(root) === initial) send([]);
  }
  const actions = new WeakMap();
  function button(host,id,label,action,overlay=false) {
    if (!host) return;
    if (overlay && getComputedStyle(host).position === 'static') host.style.position='relative';
    const existing = host.querySelector(':scope > [data-classic-action="'+id+'"]');
    if (existing) { actions.set(existing,action); return; }
    const b = document.createElement('button');
    b.type='button';
    b.dataset.classicAction=id;
    b.textContent=label;
    b.style.cssText='border:0;font:600 15px -apple-system;padding:12px;background:transparent;color:inherit;text-align:start;cursor:pointer;';
    if (overlay) b.style.cssText+='position:absolute;right:8px;top:8px;z-index:99;pointer-events:auto;background:#101010cc;color:white;border-radius:22px;min-height:40px;min-width:40px;line-height:16px;';
    else b.setAttribute('role','menuitem');
    b.setAttribute('aria-label',label);
    if (overlay && id === 'media') b.textContent='↓';
    if (id === 'openVideo') b.style.cssText+='left:8px;top:auto;bottom:8px;right:auto;font-size:13px;';
    b.addEventListener('pointerdown',e=>e.stopPropagation());
    actions.set(b,action);
    b.addEventListener('click',e=>{
      e.stopPropagation();
      if (e.isTrusted && !blocked()) actions.get(b)?.();
    });
    host.appendChild(b);
  }
  let current = null, currentID;
  document.addEventListener('click',e=>{
    if (!e.isTrusted || blocked() || !(e.target instanceof Element)) return;
    const more = e.target.closest('[data-testid="caret"],button[aria-label="More"],button[aria-label="Mais"]');
    const article = more?.closest('article');
    if (more) { current = article; currentID = article && statusID(article); }
    else if (!e.target.closest('[role="menu"],[data-testid="Dropdown"]')) current = null;
  },true);
  // iOS may never emit contextmenu for inline videos. Cancel on scrolling,
  // on multi-touch or when the media element has been recycled.
  let timer, start;
  const stop = () => { clearTimeout(timer); start = null; };
  document.addEventListener('touchstart',e=>{
    stop();
    if (!e.isTrusted || blocked() || e.touches.length !== 1 || !(e.target instanceof Element)
      || e.target.closest('button,[role="button"],input')) return;
    const el = e.target.closest(media) || e.target.closest(player)?.querySelector(media);
    if (!el) return;
    start = e.touches[0];
    const src = el.currentSrc;
    timer = setTimeout(()=>{
      if (!start || !el.isConnected || el.currentSrc !== src) return;
      const clips = clipsFor(targetRoot(el),el);
      if (clips.length) send(clips);
      stop();
    },550);
  },{capture:true,passive:true});
  document.addEventListener('touchmove',e=>{
    if (start && (e.touches.length !== 1 || Math.hypot(start.clientX-e.touches[0].clientX,start.clientY-e.touches[0].clientY)>10)) stop();
  },{capture:true,passive:true});
  for (const name of ['touchend','touchcancel','scroll']) document.addEventListener(name,stop,{capture:true,passive:true});
  document.addEventListener('contextmenu',e=>{
    stop();
    if (!e.isTrusted || blocked() || !(e.target instanceof Element)) return;
    const el = e.target.closest(media) || e.target.closest(player)?.querySelector(media);
    if (!el) return;
    const root = targetRoot(el);
    const clips = clipsFor(root,el);
    if (clips.length) { e.preventDefault(); send(clips); }
  },true);
  window.__classicMedia = {
  isGIF(el) {
    return !!el.parentElement && !!resolve(el,targetRoot(el),false)?.gif;
  },
  refresh(){
    if (blocked()) {
      document.querySelectorAll('[data-classic-action="media"],[data-classic-action="download"],[data-classic-action="openVideo"]').forEach(b=>b.remove());
      return;
    }
    const label = pt() ? '↓ Baixar mídia' : '↓ Download media';
    const menu = document.querySelector('[role="menu"],[data-testid="Dropdown"]');
    if (current && currentID!==statusID(current)) current=null;
    if (!current?.isConnected || !menu) {
      document.querySelectorAll('[data-classic-action="download"]').forEach(b=>b.remove());
    }
    if (current?.isConnected && menu && (current.querySelector(media+','+player) || timeline.lookup(statusID(current)))) {
      const article = current;
      button(menu,'download',label,()=>send(clipsFor(article)));
    }
    const drawer = document.querySelector('[data-testid="DashDrawer"] nav, [data-testid="DashDrawer"] [role="navigation"], [data-testid="DashDrawer"]');
    if (drawer) button(drawer.querySelector('nav,[role="navigation"]') || drawer,'settings',
      pt() ? 'Configurações do Twitter' : 'Twitter settings',
      ()=>window.webkit?.messageHandlers.classic?.postMessage({action:'settings'}));
    const hosts = new Set();
    for (const el of document.querySelectorAll(media)) {
      const host = el.closest(player) || el.parentElement;
      if (host && !host.matches('body,html')) hosts.add(host);
    }
    for (const host of document.querySelectorAll(player)) {
      if (!host.querySelector(media+','+player)) hosts.add(host);
    }
    document.querySelectorAll('[data-classic-action="media"],[data-classic-action="openVideo"]').forEach(b=>{
      if (!hosts.has(b.parentElement) || b.parentElement.closest(ignore)) b.remove();
    });
    for (const host of hosts) {
      if (host.closest(ignore)) continue;
      button(host,'media',label,()=>request(host),true);
      const video = host.querySelector('video');
      const root = targetRoot(host);
      const anchor = root?.querySelector('a[href*="/status/"] time')?.closest('a');
      if (video && window.classicPlayback?.home() && !window.classicPlayback.gif(video) &&
          anchor?.origin === location.origin && /\/status\/\d+/.test(anchor.pathname)) {
        button(host,'openVideo',pt() ? 'Abrir tweet' : 'Open tweet',()=>anchor.click(),true);
      } else host.querySelector(':scope > [data-classic-action="openVideo"]')?.remove();
    }
  }};
})();
"""#
}

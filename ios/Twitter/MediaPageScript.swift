enum MediaPageScript {
    static let source = #"""
(() => {
  'use strict';
  if (!window.__classicTimeline || window.__classicMedia) return;
  const blocked = () => /^\/(?:login|signup|account|i\/flow|messages|i\/chat)(?:\/|$)/.test(location.pathname);
  const pt = () => (document.documentElement.lang || navigator.language).startsWith('pt');
  const media = 'video,img[src*=".gif"]';
  const player = '[data-testid="videoPlayer"],[data-testid="videoComponent"],[data-testid="gifPlayer"]';
  function clipsFor(root,selected) {
    const anchor = root.querySelector('a[href*="/status/"] time')?.closest('a')
      || root.querySelector('a[href*="/status/"]');
    const path = root.matches('article') ? anchor?.pathname : location.pathname;
    const id = path?.match(/\/status\/(\d+)/)?.[1];
    const clips = window.__classicTimeline.lookup(id);
    const all = [...root.querySelectorAll(media)].filter(x=>!x.closest('[data-testid="quoteTweet"]'));
    if (clips?.length && !selected?.closest('[data-testid="quoteTweet"]')) {
      const index = root.matches('article') ? all.indexOf(selected) : Number(path.match(/\/video\/(\d+)/)?.[1] || 1)-1;
      return selected && clips[index] ? [clips[index]] : clips;
    }
    return (selected ? [selected] : all).map(el=>{
      const urls = [el.currentSrc,el.src,...[...el.querySelectorAll('source')].map(s=>s.src)]
        .filter(url=>url && /^https:\/\/(?:video|pbs)\.twimg\.com\/[^?#]+\.(?:gif|mp4|m3u8)(?:\?|$)/i.test(url));
      const gif = el.matches('img') || !!el.closest('[data-testid="gifPlayer"]') ||
        !!el.closest(player)?.querySelector('[aria-label="GIF"],[data-testid="gifBadge"]') ||
        urls.some(url=>url.includes('/tweet_video/'));
      return {gif,urls};
    }).filter(c=>c.urls.length);
  }
  function send(clips) {
    if (!blocked()) window.webkit?.messageHandlers.classic?.postMessage({action:'media',clips});
  }
  const actions = new WeakMap();
  function button(host,id,label,action,overlay=false) {
    if (!host) return;
    const existing = host.querySelector('[data-classic-action="'+id+'"]');
    if (existing) { actions.set(existing,action); return; }
    const b = document.createElement('button');
    b.type='button';
    b.dataset.classicAction=id;
    b.textContent=label;
    b.style.cssText='border:0;font:600 15px -apple-system;padding:12px;background:transparent;color:inherit;text-align:start;cursor:pointer;';
    if (overlay) b.style.cssText+='position:absolute;right:8px;top:12%;z-index:10;background:#101010bb;color:white;border-radius:20px;';
    else b.setAttribute('role','menuitem');
    actions.set(b,action);
    b.addEventListener('click',e=>{
      e.stopPropagation();
      if (e.isTrusted && !blocked()) actions.get(b)?.();
    });
    host.appendChild(b);
  }
  let current = null;
  document.addEventListener('click',e=>{
    if (!e.isTrusted || blocked() || !(e.target instanceof Element)) return;
    const more = e.target.closest('[data-testid="caret"],button[aria-label="More"],button[aria-label="Mais"]');
    const article = more?.closest('article');
    if (more) current = article ? clipsFor(article) : null;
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
      const clips = clipsFor(el.closest('article,[role="dialog"]') || el.parentElement,el);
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
    const root = el.closest('article,[role="dialog"]') || el.parentElement;
    const clips = clipsFor(root,el);
    if (clips.length) { e.preventDefault(); send(clips); }
  },true);
  window.__classicMedia = {refresh(){
    if (blocked()) return;
    const label = pt() ? '↓ Baixar mídia' : '↓ Download media';
    const menu = document.querySelector('[role="menu"],[data-testid="Dropdown"]');
    if (!current?.length || !menu) {
      document.querySelectorAll('[data-classic-action="download"]').forEach(b=>b.remove());
    }
    if (current?.length && menu) {
      const snapshot = current;
      button(menu,'download',label,()=>send(snapshot));
    }
    const drawer = document.querySelector('[data-testid="DashDrawer"] nav, [data-testid="DashDrawer"] [role="navigation"], [data-testid="DashDrawer"]');
    if (drawer) button(drawer.querySelector('nav,[role="navigation"]') || drawer,'settings',
      pt() ? 'Configurações do Twitter' : 'Twitter settings',
      ()=>window.webkit?.messageHandlers.classic?.postMessage({action:'settings'}));
    document.querySelectorAll('[data-classic-action="media"]').forEach(b=>{
      if (!b.parentElement.querySelector(media)) b.remove();
    });
    for (const el of document.querySelectorAll(media)) {
      const host = el.closest(player) || el.parentElement;
      if (!host || host.closest('[data-classic-ad-hidden]') || host.matches('body,html')) continue;
      const root = el.closest('article,[role="dialog"]') || host;
      if (clipsFor(root,el).length) button(host,'media',label,()=>{
        const target = host.querySelector(media);
        if (target) send(clipsFor(target.closest('article,[role="dialog"]') || host,target));
      },true);
      else host.querySelector('[data-classic-action="media"]')?.remove();
    }
  }};
})();
"""#
}

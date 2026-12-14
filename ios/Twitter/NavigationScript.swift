// Runs in the isolated client world. Never synthesizes navigation or requests.
enum NavigationScript {
    static let source = #"""
(() => {
  'use strict';
  if (!['https://x.com','https://twitter.com','https://www.x.com','https://www.twitter.com'].includes(location.origin)
      || window.classicNavigation) return;
  const root=document.documentElement;
  const profile=/^\/([a-z0-9_]{1,15})\/?$/i;
  const reserved=/^\/(home|intent|search|explore|notifications|messages|settings|login|signup|logout|compose|i|account|tos|privacy|help|communities|jobs|premium)\/?$/i;
  const handle=path=>!reserved.test(path) && path.match(profile)?.[1]?.toLowerCase();
  const auth=()=>/^\/(?:account|logout|login|signup|i\/flow)(\/|$)/.test(location.pathname);
  const current=()=>location.pathname+location.search;
  const primary=()=>document.querySelector('[data-testid=primaryColumn],main');
  const name=el=>(el?.innerText || el?.textContent || '').trim().split(/\n/)[0].slice(0,80);
  let owner='', pending, timer, anchor, enabled=false, io, frame, positionKey;
  const profiles=new Map(), historyRows=new Map(), watching=new Set();
  function put(map,key,value,limit) {
    map.delete(key);
    map.set(key,value);
    if(map.size>limit) map.delete(map.keys().next().value);
  }
  const card=document.createElement('aside');
  card.setAttribute('aria-live','polite');
  card.setAttribute('data-classic-preview','');
  card.style.cssText='position:fixed;inset:0 0 auto;z-index:90;pointer-events:none;padding:22px 18px 18px;box-shadow:0 4px 14px #0002;font:15px -apple-system,sans-serif;border-bottom:2px solid #1d9bf0';
  function hide(){clearTimeout(timer); pending=null; card.remove();}
  function clear(){
    hide(); profiles.clear(); historyRows.clear(); anchor=null;
    io?.disconnect(); watching.clear();
  }
  function preview(link,user) {
    const cached=profiles.get(user);
    const info=cached && Date.now()-cached.saved<300000 ? cached : null;
    const row=link.closest('article,[data-testid="UserCell"]');
    const author=row?.querySelector('[data-testid="User-Name"],[data-testid="UserName"]');
    const same=author && [...author.querySelectorAll('a')].some(a=>handle(a.pathname)===user);
    const title=info?.name || (same ? name(author) : '') || '@'+user;
    const bg=getComputedStyle(document.body).backgroundColor;
    const dark=matchMedia('(prefers-color-scheme: dark)').matches;
    card.style.backgroundColor=bg && !/,\s*0\)$/.test(bg) ? bg : dark?'#101820':'white';
    card.style.color=getComputedStyle(document.body).color;
    card.replaceChildren();
    const avatar=row?.querySelector('img[src*="/profile_images/"]');
    if (same && avatar?.complete && avatar.naturalWidth && avatar.src.startsWith('https://pbs.twimg.com/')) {
      const img=document.createElement('img');
      img.src=avatar.src; img.alt=''; img.style.cssText='float:left;border-radius:50%;width:46px;height:46px;margin-right:12px';
      card.append(img);
    }
    for (const [i,text] of [title,'@'+user,info?.bio, 'Abrindo perfil…'].entries()) {
      if(!text || i===1 && title===text) continue;
      const el=document.createElement('div');
      el.textContent=text;
      el.style.cssText=i===0?'font-size:19px;font-weight:bold':i===3?'margin-top:12px;color:#1d9bf0':'margin-top:4px;opacity:0.8';
      card.append(el);
    }
    pending={user,path:current()};
    document.body.append(card);
    clearTimeout(timer);
    timer=setTimeout(hide,1800);
  }
  function rows() {
    const items=[];
    for(const time of primary()?.querySelectorAll('article a[href] time') || []) {
      const link=time.closest('a'), row=link.closest('article');
      if(link.origin!==location.origin || time.closest('[data-testid="quoteTweet"],[data-classic-ad-hidden],div[role=link]')) continue;
      const id=link.pathname.match(/\/status\/(\d+)$/)?.[1];
      if(id) items.push({id,row});
    }
    return items;
  }
  function remember() {
    if (!owner || !handle(location.pathname) && !/^\/\w+\/status\/\d+$/.test(location.pathname)) return;
    const item=rows().find(x=>x.row.getBoundingClientRect().bottom>55);
    if(!item) return;
    const y=item.row.getBoundingClientRect().top;
    if(y>=innerHeight) return;
    put(historyRows,current(),{id:item.id,y},20);
  }
  window.addEventListener('popstate',()=>{
    hide(); positionKey=current(); anchor=historyRows.get(positionKey);
    sync();
  });
  for(const type of ['touchmove','wheel','keydown']) document.addEventListener(type,()=>{anchor=null;hide();},{passive:true});
  document.addEventListener('click',e=>{
    if(!e.isTrusted || e.defaultPrevented || e.metaKey || e.ctrlKey || e.shiftKey || e.button || auth()) return;
    const link=e.target.closest?.('a[href]');
    if(!link || link.origin!==location.origin || link.target==='_blank' || link.closest('[role=dialog],form,[contenteditable]')) return;
    remember();
    anchor=null;
    const user=handle(link.pathname);
    if(user && user!==handle(location.pathname) && !link.closest('[data-testid=tweetText]')) preview(link,user);
  },true);
  function warm() {
    if(!enabled || document.hidden || !owner || Number(root.dataset.classicRetry)>Date.now() ||
       navigator.connection?.saveData || /2g/.test(navigator.connection?.effectiveType||'') ||
       !window.IntersectionObserver || !navigator.onLine) return;
    io ||= new IntersectionObserver(entries=>{
      for(const {target,isIntersecting} of entries) {
        if(!enabled || !isIntersecting || document.hidden || !target.isConnected || target.complete ||
           !target.src.startsWith('https://pbs.twimg.com/') || target.closest('[data-classic-ad-hidden],video,[data-testid="videoPlayer"]')) continue;
        target.decoding='async';
        target.loading='eager';
        io.unobserve(target);
      }
    },{rootMargin:'180px'});
    for(const old of watching) if(!old.isConnected || old.complete) {io.unobserve(old);watching.delete(old);}
    for(const img of primary()?.querySelectorAll('img[loading=lazy][src^="https://pbs.twimg.com/"]') || []) {
      if (watching.size>=6) break;
      if(img.complete || watching.has(img) || !/\/(?:profile_images|profile_banners|media)\//.test(img.src)) continue;
      watching.add(img); io.observe(img);
    }
  }
  function sync() {
    const next=root.dataset.classicViewer || '';
    if(auth() || next!==owner){ clear(); owner=auth()?'':next; }
    if(auth() || document.hidden) return;
    const user=handle(location.pathname), main=primary();
    if(pending && current()!==pending.path && user!==pending.user) hide();
    const heading=main?.querySelector('[data-testid="UserName"]');
    if(user && heading && !heading.closest('article') &&
       (heading.innerText||heading.textContent).toLowerCase().split(/\s+/).includes('@'+user)) {
      if(pending?.user===user) hide();
      const unavailable=main.querySelector('[data-testid="emptyState"],[data-testid="UserUnavailable"],[data-testid="unblock"]');
      if(unavailable) profiles.delete(user);
      else if(owner) put(profiles,user,{name:name(heading),bio:main.querySelector('[data-testid="UserDescription"]')?.textContent.slice(0,180),saved:Date.now()},24);
    }
    if(anchor && current()===positionKey) {
      const item=rows().find(r=>r.id===anchor.id);
      if(item) {
        window.scrollBy(0,item.row.getBoundingClientRect().top-anchor.y);
        anchor=null;
      }
    }
    if(!frame && enabled) frame=requestAnimationFrame(()=>{frame=null;warm();});
  }
  document.addEventListener('classic-navigation',sync);
  document.addEventListener('visibilitychange',()=>{if(document.hidden){remember();hide();}else sync();});
  window.addEventListener('pagehide',clear);
  window.classicNavigation={configure(allow,purge){
    enabled=allow;
    if(!allow){io?.disconnect(); watching.clear();}
    if(purge) clear(); else sync();
  }};
  sync();
})();
"""#
}

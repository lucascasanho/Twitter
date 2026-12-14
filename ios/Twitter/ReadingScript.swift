// Isolated WKContentWorld. Only the normalized, visible home rows cross the bridge.
enum ReadingScript {
    static let source = #"""
(() => {
  'use strict';
  if (location.protocol !== 'https:' || location.port ||
      !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname) || window.classicReading) return;
  const root = document.documentElement, bridge = window.webkit?.messageHandlers?.reading;
  const home = () => /^\/home\/?$/.test(location.pathname);
  const active = () => home() && ['following','recent'].includes(root.dataset.classicFeed);
  const blocked = () => document.hidden || document.querySelector('[role="dialog"],[contenteditable=true]:focus,input:focus,textarea:focus');
  const validID = id => /^\d{1,22}$/.test(id);
  const newer = (a,b) => a.time-b.time || a.id.length-b.id.length || a.id.localeCompare(b.id);
  const rows = () => [...document.querySelectorAll('main article[data-classic-id],[data-testid="primaryColumn"] article[data-classic-id]')]
    .filter(el=>!el.closest('[data-classic-duplicate],[data-classic-ad-hidden],[hidden],[aria-hidden="true"],[role="dialog"],[data-testid="whoToFollow"]'))
    .map(el=>({el,id:el.dataset.classicId,time:Number(el.dataset.classicTime)}))
    .filter(r=>validID(r.id) && r.time>0 && r.el.getBoundingClientRect().height>0);
  const top = r => r.el.getBoundingClientRect().top;
  const visible = r => top(r)<innerHeight && r.el.getBoundingClientRect().bottom>48;
  const point = r => ({id:r.id,time:r.time});
  function snapshot(r) {
    const read = selector => {
      const node = r.el.querySelector(selector);
      return node && !node.closest('[data-testid="quoteTweet"],[contenteditable],form') ? (node.innerText || node.textContent).trim() : '';
    };
    return {...point(r),author:read('[data-testid="User-Name"],[data-testid="UserName"]').slice(0,140),
      text:read('[data-testid="tweetText"]').slice(0,3000)};
  }
  let owner, anchor, head, gap, lost, loading, wasActive = false, signedOut = false, awaitingRows=false;
  let frame, saveTimer, scrollTimer, userUntil = 0, adjusting = false;
  let nextAttempt = 0, misses = 0, manualRefresh = false, pending = false, retryTimer;
  let message = '', messageTimer, dismissed = '';
  const unread = new Map(), known = new Map(), dirty = new Map();
  const bar = document.createElement('div');
  bar.id = 'classic-reading';
  bar.style.cssText = 'position:fixed;z-index:100;left:50%;transform:translateX(-50%);top:calc(env(safe-area-inset-top) + 55px);width:max-content;max-width:94vw;display:grid;justify-items:center;gap:4px;pointer-events:none';
  function say(text) {
    message = text;
    clearTimeout(messageTimer);
    messageTimer = setTimeout(()=>{ message=''; render(); },4500);
    render();
  }
  function render() {
    const state = root.dataset.classicFeed, items = [];
    function add(label,action) { items.push([label,action]); }
    if (home() && !blocked() && state !== 'manual') {
      if (message) add(message,()=>{message=''; render();});
      else if (state && !['recent','sorting'].includes(state) && dismissed !== state) {
        const warning = state === 'popular' ? 'Popular ativo · escolha Recente' :
          state === 'following' ? 'Seguindo · ordem não confirmada' : 'Seguindo não confirmado';
        add(warning,()=>{ dismissed=state; render(); });
      }
      if (active() && !loading) {
        if (lost) add('Voltar para onde parei',resume);
        if (gap) add('Carregar tweets intermediários',()=>advance(true,true));
        if (unread.size) add(unread.size===1 ? '1 novo tweet' :
          (unread.size>99?'99+':unread.size)+' novos tweets',openUnread);
      }
    }
    if (!items.length) { bar.remove(); return; }
    const key = JSON.stringify(items.map(x=>x[0]));
    if (bar.dataset.key !== key) {
      bar.dataset.key=key;
      bar.replaceChildren();
      for (const [text,fn] of items) {
        const button=document.createElement('button');
        button.type='button';
        button.textContent=text;
        button.style.cssText='pointer-events:auto;max-width:92vw;padding:8px 15px;border:0;border-radius:22px;font:600 14px -apple-system,sans-serif;background:#1678b8;color:white;box-shadow:0 1px 4px #0003';
        button.onclick=fn;
        bar.append(button);
      }
    }
    if (!bar.isConnected) document.body?.append(bar);
  }
  function post(body) {
    try { return Promise.resolve(bridge?.postMessage(body)).catch(()=>null); }
    catch { return Promise.resolve(null); }
  }
  function save() {
    clearTimeout(saveTimer);
    saveTimer=null;
    if (!owner || !anchor || loading || !head) return;
    const tweets=[...dirty.values()];
    dirty.clear();
    post({action:'save',owner,anchor,head,gap:gap || null,tweets});
  }
  function scheduleSave() {
    if (!saveTimer && owner) saveTimer=setTimeout(save,650);
  }
  function switchAccount(next) {
    save();
    owner=next;
    anchor=head=gap=lost=loading=null;
    unread.clear(); known.clear(); dirty.clear();
    dismissed=message='';
    wasActive=false;
    if (!next) return;
    awaitingRows=!rows().length;
    const request=loading=post({action:'read',owner,empty:awaitingRows});
    request.then(value=>{
      if (request!==loading) return;
      loading=null;
      if (value?.anchor) {
        anchor=value.anchor;
        head=value.head;
        gap=value.gap;
      }
      sync();
    });
  }
  function remember(list) {
    if (!list.length) return;
    const newest=list.reduce((a,b)=>newer(a,b)>0?a:b);
    const oldest=list.reduce((a,b)=>newer(a,b)<0?a:b);
    if (head && newer(oldest,head)>0 && !gap) { gap=point(head); scheduleSave(); }
    if (gap && list.some(r=>r.id===gap.id)) { gap=null; scheduleSave(); }
    let changed=false;
    for (const r of list) {
      const item=snapshot(r), prior=known.get(r.id);
      if (!prior && head && newer(r,head)>0) unread.set(r.id,point(r));
      if (!prior || prior.author!==item.author || prior.text!==item.text) {
        known.set(r.id,item);
        if (owner && (item.author || item.text)) dirty.set(r.id,item);
        changed=true;
      }
    }
    if (!head || newer(newest,head)>0) head=point(newest);
    for (const map of [known,dirty,unread]) while (map.size>600) map.delete(map.keys().next().value);
    if (changed) {
      scheduleSave();
      if (pending) { pending=false; misses=0; }
    }
  }
  function capture(list) {
    const r=list.find(visible);
    if (!r) return;
    anchor={...point(r),offset:top(r),readAt:Date.now()};
    lost=false;
    for (const x of list) if (visible(x)) unread.delete(x.id);
    scheduleSave();
  }
  function align(r,offset) {
    if (!r || !active() || blocked()) return false;
    const delta=top(r)-offset;
    if (Math.abs(delta)>0.75) {
      adjusting=true;
      window.scrollBy({top:delta,behavior:'instant'});
      requestAnimationFrame(()=>{ adjusting=false; });
    }
    return Math.abs(top(r)-offset)<2;
  }
  function reconcile(list=rows()) {
    if (!active() || loading || blocked() || !list.length || Date.now()<userUntil) return;
    if (!anchor) capture(list);
    else {
      const r=list.find(x=>x.id===anchor.id);
      lost=!align(r,anchor.offset);
      if (!lost) for (const x of list) if (visible(x)) unread.delete(x.id);
    }
    render();
  }
  function jump(r,offset) {
    userUntil=0;
    align(r,offset);
    anchor={...point(r),offset:top(r),readAt:Date.now()};
    lost=false;
    unread.delete(r.id);
    scheduleSave();
    render();
  }
  function resume() {
    const list=rows();
    if (!list.length || !anchor) return;
    const exact=list.find(r=>r.id===anchor.id);
    if (exact) return jump(exact,anchor.offset);
    const nearest=list.reduce((a,b)=>Math.abs(a.time-anchor.time)<=Math.abs(b.time-anchor.time)?a:b);
    if (owner && bridge) {
      post({action:'open',owner,id:anchor.id}).then(found=>{
        if (!found && active() && nearest.el.isConnected && anchor) {
          jump(nearest,anchor.offset);
          say('Tweet fora da lista · mostrando o mais próximo');
        }
      });
    } else {
      jump(nearest,anchor.offset);
      say('Tweet fora da lista · mostrando o mais próximo');
    }
  }
  function openUnread() {
    const oldest=[...unread.values()].sort(newer)[0];
    if (!oldest) return;
    const target=rows().find(r=>r.id===oldest.id);
    if (target) jump(target,Math.max(80,innerHeight-target.el.getBoundingClientRect().height-80));
    else if (owner && bridge) post({action:'open',owner,id:oldest.id}).then(found=>{
      if (found) { unread.delete(oldest.id); render(); }
      else say('Tweet fora da lista carregada');
    });
    else say('Tweet fora da lista carregada');
  }
  function control(intermediate) {
    const match=intermediate ?
      /^(?:show more (?:tweets|posts)|mostrar mais (?:tweets|posts|publicações)|carregar tweets intermediários)$/i :
      /^(?:show (?:\d+\+? )?new (?:tweets|posts)|(?:mostrar|ver) (?:\d+\+? )?(?:novos (?:tweets|posts)|novas publicações)|load new (?:tweets|posts))$/i;
    return [...document.querySelectorAll('main :is(button,[role="button"]),[data-testid="primaryColumn"] :is(button,[role="button"])')]
      .find(el=>!el.closest('article,nav,form,[hidden],[role="dialog"],[aria-hidden=true],[data-classic-ad-hidden],[data-testid="sidebarColumn"]') &&
        !el.matches(':disabled,[aria-disabled=true]') && el.getBoundingClientRect().height>0 &&
        match.test((el.getAttribute('aria-label') || el.textContent).trim().replace(/\s+/g,' ')));
  }
  function advance(intermediate=false,explicit=false) {
    if (!active() || blocked() || loading || !navigator.onLine || Date.now()<userUntil) {
      if (explicit) say('Aguarde a conexão e a pausa da rolagem');
      return;
    }
    const now=Date.now(), network=navigator.connection;
    const until=Math.max(Number(root.dataset.classicRetry || 0),nextAttempt);
    if (now<until) {
      if (explicit) say('Aguarde para atualizar novamente');
      else if (!retryTimer && control(intermediate)) {
        retryTimer=setTimeout(()=>{ retryTimer=null; if (!lost) advance(); },Math.min(2147483647,until-now+100));
      }
      return;
    }
    if (!explicit && (network?.saveData || /2g/.test(network?.effectiveType || ''))) return;
    const button=control(intermediate);
    if (!button) {
      if (explicit) say(intermediate?'O site não ofereceu os tweets intermediários':'Nenhuma atualização disponível no site');
      return;
    }
    if (pending) misses=Math.min(misses+1,5);
    pending=true;
    nextAttempt=now+30000*2**misses;
    button.click();
  }
  const resize=window.ResizeObserver && new ResizeObserver(()=>{
    if (active() && !adjusting) reconcile();
  });
  const observed=new Set();
  function observe(list) {
    if (!resize) return;
    const current=new Set(list.map(r=>r.el));
    if (list.length) current.add(document.body);
    for (const el of observed) if (!current.has(el)) { resize.unobserve(el); observed.delete(el); }
    for (const el of current) if (!observed.has(el)) { resize.observe(el); observed.add(el); }
  }
  function sync() {
    if (awaitingRows && (!active() || blocked() || rows().length)) {
      awaitingRows=false;
      post({action:'loaded'});
    }
    const revoked = document.querySelector('main [data-testid="unblock"],main [data-testid="UserUnavailable"]') ||
      /^(?:your (?:tweet|post) was deleted|seu (?:tweet|post) foi excluído|sua publicação foi excluída)[.!]?$/i.test(
        document.querySelector('[data-testid="toast"]')?.textContent.trim() || '');
    if (revoked || /^\/(?:logout|login|i\/flow\/login)(?:\/|$)/.test(location.pathname) || document.querySelector('[data-testid="loginButton"]') && !document.querySelector('[data-testid="AppTabBar_Home_Link"]')) {
      if (!signedOut) { switchAccount(''); post({action:'clear'}); signedOut=true; }
      bar.remove();
      return;
    }
    if (!active()) {
      clearTimeout(retryTimer);
      retryTimer=null;
      if (wasActive) save();
      wasActive=false;
      observe([]);
      render();
      return;
    }
    signedOut=false;
    const next=root.dataset.classicAccount || '';
    if (next!==owner) switchAccount(next);
    if (loading || blocked()) { render(); return; }
    if (!wasActive) userUntil=0;
    wasActive=true;
    const list=rows();
    observe(list);
    remember(list);
    reconcile(list);
    render();
    if (manualRefresh) { manualRefresh=false; advance(false,true); }
    else if (!lost) advance();
  }
  function scrollIntent(e) {
    if ((e.target instanceof Node && bar.contains(e.target)) || !active() || blocked()) return;
    userUntil=Date.now()+350;
  }
  for (const name of ['touchmove','wheel','keydown']) window.addEventListener(name,scrollIntent,{passive:true});
  window.addEventListener('scroll',()=>{
    if (adjusting || !active() || blocked() || loading) return;
    if (Date.now()>userUntil) {
      if (!frame) frame=requestAnimationFrame(()=>{ frame=0; reconcile(); });
      return;
    }
    userUntil=Date.now()+350;
    clearTimeout(scrollTimer);
    scrollTimer=setTimeout(()=>{
      if (active() && !blocked() && !loading) { capture(rows()); render(); }
    },110);
  },{passive:true});
  document.addEventListener('classic-feed',sync);
  document.addEventListener('visibilitychange',()=>document.hidden ? save() : sync());
  window.addEventListener('pagehide',save);
  window.addEventListener('pageshow',sync);
  window.addEventListener('online',sync);
  window.addEventListener('offline',save);
  window.classicReading={
    save,
    refresh(){ save(); manualRefresh=true; },
    clear(){
      clearTimeout(saveTimer);
      saveTimer=null;
      dirty.clear();
      known.clear();
      owner=undefined;
      anchor=head=gap=loading=null;
      unread.clear();
      render();
    }
  };
  sync();
})();
"""#
}

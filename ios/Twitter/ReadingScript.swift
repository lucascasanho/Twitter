// Isolated WKContentWorld. Only normalized home data and reading state cross the bridge.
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
  const rows = () => [...document.querySelectorAll('main article[data-classic-id],[data-testid="primaryColumn"] article[data-classic-id],[data-classic-batch] [data-classic-extra]')]
    .filter(el=>!el.closest('[data-classic-duplicate],[data-classic-ad-hidden],[hidden],[aria-hidden="true"],[role="dialog"],[data-testid="whoToFollow"]'))
    .map(el=>({el,id:el.dataset.classicId,time:Number(el.dataset.classicTime)}))
    .filter(r=>validID(r.id) && r.time>0 && r.el.getBoundingClientRect().height>0);
  const top = r => r.el.getBoundingClientRect().top;
  const visible = r => top(r)<innerHeight && r.el.getBoundingClientRect().bottom>Math.max(0,Math.min(innerHeight/3,parseFloat(root.style.getPropertyValue('--classic-inset'))||0));
  const point = r => ({id:r.id,time:r.time});
  function snapshot(r) {
    const read = selector => {
      const node = r.el.querySelector(selector);
      return node && !node.closest('[data-testid="quoteTweet"],[contenteditable],form') ? (node.innerText || node.textContent).trim() : '';
    };
    return {...point(r),author:read('[data-classic-author],[data-testid="User-Name"],[data-testid="UserName"]').slice(0,140),
      text:read('[data-classic-text],[data-testid="tweetText"]').slice(0,3000)};
  }
  let owner, anchor, head, gap, lost, loading, wasActive = false, signedOut = false, awaitingRows=false;
  let frame, saveTimer, scrollTimer, userUntil = 0, adjusting = false;
  let nextAttempt=0, retryTimer, flight, held, quiet=0, gapEnd, restoreHeader=false;
  let due=0, receivedRevision='', readingSource, holdTimer, lastState, signalSeen=false;
  const trace=(event,details={})=>{
    if(window.classicDevelopment===true) console.debug('[Timeline]',event,JSON.stringify(details));
  };
  trace('initialized',{bridge:!!bridge});
  function cancelPoll(){
    clearTimeout(retryTimer);
    retryTimer=null;
    due=0;
  }
  let message = '', messageTimer;
  const unread = new Map(), known = new Map(), dirty = new Map();
  const bar = document.createElement('div');
  bar.id = 'classic-reading';
  bar.style.cssText = 'position:fixed;z-index:100;left:50%;transform:translateX(-50%);top:calc(env(safe-area-inset-top) + var(--classic-inset,48px) + 6px);width:max-content;max-width:94vw;display:grid;justify-items:center;gap:4px;pointer-events:none';
  function say(text) {
    message = text;
    clearTimeout(messageTimer);
    messageTimer = setTimeout(()=>{ message=''; render(); },2400);
    render();
  }
  function render() {
    const state = root.dataset.classicFeed, items = [];
    function add(label,action) { items.push([label,action]); }
    if (home() && !blocked() && state !== 'manual') {
      if (message) add(message,()=>{message=''; render();});
      if (active() && !loading) {
        if (lost) add('Voltar para onde parei',resume);
        if (gap && !gapControl()) add('Carregar tweets intermediários',()=>advance(true,true));
        if (unread.size) add(unread.size===1 ? '1 novo tweet' :
          unread.size+' novos tweets',openUnread);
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
    const failed=()=>{trace('bridge-failed',{action:body.action});return null;};
    try { return Promise.resolve(bridge?.postMessage(body)).catch(failed); }
    catch { return Promise.resolve(failed()); }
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
    message='';
    window.classicBatch?.clear();
    flight=held=gapEnd=readingSource=null;
    receivedRevision='';
    signalSeen=false;
    cancelPoll();
    clearTimeout(holdTimer);
    nextAttempt=0;
    quiet=0;
    window.classicHeader?.restore(0);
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
        restoreHeader=true;
      }
      sync();
    });
  }
  function remember(list) {
    if (!list.length) return;
    const newest=list.reduce((a,b)=>newer(a,b)>0?a:b);
    const oldest=list.reduce((a,b)=>newer(a,b)<0?a:b);
    if (head && newer(oldest,head)>0 && !gap) { gap=point(head); scheduleSave(); }
    if (gap && !gapEnd && list.some(r=>r.id===gap.id)) { gap=null; scheduleSave(); }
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
    if (changed) scheduleSave();
  }
  function capture(list) {
    const r=list.find(visible);
    if (!r) return;
    const i=list.indexOf(r), header=window.classicHeader?.state();
    anchor={...point(r),offset:top(r),readAt:Date.now(),before:list[i-1]?.id,after:list[i+1]?.id,
      height:r.el.getBoundingClientRect().height,header:header?.height,hidden:header?.hidden};
    lost=false;
    for (const x of list) if (visible(x)) unread.delete(x.id);
    scheduleSave();
  }
  function align(r,offset) {
    if (!r || !active() || blocked()) return false;
    const delta=top(r)-offset;
    if (Math.abs(delta)>0.75) {
      adjusting=true;
      window.classicHeader?.correction();
      const initial=top(r);
      window.scrollBy({top:delta,behavior:'instant'});
      trace('align',{anchor:r.id,before:initial,after:top(r),target:offset});
      requestAnimationFrame(()=>{ adjusting=false; });
    }
    return Math.abs(top(r)-offset)<2;
  }
  function reconcile(list=rows()) {
    if (!active() || loading || blocked() || !list.length || Date.now()<userUntil) return;
    if (!anchor) capture(list);
    else {
      const r=list.find(x=>x.id===anchor.id);
      if (r && restoreHeader) { window.classicHeader?.restore(anchor.hidden); restoreHeader=false; }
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
    const nearest=list.find(r=>r.id===anchor.after) || list.find(r=>r.id===anchor.before) || list.reduce((a,b)=>Math.abs(a.time-anchor.time)<=Math.abs(b.time-anchor.time)?a:b);
    if (owner && bridge && !list.some(r=>r.id===anchor.after || r.id===anchor.before)) {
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
    const before=anchor && document.querySelector('[data-classic-id="'+anchor.id+'"]')?.getBoundingClientRect().top;
    trace('indicator',{anchor:anchor?.id,before,unread:unread.size,pending:held?.tweets?.length||0});
    if(held) consume(held);
    unread.clear();
    render();
    if(window.classicDevelopment) requestAnimationFrame(()=>trace('dismissed',{anchor:anchor?.id,before,
      after:anchor && document.querySelector('[data-classic-id="'+anchor.id+'"]')?.getBoundingClientRect().top}));
  }
  if(window.classicIndicator) window.classicIndicator.tap=type=>{
    trace('site-action-blocked',{type});
    openUnread();
    if(!flight) { nextAttempt=Math.min(nextAttempt||Infinity,Date.now()+1000);scheduleBatch(); }
  };
  function gapControl() {
    const match=/^(?:show more (?:tweets|posts)|mostrar mais (?:tweets|posts|publicações)|carregar tweets intermediários)$/i;
    return [...document.querySelectorAll('main :is(button,[role="button"]),[data-testid="primaryColumn"] :is(button,[role="button"])')]
      .find(el=>!el.closest('article,nav,form,[hidden],[role="dialog"],[aria-hidden=true],[data-classic-ad-hidden],[data-testid="sidebarColumn"]') &&
        !el.matches(':disabled,[aria-disabled=true]') && (el.hasAttribute("data-classic-live-count") || el.getBoundingClientRect().height>0) &&
        match.test((el.getAttribute('aria-label') || el.textContent).trim().replace(/\s+/g,' ')));
  }
  // The gap control remains a real user action.
  document.addEventListener('click',e=>{
    if(!active() || blocked() || !(e.target instanceof Element)) return;
    const target=e.target.closest('button,[role="button"]');
    if(!target || target.closest('#classic-reading,article,nav,form')) return;
    const label=(target.getAttribute('aria-label') || target.textContent).trim();
    if(e.isTrusted && /^(ir para o topo|voltar ao topo|scroll to top|back to top)$/i.test(label)) scrollIntent(e);
    if(target===gapControl() && (!navigator.onLine || Date.now()<Number(root.dataset.classicRetry||0))) {
      e.preventDefault(); e.stopImmediatePropagation();
    }
  },true);
  function scheduleBatch() {
    if(!owner || !bridge || !active() || !navigator.onLine || flight || !window.classicBatch || document.hidden) {
      cancelPoll();
      return;
    }
    const now=Date.now(), server=Number(root.dataset.classicRetry||0);
    if(!nextAttempt) nextAttempt=now+30000;
    const until=Math.max(nextAttempt,server);
    if(retryTimer && due===until) return;
    cancelPoll();
    due=until;
    trace('scheduled',{delay:Math.max(0,until-now),status:Number(root.dataset.classicStatus||0)});
    retryTimer=setTimeout(()=>{retryTimer=null;due=0;advance();},Math.min(2147483647,Math.max(0,until-now)));
  }
  function consume(batch) {
    if(!batch || batch.owner!==owner || !active() || !Array.isArray(batch.tweets)) return 0;
    const hold=()=>{
      const union=new Map();
      for(const row of [...(held?.tweets||[]),...batch.tweets]) if(validID(row?.id)) union.set(row.id,row);
      held={owner,windowIDs:batch.windowIDs,tweets:[...union.values()].sort((a,b)=>newer(b,a)).slice(0,250)};
      clearTimeout(holdTimer);
      if(Date.now()<userUntil) holdTimer=setTimeout(()=>{if(held)consume(held);},userUntil-Date.now()+40);
      return 0;
    };
    if(Date.now()<userUntil || blocked() || loading) return hold();
    const before=rows(), lastHead=head;
    if(!lastHead || !before.length) return hold();
    held=null;
    const anchored=before.find(x=>x.id===anchor?.id);
    const y=anchored && top(anchored);
    const report=window.classicBatch?.merge(owner,before,batch,lastHead);
    if(!report) return 0;
    if(!report.added) { trace('merge',report);return 0; }
    const current=Array.isArray(batch.windowIDs)?new Set(batch.windowIDs):null;
    const windowRows=batch.tweets.filter(r=>validID(r?.id) && r.time>0 && (!current || current.has(r.id)));
    const first=windowRows.sort(newer)[0];
    if(first && newer(first,lastHead)>0 && !gap) { gap=lastHead; gapEnd=point(first); }
    else if(first && gap && (windowRows.some(r=>r.id===gap.id) ||
            newer(first,gap)<=0 && (!gapEnd || newer(windowRows.at(-1),gapEnd)>=0))) { gap=gapEnd=null; }
    const list=rows();
    remember(list);
    observe(list);
    reconcile(list);
    trace('merge',{...report,anchor:anchored?.id,before:y,after:anchored && top(anchored)});
    render();
    return report.added;
  }
  async function drain() {
    const revision=root.dataset.classicLatest;
    if(!owner || !revision || receivedRevision===revision || readingSource || !active() || !head || !bridge) return;
    const request=readingSource=post({action:'received',owner});
    const batch=await request;
    if(readingSource!==request) return;
    readingSource=null;
    if(batch?.owner===owner && active()) {
      receivedRevision=String(batch.revision || revision);
      trace('response',{count:batch.tweets?.length||0});
      consume(batch);
      if(revision!==root.dataset.classicLatest) drain();
    } else trace('source-unavailable');
  }
  async function advance(extended=false,manual=false) {
    if(!owner || !active() || flight || !navigator.onLine || !window.classicBatch) return;
    const now=Date.now();
    if(now<Number(root.dataset.classicRetry||0) || blocked() || loading || (!manual && navigator.connection?.saveData)) {
      nextAttempt=now+15000; scheduleBatch(); return;
    }
    cancelPoll();
    const started=performance.now();
    trace('request',{extended:extended || !!gap,manual});
    const request=flight=post({action:'sample',owner,extended:extended || !!gap,manual});
    const batch=await request;
    if(flight!==request) return;
    flight=null;
    trace(batch?.tweets?'sample-returned':'no-response',{count:batch?.tweets?.length||0,retry:batch?.retry||0,elapsedMs:Math.round(performance.now()-started)});
    const added=consume(batch);
    quiet=added ? 0 : Math.min(quiet+1,3);
    nextAttempt=Number(batch?.retry)>Date.now() ? Number(batch.retry) :
        Date.now()+Math.min(600000,(Number(batch?.interval)||45000)*2**quiet);
    if(manual && extended && !added && !held) say('Não há outros tweets disponíveis agora');
    scheduleBatch();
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
    const state=[root.dataset.classicFeed||'outside',!!root.dataset.classicAccount,!!bridge].join('/');
    if(state!==lastState){trace('feed',{state});lastState=state;}
    const notices=active() && window.classicIndicator ? window.classicIndicator.notices() : [];
    const original=notices.length>0;
    if(original && !signalSeen) {
      nextAttempt=Math.min(nextAttempt||Infinity,Date.now()+1000);
      trace('site-indicator');
    }
    signalSeen=!!original;
    for(const old of document.querySelectorAll('[data-classic-live-count]')) {
      if(!notices.includes(old) || (!unread.size && !window.classicIndicator.dismissed(old))) old.removeAttribute('data-classic-live-count');
    }
    if(unread.size) for(const el of notices) el.setAttribute('data-classic-live-count','');
    if (!active()) {
      cancelPoll();
      clearTimeout(holdTimer);
      readingSource=null;
      if (wasActive) { save(); restoreHeader=true; }
      window.classicBatch?.detach();
      flight=held=null;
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
    let list=rows();
    if(window.classicBatch) {
      window.classicBatch.attach(owner,list);
      list=rows();
    }
    observe(list);
    remember(list);
    reconcile(list);
    render();
    if(held) consume(held);
    drain();
    scheduleBatch();
  }
  function scrollIntent(e) {
    if ((e.target instanceof Node && bar.contains(e.target)) || !active() || blocked()) return;
    userUntil=Date.now()+350;
  }
  window.addEventListener('click',e=>{
    if(e.isTrusted && e.target.closest?.('[data-testid="AppTabBar_Home_Link"],nav a[href="/home"]')) scrollIntent(e);
  },true);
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
      if (active() && !blocked() && !loading) { capture(rows()); render(); if(held) {userUntil=0;consume(held);} }
    },110);
  },{passive:true});
  document.addEventListener('classic-feed',sync);
  document.addEventListener('visibilitychange',()=>document.hidden ? save() : sync());
  window.addEventListener('pagehide',save);
  window.addEventListener('pageshow',sync);
  window.addEventListener('online',()=>{nextAttempt=Date.now()+1000;sync();});
  window.addEventListener('focus',sync);
  document.addEventListener('focusout',()=>{if(home())requestAnimationFrame(sync);});
  window.addEventListener('offline',save);
  window.classicReading={
    save, consume,
    refresh(){ save(); return advance(false,true); },
    clear(){
      clearTimeout(saveTimer);
      cancelPoll();
      clearTimeout(holdTimer);
      window.classicBatch?.clear();
      flight=held=null;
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

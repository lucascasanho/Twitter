// Run in the isolated world of both the visible page and a short-lived home reader.
enum BatchScript {
    static let source = #"""
(() => {
  'use strict';
  if (location.protocol!=='https:' || location.port || !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname) || window.classicBatch) return;
  const root=document.documentElement, pending=new Map(), seen=new Map();
  let boundary;
  const blocks=new Map();
  const organic='main article[data-classic-id],[data-testid="primaryColumn"] article[data-classic-id]';
  const valid=r=>r && /^\d{1,22}$/.test(r.id) && Number.isFinite(r.time) && r.time>0 && r.time<4102444800000 &&
      typeof r.text==='string' && typeof r.author==='string' && /^\/\w{1,15}\/status\/\d{1,22}\/?$/.test(r.path);
  const compare=(a,b)=>a.time-b.time || a.id.length-b.id.length || a.id.localeCompare(b.id);
  function ready(owner) {
    return !!owner && owner===root.dataset.classicAccount && ['following','recent'].includes(root.dataset.classicFeed) &&
      /^\/home\/?$/.test(location.pathname) && !document.querySelector('[role="dialog"],[data-testid="loginButton"]');
  }
  function extract() {
    const owner=root.dataset.classicAccount, retry=Number(root.dataset.classicRetry||0);
    if (retry>Date.now()) return {retry};
    if (!ready(owner) || root.dataset.classicFeed!=='recent') return null;
    const tweets=[];
    for(const el of document.querySelectorAll(organic)) {
      if(el.closest('[data-classic-duplicate],[hidden],[data-classic-ad-hidden],[aria-hidden=true],[data-testid="sidebarColumn"]') || !el.offsetHeight) continue;
      const scoped=s=>[...el.querySelectorAll(s)].find(x=>!x.closest('[data-testid="quoteTweet"],[contenteditable],form,[data-testid="card.wrapper"]'));
      const link=scoped('a[href] time')?.closest('a');
      if(link?.origin!==location.origin) continue;
      const item={id:el.dataset.classicId,time:Number(el.dataset.classicTime),path:link.pathname,
        author:scoped('[data-testid="User-Name"],[data-testid="UserName"]')?.innerText?.trim().slice(0,140)||'',
        text:scoped('[data-testid="tweetText"]')?.innerText?.trim().slice(0,3000)||''};
      if(valid(item) && item.author) tweets.push(item);
      if(tweets.length>=250) break;
    }
    return tweets.length ? {owner,tweets} : null;
  }
  function build(row) {
    const el=document.createElement('a');
    el.href=row.path;
    el.dataset.classicExtra='';
    el.setAttribute('role','article');
    el.dataset.classicId=row.id;
    el.dataset.classicTime=String(row.time);
    el.style.cssText='display:block;padding:14px 16px;border-bottom:1px solid #8295a43d;font:16px/1.35 -apple-system,sans-serif;overflow-wrap:anywhere;color:inherit;white-space:pre-wrap;text-decoration:none';
    const author=document.createElement('strong');
    author.dataset.classicAuthor='';
    author.textContent=row.author;
    const body=document.createElement('div');
    body.dataset.classicText='';
    body.textContent=row.text;
    const footer=document.createElement('small');
    footer.style.color='#1DA1F2';
    footer.textContent=new Date(row.time).toLocaleString()+' · Abrir tweet';
    el.append(author,body,footer);
    return el;
  }
  function detach(){
    for(const block of blocks.values()) block.remove();
    blocks.clear();
  }
  function clear(){
    boundary=null;
    seen.clear(); pending.clear();
    detach();
  }
  function placement(first,leading) {
    const cell=first.closest('[data-testid="cellInnerDiv"],li[data-index]') || first;
    const surface=cell.closest('section[role=region],section,[role="region"],[aria-label^="Timeline:"]');
    if(leading && surface && !surface.querySelector('[role="tablist"]') && surface.parentElement?.closest('main,[data-testid="primaryColumn"]')) return surface;
    // Flat feeds have no section at all. A virtual grid must move as a unit.
    const parent=cell.parentElement;
    if(!parent) return null;
    if(getComputedStyle(cell).position==='absolute' || getComputedStyle(cell).transform!=='none') {
      if(surface && !surface.querySelector('[role="tablist"]')) return surface;
      return parent.matches('body,main,[data-testid="primaryColumn"]') || parent.querySelector('[role="tablist"]') ? null : parent;
    }
    return cell;
  }
  function mount(native) {
    if(!pending.size) { detach(); return; }
    if(!native.length) return;
    // The site may render the newest item before the rest of a response. Split our
    // previews at native rows, keeping absolute grids intact as a single surface.
    const groups=new Map();
    let index=0,slot=-1,target;
    for(const item of [...pending.values()].sort((a,b)=>compare(b,a))) {
      while(index<native.length && compare(native[index],item)>0) index++;
      if(index!==slot) {
        slot=index;
        const next=native[index];
        target=next ? placement(next.el,index===0) : null;
      }
      if(!target) continue;
      if(!groups.has(target)) groups.set(target,[]);
      groups.get(target).push(item.el);
    }
    for(const [target,block] of blocks) {
      if(!groups.has(target)) { block.remove(); blocks.delete(target); }
    }
    for(const [target,items] of groups) {
      let block=blocks.get(target);
      if(!block) {
        block=document.createElement('div');
        block.dataset.classicBatch='';
        blocks.set(target,block);
      }
      let next=null;
      for(let i=items.length-1;i>=0;i--) {
        const el=items[i];
        if(el.parentElement!==block || el.nextSibling!==next) block.insertBefore(el,next);
        next=el;
      }
      if(target.isConnected && block.nextElementSibling!==target) target.before(block);
    }
  }
  function attach(owner,list) {
    if(!ready(owner)){ detach(); return; }
    const native=list.filter(r=>!r.el.hasAttribute('data-classic-extra'));
    // Do not advance the lower bound past a gap just because React rendered
    // the newest row first. Retain the original boundary while it overlaps.
    if(native.length && (!boundary || native.every(row=>compare(row,boundary)>0))) {
      const newest=native.reduce((a,b)=>compare(a,b)>0?a:b);
      boundary={id:newest.id,time:newest.time};
    }
    for(const row of native) {
      seen.set(row.id,true);
      if(pending.has(row.id)) {
        pending.get(row.id).el.remove();
        pending.delete(row.id);
      }
    }
    while(seen.size>1000) seen.delete(seen.keys().next().value);
    mount(native);
  }
  function merge(owner,list,batch,head) {
    const result={added:0,duplicates:0,ignored:0,received:0,reason:'empty'};
    if(!ready(owner) || batch?.owner!==owner || !Array.isArray(batch.tweets) || !head) return result;
    attach(owner,list);
    if(!boundary) {result.reason='no-boundary';return result;}
    const fresh=[];
    for(const row of batch.tweets.slice(0,250)) {
      result.received++;
      if(!valid(row) || row.text.length>3000 || row.author.length>140) {result.ignored++;continue;}
      if(seen.has(row.id) || pending.has(row.id)) {result.duplicates++;continue;}
      if(compare(row,boundary)<=0 || pending.size>=300) {result.ignored++;continue;}
      const item={...row,el:build(row)};
      fresh.push(item);
      pending.set(item.id,item);
    }
    if(fresh.length) {
      mount(list.filter(r=>!r.el.hasAttribute('data-classic-extra')));
      result.added=fresh.filter(r=>r.el.isConnected && r.el.getBoundingClientRect().height>0).length;
      result.reason=result.added ? 'mounted' : 'no-placement';
    }
    return result;
  }
  window.classicBatch={extract,merge,attach,clear,detach};
})();
"""#
}

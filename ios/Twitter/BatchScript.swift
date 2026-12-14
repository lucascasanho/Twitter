// Run in the isolated world of both the visible page and a short-lived home reader.
enum BatchScript {
    static let source = #"""
(() => {
  'use strict';
  if (location.protocol!=='https:' || location.port || !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname) || window.classicBatch) return;
  const root=document.documentElement, pending=new Map();
  const container=document.createElement('div');
  container.dataset.classicBatch='';
  const organic='main article[data-classic-id],[data-testid="primaryColumn"] article[data-classic-id]';
  const valid=r=>r && /^\d{1,22}$/.test(r.id) && Number.isFinite(r.time) && r.time>0 && r.time<4102444800000 &&
      typeof r.text==='string' && typeof r.author==='string' && /^\/\w{1,15}\/status\/\d{1,22}\/?$/.test(r.path);
  const compare=(a,b)=>a.time-b.time || a.id.length-b.id.length || a.id.localeCompare(b.id);
  function ready(owner) {
    return !!owner && owner===root.dataset.classicAccount && root.dataset.classicFeed==='recent' &&
      /^\/home\/?$/.test(location.pathname) && !document.querySelector('[role="dialog"],[data-testid="loginButton"]');
  }
  function extract() {
    const owner=root.dataset.classicAccount, retry=Number(root.dataset.classicRetry||0);
    if (retry>Date.now()) return {retry};
    if (!ready(owner)) return null;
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
    footer.style.color='#1D9BF0';
    footer.textContent=new Date(row.time).toLocaleString()+' · Abrir tweet';
    el.append(author,body,footer);
    return el;
  }
  function clear(){pending.clear();container.replaceChildren();container.remove();}
  function attach(owner,list) {
    if(!ready(owner)){ container.remove(); return; }
    if(!pending.size) return;
    const native=list.filter(r=>!r.el.hasAttribute('data-classic-extra'));
    for(const row of native) if(pending.has(row.id)) {
      pending.get(row.id).el.remove();
      pending.delete(row.id);
    }
    const first=native[0]?.el;
    if(!first || !pending.size) { container.remove(); return; }
    const cell=first.closest('[data-testid="cellInnerDiv"],li[data-index]');
    const host=first.closest('section[role=region],section,[data-testid="primaryColumn"] [aria-label^="Timeline"]') || cell?.parentElement;
    if(!host || host.matches('body,main,[data-testid="primaryColumn"]') || host.querySelector('[role="tablist"]')) return;
    if(container.nextElementSibling!==host) host.before(container);
  }
  function merge(owner,list,batch,head) {
    if(!ready(owner) || batch?.owner!==owner || !Array.isArray(batch.tweets) || !head) return 0;
    const ids=new Set(list.map(r=>r.id));
    const base=list.filter(r=>!r.el.hasAttribute('data-classic-extra')).sort((a,b)=>compare(b,a))[0];
    if(!base) return 0;
    let inserted=0;
    for(const row of batch.tweets.slice(0,250)) {
      if(!valid(row) || ids.has(row.id) || pending.has(row.id) || compare(row,base)<=0 || pending.size>=300) continue;
      pending.set(row.id,{...row,el:build(row)});
      inserted++;
    }
    if(inserted) {
      const sorted=[...pending.values()].sort((a,b)=>compare(b,a));
      container.replaceChildren(...sorted.map(r=>r.el));
    }
    attach(owner,list);
    return container.isConnected ? inserted : 0;
  }
  window.classicBatch={extract,merge,attach,clear,detach:()=>container.remove()};
})();
"""#
}

enum UnreadScript {
    // Isolated world. Previews of actual event cards require separate permission.
    static let source = #"""
(() => {
  'use strict';
  if (location.protocol !== 'https:' || location.port ||
      !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname)) return;
  if (window.classicUnread) return;

  function count(links) {
    let result = null;
    for (const link of document.querySelectorAll(links)) {
      if (link.closest('article,[data-testid="tweet"],[data-testid="tweetText"],[data-testid="messageText"],[data-testid="UserDescription"],[role="dialog"],[hidden],[contenteditable],[aria-hidden="true"]')) continue;
      if (link.matches('a[href]') && link.origin !== location.origin) continue;
      const labels = [link, ...link.querySelectorAll('[aria-label],[title],[data-count]')]
        .flatMap(el => ['aria-label','title','data-count'].map(attr => el.getAttribute(attr) || ''));
      const text = link.textContent.trim();
      // Navigation badges may be numeric, capped (20+), or a dot with an accessible label.
      const number = labels.join(' ').match(/\b(\d{1,4})\+?\b/) ||
        text.match(/(?:^|\s)(\d{1,4})\+?(?:$|\s)/) ||
        Array.from(link.querySelectorAll('span,div')).map(el => el.textContent.trim().match(/^(\d{1,4})\+?$/)).find(Boolean);
      const dot = labels.some(s => /\bunread\b|new (?:notifications?|messages?)|não lid[ao]s?|novas? (?:notificaç|mensage)/i.test(s));
      result = Math.max(result ?? 0, number ? Number(number[1]) : (dot ? 1 : 0));
    }
    return result;
  }

  function read() {
    const path = location.pathname;
    if (/^\/(?:i\/flow\/login|login)(?:\/|$)/.test(path) ||
        document.querySelector('[data-testid="loginButton"]') && !document.querySelector('[data-testid="AppTabBar_Home_Link"]')) {
      return {logout:true};
    }
    if (/^\/(?:i\/flow|logout)(?:\/|$)/.test(path)) return null;
    let activity = count('[data-testid="AppTabBar_Notifications_Link"],[data-testid="SideNav_Notifications_Link"],a[href="/notifications"],a[href="/notifications/mentions"],a[href^="/notifications?"],nav a[href$="/notifications"]');
    const messages = count('[data-testid="AppTabBar_DirectMessage_Link"],[data-testid="AppTabBar_Chat_Link"],a[href="/messages"],a[href="/i/chat"],a[href="/i/chat/"],a[href^="/messages?"],nav a[href$="/messages"]');
    // Mobile layouts may unmount the bottom bar. Use only the site's global
    // count on a known home title and never add the same DMs twice.
    const title = document.title.match(/^(?:\((\d{1,4})\+?\)\s*)?(?:Home|Página inicial|Início)\s*\/\s*(?:X|Twitter)$/i);
    if (title && path === '/home' && (activity === null || (!activity && title[1]))) {
      activity = Math.max(0, Number(title[1] || 0) - (messages || 0));
    }
    const profile=document.querySelector('a[data-testid="AppTabBar_Profile_Link"],a[data-testid="SideNav_Profile_Link"]');
    const owner=(profile?.origin===location.origin && profile.pathname.match(/^\/(\w{1,15})\/?$/)?.[1]?.toLowerCase()) ||
      document.documentElement.dataset.classicViewer;
    if (activity === null && messages === null && !owner) return null;
    return owner ? {activity,messages,owner} : {activity,messages};
  }

  const patterns=[
    ['request',/requested to follow you|solicitou seguir você|pediu para seguir você/i],
    ['follow',/followed you|started following you|começou a seguir você|agora segue você/i],
    ['reaction',/reacted to your message|reagiu [àa] sua mensagem/i],
    ['message',/sent you a message|enviou (?:uma )?mensagem/i],
    ['reply',/replied to (?:you|your)|respondeu (?:a você|ao seu|à sua)/i],
    ['quote',/quoted your|citou (?:seu|sua)/i],
    ['mention',/mentioned you|mencionou você/i],
    ['like',/liked your|curtiu (?:seu|sua)|curtiram (?:seu|sua)/i],
    ['retweet',/(?:reposted|retweeted) your|(?:retweetou|repostou|republicou) (?:seu|sua)/i],
    ['tweet',/new (?:tweet|post) from|nov[oa] (?:tweet|post|publicação) de/i]
  ];
  let preview=false, privatePreview=false, baseline, initialized=false;
  function events(owner) {
    if(!owner || !/^\w{1,15}$/.test(owner)) return [];
    const results=[];
    const cards=document.querySelectorAll('[data-testid="toast"],[role="alert"],main [data-testid="notification"],main [data-testid="Notification"]');
    for(const card of cards) {
      if(card.closest('article,form,[contenteditable],[hidden],[aria-hidden=true],[data-classic-ad-hidden],[data-testid="tweetText"],[data-testid="messageText"],[data-testid="UserDescription"]') ||
         card.querySelector('[data-testid="promotedIndicator"],[data-testid="adLabel"],[data-testid="promotedTweet"],[data-testid="whoToFollow"],[data-testid="premiumUpsell"],[data-promoted=true]')) continue;
      const live=card.matches('[role="alert"],[data-testid="toast"]');
      if(!live && !/^\/notifications(?:\/|$)/.test(location.pathname)) continue;
      const copy=card.cloneNode(true);
      copy.querySelectorAll('[data-testid="tweetText"],[data-testid="messageText"],[data-testid="User-Name"],[data-testid="UserName"],article,form,a[href],time').forEach(e=>e.remove());
      const label=(copy.textContent||'').replace(/\s+/g,' ').trim();
      const type=patterns.find(([,re])=>re.test(label))?.[0];
      if(!type) continue;
      const links=[...card.querySelectorAll('a[href]')].filter(a=>a.origin===location.origin &&
        !a.closest('[data-testid="tweetText"],[data-testid="messageText"],[data-testid="quoteTweet"]'));
      const actor=links.find(a=>/^\/\w{1,15}\/?$/.test(a.pathname) && !/^\/(?:i|home|messages|notifications|settings|explore|search)\/?$/.test(a.pathname));
      if(!actor) continue;
      const handle=actor.pathname.split('/')[1];
      const dm=['message','reaction'].includes(type);
      const target=dm ? links.find(a=>/^\/(?:messages|i\/chat)\/[\d-]+$/.test(a.pathname)) :
        ['follow','request'].includes(type) ? actor : links.find(a=>/^\/\w{1,15}\/status\/\d+$/.test(a.pathname));
      if(!target) continue;
      const stamp=card.dataset.notificationId || card.getAttribute('data-event-id') || card.querySelector('time')?.dateTime;
      const when=Date.parse(card.querySelector('time')?.dateTime || '');
      if(!live && (!stamp || !(card.matches('[data-unread="true"]') || card.querySelector('[data-testid="unread"]') ||
            (Number.isFinite(when) && Math.abs(Date.now()-when)<300000)))) continue;
      const name=actor.textContent.trim().split('@')[0].trim().slice(0,80);
      const body=dm ? (privatePreview && card.querySelector('[data-testid="messageText"]')) :
        (preview && card.querySelector('[data-testid="tweetText"]'));
      const event={owner,type,handle,name,path:target.pathname,stamp:String(stamp||target.pathname).slice(0,96),
        excerpt:body?.textContent?.trim().slice(0,300)||''};
      const others=label.match(/(?:and|e)\s+(\d{1,4})\s+(?:others?|outras? pessoas)/i);
      if(others) event.others=Number(others[1]);
      results.push(event);
      if(results.length>=12) break;
    }
    return results;
  }
  let observer, timer, last, pending, heartbeat;
  function sample() {
    timer = null;
    const value = read();
    if(value?.owner && value.owner===baseline && initialized) {
      const detail=events(value.owner);
      if(detail.length) value.events=detail;
    }
    const key = JSON.stringify(value);
    if (!value || key === last) { pending = null; return; }
    // Ignore transient empty tabs during SPA navigation and initial hydration.
    if (pending !== key) {
      pending = key;
      timer = setTimeout(sample, last && !value.logout ? 450 : 1500);
      return;
    }
    if(value.owner && (!initialized || baseline!==value.owner)) {
      baseline=value.owner;
      initialized=true;
      const initial=events(value.owner);
      if(initial.length) { value.events=initial; value.baseline=true; }
    }
    if(value.logout) { initialized=false; baseline=null; }
    window.webkit.messageHandlers.unread.postMessage(value);
    pending = null;
    last = key;
  }
  function schedule() {
    if (observer && !timer) timer = setTimeout(sample, 250);
  }
  function watch(enabled,publicText=false,privateText=false) {
    preview=publicText;
    privatePreview=privateText;
    initialized=false;
    baseline=null;
    observer?.disconnect();
    clearTimeout(timer);
    clearInterval(heartbeat);
    observer = timer = last = pending = null;
    if (!enabled) return;
    observer = new MutationObserver(schedule);
    observer.observe(document.documentElement, {childList:true, characterData:true, subtree:true,
      attributes:true, attributeFilter:['aria-label','title','data-count','data-testid','href','hidden','aria-hidden','data-unread','data-classic-viewer']});
    heartbeat = setInterval(()=>{ if (!document.hidden) schedule(); },15000);
    schedule();
  }
  window.classicUnread = {read, watch, events};
  window.addEventListener('pageshow', schedule);
  document.addEventListener('visibilitychange', schedule);
})();
"""#
}

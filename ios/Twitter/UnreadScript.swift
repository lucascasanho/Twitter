enum UnreadScript {
    // Installed in the isolated client world. Only counts from navigation controls
    // may cross the bridge, never page text, account identifiers or message bodies.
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
    if (activity === null && messages === null) return null;
    return {activity, messages};
  }

  let observer, timer, last, pending, heartbeat;
  function sample() {
    timer = null;
    const value = read();
    const key = JSON.stringify(value);
    if (!value || key === last) { pending = null; return; }
    // Ignore transient empty tabs during SPA navigation and initial hydration.
    if (pending !== key) {
      pending = key;
      timer = setTimeout(sample, last && !value.logout ? 450 : 1500);
      return;
    }
    window.webkit.messageHandlers.unread.postMessage(value);
    pending = null;
    last = key;
  }
  function schedule() {
    if (observer && !timer) timer = setTimeout(sample, 250);
  }
  function watch(enabled) {
    observer?.disconnect();
    clearTimeout(timer);
    clearInterval(heartbeat);
    observer = timer = last = pending = null;
    if (!enabled) return;
    observer = new MutationObserver(schedule);
    observer.observe(document.documentElement, {childList:true, characterData:true, subtree:true,
      attributes:true, attributeFilter:['aria-label','title','data-count','data-testid','href','hidden','aria-hidden']});
    heartbeat = setInterval(()=>{ if (!document.hidden) schedule(); },15000);
    schedule();
  }
  window.classicUnread = {read, watch};
  window.addEventListener('pageshow', schedule);
  document.addEventListener('visibilitychange', schedule);
})();
"""#
}

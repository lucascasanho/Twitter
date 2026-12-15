// The first capture listener must be registered before page event delegation.
// Restrict it to explicit new-post notices in the home feed, including portals.
enum IndicatorScript {
    static let source = #"""
(() => {
  'use strict';
  if (!['https://x.com','https://twitter.com','https://www.x.com','https://www.twitter.com'].includes(location.origin) || window.classicIndicator) return;
  const controls='button,[role="button"],[data-testid="newTweetsPill"],[data-testid="newPostsPill"],[data-testid="timelineNewTweets"]';
  const excluded='article,nav,form,[role="tab"],[role="navigation"],[role="menu"],[role="dialog"],[contenteditable],#classic-reading,[data-classic-batch],[data-testid="sidebarColumn"],[data-testid="DashDrawer"],[data-testid="tweetText"],[hidden],[aria-hidden=true]';
  const notice=/^(?:(?:show|view|see|load|mostrar|ver|exibir|carregar)\s+)?(?:\d[\d.,]*\+?\s+)?(?:new (?:tweets?|posts?)|nov[oa]s? (?:tweets?|posts?|publicaç(?:ão|ões))|(?:tweets?|posts?|publicaç(?:ão|ões)) nov[oa]s?)[!.]?$/i;
  const count=/^(?:show|mostrar|ver|exibir)\s+\d[\d.,]*\+?\s+(?:tweets?|posts?|publicaç(?:ão|ões))$/i;
  function active(){
    const mode=document.documentElement?.dataset.classicFeed;
    return /^\/home\/?$/.test(location.pathname) && (!mode || ['recent','following'].includes(mode));
  }
  function match(el) {
    if (!el || el.closest(excluded) || el.matches(':disabled,[aria-disabled=true]')) return false;
    if (/^(newTweetsPill|newPostsPill|timelineNewTweets)$/.test(el.dataset.testid||'')) return true;
    return [el.getAttribute('aria-label'),el.title,el.textContent].some(label=>{
      if(!label || label.length>100) return false;
      const value=label.trim().replace(/\s+/g,' ');
      return notice.test(value) || count.test(value);
    });
  }
  const dismissed=new WeakMap();
  const key=el=>[el.getAttribute('aria-label'),el.title,el.textContent].join('|');
  const api=window.classicIndicator={
    tap:null,
    notices(){return active()?[...document.querySelectorAll(controls)].filter(el=>match(el) &&
      (el.hasAttribute('data-classic-live-count') || el.getClientRects().length)):[];},
    dismissed(el){return dismissed.get(el)===key(el);}
  };
  function intercept(e) {
    if(!active() || (e.type.startsWith('key') && !['Enter',' '].includes(e.key))) return;
    const el=e.target.closest?.(controls);
    if(!match(el)) return;
    e.stopImmediatePropagation();
    // Keep native panning available. Cancel activation, not the start of a drag.
    if(e.type==='click' || e.type==='keydown' || e.type==='keyup') e.preventDefault();
    if(e.type==='click' || (e.type==='keydown' && !e.repeat)) {
      dismissed.set(el,key(el));
      el.setAttribute('data-classic-live-count','');
      api.tap?.(e.type);
    }
  }
  for(const type of ['pointerdown','pointerup','touchstart','touchend','mousedown','mouseup','click','keydown','keyup'])
    window.addEventListener(type,intercept,{capture:true,passive:false});
})();
"""#
}

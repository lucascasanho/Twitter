enum PlaybackScript {
    // Install before the site's first player. Waiting for the DOM filter leaves
    // time for the first video to acquire the iPhone's audio session.
    static let source = #"""
(() => {
  'use strict';
  if (location.protocol !== 'https:' || !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname)
      || window.classicPlayback) return;
  const home = () => /^\/(?:home\/?)?$/.test(location.pathname);
  const gif = el => {
    if (!(el instanceof HTMLVideoElement)) return false;
    if (el.closest('[data-testid="gifPlayer"]') ||
        el.closest('[data-testid="videoPlayer"],[data-testid="videoComponent"]')?.querySelector('[data-testid="gifBadge"],[aria-label="GIF"]')) return true;
    if ([el.currentSrc,el.src,el.poster].some(src=>/^https:\/\/(?:video|pbs)\.twimg\.com\/tweet_video(?:_thumb)?\//i.test(src))) return true;
    return !!window.__classicMedia?.isGIF(el);
  };
  const proto = HTMLMediaElement.prototype;
  const original = proto.play;
  const mute = Object.getOwnPropertyDescriptor(proto,'muted');
  function protect(el) {
    if (!home()) return true;
    if (!el.muted) el.muted = true;
    if (el.hasAttribute('autoplay')) el.removeAttribute('autoplay');
    if (gif(el)) {
      if (!el.playsInline) el.playsInline = true;
      return true;
    }
    if (!el.paused) el.pause();
    return false;
  }
  if (mute?.configurable && mute.set) {
    Object.defineProperty(proto,'muted',{...mute,set(value) {
      mute.set.call(this,home() ? true : value);
    }});
  }
  proto.play = function(...args) {
    if (!protect(this)) return Promise.reject(new DOMException('Open the tweet to play the video.','NotAllowedError'));
    return original.apply(this,args);
  };
  function scan() {
    if (home()) document.querySelectorAll('video,audio').forEach(protect);
  }
  for (const name of ['play','playing','loadedmetadata','volumechange']) {
    document.addEventListener(name,event=>{
      if (event.target instanceof HTMLMediaElement) protect(event.target);
    },true);
  }
  new MutationObserver(records=>{
    if (!window.document || !home()) return;
    for (const record of records) {
      if (record.target instanceof HTMLMediaElement) protect(record.target);
      for (const node of record.addedNodes) {
        if (node instanceof HTMLMediaElement) protect(node);
        else if (node.nodeType === 1) node.querySelectorAll('video,audio').forEach(protect);
      }
    }
  }).observe(document,{subtree:true,childList:true,attributes:true,attributeFilter:['src','poster','autoplay']});
  for (const name of ['pushState','replaceState']) {
    const old = history[name];
    history[name] = function(...args) {
      const result = old.apply(this,args);
      scan();
      return result;
    };
  }
  window.addEventListener('popstate',scan);
  window.addEventListener('pageshow',scan);
  window.classicPlayback = {home, gif, protect};
  scan();
})();
"""#
}

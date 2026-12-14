enum ComposerScript {
    static let source = #"""
(() => {
  if (location.protocol !== 'https:' || location.port ||
      !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname) || window.classicReview) return;
  const blocked = () => /^\/(?:i\/flow|i\/chat|i\/grok|messages|login|signup|account|settings)(?:\/|$)/.test(location.pathname);
  const scope = '[data-testid^="tweetTextarea_"]';
  const editorSelector = '[contenteditable="true"],textarea';
  const buttons = new Map();
  let pending;
  const text = el => el.matches('textarea') ? el.value : el.innerText;
  function valid(el) {
    return el.isConnected && !blocked() && el.matches(editorSelector) &&
      el.closest(scope) && !el.closest('[data-testid="DMComposer"],[aria-hidden="true"],[hidden],article [data-testid="tweetText"]');
  }
  function refresh() {
    for (const [el,b] of buttons) {
      if (!valid(el) || !b.isConnected) { b.remove(); buttons.delete(el); }
    }
    if (blocked()) return;
    for (const wrap of document.querySelectorAll(scope)) {
      if (!/^tweetTextarea_\d+$/.test(wrap.dataset.testid)) continue;
      const el = wrap.matches(editorSelector) ? wrap : wrap.querySelector(editorSelector);
      if (!el || !valid(el) || buttons.has(el)) continue;
      const b = document.createElement('button');
      b.type = 'button';
      b.dataset.classicReview = 'true';
      b.textContent = '✦ Revisar';
      b.setAttribute('aria-label','Revisar tweet ou pedir ajuda ao Grok');
      b.style.cssText='font:600 14px -apple-system;display:block;align-self:flex-start;width:max-content;color:#1688ce;background:rgba(29,155,240,.12);padding:9px 13px;border-radius:20px;border:0;margin:5px 0;cursor:pointer';
      b.addEventListener('mousedown',e=>e.preventDefault());
      b.addEventListener('click',e=>{
        e.stopPropagation();
        if (!e.isTrusted || !valid(el)) return;
        const original = text(el);
        const id = crypto.randomUUID();
        pending = {el,original,id,path:location.pathname};
        window.webkit.messageHandlers.review.postMessage({id,original});
      });
      // Stay outside Draft.js so the button can never become part of a tweet.
      const host = wrap.closest('.DraftEditor-root') || wrap;
      if (!host.parentElement || host.parentElement.closest('[contenteditable="true"]')) continue;
      host.after(b);
      buttons.set(el,b);
    }
  }
  window.classicReview = {async apply(id,value) {
    if (!pending || pending.id !== id || pending.path !== location.pathname) return false;
    const {el,original} = pending;
    if (!valid(el) || text(el) !== original || !value.trim()) return false;
    el.focus();
    if (el.matches('textarea')) {
      Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype,'value').set.call(el,value);
      el.dispatchEvent(new Event('input',{bubbles:true}));
    } else {
      const range = document.createRange();
      range.selectNodeContents(el);
      const selection = getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      // Draft.js maintains its own model. Use its normal paste handler where available.
      await new Promise(resolve=>setTimeout(resolve,50));
      if (!valid(el) || text(el) !== original || !el.contains(selection.anchorNode) || !el.contains(selection.focusNode)) return false;
      const data = new DataTransfer();
      data.setData('text/plain',value);
      const paste = new ClipboardEvent('paste',{clipboardData:data,bubbles:true,cancelable:true});
      if (el.dispatchEvent(paste) && text(el) === original) document.execCommand('insertText',false,value);
    }
    await new Promise(resolve=>setTimeout(resolve,200));
    return valid(el) && text(el).replace(/\u00a0/g,' ') === value.replace(/\u00a0/g,' ');
  }, cancel(id) { if (pending?.id === id) pending = null; }};
  let scheduled;
  new MutationObserver(()=>{
    if (!scheduled) scheduled=setTimeout(()=>{scheduled=null;refresh();},180);
  }).observe(document.documentElement,{childList:true,subtree:true,attributes:true,attributeFilter:['data-testid','contenteditable','aria-hidden']});
  refresh();
})();
"""#
}

enum ComposerScript {
    static let source = #"""
(() => {
  if (location.protocol !== 'https:' || location.port ||
      !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname) || window.classicReview) return;
  const blocked = () => /^\/(?:i\/flow|i\/chat|i\/grok|messages|login|signup|account|settings)(?:\/|$)/.test(location.pathname);
  const scope = '[data-testid^="tweetTextarea_"]';
  const editorSelector = '[contenteditable="true"],textarea';
  let pending, lastEditor, shown = false;
  const text = el => el.matches('textarea') ? el.value : el.innerText;
  function editor() {
    if (blocked()) return null;
    const candidates = new Set();
    for (const wrap of document.querySelectorAll(scope)) {
      if (!/^tweetTextarea_\d+$/.test(wrap.dataset.testid)) continue;
      const el = wrap.closest(editorSelector) || wrap.querySelector(editorSelector);
      if (!el || !el.isConnected || el.disabled || el.readOnly ||
          el.closest('[data-testid="DMComposer"],[aria-hidden="true"],[hidden],article [data-testid="tweetText"]')) continue;
      const rect = el.getBoundingClientRect();
      if (!rect.width || !rect.height || rect.bottom <= 0 || rect.top >= innerHeight) continue;
      candidates.add(el);
    }
    for (const el of candidates) {
      if (el === document.activeElement || el.contains(document.activeElement)) return lastEditor = el;
    }
    const dialogs = [...candidates].filter(el=>el.closest('[role="dialog"],[aria-modal="true"]'));
    const choices = dialogs.length ? dialogs : [...candidates];
    return choices.includes(lastEditor) ? lastEditor : choices.length === 1 ? choices[0] : null;
  }
  function refresh() {
    const el = editor();
    if (lastEditor && !lastEditor.isConnected) lastEditor = null;
    const ready = !!el && !!text(el).trim();
    if (shown !== ready) {
      shown = ready;
      window.webkit.messageHandlers.review.postMessage({ready});
    }
  }
  // The native button stays above the keyboard, outside the image tools and
  // Draft.js. The draft leaves the editor only on a native button tap.
  window.classicReview = {take() {
    const el = editor();
    if (!el) return null;
    const original = text(el);
    if (!original.trim()) return null;
    const id = crypto.randomUUID();
    pending = {el,original,id,path:location.pathname};
    return {id,original};
  }, async apply(id,value) {
    if (!pending || pending.id !== id || pending.path !== location.pathname) return false;
    const {el,original} = pending;
    const valid = node => node.isConnected && !blocked() && node.matches(editorSelector) &&
      (node.closest(scope) || node.querySelector(scope)) && !node.closest('[hidden],[aria-hidden=true]');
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
  function schedule() {
    if (!scheduled) scheduled=setTimeout(()=>{scheduled=null;refresh();},100);
  }
  new MutationObserver(records=>{
    if (lastEditor || shown || records.some(r=>r.type!=='characterData' ||
        r.target.parentElement?.closest(scope))) schedule();
  }).observe(document.documentElement,{childList:true,characterData:true,subtree:true,
    attributes:true,attributeFilter:['data-testid','contenteditable','aria-hidden','hidden']});
  for (const type of ['input','focusin','focusout','scroll','visibilitychange']) document.addEventListener(type,schedule,true);
  for (const type of ['pageshow','popstate','resize']) window.addEventListener(type,schedule);
  refresh();
})();
"""#
}

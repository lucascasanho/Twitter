enum ComposerScript {
    static let source = #"""
(() => {
  if (location.protocol !== 'https:' || location.port ||
      !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname) || window.classicReview) return;
  const blocked = () => /^\/(?:i\/flow|i\/chat|i\/grok|messages|login|signup|account|settings)(?:\/|$)/.test(location.pathname);
  const scope = '[data-testid^="tweetTextarea_"]';
  const editorSelector = '[contenteditable="true"],[contenteditable="plaintext-only"],textarea';
  const dialogSelector = '[role="dialog"],[aria-modal="true"]';
  const toolBar = '[role="toolbar"],[data-testid="toolBar"]';
  const controlSelector = 'button,[role="button"],[role="menuitem"]';
  const unavailable = '[hidden],[aria-hidden="true"],[inert]';
  const excluded = 'article,form[action*="login"],[data-testid="DMComposer"]';
  const marker = /^tweetTextarea_\d+(?:RichTextInputContainer)?$/;
  const publishButton = '[data-testid="tweetButton"],[data-testid="tweetButtonInline"]';
  const semanticEditor = 'textarea,[role="textbox"][contenteditable="true"],[role="textbox"][contenteditable="plaintext-only"]';
  let pending, lastEditor, shown = false, undo;
  const edits=new WeakMap();
  const text = el => el.matches('textarea') ? el.value : el.innerText;
  function composerField(el) {
    if (!el || !el.isConnected || blocked() || el.disabled || el.readOnly ||
        el.closest(unavailable + ',[data-testid="DMComposer"],article [data-testid="tweetText"],form[action*="login"]')) return false;
    if ([el.closest(scope), ...el.querySelectorAll(scope)].some(node => node && marker.test(node.dataset.testid))) return true;
    if (!el.matches(semanticEditor) || el.closest(excluded)) return false;
    const container = el.closest(dialogSelector) || el.closest('[data-testid="primaryColumn"],main');
    return !!container && [...container.querySelectorAll(publishButton)].some(button =>
      !button.closest(excluded + ',' + unavailable) && button.closest(dialogSelector) === el.closest(dialogSelector));
  }
  function editor() {
    if (blocked()) return null;
    const candidates = new Set();
    for (const el of document.querySelectorAll(editorSelector)) {
      if (!composerField(el)) continue;
      const rect = el.getBoundingClientRect();
      if (!rect.width || !rect.height || getComputedStyle(el).visibility==='hidden') continue;
      // A keyboard or overflow sheet may obscure a focused field without removing it.
      if((rect.bottom<=0 || rect.top>=innerHeight) && el!==document.activeElement && lastEditor!==el) continue;
      candidates.add(el);
    }
    for (const el of candidates) {
      if (el === document.activeElement || el.contains(document.activeElement)) return lastEditor = el;
    }
    const dialogs = [...candidates].filter(el=>el.closest(dialogSelector));
    const choices = dialogs.length ? dialogs : [...candidates];
    const chosen=choices.includes(lastEditor) ? lastEditor : choices.length === 1 ? choices[0] : null;
    if(chosen) lastEditor=chosen;
    return chosen;
  }
  function actionSheet(button) {
    const menu=button.closest('[role=menu]');
    if(menu) return menu;
    // A compact action sheet may use dialog semantics. A full composer or
    // an image prompt with an editor is never an overflow menu.
    const dialog=button.closest(dialogSelector);
    if(!dialog || dialog.querySelector(scope+',input,textarea,[contenteditable],form')) return null;
    const controls=[...dialog.querySelectorAll(controlSelector)];
    return controls.some(b=>/^(?:cancelar|cancel)$/i.test(label(b))) ? dialog : null;
  }
  function available(button) {
    return !button.closest(excluded + ',' + unavailable) &&
      !button.matches(':disabled,[aria-disabled="true"]') &&
      getComputedStyle(button).visibility === 'visible' &&
      [...button.getClientRects()].some(rect => rect.width > 0 && rect.height > 0 &&
        rect.bottom > 0 && rect.top < innerHeight && rect.right > 0 && rect.left < innerWidth);
  }
  function refresh(force = false) {
    const el = editor();
    if (lastEditor && !lastEditor.isConnected) lastEditor = null;
    const draft = el ? text(el) : '';
    const ready = !!draft.trim() && draft.length <= 50000;
    if (ready) {
      const dialog = el.closest(dialogSelector);
      const controls = [...document.querySelectorAll(controlSelector)];
      const original = controls.find(button => button !== improve && reviewLabel.test(label(button)) &&
        available(button) && (actionSheet(button) ||
          (button.closest(toolBar) && button.closest(dialogSelector) === dialog)));
      if (original) {
        improve.remove();
      } else {
        const menuImage = controls.find(button => imageLabel.test(label(button)) &&
          available(button) && actionSheet(button));
        if (menuImage) {
          if (improve.previousElementSibling !== menuImage) menuImage.after(improve);
        } else {
          improve.remove();
        }
      }
    } else {
      improve.remove();
    }
    if (force || shown !== ready) {
      shown = ready;
      window.webkit?.messageHandlers?.review?.postMessage({ready});
    }
  }
  const label=button=>(button.getAttribute('aria-label') || button.title || button.innerText || '').trim();
  const reviewLabel = /^(?:melhor(?:e|ar) (?:seu )?(?:post|tweet) com (?:o )?grok|(?:improve|enhance) (?:your )?(?:post|tweet) with grok)$/i;
  const imageLabel = /^(?:gerar imagem(?: com (?:o )?grok)?|generate (?:an )?image(?: with grok)?|create image|criar imagem)$/i;
  const improve=document.createElement('button');
  improve.type='button';
  improve.dataset.classicImprove='';
  improve.setAttribute('role','menuitem');
  improve.textContent='Melhore seu tweet com o Grok';
  improve.style.cssText='box-sizing:border-box;display:block;width:100%;min-height:44px;border:0;text-align:start;color:inherit;background:transparent;font:inherit;padding:12px 16px';
  improve.addEventListener('click',e=>{
    if(!e.isTrusted || !editor())return;
    e.preventDefault();e.stopPropagation();
    window.webkit?.messageHandlers?.review?.postMessage({ready:true,capture:true});
  });
  window.classicReview = {refresh() { refresh(true); }, resumeEditor() {
    const el=editor();
    if(!el || (!el.closest('[role=dialog],[aria-modal=true]') &&
       !/^\/compose\/(?:post|tweet)\/?$/.test(location.pathname) &&
       document.activeElement!==el && !text(el).trim())) return false;
    el.focus({preventScroll:true});
    return true;
  }, take() {
    const el = editor();
    if (!el) return null;
    const original = text(el);
    if (!original.trim() || original.length > 50000) return null;
    const id = crypto.randomUUID();
    const sel=getSelection();
    let caret=el.matches('textarea') ? el.selectionStart : original.length;
    if(sel?.rangeCount && sel.isCollapsed && el.contains(sel.focusNode)) {
      const prefix=document.createRange();
      prefix.selectNodeContents(el);
      prefix.setEnd(sel.focusNode,sel.focusOffset);
      caret=prefix.toString().length;
    }
    pending = {el,original,id,path:location.pathname,caret,revision:edits.get(el)};
    return {id,original};
  }, async undo() {
    if (!undo || undo.path!==location.pathname || editor()!==undo.el || text(undo.el)!==undo.original) return false;
    pending=undo;
    return await window.classicReview.apply(undo.id,undo.restore);
  }, async apply(id,value) {
    if (!pending || pending.id !== id || pending.path !== location.pathname) return false;
    const {el,original,restore,caret,revision} = pending;
    if (!composerField(el) || editor()!==el || edits.get(el)!==revision || text(el) !== original || !value.trim()) return false;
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
      if (!composerField(el) || edits.get(el)!==revision || text(el) !== original || !el.contains(selection.anchorNode) || !el.contains(selection.focusNode)) return false;
      const data = new DataTransfer();
      data.setData('text/plain',value);
      const paste = new ClipboardEvent('paste',{clipboardData:data,bubbles:true,cancelable:true});
      if (el.dispatchEvent(paste) && text(el) === original) document.execCommand('insertText',false,value);
    }
    await new Promise(resolve=>setTimeout(resolve,200));
    if (!composerField(el) || text(el).replace(/\u00a0/g,' ') !== value.replace(/\u00a0/g,' ')) return false;
    const offset=Math.max(0, Math.min(value.length,caret===original.length?value.length:caret));
    if(el.matches('textarea')) el.setSelectionRange(offset,offset);
    else if(el.textContent===value) {
      const walk=document.createTreeWalker(el,NodeFilter.SHOW_TEXT);
      let at=offset,node;
      while((node=walk.nextNode())) {
        if(at<=node.length) { getSelection().collapse(node,at);break; }
        at-=node.length;
      }
    }
    undo=restore ? null : {el,id,original:text(el),restore:original,path:location.pathname,caret,revision:edits.get(el)};
    pending=null;
    return true;
  }, cancel(id) { if (pending?.id === id) pending = null; }};
  document.addEventListener('input',e=>{
    const el=e.target.closest?.(editorSelector);
    if(composerField(el)) edits.set(el,(edits.get(el)||0)+1);
  },true);
  let scheduled;
  function schedule() {
    if (!scheduled) scheduled=setTimeout(()=>{scheduled=null;refresh();},100);
  }
  new MutationObserver(records=>{
    if (records.every(record => record.type === 'attributes' && ['style','class'].includes(record.attributeName)) && !lastEditor) return;
    if (lastEditor || shown || records.some(r=>r.type!=='characterData' ||
        r.target.parentElement?.closest(scope))) schedule();
  }).observe(document.documentElement,{childList:true,characterData:true,subtree:true,
    attributes:true,attributeFilter:['data-testid','contenteditable','aria-hidden','hidden','inert','role','aria-label','aria-disabled','disabled','style','class']});
  for (const type of ['input','focusin','focusout','scroll','visibilitychange']) document.addEventListener(type,schedule,true);
  for (const type of ['pageshow','popstate','resize']) window.addEventListener(type,schedule);
  window.visualViewport?.addEventListener('resize',schedule);
  refresh(true);
})();
"""#
}

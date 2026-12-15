enum ComposerScript {
    static let source = #"""
(() => {
  if (location.protocol !== 'https:' || location.port ||
      !['x.com','twitter.com','www.x.com','www.twitter.com'].includes(location.hostname) || window.classicReview) return;
  const blocked = () => /^\/(?:i\/flow|i\/chat|i\/grok|messages|login|signup|account|settings)(?:\/|$)/.test(location.pathname);
  const scope = '[data-testid^="tweetTextarea_"]';
  const editorSelector = '[contenteditable="true"],[contenteditable="plaintext-only"],textarea';
  let pending, lastEditor, shown = false, undo, imageButton, imageEditor, integrated=false;
  const edits=new WeakMap();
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
      if (!rect.width || !rect.height || getComputedStyle(el).visibility==='hidden') continue;
      // A keyboard or overflow sheet may obscure a focused field without removing it.
      if((rect.bottom<=0 || rect.top>=innerHeight) && el!==document.activeElement && lastEditor!==el) continue;
      candidates.add(el);
    }
    for (const el of candidates) {
      if (el === document.activeElement || el.contains(document.activeElement)) return lastEditor = el;
    }
    const dialogs = [...candidates].filter(el=>el.closest('[role="dialog"],[aria-modal="true"]'));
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
    const dialog=button.closest('[role=dialog],[aria-modal=true]');
    if(!dialog || dialog.querySelector(scope+',input,textarea,[contenteditable],form')) return null;
    const controls=[...dialog.querySelectorAll('button,[role=button],[role=menuitem]')];
    return controls.some(b=>/^(?:cancelar|cancel)$/i.test(label(b))) ? dialog : null;
  }
  function refresh() {
    const el = editor();
    if (lastEditor && !lastEditor.isConnected) lastEditor = null;
    const ready = !!el && !!text(el).trim();
    const tools=el && [...document.querySelectorAll('button,[role=button],[role=menuitem]')].filter(b=>
      !b.closest('article,form[action*="login"],[hidden],[aria-hidden=true],[data-testid="DMComposer"]') &&
      !b.hasAttribute('data-classic-improve') && b.getClientRects().length);
    const original=tools?.find(b=>/^(?:melhor(?:e|ar) (?:seu )?(?:post|tweet) com (?:o )?grok|(?:improve|enhance) (?:your )?(?:post|tweet) with grok)$/i.test(label(b)) &&
        !b.matches(':disabled,[aria-disabled=true]') && (b.closest('[role=toolbar],[data-testid=toolBar]') || actionSheet(b)));
    const menuImage=tools?.find(b=>imageControl(b) && actionSheet(b));
    const inToolbar=tools?.some(b=>!b.closest('[role=menu]') && b.getAttribute('aria-haspopup')!=='menu' && imageControl(b) &&
      b.closest('[role=dialog]')===el.closest('[role=dialog]'));
    const add=ready && !original && menuImage;
    if(add && improve.previousElementSibling!==menuImage) menuImage.after(improve);
    if(!add && improve.isConnected) improve.remove();
    const hasTool=!!(original || add || inToolbar);
    if (shown !== ready || hasTool!==integrated) {
      shown = ready;
      integrated=hasTool;
      window.webkit?.messageHandlers?.review?.postMessage(hasTool?{ready,integrated:true}:{ready});
    }
  }
  const label=button=>(button.getAttribute('aria-label') || button.title || button.innerText || '').trim();
  const improve=document.createElement('button');
  improve.type='button';
  improve.dataset.classicImprove='';
  improve.setAttribute('role','menuitem');
  improve.textContent='Melhore seu tweet com o Grok';
  improve.style.cssText='box-sizing:border-box;display:block;width:100%;min-height:44px;border:0;text-align:start;color:inherit;background:transparent;font:inherit;padding:12px 16px';
  improve.addEventListener('click',e=>{
    if(!e.isTrusted || !editor())return;
    e.preventDefault();e.stopPropagation();
    window.webkit?.messageHandlers?.review?.postMessage({ready:true,integrated:true,capture:true});
  });
  function imageControl(button) {
    if (!button?.isConnected || blocked() ||
        button.closest('article,[data-testid="DMComposer"],[hidden]') || button.disabled ||
        button.matches('[aria-disabled=true],[data-testid=tweetButton],[data-testid=tweetButtonInline]')) return false;
    const label=(button.getAttribute('aria-label') || button.title || button.innerText || '').trim();
    const known=/^(?:grok|gerar imagem(?: com (?:o )?grok)?|generate (?:an )?image(?: with grok)?|create image|criar imagem)$/i.test(label) ||
      /^(?:grokButton|grokImageButton|grokImgGen|grokImageGeneration|generateImageButton)$/i.test(button.dataset.testid);
    return known && !!(button.closest('[data-testid="toolBar"],[role="toolbar"]') || actionSheet(button));
  }
  document.addEventListener('click',event=>{
    if (!event.isTrusted || !window.webkit?.messageHandlers?.review) return;
    const button=event.target.closest?.('button,[role=button],[role=menuitem]');
    if (!imageControl(button) || actionSheet(button) || button.getAttribute('aria-haspopup')==='menu') return;
    const field=editor();
    if (!field || field.closest('[role=dialog]')!==button.closest('[role=dialog]')) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    imageButton=button;
    imageEditor=field;
    window.webkit.messageHandlers.review.postMessage({menu:true,integrated:true,ready:!!text(field).trim()});
  },true);
  window.classicReview = {resumeEditor() {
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
    if (!original.trim()) return null;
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
  }, image() {
    if(editor()!==imageEditor) return false;
    const button=imageControl(imageButton)?imageButton:[...document.querySelectorAll('button,[role=button]')].find(b=>
        imageControl(b) && b.closest('[role=dialog]')===imageEditor?.closest('[role=dialog]'));
    imageButton=imageEditor=null;
    if (!imageControl(button)) return false;
    button.click();
    return true;
  }, async undo() {
    if (!undo || undo.path!==location.pathname || editor()!==undo.el || text(undo.el)!==undo.original) return false;
    pending=undo;
    return await window.classicReview.apply(undo.id,undo.restore);
  }, async apply(id,value) {
    if (!pending || pending.id !== id || pending.path !== location.pathname) return false;
    const {el,original,restore,caret,revision} = pending;
    const valid = node => node.isConnected && !blocked() && node.matches(editorSelector) &&
      (node.closest(scope) || node.querySelector(scope)) && !node.closest('[hidden],[aria-hidden=true]');
    if (!valid(el) || editor()!==el || edits.get(el)!==revision || text(el) !== original || !value.trim()) return false;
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
      if (!valid(el) || edits.get(el)!==revision || text(el) !== original || !el.contains(selection.anchorNode) || !el.contains(selection.focusNode)) return false;
      const data = new DataTransfer();
      data.setData('text/plain',value);
      const paste = new ClipboardEvent('paste',{clipboardData:data,bubbles:true,cancelable:true});
      if (el.dispatchEvent(paste) && text(el) === original) document.execCommand('insertText',false,value);
    }
    await new Promise(resolve=>setTimeout(resolve,200));
    if (!valid(el) || text(el).replace(/\u00a0/g,' ') !== value.replace(/\u00a0/g,' ')) return false;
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
    if(el?.closest(scope)) edits.set(el,(edits.get(el)||0)+1);
  },true);
  let scheduled;
  function schedule() {
    if (!scheduled) scheduled=setTimeout(()=>{scheduled=null;refresh();},100);
  }
  new MutationObserver(records=>{
    if (lastEditor || shown || records.some(r=>r.type!=='characterData' ||
        r.target.parentElement?.closest(scope))) schedule();
  }).observe(document.documentElement,{childList:true,characterData:true,subtree:true,
    attributes:true,attributeFilter:['data-testid','contenteditable','aria-hidden','hidden','role','aria-label','aria-disabled','disabled','aria-haspopup']});
  for (const type of ['input','focusin','focusout','scroll','visibilitychange']) document.addEventListener(type,schedule,true);
  for (const type of ['pageshow','popstate','resize']) window.addEventListener(type,schedule);
  window.visualViewport?.addEventListener('resize',schedule);
  refresh();
})();
"""#
}

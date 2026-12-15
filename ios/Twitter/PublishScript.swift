// No network calls or submit actions. The final tap belongs to the site.
enum PublishScript {
    static let source = #"""
(() => {
  'use strict';
  if(location.origin!=='https://x.com' || window.classicPublish) return;
  const compose=()=>/^\/compose\/(?:post|tweet)\/?$/.test(location.pathname);
  const report=state=>window.webkit?.messageHandlers?.publish?.postMessage({state});
  let attempted=false, settled=false, transferring=false, filled=false, timer, lastToast, lastStatus;
  const read=el=>el.matches('textarea')?el.value:el.innerText;
  function field(){
    if(!compose() || document.querySelector('[data-testid=DMComposer],form[action*="login"]')) return null;
    const fields=new Set();
    for(const box of document.querySelectorAll('[data-testid^=tweetTextarea_]')) {
      if(!/^tweetTextarea_\d+$/.test(box.dataset.testid)) continue;
      const selector='textarea,[contenteditable=true]';
      const el=box.closest(selector)||box.querySelector(selector);
      if(el && !el.disabled && !el.readOnly && !el.closest('[hidden],[aria-hidden=true],article') && el.getClientRects().length) fields.add(el);
    }
    return fields.size===1 ? [...fields][0] : null;
  }
  const clean=value=>value.replace(/\u00a0/g,' ').replace(/\r\n/g,'\n');
  window.classicPublish={async insert(value,bytes,mime){
    const el=field();
    if(!el || attempted || transferring || filled || read(el).trim() || !navigator.onLine) return 'blocked';
    const dialog=el.closest('[role=dialog],main') || document;
    if(dialog.querySelector('[data-testid=attachments],[data-testid=pollForm],[data-testid=quoteTweet]')) return 'blocked';
    transferring=true;
    try {
      if(value) {
        el.focus();
        if(el.matches('textarea')){
          Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype,'value').set.call(el,value);
          el.dispatchEvent(new Event('input',{bubbles:true}));
        } else {
          const data=new DataTransfer();
          data.setData('text/plain',value);
          if(el.dispatchEvent(new ClipboardEvent('paste',{clipboardData:data,bubbles:true,cancelable:true})) && !read(el).trim())
            document.execCommand('insertText',false,value);
        }
        await new Promise(resolve=>setTimeout(resolve,220));
        if(el!==field() || clean(read(el))!==clean(value) || attempted) return 'check';
      }
      filled=true;
      if(bytes) {
        const inputs=dialog.querySelectorAll('input[type=file][accept*="image"],input[type=file][accept*="video"]');
        if(inputs.length!==1 || inputs[0].files.length || inputs[0].disabled || !navigator.onLine) return 'media';
        const ext={'image/jpeg':'jpg','image/png':'png','image/gif':'gif','image/heic':'heic','image/webp':'webp','video/mp4':'mp4','video/quicktime':'mov'}[mime];
        if(!ext || bytes.length>11200000) return 'media';
        const file=new File([Uint8Array.from(atob(bytes),c=>c.charCodeAt(0))],'tweet.'+ext,{type:mime});
        const transfer=new DataTransfer();
        transfer.items.add(file);
        inputs[0].files=transfer.files;
        inputs[0].dispatchEvent(new Event('change',{bubbles:true}));
        return 'verifyMedia';
      }
      return 'inserted';
    } finally { transferring=false; }
  }};
  const toast=()=>document.querySelector('[data-testid=toast]:not(article *):not([hidden])');
  const publication=()=>[...(toast()?.querySelectorAll('a[href]')||[])].find(a=>
    a.origin===location.origin && /^\/\w{1,15}\/status\/\d+(?:\/)?$/.test(a.pathname))?.pathname;
  document.addEventListener('click',e=>{
    if(!e.isTrusted || !compose() || !e.target.closest?.('[data-testid=tweetButton],[data-testid=tweetButtonInline]') ||
       e.target.closest('button:disabled,[aria-disabled=true]')) return;
    if(settled || attempted || transferring || !navigator.onLine) {
      e.preventDefault(); e.stopImmediatePropagation();
      report(attempted?'uncertain':transferring?'wait':'offline');
      return;
    }
    attempted=true;
    lastToast=toast()?.innerText?.trim();
    lastStatus=publication();
    report('sending');
    timer=setTimeout(()=>{ if(attempted) report('uncertain'); },25000);
  },true);
  new MutationObserver(()=>{
    if(!attempted || settled) return;
    const msg=toast()?.innerText?.trim();
    if(!msg || (msg===lastToast && publication()===lastStatus)) return;
    if(/^(?:your (?:tweet|post) was sent|seu (?:tweet|post) foi enviado|sua publicação foi enviada)[.!]?(?:\s+(?:view|ver))?$/i.test(msg)) {
      // Only finish on a new official success notification with a status permalink.
      if(!publication() || publication()===lastStatus) return;
      clearTimeout(timer); settled=true; report('sent');
    } else if(/rate limit|limite de solicitações|too many requests|tente novamente mais tarde/i.test(msg)) {
      clearTimeout(timer); settled=true; report('limit');
    } else if(/failed|não foi possível|erro|something went wrong/i.test(msg)) {
      clearTimeout(timer); settled=true; report('uncertain');
    }
  }).observe(document,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['href']});
  window.addEventListener('offline',()=>report(attempted?'uncertain':'offline'));
})();
"""#
}

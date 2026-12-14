enum GrokScript {
    // Runs in a separate client world on the visible, official text chat.
    // Never submit from a conversation, an image tool, a login or an unknown form.
    static let source = #"""
    if (!['https://grok.com','https://x.com'].includes(location.origin)) return 'wait';
    const x = location.hostname === 'x.com';
    const root = x ? '/i/grok' : '';
    const path = location.pathname.replace(/\/$/,'');
    const visible = el => el.getClientRects().length && !el.closest('[hidden],[aria-hidden=true]') &&
      getComputedStyle(el).visibility !== 'hidden';
    const begin = tag+'INICIO', end = tag+'FIM';
    if (phase === 'reply') {
      if (path !== root && !(x ? path.startsWith('/i/grok/') : path.startsWith('/c/'))) return 'wait';
      // Only return an answer bounded by the unique markers for this request.
      const nodes = document.querySelectorAll('main [dir=auto],main p,main .markdown,main .response-content-markdown,[data-message-author-role=assistant],main [data-testid*="answer" i],main [class*="prose"],main [class*="markdown"]');
      for (const el of Array.from(nodes).reverse()) {
        if (!visible(el) || el.closest('form,[contenteditable],textarea,[data-message-author-role=user]')) continue;
        const text = el.innerText.trim();
        if (!text.startsWith(begin)) continue;
        let block = el;
        for (let i=0;i<5 && block && block.tagName!=='MAIN';i++,block=block.parentElement) {
          const value = block.innerText.trim();
          if (!value.startsWith(begin)) break;
          const stop = value.indexOf(end,begin.length);
          if (stop < 0) continue;
          const answer = value.slice(begin.length,stop).trim();
          if (answer && answer.length <= 50000 && !answer.includes(begin)) return 'answer:'+answer;
        }
      }
      return 'wait';
    }
    if (path !== root || location.search || location.hash) return 'wait';
    const tools = 'article,[role=dialog],[data-testid^=tweetTextarea],form[action*="login"],[data-testid*="imagine" i]';
    const inputs = [...document.querySelectorAll('main textarea, main [contenteditable=true], form textarea, form [contenteditable=true]')]
      .filter(el=>visible(el) && !el.disabled && !el.readOnly && !el.closest(tools));
    if (inputs.length !== 1) return 'wait';
    const el = inputs[0];
    const label = node => ['placeholder','aria-label','data-placeholder','title','data-testid']
      .map(a=>node.getAttribute(a)||'').join(' ');
    const image = /imagine|imagem|imagens|image|illustrat|vídeo|video|picture|foto|descreva|describe/i;
    const context = el.closest('form') || el.closest('main') || el.parentElement;
    const active = [...context.querySelectorAll('[aria-pressed=true],[aria-selected=true],[data-state=active]')];
    const hint = label(el)+' '+(el.querySelector('[data-placeholder]')?.dataset.placeholder || '');
    if (image.test(hint) || active.some(node=>visible(node) && image.test(label(node)+' '+node.innerText))) return 'image';
    if (!/ask|pergunt|message|mensagem|grok|chat|prompt|what.+mind|pensando|como posso ajudar/i.test(hint) &&
        !el.matches('.ProseMirror') && !el.closest('[data-testid*="chat" i]')) return 'wait';
    const read = () => (el.matches('textarea') ? el.value : el.innerText).trim();
    if (read() && read() !== request) return 'busy';
    if (!read()) {
      if (phase === 'confirm') return 'sent';
      el.focus();
      if (el.matches('textarea')) {
        Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype,'value').set.call(el,request);
        el.dispatchEvent(new Event('input',{bubbles:true}));
      } else document.execCommand('insertText',false,request);
      return 'filled';
    }
    const senders = [...context.querySelectorAll('button,[role=button]')].filter(b=>{
      if (!visible(b) || b.disabled || b.getAttribute('aria-disabled') === 'true' || b.closest(tools)) return false;
      const name = (label(b)+' '+b.innerText).trim();
      return !image.test(name) && (/(?:^|\s)(?:send|submit|enviar|mandar)(?:\s|$)/i.test(name) ||
        /^(?:sendbutton|grokchatinputsendbutton|grok-send-button)$/i.test(b.dataset.testid||'') ||
        (!name && b.matches('button[type=submit]') && el.closest('form') === b.form && b.form));
    });
    if (phase !== 'confirm' || senders.length !== 1) return 'filled';
    if (window.sentReviewTag === tag) return 'sent';
    window.sentReviewTag = tag;
    senders[0].click();
    return 'sent';
    """#
}

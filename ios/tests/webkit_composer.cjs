// Real WebKit editing and focus, no Grok response and no publication.
const {webkit}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs');
const source=name=>fs.readFileSync('ios/Twitter/'+name+'.swift','utf8').split('#"""')[1].split('"""#')[0];
(async()=>{
  const browser=await webkit.launch();
  try {
    for(const theme of ['light','dark']) {
      const page=await browser.newPage({viewport:{width:360,height:780},hasTouch:true,isMobile:true,colorScheme:theme});
      const errors=[],requests=[];
      page.on('pageerror',e=>errors.push(e.message));
      page.setDefaultTimeout(4000);
      await page.route('**/*',route=>{
        requests.push(route.request().url());
        return route.fulfill({contentType:'text/html',body:'<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width">'+
          '<main><textarea data-testid="tweetTextarea_0">Não tocar</textarea>'+
          '<div role="dialog"><textarea data-testid="tweetTextarea_1"></textarea>'+
          '<div data-testid="attachments">GIF</div><div data-testid="quoteTweet">Citação</div><div data-testid="pollForm">Enquete</div>'+
          '<div role="toolbar"><button aria-label="Gerar imagem" id="grok" onclick="window.images++">Grok</button></div>'+
          '<button data-testid="tweetButton" onclick="window.posts++">Tweetar</button></div></main>'});
      });
      await page.goto('https://x.com/compose/post');
      await page.evaluate(()=>{
        window.posts=0;window.calls=[];window.images=0;
        window.webkit={messageHandlers:{review:{postMessage:msg=>calls.push(msg)}}};
        window.attachment=document.querySelector('[data-testid=attachments]');
      });
      await page.addScriptTag({content:source('ComposerScript')});
      assert(await page.evaluate(()=>classicReview.resumeEditor()));
      await page.locator('#grok').tap();
      assert.equal(await page.evaluate(()=>calls.at(-1).ready),false);
      const field=page.locator('[data-testid=tweetTextarea_1]');
      await field.fill('Olá');
      await page.waitForFunction(()=>calls.at(-1).ready===true);
      assert.deepEqual(await page.evaluate(()=>calls.at(-1)),{ready:true},'Image alone must not hide the app review');
      assert.equal(await page.evaluate(()=>images),1,'The original image action must receive the tap');
      await page.evaluate(()=>{
        document.querySelector('[role=toolbar]').innerHTML='<button aria-label="Mais">…</button>';
        document.body.insertAdjacentHTML('beforeend','<div role="menu"><button role="menuitem" onclick="window.images++">Gerar imagem</button></div>');
      });
      const action=page.locator('[data-classic-improve]');
      await action.waitFor();
      await page.locator('[role=menuitem]').first().tap();
      assert.equal(await page.evaluate(()=>images),2);
      await page.evaluate(()=>{const m=document.querySelector('[role=menu]');m.innerHTML='<button role="menuitem">Gerar imagem</button>'});
      await action.tap();
      assert.equal(await page.evaluate(()=>calls.at(-1).capture),true);
      const original='Texto 👋 @ana '+ 'conteúdo '.repeat(80)+'#teste';
      await field.fill(original);
      await field.evaluate(e=>e.setSelectionRange(4,4));
      await page.setViewportSize({width:360,height:340});
      const taken=await page.evaluate(()=>classicReview.take());
      assert.equal(taken.original,original);
      // A manual edit is used to exercise the editor, never a fake service reply.
      assert(await page.evaluate(({id,original})=>classicReview.apply(id,original+'!'),taken));
      assert.equal(await field.evaluate(e=>e.selectionStart),4);
      assert(await page.evaluate(()=>classicReview.undo()));
      assert.equal(await field.inputValue(),original);
      const pending=await page.evaluate(()=>classicReview.take());
      await field.fill('outra versão');await field.fill(original);
      assert.equal(await page.evaluate(id=>classicReview.apply(id,'Não aplicar'),pending.id),false);
      assert.equal(await page.locator('[data-testid=tweetTextarea_0]').inputValue(),'Não tocar');
      assert(await page.evaluate(()=>attachment.isConnected && posts===0));
      assert.equal(await page.locator('[data-testid=pollForm],[data-testid=quoteTweet]').count(),2);
      await page.evaluate(()=>document.querySelector('[role=menu]').insertAdjacentHTML('beforeend','<button role="menuitem">Melhore seu post com o Grok</button>'));
      await action.waitFor({state:'detached'});
      await page.evaluate(()=>{
        const sheet=document.querySelector('[role=menu]');
        sheet.setAttribute('role','dialog');
        sheet.innerHTML='<button>Gerar imagem</button><button id="cancel">Cancelar</button>';
      });
      await action.waitFor();
      assert.equal(await action.evaluate(b=>b.nextElementSibling.id),'cancel');
      await action.tap();
      assert.equal(await page.evaluate(()=>calls.at(-1).capture),true);
      await page.evaluate(()=>{
        document.getElementById('cancel').parentElement.style.visibility = 'hidden';
      });
      await page.waitForFunction(()=>calls.at(-1).ready && !calls.at(-1).integrated);
      await page.evaluate(()=>{
        document.getElementById('cancel').parentElement.remove();
        document.querySelector('[role=toolbar]').remove();
        calls.length = 0;
        classicReview.refresh();
      });
      assert.deepEqual(await page.evaluate(()=>calls.at(-1)),{ready:true});
      await page.evaluate(()=>{
        document.querySelector('[data-testid=tweetTextarea_1]').insertAdjacentHTML('afterend',
          '<div data-testid="tweetTextarea_2RichTextInputContainer"><div role="textbox" contenteditable="true">Resposta @bia 🙂</div></div>');
        document.querySelector('[role=textbox]').focus();
      });
      const rich=await page.evaluate(()=>classicReview.take());
      assert.equal(rich.original,'Resposta @bia 🙂');
      assert(await page.evaluate(({id,original})=>classicReview.apply(id,original+'!'),rich));
      assert.equal(await page.locator('[role=textbox]').innerText(),rich.original+'!');
      assert(await page.evaluate(()=>classicReview.undo()));
      assert.equal(await page.locator('[role=textbox]').innerText(),rich.original);
      assert.equal(await field.inputValue(),original);
      assert(await page.evaluate(()=>attachment.isConnected && posts===0));
      await page.evaluate(()=>{
        const dialog=document.querySelector('[role=dialog]');
        document.querySelector('[data-testid=tweetTextarea_2RichTextInputContainer]').remove();
        dialog.insertAdjacentHTML('beforeend','<div id="newComposer" role="textbox" contenteditable="true">Versão sem identificador</div>');
        document.getElementById('newComposer').focus();
        classicReview.refresh();
      });
      const semantic=await page.evaluate(()=>classicReview.take());
      assert.equal(semantic.original,'Versão sem identificador');
      assert(await page.evaluate(id=>classicReview.apply(id,'Versão revisada'),semantic.id));
      assert.equal(await page.locator('#newComposer').innerText(),'Versão revisada');
      await page.evaluate(()=>{
        document.querySelector('[role=dialog]').remove();
        document.querySelector('[data-testid=tweetTextarea_0]').value='';
        document.querySelector('main').insertAdjacentHTML('beforeend','<div role="textbox" contenteditable="true">Busca ou outro formulário</div>');
        history.pushState({},'','/home');
      });
      assert.equal(await page.evaluate(()=>classicReview.resumeEditor()),false);
      assert.equal(await page.evaluate(()=>classicReview.take()),null);
      assert.deepEqual(requests,['https://x.com/compose/post']);
      assert.deepEqual(errors,[]);
      await page.close();
    }
    console.log('Composer passed: fallback independent of image tools, menu replacement, caret, apply, undo, conflict and attachments');
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

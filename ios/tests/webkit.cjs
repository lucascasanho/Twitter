// Optional integration test. Routes are local fixtures, including the x.com origin.
const {webkit} = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const script = name => fs.readFileSync('ios/Twitter/'+name+'.swift','utf8').split('#"""')[1].split('"""#')[0];
(async()=>{
  const browser = await webkit.launch();
  try {
    const page = await browser.newPage({viewport:{width:390,height:844},isMobile:true,hasTouch:true});
    const errors = [];
    page.on('pageerror',err=>errors.push(err.message));
    await page.route('**/*',route=>{
      const path = new URL(route.request().url()).pathname;
      if (path === '/home') return route.fulfill({contentType:'text/html',body:`
        <!doctype html><html lang="pt-BR"><meta name="viewport" content="width=device-width">
        <style>body{margin:0}article{min-height:90px}#ad{padding:15px;min-height:100px}video{height:120px;width:100%}</style>
        <article id="above">Antes</article>
        <li data-index="4" id="ad"><article><span>Promovido</span></article></li>
        <article id="below">Depois</article>
        <article><a href="/user/status/12"><time>12</time></a>
          <button data-testid="caret" onclick="document.querySelector('aside').setAttribute('role','menu')">Mais</button>
          <div data-testid="videoPlayer" style="position:relative"><video></video></div>
        </article><aside></aside><button id="post">Postar</button>
        </html>`});
      if (path === '/tweet') return route.fulfill({json:{rest_id:"345",mediaDetails:[2,3].map(i=>({
        type:i===3?'animated_gif':'video',videoInfo:{variants:[{url:'https://video.twimg.com/ext_tw_video/'+i+'/vid/1280x720/file.mp4'}]}
      }))}});
      if (path === '/timeline') return route.fulfill({json:{entries:[
        {entryId:'promoted-tweet-77'},
        {entryId:'tweet-12',content:{legacy:{id_str:'12',extended_entities:{media:[
          {type:'video',video_info:{variants:[{url:'https://video.twimg.com/video.mp4'}]}}
        ]}}}}
      ]}});
      return route.abort();
    });
    await page.addInitScript({content:script('PlaybackScript')+'\n'+script('TimelineScript')});
    await page.goto('https://x.com/home');
    const lengths = await page.evaluate(async()=>{
      window.messages = [];
      window.webkit = {messageHandlers:{classic:{postMessage:m=>messages.push(m)}}};
      const json = await (await fetch('/timeline')).json();
      const text = JSON.parse(await (await fetch('/timeline')).text());
      const xhr = await new Promise(resolve=>{
        const x = new XMLHttpRequest();
        x.open('GET','/timeline');
        x.onload = ()=>resolve(JSON.parse(x.responseText));
        x.send();
      });
      return [json,text,xhr].map(x=>x.entries.length);
    });
    assert.deepEqual(lengths,[1,1,1]);
    await page.addScriptTag({content:script('MediaPageScript')+'\n'+script('ClassicPageScript')});
    await page.waitForSelector('#ad[data-classic-ad-hidden]',{state:'attached',timeout:3000});
    const gap = ()=>page.evaluate(()=>document.querySelector('#below').getBoundingClientRect().top -
      document.querySelector('#above').getBoundingClientRect().bottom);
    assert.equal(await gap(),0);
    assert.equal(await page.textContent('#post'),'Tweet');
    await page.locator('[data-testid="caret"]').tap({timeout:3000});
    await page.locator('[data-classic-action="download"]').tap({timeout:3000});
    await page.locator('[data-classic-action="media"]').tap({timeout:3000});
    assert.deepEqual(await page.evaluate(()=>messages.map(x=>x.clips[0].urls[0])),Array(2).fill('https://video.twimg.com/video.mp4'));
    await page.evaluate(async()=>{
      await (await fetch('/tweet')).json();
      document.body.insertAdjacentHTML('beforeend','<article id="stills"><a href="/me/status/345"><time></time></a><div data-testid="videoPlayer" style="height:120px"></div><div data-testid="gifPlayer" style="height:120px"></div></article>');
    });
    await page.locator('#stills [data-classic-action="media"]').nth(1).tap({timeout:3000});
    assert.deepEqual(await page.evaluate(()=>messages.at(-1).clips),[{gif:true,urls:['https://video.twimg.com/ext_tw_video/3/vid/1280x720/file.mp4']}]);
    await page.evaluate(()=>document.querySelector('#ad span').textContent='Item orgânico');
    await page.waitForSelector('#ad:not([data-classic-ad-hidden])',{timeout:3000});
    assert.equal(await gap(),130);
    await page.evaluate(()=>{
      document.body.innerHTML = '<div data-testid="tweetTextarea_0"><div class="DraftEditor-root"><div contenteditable="true">Ola mundo</div></div></div><textarea id="unrelated"></textarea>';
      window.webkit.messageHandlers.review = {postMessage:m=>window.request=m};
    });
    await page.addScriptTag({content:script('ComposerScript')});
    assert.deepEqual(await page.evaluate(()=>window.request),{ready:true});
    await page.evaluate(()=>window.request=window.classicReview.take());
    assert.equal(await page.evaluate(()=>window.request.original),'Ola mundo');
    assert.equal(await page.evaluate(()=>window.classicReview.apply(window.request.id,'Olá, mundo!')),true);
    assert.equal(await page.innerText('[contenteditable]'),'Olá, mundo!');
    assert.equal(await page.evaluate(()=>window.classicReview.apply(window.request.id,'overwrite')),false);
    assert.equal(await page.inputValue('#unrelated'),'');
    assert.equal(await page.evaluate(()=>window.classicReview.undo()),true);
    assert.equal(await page.innerText('[contenteditable]'),'Ola mundo');
    await page.evaluate(()=>{
      document.body.insertAdjacentHTML('beforeend','<div data-testid="toolBar"><button id="image" aria-label="Generate image">Grok</button><img id="attachment"></div>');
      window.images=0;
      document.querySelector('#image').onclick=()=>window.images++;
    });
    await page.locator('#image').tap();
    assert.deepEqual(await page.evaluate(()=>[window.request.menu,window.images]),[true,0]);
    assert.equal(await page.evaluate(()=>window.classicReview.image()),true);
    assert.equal(await page.evaluate(()=>window.images),1);
    await page.evaluate(()=>{
      window.pendingReview=window.classicReview.take();
      document.querySelector('[contenteditable]').innerText='Mudou';
    });
    assert.equal(await page.evaluate(()=>window.classicReview.apply(pendingReview.id,'Substituir')),false);
    assert.equal(await page.locator('#attachment').count(),1);
    await page.evaluate(()=>{
      document.body.innerHTML = '<article><div style="height:160px" data-testid="videoPlayer"><video src="blob:example" poster="https://pbs.twimg.com/ext_tw_video_thumb/987/pu/img/test.jpg"></video></div></article>';
      window.performance.getEntriesByType = ()=>[
        {name:'https://video.twimg.com/ext_tw_video/987/pu/vid/correct.mp4?tag=12'},
        {name:'https://video.twimg.com/ext_tw_video/988/pu/vid/wrong.mp4'}
      ];
    });
    const arrow = page.locator('[data-classic-action="media"]');
    await arrow.tap({timeout:3000});
    assert.equal(await page.evaluate(()=>messages.at(-1).clips[0].urls[0]),'https://video.twimg.com/ext_tw_video/987/pu/vid/correct.mp4?tag=12');
    await page.evaluate(()=>{
      document.body.innerHTML = '<article><div data-testid="gifPlayer" style="height:160px"></div></article>';
    });
    await arrow.tap({timeout:3000});
    await page.evaluate(()=>{
      document.querySelector('[data-testid="gifPlayer"]').innerHTML = '<video src="https://video.twimg.com/tweet_video/late.mp4"></video>';
    });
    await page.waitForFunction(()=>messages.at(-1).clips[0]?.gif === true,null,{timeout:4000});
    assert.equal(await page.evaluate(()=>messages.at(-1).clips[0].urls[0]),'https://video.twimg.com/tweet_video/late.mp4');
    await page.evaluate(()=>{
      history.pushState({},'', '/i/flow/login');
      document.body.innerHTML = '<div data-testid="tweetTextarea_0"><textarea></textarea></div>';
    });
    await page.waitForTimeout(300);
    assert.deepEqual(await page.evaluate(()=>window.request),{ready:false});
    assert.equal(await page.evaluate(()=>window.classicReview.take()),null);
    assert.deepEqual(errors,[]);
    console.log('WebKit '+browser.version()+': fetch, XHR, layout, reuse, menu and touch passed');
  } finally { await browser.close(); }
})().catch(e=>{ console.error(e); process.exitCode=1; });

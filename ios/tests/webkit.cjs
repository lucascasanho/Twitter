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
      if (path === '/timeline') return route.fulfill({json:{entries:[
        {entryId:'promoted-tweet-77'},
        {entryId:'tweet-12',content:{legacy:{id_str:'12',extended_entities:{media:[
          {type:'video',video_info:{variants:[{url:'https://video.twimg.com/video.mp4'}]}}
        ]}}}}
      ]}});
      return route.abort();
    });
    await page.addInitScript({content:script('TimelineScript')});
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
    await page.evaluate(()=>document.querySelector('#ad span').textContent='Item orgânico');
    await page.waitForSelector('#ad:not([data-classic-ad-hidden])',{timeout:3000});
    assert.equal(await gap(),130);
    assert.deepEqual(errors,[]);
    console.log('WebKit '+browser.version()+': fetch, XHR, layout, reuse, menu and touch passed');
  } finally { await browser.close(); }
})().catch(e=>{ console.error(e); process.exitCode=1; });

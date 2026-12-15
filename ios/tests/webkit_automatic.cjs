// No test calls refresh(), consume(), an intercepted timer callback or an insertion API.
// The mock website receives chronological responses without rendering the new entries itself.
const {webkit}=require('playwright');
const assert=require('node:assert/strict'), fs=require('node:fs'),cp=require('node:child_process');
const src=name=>{
  const file='ios/Twitter/'+name+'.swift';
  const text=process.argv[2]?cp.execFileSync('git',['show',process.argv[2]+':'+file],{encoding:'utf8'}):fs.readFileSync(file,'utf8');
  return text.split('#"""')[1].split('"""#')[0];
};
const origin='https://x.com';
const base=Date.now()-60000;
const stamp=i=>new Date(base+i*1000).toISOString();
const row=i=>'<article id="r'+i+'"><a href="/sam/status/'+i+'"><time datetime="'+stamp(i)+'"></time></a><div data-testid="User-Name">Sam</div><div data-testid="tweetText">Row '+i+'</div></article>';
const entry=(i,time)=>({entryId:'tweet-'+i,content:{itemContent:{tweet_results:{result:{
  rest_id:String(i),legacy:{created_at:new Date(time).toISOString(),full_text:'New '+i},
  core:{user_results:{result:{core:{screen_name:'sam',name:'Sam'}}}}
}}}}});
const payload=entries=>({data:{home:{home_timeline_urt:{instructions:[{entries}]}}}});
(async()=>{
  const browser=await webkit.launch();
  const errors=[];
  try {
    const page=await browser.newPage({viewport:{width:390,height:780},isMobile:true,hasTouch:true});
    page.setDefaultTimeout(4500);
    page.on('pageerror',err=>errors.push(err.message));
    const html='<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width">'+
      '<style>body{margin:0} article{height:192px}header{background:white;height:48px;position:sticky;top:0}</style>'+
      '<header role="banner"><div data-testid="TopNavBar"><div role="button"><span data-testid="UserAvatar-Container-alpha">Perfil</span></div></div></header>'+
      '<main><nav role="tablist"><a role="tab">Para você</a><a role="tab" aria-haspopup="menu" aria-selected="true" onclick="window.menu=true">Seguindo</a></nav>'+
      Array.from({length:12},(_,i)=>row(12-i)).join('')+'</main>';
    let data=payload([]), requested=0, sampleCount=0;
    await page.route('**/*',route=>{
      const url=new URL(route.request().url());
      if(url.origin!==origin) return route.abort();
      if(url.pathname==='/home') return route.fulfill({contentType:'text/html',body:html});
      if(url.pathname==='/fixture/HomeLatestTimeline'){ requested++;return route.fulfill({json:data}); }
      return route.abort();
    });
    await page.addInitScript({content:src('HeaderScript')+'\n'+src('TimelineScript')});
    await page.goto(origin+'/home');
    await page.exposeFunction('sampleHome',()=>{sampleCount++;return false;});
    await page.evaluate(()=>{
      window.webkit={messageHandlers:{reading:{postMessage:async msg=>{
        if(msg.action==='received') return window.__classicTimeline.batch();
        if(msg.action==='sample') return sampleHome();
        return false;
      }}}};
      window.exchange=()=>fetch('/fixture/HomeLatestTimeline').then(r=>r.json());
    });
    await page.addScriptTag({content:['ClassicPageScript','BatchScript','ReadingScript','NavigationScript'].map(src).join('\n')});
    await page.waitForFunction(()=>document.documentElement.dataset.classicFeed==='following');
    await page.waitForTimeout(240);
    const position=()=>page.evaluate(()=>document.querySelector('#r10').getBoundingClientRect().top);
    const ids=()=>page.evaluate(()=>Array.from(document.querySelectorAll('main [data-classic-id]'),x=>Number(x.dataset.classicId)));
    await page.evaluate(()=>{dispatchEvent(new Event('touchmove'));scrollBy(0,document.querySelector('#r10').getBoundingClientRect().top+26);});
    await page.waitForTimeout(500);
    assert.equal(await position(),-26);
    const original=await page.locator('#r10').elementHandle();
    let latest=12;
    for(const count of [3,1,10,50,100]){
      const published=Date.now();
      const entries=Array.from({length:count},(_,i)=>entry(latest+1+i,published));
      data=payload([entries.at(-1),...entries.reverse(),{entryId:'promoted-tweet-183'},entry(12,base+12000)]);
      latest+=count;
      await page.evaluate(()=>window.exchange());
      await page.waitForFunction(id=>document.querySelector('[data-classic-extra][data-classic-id="'+id+'"]'),latest);
      const latency=Date.now()-published;
      const actual=await ids();
      assert.deepEqual(actual,Array.from({length:latest},(_,i)=>latest-i));
      assert.equal(await position(),-26);
      assert(await original.evaluate(el=>el.isConnected && el===document.getElementById('r10')));
      if(count===3) assert.deepEqual(actual.slice(0,6).reverse(),[10,11,12,13,14,15]);
      await page.locator('#classic-reading button').last().tap();
      assert.equal(await position(),-26);
      assert.equal(await page.locator('[data-classic-head=away]').count(),1);
      console.log('Fixture',count,'published to mounted',latency,'ms. C = 10 at',await position());
    }
    await page.evaluate(()=>window.exchange());
    await page.waitForTimeout(300);
    assert.equal((await ids()).length,latest);
    assert.equal(await page.locator('#classic-reading').count(),0);
    const pub=Date.now();
    data=payload([entry(latest+3,pub)]);
    await page.evaluate(()=>window.exchange());
    await page.waitForSelector('#classic-reading');
    await page.waitForFunction(()=>document.body.innerText.includes('Carregar tweets intermediários'));
    data=payload([entry(latest+1,pub),entry(latest+2,pub),entry(latest,pub-5)]);
    await page.evaluate(()=>window.exchange());
    await page.waitForFunction(()=>!document.body.innerText.includes('Carregar tweets intermediários'));
    assert.deepEqual((await ids()).slice(0,4),[latest+3,latest+2,latest+1,latest]);
    await page.evaluate(markup=>document.querySelector('main').insertAdjacentHTML('beforeend',markup),row(0));
    await page.waitForFunction(()=>document.getElementById('r0').dataset.classicId==='0');
    for(const path of ['/sam','/notifications']){
      await page.evaluate(p=>{history.pushState({},'',p);document.querySelector('main').hidden=true;document.querySelector('header').append(' ');},path);
      await page.waitForTimeout(260);
      await page.evaluate(()=>{history.back()});
      await page.waitForURL('**/home');
      await page.evaluate(()=>{document.querySelector('main').hidden=false;document.querySelector('header').append(' ');});
      await page.waitForTimeout(350);
      assert.equal(await position(),-26);
    }
    await page.evaluate(()=>{window.dispatchEvent(new Event('pagehide'));window.dispatchEvent(new Event('pageshow'));});
    assert.equal(await position(),-26);
    assert.equal(await page.evaluate(()=>!!window.menu),false);
    assert.equal(await page.getByText(/ordem não confirmada/).count(),0);
    assert.equal(requested,8);
    assert.deepEqual(errors,[]);
    console.log('Automatic responses, gap, pagination, return, deduplication and anchored reads passed. Auxiliary requests:',sampleCount);
  } finally { await browser.close(); }
})().catch(error=>{console.error(error);process.exitCode=1;});


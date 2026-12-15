// All traffic is fulfilled locally. Simulate the site's virtual list and the native reply bridge.
const {webkit}=require('playwright');
const fs=require('node:fs');
const assert=require('node:assert/strict');
const script=name=>fs.readFileSync('ios/Twitter/'+name+'.swift','utf8').split('#"""')[1].split('"""#')[0];
(async()=>{
  const browser=await webkit.launch();
  try {
    const page=await browser.newPage({viewport:{width:390,height:844},isMobile:true,hasTouch:true});
    const errors=[];
    const stored=new Map();
    let sample;
    let samples=0;
    page.on('pageerror',err=>errors.push(err.message));
    await page.exposeFunction('nativeReading',msg=>{
      if(msg.action==='sample') { samples++; return sample || false; }
      if(msg.action==='read') return stored.get(msg.owner) || null;
      if(msg.action==='save') stored.set(msg.owner,msg);
      if(msg.action==='clear') stored.clear();
      return false;
    });
    await page.route('**/*',route=>route.fulfill({contentType:'text/html',body:`
      <!doctype html><meta name="viewport" content="width=device-width">
      <style>body{margin:0} article{height:180px}button{min-height:38px}</style>
      <header role="banner" style="position:sticky;top:0;height:48px;z-index:5;background:white"><a href="/home" data-testid="AppTabBar_Logo_Link">X</a><a data-testid="AppTabBar_Profile_Link" href="/alpha">Perfil</a></header>
      <main><div style="position:sticky;top:48px;background:white" role="tablist"><button role="tab">For you</button><button role="tab" aria-selected="true" aria-haspopup="menu" onclick="window.menu=true">Following</button></div>
      <div role="radiogroup"><button role="radio">Popular</button><button role="radio" aria-checked="true">Latest</button></div>
      <div data-testid="SpacesBar" style="position:sticky;top:86px;height:28px">Ao vivo</div><section></section></main><footer style="position:fixed;bottom:0">Rodapé</footer>`}));
    async function setup() {
      await page.goto('https://x.com/home');
      await page.evaluate(()=>{
        window.webkit={messageHandlers:{reading:{postMessage:msg=>nativeReading(msg)}}};
        const schedule=window.setTimeout;
        window.setTimeout=(fn,delay,...args)=>{
          if(delay>20000 && delay<=900000) window.runSampler=fn;
          return schedule(fn,delay,...args);
        };
        window.feed=document.querySelector('section');
        window.row=i=>'<div data-testid="cellInnerDiv"><article id="r'+i+'"><a role="link" href="/test/status/'+i+'"><time datetime="'+new Date(1700000000000+i*60000).toISOString()+'"></time></a><span data-testid="User-Name">Pessoa</span><div data-testid="tweetText">Mensagem '+i+'</div></article></div>';
        window.range=(max,n)=>Array.from({length:n},(_,i)=>row(max-i)).join('');
        feed.innerHTML=range(50,50);
      });
      await page.addScriptTag({content:script('IndicatorScript')+'\n'+script('TimelineScript')+'\n'+script('ClassicPageScript')+'\n'+script('HeaderScript')+'\n'+script('BatchScript')+'\n'+script('ReadingScript')});
      await page.waitForFunction(()=>document.querySelector('#r50').dataset.classicId==='50');
      await page.waitForTimeout(350);
    }
    await setup();
    assert.equal(await page.evaluate(()=>document.querySelector('#classic-bird').getBoundingClientRect().left+12),195);
    assert.equal(await page.evaluate(()=>classicBatch.extract().tweets.length),50);
    const pos=()=>page.evaluate(()=>document.querySelector('#r40').getBoundingClientRect().top);
    const settle=()=>page.waitForTimeout(550);
    await page.evaluate(()=>{
      window.dispatchEvent(new Event('touchmove'));
      window.scrollBy(0,document.querySelector('#r40').getBoundingClientRect().top+27);
    });
    await settle();
    assert.equal(await pos(),-27);
    assert.equal(await page.locator('[data-classic-head=away]').count(),3);
    assert.equal(await page.locator('footer[data-classic-head]').count(),0);
    assert.equal(await page.evaluate(()=>!!window.menu),false);
    await page.evaluate(()=>{
      const b=document.createElement('button');
      b.innerText='Show 35 new posts';
      b.id='siteCount';
      b.onclick=()=>{window.jumped=true;window.scrollTo(0,0);};
      document.querySelector('main').append(b);
    });
    await settle();
    assert.equal(await pos(),-27);
    await page.evaluate(()=>{
      document.getElementById('siteCount').click();
      feed.insertAdjacentHTML('afterbegin',range(85,35)+row(85)+'<div data-testid="cellInnerDiv"><article><span>Ad</span></article></div>');
    });
    await settle();
    assert.equal(await page.evaluate(()=>!!window.jumped),false);
    assert.equal(await pos(),-27);
    assert.equal(await page.locator('[data-classic-duplicate]').count(),1);
    assert.equal(await page.locator('[data-classic-ad-hidden]').count(),1);
    assert.match(await page.innerText('#classic-reading'),/35 novos tweets/);
    await page.evaluate(()=>document.querySelector('#r42').style.height='390px');
    await settle();
    assert.equal(await pos(),-27);
    for(const path of ['/test/status/40','/test','/test/status/40/photo/1']) {
      await page.evaluate(p=>{ history.pushState({},'',p); document.querySelector('main').hidden=true; },path);
      await settle();
      await page.evaluate(()=>{ window.scrollTo(0,0); history.pushState({},'','/home'); document.querySelector('main').hidden=false; document.querySelector('header').append(' '); });
      await settle();
      assert.equal(await pos(),-27,path);
    }
    await page.evaluate(()=>{window.classicReading.refresh(); window.__TWITTER_CLASSIC__.refreshHome();});
    await settle();
    assert.equal(await pos(),-27);
    assert.equal(stored.get('alpha').anchor.id,'40');
    assert.equal(stored.get('alpha').anchor.offset,-27);
    await page.getByText('35 novos tweets',{exact:true}).tap({timeout:3000});
    await settle();
    assert.equal(await pos(),-27,'indicator must not navigate');
    assert.equal(await page.locator('[data-classic-head=away]').count(),3);
    const batch=(count,owner='alpha')=>({owner,tweets:Array.from({length:count},(_,i)=>({
      id:String(85+i),time:1700000000000+(85+i)*60000,author:'Nome',text:'<b>Texto</b>',path:'/test/status/'+(85+i)
    }))});
    assert.equal(await page.evaluate(b=>classicReading.consume(b),batch(4,'beta')),0);
    sample=batch(4);
    const previousSamples=samples;
    await page.evaluate(()=>window.runSampler());
    assert.equal(samples,previousSamples+1);
    await settle();
    assert.equal(await pos(),-27);
    assert.deepEqual(await page.evaluate(()=>[...document.querySelectorAll('[data-classic-id]')].slice(0,4).map(n=>n.dataset.classicId)),['88','87','86','85']);
    assert.equal(await page.locator('[data-classic-extra] b').count(),0);
    assert.equal(await page.evaluate(b=>classicReading.consume(b),sample),0);
    assert.equal(await page.evaluate(b=>classicReading.consume(b),batch(204)),200);
    await settle();
    assert.equal(await pos(),-27,'200 more');
    assert.equal(await page.locator('[data-classic-head=away]').count(),3);
    assert.equal(await page.locator('[data-classic-extra]').count(),203);
    assert.match(await page.innerText('#classic-reading'),/203 novos tweets/);
    await page.evaluate(()=>{window.dispatchEvent(new Event('touchmove'));window.scrollBy(0,-150);});
    await settle();
    assert.equal(await page.locator('[data-classic-head=away]').count(),0);
    assert.equal(await page.evaluate(()=>!!window.menu),false);
    await page.evaluate(()=>{
      window.dispatchEvent(new Event('touchmove'));
      window.scrollBy(0,document.querySelector('#r40').getBoundingClientRect().top+27);
    });
    await settle();
    await page.evaluate(()=>window.classicReading.save());
    await settle();
    await setup();
    assert.equal(await pos(),-27,'reopen');
    await page.evaluate(()=>document.querySelector('#r40').remove());
    await settle();
    await page.getByText('Voltar para onde parei',{exact:true}).tap({timeout:3000});
    await settle();
    assert.match(await page.innerText('#classic-reading'),/mais próximo/);
    await page.context().setOffline(true);
    await page.evaluate(()=>{
      feed.innerHTML=range(1000,10);
      const btn=document.createElement('button');
      btn.textContent='Mostrar mais tweets';
      btn.onclick=()=>{ btn.remove(); feed.insertAdjacentHTML('beforeend',range(288,204)); };
      document.querySelector('main').append(btn);
    });
    await settle();
    const gap=page.getByText('Mostrar mais tweets',{exact:true});
    await gap.tap({timeout:3000});
    assert.equal(await page.locator('#r85').count(),0);
    await page.context().setOffline(false);
    await gap.tap({timeout:3000});
    await settle();
    assert.equal(await page.locator('#r85').count(),1);
    assert.equal(await gap.count(),0);
    await page.evaluate(()=>{
      document.querySelector('[data-testid="AppTabBar_Profile_Link"]').href='/beta';
      feed.innerHTML=range(400,12);
    });
    await page.waitForTimeout(1200);
    assert.equal(stored.get('beta').tweets.length,12);
    assert(stored.get('beta').tweets.every(r=>Number(r.id)<=400 && Number(r.id)>388));
    await page.evaluate(()=>{ history.pushState({},'','/i/flow/login'); feed.replaceChildren(); });
    await settle();
    assert.equal(stored.size,0);
    assert.deepEqual(errors,[]);
    console.log('WebKit reading passed: header, menu, 35 + 203 new, exact offset, resize, navigation, refresh, reopen, deletion, offline, gap and account switch');
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});

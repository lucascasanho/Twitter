// Screenshots are optional and use local synthetic markup only.
const {webkit}=require('playwright');
const fs=require('node:fs'), assert=require('node:assert/strict');
const script=name=>fs.readFileSync('ios/Twitter/'+name+'.swift','utf8').split('#"""')[1].split('"""#')[0];
const svg=fs.readFileSync('ios/Twitter/Assets.xcassets/TwitterBird.imageset/twitter-bird.svg','utf8');
(async()=>{
  const browser=await webkit.launch();
  try {
    for(const width of [320,390,430]) for(const colorScheme of ['light','dark']) {
      const page=await browser.newPage({viewport:{width,height:760},isMobile:true,hasTouch:true,
        deviceScaleFactor:2,colorScheme,reducedMotion:width===320?'reduce':'no-preference'});
      await page.route('**/*',route=>route.fulfill({contentType:'text/html',body:`
        <!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><style>
        :root{color-scheme:light dark}body{margin:0;font:15px -apple-system,Arial,sans-serif;height:2500px}
        header{position:sticky;top:0;background:Canvas;border-bottom:1px solid #85858544}
        header>div{display:flex;height:48px;align-items:center;justify-content:space-between}
        header a:first-child{margin-left:16px;width:32px;height:32px;border-radius:50%;background:#8497a6}
        button{font:inherit;border:0;background:transparent;min-width:44px;height:44px;color:inherit}
        [role=tab]{width:42%} [aria-selected]{font-weight:bold;border-bottom:3px solid #1d9bf0}
        [data-testid=SpacesBar]{position:sticky;top:97px;background:Canvas;padding:10px;border-bottom:1px solid #85858544}
        [data-testid=SpacesBar] div{font-size:13px;background:#ff336622;border-radius:20px;padding:8px 12px;color:light-dark(#c52244,#ff94a8)}
        </style><header role="banner"><div><a data-testid="AppTabBar_Profile_Link" href="/exemplo" aria-label="Perfil"></a>
        <a data-testid="AppTabBar_Logo_Link" href="/home">X</a></div>
        <div role="tablist"><button role="tab">Para você</button>
        <button role="tab" aria-haspopup="menu" aria-selected="true">Seguindo <span style="display:inline-block;width:6px;height:6px;vertical-align:3px;margin-left:4px;transform:rotate(45deg);border-right:1px solid currentColor;border-bottom:1px solid currentColor"></span></button><button><span style="font-size:20px">+</span></button></div></header>
        <div data-testid="SpacesBar"><div><span style="display:inline-block;width:9px;height:9px;background:#ea4865;border-radius:50%;margin-right:6px"></span> Transmissão ao vivo</div></div><main></main>`}));
      await page.addInitScript({content:script('HeaderScript')});
      await page.goto('https://x.com/home');
      await page.addScriptTag({content:script('ClassicPageScript')});
      await page.waitForSelector('#classic-bird',{timeout:3000});
      const check=async()=>{
        const bird=await page.locator('#classic-bird').boundingBox();
        assert.equal(bird.width,24);
        assert(Math.abs(bird.height-24*204/248)<0.1);
        assert.equal(bird.x+bird.width/2,width/2);
        assert(Math.abs(bird.y+bird.height/2-24)<=0.25); // WebKit snaps at device scale 2.
        assert.equal(await page.evaluate(()=>getComputedStyle(document.querySelector('#classic-bird')).backgroundColor),'rgba(0, 0, 0, 0)');
        assert.equal(await page.locator('#classic-bird path').getAttribute('d'),svg.match(/ d="([^"]+)"/)[1]);
        assert.equal(await page.locator('#classic-bird').count(),1);
        assert.equal(await page.locator('#classic-bird path').getAttribute('fill'),'#1DA1F2');
      };
      await check();
      if(width===390 && process.argv.includes('--preview')){
        fs.mkdirSync('dist',{recursive:true});
        await page.screenshot({path:'dist/header-'+colorScheme+'.png',clip:{x:0,y:0,width,height:154}});
      }
      await page.locator('[data-testid=AppTabBar_Logo_Link]').evaluate(e=>e.remove());
      await page.waitForTimeout(250);
      await check();
      await page.evaluate(()=>document.querySelector('header>div').insertAdjacentHTML('beforeend','<svg aria-label="X" id="dynamicMark"><path d="M18.244 2.25h1"/></svg>'));
      await check();
      assert.equal(await page.locator('#dynamicMark').isVisible(),false);
      assert.equal(await page.locator('header [data-classic-mark]').count(),0);
      await page.evaluate(()=>{dispatchEvent(new Event('touchmove'));scrollBy(0,290);});
      await page.waitForTimeout(160);
      assert.equal(await page.locator('[data-classic-head=away]').count(),2);
      assert.equal(await page.locator('#classic-bird').isVisible(),false);
      await page.evaluate(()=>{dispatchEvent(new Event('touchmove'));scrollTo(0,0);});
      await page.waitForTimeout(180);
      await check();
      await page.close();
    }
    console.log('WebKit header: 320/390/430, light and dark, transparent vector, missing logo, scroll and reduced motion passed');
  } finally {await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});

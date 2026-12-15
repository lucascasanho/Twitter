const {webkit}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),cp=require('node:child_process');
const revision=process.argv[2];
const source=name=>{
  const path='ios/Twitter/'+name+'.swift';
  const swift=revision?cp.execFileSync('git',['show',revision+':'+path],{encoding:'utf8'}):fs.readFileSync(path,'utf8');
  return swift.split('#"""')[1].split('"""#')[0];
};
(async()=>{
  const browser=await webkit.launch();
  try {
    const page=await browser.newPage({viewport:{width:390,height:780},isMobile:true,hasTouch:true});
    page.setDefaultTimeout(4000);
    const errors=[];
    page.on('pageerror',e=>errors.push(e.message));
    page.on('console',msg=>{if(msg.text().includes('[Timeline]'))console.log(msg.text())});
    await page.addInitScript({content:source('HeaderScript')+'\n'+(revision?'':source('IndicatorScript'))});
    await page.route('**/*',r=>r.fulfill({contentType:'text/html',body:'<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width">'+
      '<style>article{height:160px}header{position:sticky;top:0;height:46px}#portal{position:fixed;top:70px;left:10px}button{height:42px}</style>'+
      '<header role="banner"><a data-testid="AppTabBar_Profile_Link" href="/reader">Perfil</a></header>'+
      '<main><div role="tablist"><a role="tab">Para você</a><a role="tab" aria-selected="true">Seguindo</a></div>'+
      Array.from({length:20},(_,j)=>'<article id="a'+j+'"><a href="/test/status/'+(20-j)+'"><time datetime="2026-01-'+(20-j)+'T00:00:00Z"></time></a></article>').join('')+
      '</main><div id="portal"><button aria-label="Ver 3 novos posts"><span>Novidades</span></button></div>'+
      '<script>window.jumps=[];window.tops=0;const topCall=window.scrollTo;window.scrollTo=(...args)=>{tops++;topCall(...args)};'+
      'for(const kind of ["pointerdown","touchstart","touchend","click","keydown"])window.addEventListener(kind,e=>{if(e.target.closest("#portal button")){jumps.push(kind);requestAnimationFrame(()=>scrollTo(0,0));}},true);</script>'}));
    await page.goto('https://x.com/home');
    await page.addScriptTag({content:'window.classicDevelopment=true;\n'+['ClassicPageScript','BatchScript','ReadingScript'].map(source).join('\n')});
    await page.waitForFunction(()=>document.documentElement.dataset.classicFeed==='following');
    await page.evaluate(()=>{dispatchEvent(new Event('touchmove'));scrollBy(0,document.getElementById('a5').getBoundingClientRect().top+15)});
    await page.waitForTimeout(460);
    const before=await page.evaluate(()=>[scrollY,document.getElementById('a5').getBoundingClientRect().top,classicHeader.state().hidden]);
    for(const label of ['Ver 3 novos posts','Show 10 new posts','Ver novos Tweets','Mostrar novas publicações']){
      await page.evaluate(label=>{
        const button=document.createElement('button');
        button.setAttribute('aria-label',label);
        button.innerHTML='<span>Novidades</span>';
        document.getElementById('portal').replaceChildren(button);
      },label);
      await page.locator('#portal span').tap();
      await page.waitForTimeout(200);
      const state=await page.evaluate(()=>({jumps,tops,position:[scrollY,document.getElementById('a5').getBoundingClientRect().top,classicHeader.state().hidden]}));
      console.log(label,state);
      assert.deepEqual(state,{jumps:[],tops:0,position:before});
    }
    await page.evaluate(()=>{
      const portal=document.getElementById('portal');
      portal.innerHTML='<button>Ir para o topo</button>';
    });
    await page.locator('#portal button').tap();
    await page.waitForTimeout(120);
    assert(await page.evaluate(()=>jumps.length>0 && tops>0 && scrollY===0));
    assert.deepEqual(errors,[]);
    console.log('Indicator capture and intentional independent top action passed');
  } finally { await browser.close() }
})().catch(e=>{console.error(e);process.exitCode=1});

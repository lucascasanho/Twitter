const {webkit}=require('playwright');
const assert=require('node:assert/strict'),fs=require('node:fs'),cp=require('node:child_process');
const recordDir=process.env.CLASSIC_RECORD_DIR;
const recordVideo=recordDir ? {dir:recordDir,size:{width:390,height:844}} : undefined;
// In these fixtures only the original marks use magenta. Count frames with a
// matching pixel cluster, including when the mark moves during navigation.
function inspect(file) {
  const raw=cp.execFileSync(process.env.FFMPEG || 'ffmpeg',
    ['-v','error','-i',file,'-vsync','0','-pix_fmt','rgb24','-f','rawvideo','-'],{maxBuffer:256*1024*1024});
  const size=390*844*3;
  assert.equal(raw.length%size,0);
  let x=0,bird=0;
  for(let start=0;start<raw.length;start+=size) {
    let magenta=0,blue=0;
    for(let i=start;i<start+size;i+=3) {
      if(raw[i]>160 && raw[i+1]<90 && raw[i+2]>135) magenta++;
      if(raw[i]<100 && raw[i+1]>90 && raw[i+2]>175 && raw[i+2]-raw[i+1]>28) blue++;
    }
    if(magenta>=4) x++;
    if(blue>=40) bird++;
  }
  const result={frames:raw.length/size,x,bird};
  console.log('Recorded WebKit frames',file,JSON.stringify(result));
  assert(result.frames>=5 && result.bird>0);
  assert.equal(result.x,0);
}
const src=name=>{
  const file='ios/Twitter/'+name+'.swift';
  const code=process.argv[2]?cp.execFileSync('git',['show',process.argv[2]+':'+file],{encoding:'utf8'}):fs.readFileSync(file,'utf8');
  return code.split('#"""')[1].split('"""#')[0];
};
(async()=>{
  const browser=await webkit.launch();
  try {
    let frames=0;
    for(const route of ['/home','/login','/i/flow/login','/notifications','/compose/post']){
      const page=await browser.newPage({recordVideo,viewport:{width:390,height:844},isMobile:true,hasTouch:true});
      const errors=[];
      page.on('pageerror',e=>errors.push(e.message));
      // The old production installer ran this hook at document end. Reproduce
      // its timing when comparing a revision that still uses that installer.
      const delayed=process.argv[2] && cp.execFileSync('git',['show',process.argv[2]+':ios/Twitter/TwitterWebView.swift'],{encoding:'utf8'})
        .includes('source: HeaderScript.source +');
      if(!delayed) await page.addInitScript({content:src('HeaderScript')});
      // The document remains incomplete while the first frames are produced.
      await page.route('**/*',async r=>{
        const url=new URL(r.request().url());
        if(url.pathname==='/slow.js'){
          await new Promise(done=>setTimeout(done,450));
          return r.fulfill({contentType:'text/javascript',body:'window.slow=true;'});
        }
        return r.fulfill({contentType:'text/html',body:'<!doctype html><meta charset="utf-8">'+
          '<meta name="viewport" content="width=device-width"><style>body{height:2400px;margin:0}header{display:flex;height:48px;top:0;position:sticky}svg{width:24px;height:22px}[data-original]{color:#ff00d0;fill:#ff00d0;font:900 24px sans-serif}</style>'+
          '<div id="placeholder"><svg id="splash" data-original aria-label="X"><path d="M0 0H6L22 22H16Z M16 0H22L6 22H0Z"/></svg></div>'+
          '<header role="banner"><a href="/home" data-original data-testid="AppTabBar_Logo_Link">X</a>'+
          '<button id="close" aria-label="X">X</button><span data-testid="grokButton"><svg aria-label="X" id="grok"></svg></span></header>'+
          '<article><span data-testid="tweetText">X</span><img alt="X" id="picture"></article><form><input value="X"></form>'+
          '<script>window.framesSeen=[];function survey(){'+
          'const visible=e=>getComputedStyle(e).visibility==="visible"&&e.getBoundingClientRect().height>0;'+
          'framesSeen.push({x:[...document.querySelectorAll("[data-original]")].some(visible),'+
          'bird:[...document.querySelectorAll("#classic-bird,[data-classic-mark]")].some(visible),ready:!!window.slow});requestAnimationFrame(survey)}'+
          'requestAnimationFrame(survey)</script><script src="/slow.js"></script>'});
      });
      await page.goto('https://x.com'+route);
      await page.addScriptTag({content:src('ClassicPageScript')});
      if(delayed) await page.addScriptTag({content:src('HeaderScript')});
      await page.evaluate(()=>{
        document.getElementById('placeholder').remove();
        const item=document.querySelector('header a[data-original]');
        item.outerHTML='<a href="/home" data-testid="AppTabBar_Logo_Link" data-original><svg aria-label="X"><path d="M18.244 2.25H23L6 22H1Z M1 2H7L23 22H17Z"/></svg></a>';
        window.dispatchEvent(new Event('pageshow'));
      });
      await page.emulateMedia({colorScheme:'dark'});
      await page.waitForTimeout(220);
      if(route!=='/home'){
        assert.equal(await page.locator('header a[data-classic-copy]:visible').count(),1);
        await page.evaluate(()=>{const h=document.querySelector('header'); h.replaceWith(h.cloneNode(true));});
        assert.equal(await page.locator('header a[data-classic-copy]:visible').count(),1);
      }
      await page.context().setOffline(true);
      await page.evaluate(()=>{
        const header=document.querySelector('header');
        header.replaceWith(header.cloneNode(true));
        history.pushState({},'', '/home');
        document.dispatchEvent(new Event('classic-feed'));
      });
      await page.waitForTimeout(220);
      assert.equal(await page.locator('header [data-classic-copy]').count(),0);
      const restored=await page.locator('#classic-bird:visible').count();
      await page.context().setOffline(false);
      await page.evaluate(()=>{
        window.dispatchEvent(new Event('touchmove'));
        scrollBy(0,210);
      });
      await page.waitForTimeout(150);
      await page.evaluate(()=>{window.dispatchEvent(new Event('touchmove'));scrollTo(0,0);});
      await page.waitForTimeout(220);
      const result=await page.evaluate(()=>({frames:framesSeen.length,x:framesSeen.filter(x=>x.x).length,
        early:framesSeen.filter(x=>!x.ready).length,first:framesSeen[0],end:framesSeen.at(-1),
        user:document.querySelector('[data-testid=tweetText]').textContent,field:document.querySelector('input').value}));
      console.log(route,JSON.stringify(result));
      for(const id of ['close','grok','picture'])assert(await page.locator('#'+id).isVisible(),id);
      const recording=page.video();
      if(recording) {
        await page.context().close();
        inspect(await recording.path());
      }
      assert.equal(restored,1);
      assert(result.early>0);
      assert.equal(result.x,0);
      assert(result.first.bird && result.end.bird);
      assert.equal(result.user,'X');assert.equal(result.field,'X');
      assert.deepEqual(errors,[]);
      frames+=result.frames;
      if(!recording) await page.close();
    }
    console.log('WebKit animation frame samples:',frames,'visible original marks: 0');
  } finally {await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});

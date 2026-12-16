const {webkit}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs');
const source=name=>fs.readFileSync('ios/Twitter/'+name+'.swift','utf8').split('#"""')[1].split('"""#')[0];
(async()=>{
  const browser=await webkit.launch();
  try {
    for(const colorScheme of ['light','dark']) {
      const page=await browser.newPage({viewport:{width:320,height:720},isMobile:true,colorScheme,hasTouch:true});
      const errors=[];
      let requests=0;
      const menu=who=>'<div data-testid="DashDrawer"><a data-testid="profile" href="/'+who+'">Nome @'+who+'</a>'+
        '<div id="wrap" style="padding:30px"><button>Baixar o aplicativo do X</button></div><hr>'+
        '<div id="install"><a href="https://apps.apple.com/br/app/x/id333903271">Instalar</a></div>'+
        '<div id="premium"><a href="/i/premium_sign_up">Assine o Premium</a></div>'+
        '<button id="settings">Configurações</button><article><a id="tweet" href="https://apps.apple.com/br/app/x/id333903271">Baixar o X</a></article></div>';
      page.setDefaultTimeout(4500);
      page.on('pageerror',e=>errors.push(e.message));
      let info;
      await page.route('**/*',r=>{
        requests++;
        if(r.request().url().endsWith('/fixture/profile'))return r.fulfill({json:info});
        return r.fulfill({contentType:'text/html',body:'<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width">'+
            '<style>:root{color-scheme:light dark}</style><header><a id="owner" data-testid="AppTabBar_Profile_Link" href="/ana">Perfil</a></header>'+
            '<div id="host">'+menu('ana')+'</div><main></main>'});
      });
      await page.addInitScript({content:source('TimelineScript')});
      await page.goto('https://x.com/home');
      await page.addScriptTag({content:source('ClassicPageScript')});
      await page.waitForFunction(()=>document.documentElement.dataset.classicViewer==='ana');
      const counts=page.locator('[data-classic-counts]');
      assert.equal(await counts.count(),0);
      const response=async(user,following,followers)=>{
        info={data:{user:{result:{__typename:'User',core:{screen_name:user},legacy:{friends_count:following,followers_count:followers}}}}};
        await page.evaluate(()=>fetch('/fixture/profile').then(r=>r.json()));
      };
      await response('ana',321,12345);
      await counts.waitFor();
      assert.equal(await counts.textContent(),'321 Seguindo12.345 Seguidores');
      assert.equal(await page.locator('#wrap:visible,#premium:visible,#install:visible,hr:visible').count(),0);
      assert(await page.locator('#settings').isVisible());
      assert(await page.locator('#tweet').isVisible());
      await page.evaluate(()=>{
        window.routes=[];
        document.addEventListener('click',e=>{
          const a=e.target.closest('[data-classic-counts] a');
          if(a) {e.preventDefault();routes.push(a.pathname);history.pushState({},'',a.pathname)}
        });
      });
      await counts.locator('a').first().tap();await page.evaluate(()=>history.back());
      await page.waitForURL('**/home');
      await counts.locator('a').last().tap();await page.evaluate(()=>history.back());
      await page.waitForURL('**/home');
      assert.deepEqual(await page.evaluate(()=>routes),['/ana/following','/ana/followers']);
      await response('ana',322,12346);
      await page.waitForFunction(()=>document.querySelector('[data-classic-counts]')?.textContent.includes('12.346'));
      await page.evaluate(html=>{document.getElementById('host').innerHTML=html},menu('ana'));
      await counts.waitFor();
      assert.equal(await counts.textContent(),'322 Seguindo12.346 Seguidores');
      assert.equal(requests,3);
      await page.evaluate(html=>{document.getElementById('owner').href='/bia';document.getElementById('host').innerHTML=html},menu('bia'));
      await page.waitForFunction(()=>document.documentElement.dataset.classicViewer==='bia');
      assert.equal(await counts.count(),0);
      await response('bia',25,60);await counts.waitFor();
      assert.equal(await counts.textContent(),'25 Seguindo60 Seguidores');
      await page.evaluate(()=>{
        document.querySelector('[data-testid=DashDrawer]').insertAdjacentHTML('beforeend',
          '<a id="native1" href="/bia/following">25 Seguindo</a><a id="native2" href="/bia/followers">60 Seguidores</a>');
      });
      await page.locator('#native1[data-classic-drawer-hidden]').waitFor({state:'attached'});
      await page.evaluate(()=>document.getElementById('native1').textContent='26 Seguindo');
      await page.waitForFunction(()=>document.querySelector('[data-classic-counts]')?.textContent.startsWith('26 '));
      await response('bia',27,61);
      await page.waitForFunction(()=>document.querySelector('[data-classic-counts]')?.textContent==='27 Seguindo61 Seguidores');
      await response('ana',55,222);
      assert.equal(await counts.textContent(),'27 Seguindo61 Seguidores');
      await page.evaluate(()=>document.getElementById('host').querySelector('[data-testid=DashDrawer]')
        .insertAdjacentHTML('beforeend','<div><button id="remote">Abrir no aplicativo</button></div>'));
      await page.locator('#remote').waitFor({state:'hidden'});
      await page.evaluate(()=>window.__TWITTER_CLASSIC__.update({hidePromoted:false,hidePremium:false},false));
      await page.locator('#wrap').waitFor();
      await page.locator('#remote').waitFor();
      await page.evaluate(()=>{
        window.drawerMessages=[];
        window.webkit={messageHandlers:{classic:{postMessage:msg=>drawerMessages.push(msg)}}};
        document.getElementById('owner').href='/carla';
        document.getElementById('host').innerHTML=
          '<div data-testid="sheetDialog" role="dialog"><a aria-label="Perfil" href="/carla">Perfil</a></div>';
      });
      await page.waitForFunction(()=>drawerMessages.some(m=>m.action==='drawerProfile' && m.owner==='carla'));
      assert.equal(await counts.count(),0);
      assert.equal(await page.evaluate(()=>window.__TWITTER_CLASSIC__.drawerOwner()),'carla');
      assert.equal(await page.evaluate(()=>window.__TWITTER_CLASSIC__.setDrawerCounts('bia',9,9)),false);
      assert.equal(await page.evaluate(()=>window.__TWITTER_CLASSIC__.setDrawerCounts('carla',132,22015)),true);
      await counts.waitFor();
      assert.equal(await counts.textContent(),'132 Seguindo22.015 Seguidores');
      assert.equal(await page.evaluate(()=>drawerMessages.filter(m=>m.action==='drawerProfile').length),1);
      await page.evaluate(()=>{
        history.pushState({},'', '/carla');
        const main=document.querySelector('main');
        main.innerHTML='<a href="/carla/following">Seguindo 240</a><a href="/carla/followers"><strong>22.016</strong>Seguidores</a>';
      });
      assert.deepEqual(await page.evaluate(()=>window.__TWITTER_CLASSIC__.profileCounts('carla')),{following:240,followers:22016});
      await page.evaluate(()=>{history.pushState({},'', '/logout');dispatchEvent(new Event('popstate'))});
      await counts.waitFor({state:'detached'});
      assert.equal(await page.evaluate(()=>window.__classicTimeline.counts('bia')),undefined);
      assert.deepEqual(errors,[]);
      await page.close();
    }
    console.log('Drawer: PT-BR, account change, profile updates, links, cache, no extra requests, promo collapse and reversibility passed');
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

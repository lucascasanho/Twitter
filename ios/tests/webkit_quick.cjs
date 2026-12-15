const {webkit}=require('playwright');
const fs=require('fs'),assert=require('node:assert/strict');
const script=name=>fs.readFileSync('ios/Twitter/'+name+'.swift','utf8').split('#"""')[1].split('"""#')[0];
(async()=>{
  const browser=await webkit.launch();
  try {
    const p=await browser.newPage({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
    p.setDefaultTimeout(4000);
    const requests=[],errors=[];
    p.on('pageerror',e=>errors.push(e.message));
    await p.route('**/*',route=>{
      requests.push(route.request().url());
      return route.fulfill({contentType:'text/html',body:`<!doctype html><meta name="viewport" content="width=device-width">
        <main><textarea data-testid="tweetTextarea_0"></textarea><input type="file" accept="image/*,video/*">
        <button data-testid="tweetButton" onclick="window.taps++">Tweetar</button>
        <div data-testid="toast"></div></main>`});
    });
    await p.addInitScript({content:'window.taps=0;window.actions=[];window.webkit={messageHandlers:{publish:{postMessage:m=>actions.push(m.state)}}};'+script('PublishScript')});
    const send=()=>p.evaluate(()=>classicPublish.insert('Olá 👨‍👩‍👧‍👦 #teste @ana https://example.com','R0lGODlh','image/gif'));
    await p.goto('https://x.com/i/flow/login');
    assert.equal(await send(),'blocked');
    await p.goto('https://x.com/compose/post');
    await p.fill('textarea','Anterior');
    assert.equal(await send(),'blocked');
    assert.equal(await p.inputValue('textarea'),'Anterior');
    await p.fill('textarea','');
    assert.equal(await send(),'verifyMedia');
    assert.equal(await send(),'blocked');
    assert.equal(await p.evaluate(()=>document.querySelector('input').files[0].type),'image/gif');
    assert.equal(await p.evaluate(()=>taps),0);
    await p.context().setOffline(true);
    await p.locator('button').tap();
    assert.equal(await p.evaluate(()=>taps),0);
    assert.match(await p.inputValue('textarea'),/Olá/);
    await p.context().setOffline(false);
    await p.locator('button').tap();
    await p.locator('button').tap();
    assert.equal(await p.evaluate(()=>taps),1);
    assert(!await p.evaluate(()=>actions.includes('sent')));
    await p.evaluate(()=>document.querySelector('[data-testid=toast]').innerText='Your post was sent.');
    await p.waitForTimeout(100);
    assert(!await p.evaluate(()=>actions.includes('sent')));
    await p.evaluate(()=>document.querySelector('[data-testid=toast]').insertAdjacentHTML('beforeend',' <a href="/tester/status/42">View</a>'));
    await p.waitForFunction(()=>actions.includes('sent'));
    await p.goto('https://x.com/compose/post');
    await p.locator('button').tap();
    await p.evaluate(()=>document.querySelector('[data-testid=toast]').innerText='Rate limit exceeded');
    await p.waitForFunction(()=>actions.includes('limit'));
    assert(!await p.evaluate(()=>actions.includes('sent')));
    await p.goto('https://x.com/home');
    await p.evaluate(()=>{
      document.documentElement.dataset.classicViewer='tester';
      document.body.innerHTML='<main><article><div data-testid="User-Name"><a href="/ana">Ana</a></div></article></main>';
      document.addEventListener('click',e=>{e.preventDefault();history.pushState({},'',e.target.href)});
    });
    await p.addScriptTag({content:script('NavigationScript')});
    await p.evaluate(()=>classicNavigation.configure(true,false));
    await p.locator('a').tap();
    assert.match(await p.innerText('[data-classic-preview]'),/Ana/);
    await p.evaluate(()=>{
      document.querySelector('main').innerHTML='<div data-testid="UserName">Ana<br>@ana</div><div data-testid="UserDescription">Bio de teste</div>';
      document.dispatchEvent(new Event('classic-navigation'));
      history.pushState({},'', '/home');
      document.querySelector('main').innerHTML='<a href="/ana">Perfil</a>';
    });
    await p.locator('a').tap();
    assert.match(await p.innerText('[data-classic-preview]'),/Bio de teste/);
    await p.evaluate(()=>{
      document.documentElement.dataset.classicViewer='beta';
      document.dispatchEvent(new Event('classic-navigation'));
      history.pushState({},'', '/home');
    });
    await p.locator('a').tap();
    assert.doesNotMatch(await p.innerText('[data-classic-preview]'),/Bio de teste/);
    assert.equal(requests.length,4);
    assert.deepEqual(errors,[]);
    console.log('Quick WebKit: explicit text/media, login, offline, rate limit, no retry, profile preview and account isolation passed');
  } finally {await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});

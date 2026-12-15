// Isolated world. Bird path from TwitterBird.imageset, twitter/opensource-website.
enum HeaderScript {
    static let source = #"""
(() => {
  'use strict';
  if (location.protocol!=='https:' || location.port || !['twitter.com','x.com','www.twitter.com','www.x.com'].includes(location.hostname) || window.classicHeader) return;
  if(!document.documentElement) {
    const boot=new MutationObserver(()=>{if(document.documentElement){boot.disconnect();install();}});
    boot.observe(document,{childList:true});
    return;
  }
  install();
  function install(){
  const root=document.documentElement;
  // Installed before the parser creates any brand nodes. CSS keeps new and recycled marks blank
  // while the mutation microtask installs the local vector, including outside the home route.
  const logo='[data-testid="AppTabBar_Logo_Link"],header a[href="/home"]:is([aria-label="X"],[aria-label="Twitter"]),[data-testid="TopNavBar"] a[aria-label="X"]';
  const protectedNodes='article,form,[contenteditable],[data-testid="tweetText"],[data-testid="UserDescription"],[data-testid="messageText"],[data-testid*="grok" i],[data-testid="app-bar-close"],[data-testid="close"],button,[role="button"]';
  const surface='header,[data-testid="TopNavBar"],[data-testid="SplashScreen"],[data-testid="LoginForm_Login_Header"],[data-testid="primaryColumn"] h1,#placeholder,[role="banner"],[data-testid="DashDrawer"]';
  const exact='svg[aria-label="X"],img[alt="X"],[data-testid="TwitterLogo"],[data-testid="XLogo"],[data-testid="xLogo"],svg:has(path[d^="M18.244 2.25"]),svg:has(path[d^="M18.901 1.153"])';
  const graphic=':is('+surface+') :is('+exact+'),#react-root :is(svg:has(path[d^="M18.244 2.25"]),svg:has(path[d^="M18.901 1.153"])),#placeholder > svg,[data-testid="SplashScreen"] > svg';
  const safe=':not(:is('+protectedNodes+')):not(:is('+protectedNodes+') *)';
  const brandNodes=':is('+logo+','+graphic+')'+safe+':not([data-classic-copy],[data-classic-mark],#classic-bird)';
  const account='header [data-testid="AppTabBar_Profile_Link"],header [data-testid^="UserAvatar-Container-"],[data-testid="AppTabBar_AccountSwitcher_Button"],[data-testid="TopNavBar"] [data-testid="UserAvatar-Container"]';
  const spaces='[data-testid="liveBar"],[data-testid="SpacesBar"],[data-testid="spacebar"],[data-testid="audioSpaceBar"],[data-testid="LivePipeline"],[data-testid="livePipeline"],[data-testid="fleetline"]';
  const css=document.createElement('style');
  css.textContent='[data-classic-head]{translate:0 var(--classic-shift,0px)!important;will-change:translate}'+
      '[data-classic-head="away"],[data-classic-head="away"] *{pointer-events:none!important;visibility:hidden!important}'+
      brandNodes+','+brandNodes+' *{visibility:hidden!important}'+
      '[data-classic-replaced]{display:none!important}';
  css.id='classic-brand-start';
  (document.head||root).append(css);
  const bird=document.createElementNS('http://www.w3.org/2000/svg','svg');
  bird.id='classic-bird';
  bird.setAttribute('viewBox','0 0 248 204');
  bird.setAttribute('aria-hidden','true');
  bird.style.cssText='position:fixed;pointer-events:none;z-index:20;left:50%;width:24px;height:19.742px;background:transparent;transform:translate(-50%,-50%)';
  const shape=document.createElementNS(bird.namespaceURI,'path');
  shape.setAttribute('fill','#1DA1F2');
  shape.setAttribute('d','M221.95 51.29c.15 2.17.15 4.34.15 6.53 0 66.73-50.8 143.69-143.69 143.69v-.04C50.97 201.51 24.1 193.65 1 178.83c3.99.48 8 .72 12.02.73 22.74.02 44.83-7.61 62.72-21.66-21.61-.41-40.56-14.5-47.18-35.07 7.57 1.46 15.37 1.16 22.8-.87C27.8 117.2 10.85 96.5 10.85 72.46v-.64c7.02 3.91 14.88 6.08 22.92 6.32C11.58 63.31 4.74 33.79 18.14 10.71c25.64 31.55 63.47 50.73 104.08 52.76-4.07-17.54 1.49-35.92 14.61-48.25 20.34-19.12 52.33-18.14 71.45 2.19 11.31-2.23 22.15-6.38 32.07-12.26-3.77 11.69-11.66 21.62-22.2 27.93 10.01-1.18 19.79-3.86 29-7.95-6.78 10.16-15.32 19.01-25.2 26.16z');
  bird.append(shape);
  const reduce=matchMedia('(prefers-reduced-motion: reduce)');
  let layers=[], height=0, offset=0, last=0, direction=0, motion=0, frame=0, center, fraction=0, manualUntil=0;
  const home=()=>/^\/home\/?$/.test(location.pathname);
  const ignored='article,footer,[role="dialog"],[data-testid="BottomBar"],[data-testid="sidebarColumn"],[data-testid="DashDrawer"]';
  const resize=window.ResizeObserver && new ResizeObserver(()=>schedule(true));
  function outer(node) {
    if (!node || node.closest(ignored)) return;
    let layer;
    for (let el=node; el && el!==document.body; el=el.parentElement) {
      const style=getComputedStyle(el);
      if (['sticky','fixed'].includes(style.position) && style.top!=='auto' &&
          el.offsetHeight>0 && el.offsetHeight<innerHeight*.48 && !el.querySelector('article')) layer=el;
    }
    return layer;
  }
  function reset(el) { delete el.dataset.classicHead; el.style.removeProperty('--classic-shift'); resize?.unobserve(el); }
  const centered=el=>el.matches(logo) || (!!el.closest('header,[data-testid="TopNavBar"],[role="banner"]') &&
    !el.closest('[role="dialog"],[data-testid="DashDrawer"],[data-testid="SplashScreen"],#placeholder'));
  const replacements=new Map();
  function replaceMarks(enabled) {
    const identified=new Set(document.querySelectorAll(brandNodes));
    // Recycled headers can contain a clone of a replacement created for their predecessor.
    for(const copy of document.querySelectorAll('[data-classic-copy]')) {
      if(replacements.get(copy.previousElementSibling)!==copy) copy.remove();
    }
    for(const [el,copy] of replacements) {
      if(!identified.has(el) || !el.isConnected || (enabled && centered(el)) || el.nextSibling!==copy || (el.matches('a[href]') && el.href!==copy.href)) {
        el.removeAttribute('data-classic-replaced');
        copy.remove();
        replacements.delete(el);
      }
    }
    for(const el of identified) {
      if(!replacements.has(el)) el.removeAttribute('data-classic-replaced');
      if(replacements.has(el) || (enabled && centered(el)) || el.parentElement?.closest(brandNodes)) continue;
      const copy=bird.cloneNode(true);
      copy.removeAttribute('id');
      copy.dataset.classicMark='';
      copy.style.cssText='display:block;pointer-events:none;width:24px;height:19.742px;background:transparent;flex-shrink:0';
      if(el.closest('#placeholder,[data-testid="SplashScreen"]')) {
        copy.style.width='48px';
        copy.style.height='39.484px';
      }
      // Preserve the original navigation target and VoiceOver affordance.
      if(el.matches('a[href]')) {
        const link=document.createElement('a');
        link.dataset.classicCopy='';
        link.href=el.href;
        link.setAttribute('aria-label','Twitter');
        link.append(copy);
        el.after(link);
        replacements.set(el,link);
      } else {
        copy.dataset.classicCopy='';
        el.after(copy);
        replacements.set(el,copy);
      }
      el.setAttribute('data-classic-replaced','');
    }
  }
  function measure() {
    const enabled=home() && innerWidth<900;
    const tabs=enabled && [...document.querySelectorAll('[role="tablist"]')].find(x=>
      !x.closest(ignored) && [...x.querySelectorAll('[role="tab"]')].some(t=>/^(following|seguindo)\b/i.test((t.getAttribute('aria-label')||t.textContent).trim())));
    if(!css.isConnected) (document.head||root).append(css);
    const brand=enabled && !document.querySelector('[role="dialog"]:not([aria-hidden="true"]),[aria-modal="true"]');
    replaceMarks(brand);
    const visible=x=>!x.closest(ignored) && x.offsetHeight>0 && x.offsetHeight<innerHeight*.48;
    const original=enabled && [...document.querySelectorAll(logo)].find(x=>!x.hasAttribute("data-classic-copy") && !x.closest(protectedNodes) && visible(x));
    const profile=brand && [...document.querySelectorAll(account)].find(visible);
    const next=enabled ? [...new Set([tabs,original,profile,...document.querySelectorAll(spaces+',header[role="banner"],[data-testid="TopNavBar"]')]
      .filter(Boolean).map(outer).filter(Boolean))] : [];
    for(const el of layers) if(!next.includes(el)) reset(el);
    for(const el of next) if(!layers.includes(el)) resize?.observe(el);
    layers=next;
    height=0;
    for(const el of layers) {
      const y=parseFloat(getComputedStyle(el).top)||0;
      height=Math.max(height,el.offsetHeight+y);
    }
    if(height) offset=fraction*height;
    center=brand && (profile || original || document.querySelector('[data-testid="TopNavBar"],header[role="banner"],header'));
    if (!center && brand && tabs && outer(tabs) && tabs.offsetTop>=36) center=tabs;
    if(!enabled) { fraction=offset=0; manualUntil=0; }
    if (!center) bird.remove();
    else if(!bird.isConnected) document.body?.append(bird);
    last=Math.max(0,scrollY);
    paint();
  }
  function paint() {
    const move=reduce.matches ? (offset>height/2?height:0) : offset;
    for(const layer of layers) {
      layer.style.setProperty('--classic-shift',-move+'px');
      layer.dataset.classicHead=move>=height && height>0 ? 'away' : 'visible';
    }
    if(center && bird.isConnected) {
      const box=center.getBoundingClientRect();
      const shell=center.closest('header,[data-testid="TopNavBar"]')?.getBoundingClientRect();
      const y=center.matches('[role=tablist]') ? box.top-center.offsetTop/2 :
        shell && shell.height>0 && shell.height<=64 ? shell.top+shell.height/2 : box.top+Math.min(56,box.height)/2;
      bird.style.top=y+'px';
      bird.style.visibility=y<0 || y>innerHeight*.4 || (height && move>=height) ? 'hidden' : 'visible';
    }
    root.style.setProperty('--classic-inset',Math.max(0,height-move)+'px');
  }
  let dirty=false;
  function schedule(layout=false) {
    dirty=dirty||layout;
    if(frame) return;
    frame=requestAnimationFrame(()=>{
      frame=0;
      if(dirty) { dirty=false; measure(); return; }
      const y=Math.max(0,scrollY), diff=y-last;
      last=y;
      if(home() && performance.now()<manualUntil && height && !document.querySelector('[role="dialog"]')) {
        if(diff) manualUntil=performance.now()+220;
        if(Math.sign(diff)!==direction) { direction=Math.sign(diff); motion=0; }
        motion+=Math.abs(diff);
        if(y<=1) offset=0;
        else if(motion>7) offset=Math.min(height,Math.max(0,offset+diff));
        fraction=offset/height;
      }
      if(home()) paint();
    });
  }
  for(const name of ['touchmove','wheel','keydown']) addEventListener(name,e=>{
    if(!home() || e.target?.closest?.('[role="dialog"],#classic-reading,[contenteditable],input,textarea')) return;
    manualUntil=performance.now()+320;
  },{passive:true});
  addEventListener('scroll',()=>schedule(),{passive:true});
  addEventListener('resize',()=>schedule(true));
  const brandSelector=surface+','+logo+',svg,img,path,[data-testid="TwitterLogo"],[data-testid="XLogo"],[data-testid="xLogo"],[role="tablist"],[role="dialog"]';
  const refreshMark=records=>{
    if(!css.isConnected || (center && !center.isConnected) || (home() && !bird.isConnected && center)) {measure();return;}
    for(const record of records) {
      const target=record.target;
      if(target.closest?.('article,[data-classic-batch],#classic-bird,[data-classic-mark]')) continue;
      if(record.type==='attributes' && (target.matches(brandSelector) || replacements.has(target) || target.closest('header'))) { measure();return; }
      for(const node of [...record.addedNodes,...record.removedNodes]) {
        if(node.nodeType!==1 || node.matches('#classic-bird,[data-classic-copy],[data-classic-mark],article,[data-classic-batch]')) continue;
        if(node.matches(brandSelector) || node.querySelector(brandSelector)) { measure(); return; }
      }
    }
  };
  new MutationObserver(refreshMark).observe(root,{childList:true,subtree:true,attributes:true,
    attributeFilter:['href','aria-label','data-testid','d','alt','role']});
  document.addEventListener('classic-feed',measure);
  addEventListener('pageshow',measure);
  addEventListener('popstate',measure);
  window.classicHeader={
    correction(){manualUntil=0; last=Math.max(0,scrollY);},
    state(){return {height,hidden:fraction};},
    restore(value){fraction=Math.min(1,Math.max(0,Number(value)||0));offset=fraction*height;paint();}
  };
  measure();
  }
})();
"""#
}

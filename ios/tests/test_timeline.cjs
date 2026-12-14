const assert = require('node:assert/strict');
const fs = require('node:fs');
const { JSDOM } = require('jsdom');
const script = file => fs.readFileSync('ios/Twitter/'+file+'.swift','utf8').split('#"""')[1].split('"""#')[0];
const delay = () => new Promise(resolve=>setTimeout(resolve,260));

async function test() {
  const dom = new JSDOM(`<body>
    <div data-testid="DashDrawer"><nav><a href="https://ads.x.com/">Ads</a><a href="/settings">Settings</a></nav></div>
    <div id="ad" data-testid="cellInnerDiv"><article><span data-promoted="true">abc</span></article></div>
    <article><a href="/user/status/123"><time></time></a><div data-testid="videoPlayer"><video src="blob:abc"></video></div>
    <div data-testid="tweetText"><button>Post</button></div></article>
    <div data-testid="UserDescription"><button>Repost</button></div>
    <div data-testid="messageText"><button>Posts</button></div>
    <div contenteditable="true">Post</div>
    <div role="menuitem" id="undo">Desfazer repost</div>
    <div role="tab" id="counter" aria-label="12 Reposts">12 Publicações</div>
    <button id="dynamic" title="Quote post">Postar</button>
    <button id="platform" data-testid="platformName">X</button><button id="close">X</button>
    <div role="alert">Sua publicação foi enviada</div>
    <div data-testid="premiumBanner">Premium</div>
    <div data-testid="videoAd"><video></video></div></body>`,
    {url:'https://x.com/home',runScripts:'outside-only'});
  const w = dom.window;
  const first = selector => w.document.querySelector(selector);
  const feed = 'https://x.com/feed/HomeTimeline';
  const payload = () => ({data:{instructions:[{entries:[
    {entryId:'promoted-tweet-7'},
    {entryId:'tweet-123',content:{itemContent:{tweet_results:{result:{legacy:{id_str:'123',extended_entities:{media:[
      {type:'animated_gif',video_info:{variants:[{url:'https://video.twimg.com/low.mp4',bitrate:12},{url:'https://video.twimg.com/high.mp4',bitrate:128}]}}
    ]},verified:true,quoted_status_result:{promotedMetadata:{}},text:'Ads Post X'}}}}}},
    {entryId:'tweet-2',content:{itemContent:{promotedMetadata:{advertiser:2}}}},
    {entryId:'module-1',content:{items:[{item:{itemContent:{promoted_metadata:{}}}},{entryId:'organic'}]}},
    {entryId:'module-2',content:{items:[{entryId:'promoted-user-78'}]}},
    {entryId:'premium-upsell-1'},
    {entryId:'cursor-bottom'}
  ]},{entry:{entryId:'promoted-trend-1'}}],video:{preRollAds:[1],midRollAds:[2],postRollAds:[3],variants:[4]}}});
  w.Response = class {
    constructor(url) { this.url = url; }
    async json() { return payload(); }
    async text() { return JSON.stringify(payload()); }
  };
  w.XMLHttpRequest = class {
    readyState = 4; responseType = 'text'; responseURL = feed;
    get responseText() { return JSON.stringify(payload()); }
    get response() { return this.responseText; }
  };
  try {
    for (const name of ['TimelineScript','MediaPageScript','ClassicPageScript']) w.eval(script(name));
    for (const surface of ['HomeTimeline','HomeLatestTimeline','TweetDetail','Search','UserTweets','Explore','Video','Recommendations']) {
      const {data} = await new w.Response('https://x.com/feed/'+surface).json();
      assert.equal(data.instructions.length,1);
      const entries = data.instructions[0].entries;
      assert.deepEqual(entries.map(e=>e.entryId),['tweet-123','module-1','cursor-bottom']);
      assert.equal(entries[1].content.items.length,1);
      assert.deepEqual(data.video,{preRollAds:[],midRollAds:[],postRollAds:[],variants:[4]});
    }
    assert.equal(w.__classicTimeline.lookup('123')[0].urls[0],'https://video.twimg.com/high.mp4');
    assert.equal(w.__classicTimeline.lookup('123')[0].gif,true);
    const xhr = new w.XMLHttpRequest();
    assert.equal(JSON.parse(xhr.responseText).data.instructions[0].entries.length,3);
    assert.equal(xhr.responseText,xhr.response);
    for (const url of ['https://example.com/timeline','https://x.com/messages/timeline','https://x.com/auth/login']) {
      assert.deepEqual(await new w.Response(url).json(),payload());
    }
    await delay();
    assert.equal(first('#dynamic').textContent,'Tweet');
    assert.equal(first('#dynamic').title,'Quote Tweet');
    assert.equal(first('#counter').textContent,'12 Tweets');
    assert.equal(first('#counter').getAttribute('aria-label'),'12 Retweets');
    assert.equal(first('#undo').textContent,'Desfazer retweet');
    assert.equal(first('#platform').textContent,'Twitter');
    assert.equal(first('#close').textContent,'X');
    assert.equal(first('[role="alert"]').textContent,'Seu tweet foi enviado');
    assert.equal(first('[data-testid="tweetText"]').textContent,'Post');
    assert.equal(first('[data-testid="UserDescription"]').textContent,'Repost');
    assert.equal(first('[data-testid="messageText"]').textContent,'Posts');
    assert.equal(first('[contenteditable]').textContent,'Post');
    assert.equal(w.getComputedStyle(first('#ad')).height,'0px');
    assert(first('[data-classic-action="media"]'));
    assert(first('[data-classic-action="settings"]'));
    assert(first('[data-testid="videoAd"]').hasAttribute('data-classic-ad-hidden'));
    assert.equal(w.getComputedStyle(first('nav a')).display,'none');
    assert.notEqual(w.getComputedStyle(first('a[href="/settings"]')).display,'none');
    assert.equal(w.getComputedStyle(first('[data-testid="premiumBanner"]')).display,'none');
    const originals = ['Postar','Post','Posts','Publicação','Publicações','Repostar','Repost','Reposts',
      'Republicar','Republicações','Desfazer repost','Repostado','Citar publicação','Nova publicação','X'];
    const classic = ['Tweet','Tweet','Tweets','Tweet','Tweets','Retweet','Retweet','Retweets',
      'Retweet','Retweets','Desfazer retweet','Retweetado','Citar tweet','Novo tweet','Twitter'];
    const buttons = originals.map(label=>{
      const b = w.document.createElement('button');
      b.textContent=label;
      b.setAttribute('aria-label',label);
      if (label === 'X') b.dataset.testid='platformName';
      w.document.body.appendChild(b);
      first('[data-testid="tweetText"]').appendChild(b.cloneNode(true));
      return b;
    });
    await delay();
    assert.deepEqual(buttons.map(x=>x.textContent),classic);
    assert.deepEqual(buttons.map(x=>x.getAttribute('aria-label')),classic);
    assert.deepEqual([...first('[data-testid="tweetText"]').children].slice(1).map(x=>x.textContent),originals);
    first('#dynamic').textContent='Repostar';
    first('#ad span').removeAttribute('data-promoted');
    await delay();
    assert.equal(first('#dynamic').textContent,'Retweet');
    assert(!first('#ad').hasAttribute('data-classic-ad-hidden'));
    w.__TWITTER_CLASSIC__.update({classicTerms:false,hidePromoted:false,hidePremium:false});
    await delay();
    assert.deepEqual(buttons.map(x=>x.textContent),originals);
    assert.deepEqual(buttons.map(x=>x.getAttribute('aria-label')),originals);
    assert.equal(first('#dynamic').textContent,'Repostar');
    assert.equal(first('#dynamic').title,'Quote post');
    assert.deepEqual(JSON.parse(await new w.Response(feed).text()),payload());
    w.history.pushState(null,'','/i/flow/login');
    w.__TWITTER_CLASSIC__.update({classicTerms:true,hidePromoted:true,hidePremium:true});
    await delay();
    assert.deepEqual(await new w.Response(feed).json(),payload());
    assert.equal(first('#dynamic').textContent,'Repostar');
    console.log('Timeline, media, PT/EN and protected content fixtures passed');
  } finally { w.close(); }
}
module.exports = test;

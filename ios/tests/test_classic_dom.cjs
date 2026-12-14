const assert = require('node:assert/strict');
const fs = require('node:fs');
const { JSDOM } = require('jsdom');
const swift = fs.readFileSync('ios/Twitter/ClassicPageScript.swift','utf8');
const source = swift.split('#"""')[1].split('"""#')[0];
const dom = new JSDOM(`<!doctype html><body>
<div role="tablist"><button role="tab" aria-label="For you" aria-selected="true">For you</button><button id="following" role="tab" aria-label="Following" aria-selected="false">Following</button></div>
<li data-index="1" id="ad"><article data-testid="tweet"><div><span>Promoted</span></div><div data-testid="tweetText">Buy this</div></article></li>
<div id="pt" data-testid="cellInnerDiv"><article><span>Anúncio</span><div data-testid="tweetText">Compre</div></article></div>
<div id="organic" data-testid="cellInnerDiv"><article><div data-testid="User-Name"><span>Ad</span></div><div data-testid="tweetText"><span>Promoted</span></div><div data-testid="placementTracking"></div><video autoplay></video></article></div>
<div id="marker" data-testid="cellInnerDiv"><article><span data-testid="promotedIndicator"></span><div data-testid="tweetText">Ad</div></article></div>
<div id="quoted" data-testid="cellInnerDiv"><article><div data-testid="quoteTweet"><span>Ad</span></div><div data-testid="tweetText">Quoted content</div></article></div>
<li data-index="3" id="footer"><article><div data-testid="tweetText">Example</div><a class="x-link" target="_blank" href="https://example.org"><div>Ad from example.org</div></a></article></li>
<li data-index="4" id="disclosure"><div data-testid="cellInnerDiv"><article><div data-testid="tweetText">Example</div></article><div class="x-data-ad-disclosure"></div></div></li>
<li data-index="5" id="icon"><article><svg data-icon="icon-promoted-square-fill"></svg></article></li>
<div data-testid="cellInnerDiv" id="organiclink"><article><div data-testid="tweetText"><a target="_blank" href="https://example.org">Ad from example.org</a></div></article></div>
<li data-index="6" id="footerpt"><article><div data-testid="tweetText">Exemplo</div><a target="_blank" href="https://example.org"><div>Anúncio de example.org</div></a></article></li>
</body>`,{url:'https://x.com/home',runScripts:'outside-only'});
const {window:w}=dom;
const q=id=>w.document.getElementById(id);
const hidden=id=>q(id).hasAttribute('data-classic-ad-hidden');
const delay=()=>new Promise(r=>setTimeout(r,300));
let clicks=0;
q('following').addEventListener('click',()=>clicks++);
(async()=>{
  try {
    w.eval(source); await delay();
    assert(hidden('ad')); assert(hidden('pt')); assert(hidden('marker'));
    assert(!hidden('organic')); assert(!hidden('quoted')); assert(!hidden('organiclink'));
    assert(hidden('footer')); assert(hidden('footerpt')); assert(hidden('disclosure')); assert(hidden('icon'));
    assert.match(w.__TWITTER_CLASSIC__.diagnostic(),/Rodapés: 2/);
    assert.equal(clicks,0);
    const video=q('organic').querySelector('video');
    assert(!video.hasAttribute('autoplay')); assert(video.hasAttribute('playsinline'));
    q('ad').querySelector('span').textContent='Ordinary';
    await delay(); assert(!hidden('ad')); assert.equal(clicks,0);
    w.__TWITTER_CLASSIC__.update({hidePromoted:false},false);
    await delay(); assert(!hidden('pt')); assert(!hidden('marker')); assert(!hidden('footer')); assert(!hidden('icon'));
    w.__TWITTER_CLASSIC__.update({hidePromoted:true},false);
    await delay(); assert(hidden('pt')); assert(hidden('marker')); assert.equal(clicks,0);
    console.log('DOM fixtures passed');
    await require('./test_timeline.cjs')();
    await require('./test_reading.cjs')();
    await require('./test_unread.cjs')();
    await require('./test_playback.cjs')();
    await require('./test_grok.cjs')();
  } finally { w.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});

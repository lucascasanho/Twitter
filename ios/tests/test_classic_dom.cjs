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
    assert(!hidden('organic')); assert(!hidden('quoted'));
    assert.equal(clicks,1);
    const video=q('organic').querySelector('video');
    assert(!video.hasAttribute('autoplay')); assert(video.hasAttribute('playsinline'));
    q('ad').querySelector('span').textContent='Ordinary';
    await delay(); assert(!hidden('ad')); assert.equal(clicks,1);
    w.__TWITTER_CLASSIC__.update({hidePromoted:false},false);
    await delay(); assert(!hidden('pt')); assert(!hidden('marker'));
    w.__TWITTER_CLASSIC__.update({hidePromoted:true},false);
    await delay(); assert(hidden('pt')); assert(hidden('marker')); assert.equal(clicks,1);
    console.log('DOM fixtures passed');
  } finally { w.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});

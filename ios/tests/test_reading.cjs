const assert = require('node:assert/strict');
const fs = require('node:fs');
const {JSDOM} = require('jsdom');
const script = name=>fs.readFileSync('ios/Twitter/'+name+'.swift','utf8').split('#"""')[1].split('"""#')[0];
const delay = ()=>new Promise(resolve=>setTimeout(resolve,280));

module.exports = async function test() {
  const dom = new JSDOM('<main><div role="tablist"><button role="tab">Para você</button><button id="following" role="tab">Seguindo</button></div>'+
    '<div role="radiogroup"><button role="radio" id="popular" aria-checked="true">Popular</button><button role="radio" id="recent">Recente</button></div>'+
    '<article><div role="menu"><button role="menuitem">Popular</button><button role="menuitem">Recente</button></div></article></main>',
    {url:'https://x.com/home',runScripts:'outside-only',pretendToBeVisual:true});
  const w=dom.window, d=w.document, get=id=>d.getElementById(id);
  const controls=[];
  d.addEventListener('click',e=>controls.push(e.target.id));
  get('following').onclick=()=>get('following').setAttribute('aria-selected','true');
  get('recent').onclick=()=>{
    get('recent').setAttribute('aria-checked','true');
    get('popular').setAttribute('aria-checked','false');
    get('recent').textContent='Recente';
  };
  const tweet = (id,day,rank,extra={})=>({entryId:'tweet-'+id,sortIndex:rank,
    content:{itemContent:{...extra,tweet_results:{result:{rest_id:id,legacy:{created_at:'2026-01-'+day+'T12:00:00Z',favorite_count:100-day}}}}}});
  const cursor={entryId:'cursor-bottom',content:{value:'opaque'}};
  const module={entryId:'conversation',content:{items:[{entryId:'reply'}]}};
  const first='1900000000000000001', second='1900000000000000002';
  const payload=()=>({data:{home:{home_timeline_urt:{instructions:[{entries:[
    tweet('1',11,'40'),tweet(first,12,'30'),tweet(second,12,'20'),tweet(first,12,'10'),
    tweet('7',15,'9',{isRecommendation:true}),module,tweet('8',15,'8'),cursor
  ]}]}}}});
  const feed='https://x.com/fixture/HomeLatestTimeline';
  const entries=data=>data.data.home.home_timeline_urt.instructions[0].entries;
  w.Response=class {
    constructor(url,status=200) { this.url=url; this.status=status; this.headers={get:()=> '120'}; }
    async json() { return this.value || payload(); }
    async text() { return JSON.stringify(payload()); }
  };
  try {
    for (const name of ['TimelineScript','ClassicPageScript','ReadingScript']) w.eval(script(name));
    await delay(); await delay();
    assert.deepEqual(controls,[]);
    assert.equal(d.documentElement.dataset.classicFeed,'waiting');
    get('following').setAttribute('aria-haspopup','menu');
    get('following').click();
    await delay();
    assert.equal(d.documentElement.dataset.classicFeed,'popular');
    assert.deepEqual(controls,['following']);
    get('recent').click();
    await delay();
    assert.deepEqual(controls,['following','recent']);
    assert.equal(d.documentElement.dataset.classicFeed,'recent');
    const expected=['tweet-'+second,'tweet-'+first,'tweet-1','conversation','tweet-8','cursor-bottom'];
    for (let i=0;i<40;i++) {
      const values=entries(JSON.parse(await new w.Response(feed).text()));
      assert.deepEqual(values.map(v=>v.entryId),expected);
      assert.deepEqual(values.slice(0,3).map(v=>v.sortIndex),['40','30','20']);
      assert.deepEqual(values.at(-1),cursor);
      assert.deepEqual(values[3],module);
    }
    assert.deepEqual(await new w.Response('https://x.com/fixture/HomeTimeline').json(),payload());
    w.__TWITTER_CLASSIC__.update({preferFollowing:false});
    await delay();
    assert.deepEqual(await new w.Response(feed).json(),payload());
    w.__TWITTER_CLASSIC__.update({preferFollowing:true},true);
    await delay();
    const share=tweet('25',13,'1');
    const result=share.content.itemContent.tweet_results.result;
    result.legacy.retweeted_status_result={result:{rest_id:'20'}};
    result.core={user_results:{result:{core:{screen_name:'Share'}}}};
    const response=new w.Response(feed);
    const data=payload();
    entries(data).push(share);
    response.value=data;
    await response.json();
    assert.equal(w.__classicTimeline.share('20@share').id,'25');
    const time=Date.now();
    await new w.Response(feed,429).text();
    assert(+d.documentElement.dataset.classicRetry>=time+120000);
    get('recent').setAttribute('aria-checked','false');
    get('popular').setAttribute('aria-checked','true');
    get('recent').onclick=()=>{};
    w.__TWITTER_CLASSIC__.update({},true);
    await delay();
    assert.equal(d.documentElement.dataset.classicFeed,'popular');
    assert(!get('classic-reading'));
    assert.deepEqual(controls,['following','recent']);
    assert.deepEqual(await new w.Response(feed).json(),payload());
    w.history.pushState(null,'','/i/flow/login');
    w.__TWITTER_CLASSIC__.update({},true);
    await delay();
    assert(!get('classic-reading'));
    assert(!controls.includes('popular'));
    console.log('Reading: sort, rank slots, duplicates, cursor boundaries, manual opt-out, Popular and 429 passed');
  } finally { w.close(); }
};

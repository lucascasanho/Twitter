// Counts DOM operations in a fixed synthetic workload, not device latency.
const {JSDOM}=require('jsdom');
const fs=require('fs'),cp=require('child_process');
function script(name){
  const file='ios/Twitter/'+name+'.swift';
  const s=process.argv[2] ? cp.execFileSync('git',['show',process.argv[2]+':'+file],{encoding:'utf8'}) : fs.readFileSync(file,'utf8');
  return s.split('#"""')[1].split('"""#')[0];
}
(async()=>{
  const dom=new JSDOM('<main>'+Array.from({length:30},(_,i)=>'<article><div data-testid="tweetText">Texto</div><button data-testid="like"><span>'+i+'</span></button></article>').join('')+'</main>',
    {runScripts:'outside-only',url:'https://x.com/example'});
  const w=dom.window;
  try {
    const q=w.document.querySelectorAll.bind(w.document);
    let queries=0;
    w.document.querySelectorAll=s=>{queries++; return q(s);};
    for(const n of ['PlaybackScript','TimelineScript','MediaPageScript','ClassicPageScript','ComposerScript']) w.eval(script(n));
    await new Promise(r=>setTimeout(r,400));
    queries=0;
    for(let i=0;i<10;i++) {
      q('button span')[i].firstChild.data=String(i+50);
      await new Promise(r=>setTimeout(r,180));
    }
    console.log('document.querySelectorAll calls for ten count updates:',queries);
    if(!process.argv[2]) require('assert')(queries<30);
  } finally {w.close();}
})();

const assert = require('node:assert/strict');
const fs = require('node:fs');
const {JSDOM} = require('jsdom');
const source = fs.readFileSync('ios/Twitter/PlaybackScript.swift','utf8').split('#"""')[1].split('"""#')[0];

module.exports = async function testPlayback() {
  const {window:w} = new JSDOM('',{url:'https://x.com/home',runScripts:'outside-only'});
  try {
    const playing = new Set();
    const proto = w.HTMLMediaElement.prototype;
    Object.defineProperty(proto,'paused',{get(){return !playing.has(this);}});
    proto.play = async function() {playing.add(this);};
    proto.pause = function() {playing.delete(this);};
    w.eval(source);
    const v = w.document.createElement('video');
    v.autoplay = true;
    w.document.body.append(v);
    await assert.rejects(v.play(),{name:'NotAllowedError'});
    assert(v.muted && v.paused && !v.autoplay);
    v.muted = false;
    assert(v.muted);
    const audio = new w.Audio();
    await assert.rejects(audio.play(),{name:'NotAllowedError'});
    assert.equal(playing.size,0);
    v.src = 'https://video.twimg.com/tweet_video/abc.mp4';
    await v.play();
    assert(!v.paused && v.muted && v.playsInline);
    v.src = 'https://video.twimg.com/ext_tw_video/123/player.mp4';
    await new Promise(r=>setTimeout(r,10));
    assert(v.paused);
    w.history.pushState({},'', '/user/status/42');
    v.muted = false;
    await v.play();
    assert(!v.paused && !v.muted);
    w.history.replaceState({},'', '/home?tab=following');
    assert(v.paused && v.muted);
    console.log('Playback: first video, audio, silent GIF, recycled player and return to home passed');
  } finally { w.close(); }
};

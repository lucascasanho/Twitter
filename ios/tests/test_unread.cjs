const assert = require('node:assert/strict');
const fs = require('node:fs');
const {JSDOM} = require('jsdom');
const source = fs.readFileSync('ios/Twitter/UnreadScript.swift','utf8').split('#"""')[1].split('"""#')[0];

module.exports = async function testUnread() {
  for (const url of ['http://x.com/', 'https://x.com.evil.invalid/', 'https://x.com:8000/']) {
    const {window} = new JSDOM('',{url, runScripts:'outside-only'});
    window.eval(source);
    assert.equal(window.classicUnread, undefined);
    window.close();
  }
  const {window:w} = new JSDOM(
    '<article><nav><a href="/messages">990</a></nav></article><nav id="nav"></nav>',
    {url:'https://x.com/home',runScripts:'outside-only'});
  try {
    const seen = [];
    w.webkit = {messageHandlers:{unread:{postMessage(v) {seen.push(JSON.stringify(v));}}}};
    w.eval(source);
    const nav = w.document.querySelector('#nav');
    const read = () => JSON.parse(JSON.stringify(w.classicUnread.read()));
    assert.equal(read(),null);
    w.document.title = '(7) Página inicial / X';
    assert.deepEqual(read(),{activity:7,messages:null});
    nav.innerHTML = '<a href="/messages" data-count="3">Mensagens</a>';
    assert.deepEqual(read(),{activity:4,messages:3});
    w.document.title = 'Home / X';
    assert.deepEqual(read(),{activity:0,messages:3});
    w.document.title = '';
    nav.innerHTML = '<a data-testid="AppTabBar_Notifications_Link" aria-label="Notificações (2 não lidas)"></a>';
    assert.deepEqual(read(),{activity:2,messages:null});
    nav.innerHTML += '<a href="/i/chat" aria-label="Messages"><span>20+</span>Messages</a>';
    assert.deepEqual(read(),{activity:2,messages:20});
    nav.innerHTML = '<a href="/notifications">Notifications</a><a data-testid="AppTabBar_DirectMessage_Link" aria-label="Unread messages"></a>';
    assert.deepEqual(read(),{activity:0,messages:1});
    nav.lastChild.setAttribute('aria-label','Direct Messages (5 unread)');
    w.classicUnread.watch(true);
    const delay = ms => new Promise(resolve => setTimeout(resolve,ms));
    await delay(2000);
    nav.lastChild.setAttribute('aria-label','Messages');
    await delay(300);
    nav.lastChild.setAttribute('aria-label','Messages (5 unread)');
    await delay(600);
    assert.deepEqual(seen,['{"activity":0,"messages":5}']);
    nav.firstChild.innerHTML = '<span>3</span>';
    await delay(950);
    assert.equal(seen[1],'{"activity":3,"messages":5}');
    w.classicUnread.watch(false);
    nav.innerHTML = '';
    w.history.pushState({},'', '/i/flow/login');
    assert.deepEqual(read(),{logout:true});
    await delay(300);
    assert.equal(seen.length,2);
    console.log('Unread DOM fixtures passed');
  } finally { w.close(); }
};

const assert = require('node:assert/strict');
const fs = require('node:fs');
const {JSDOM} = require('jsdom');
const source = fs.readFileSync('ios/Twitter/GrokScript.swift','utf8').split('#"""')[1].split('"""#')[0];

module.exports = async function testGrok() {
  const {window:w} = new JSDOM('<main><form><textarea placeholder="Ask Grok"></textarea><button aria-label="Send"></button></form></main>',
    {url:'https://grok.com/',runScripts:'outside-only'});
  try {
    w.HTMLElement.prototype.getClientRects = () => [{}];
    Object.defineProperty(w.HTMLElement.prototype,'innerText',{get(){return this.textContent;}});
    const step = new w.Function('phase','request','tag',source);
    const run = phase => step(phase,'Revise a mensagem do tweet','TW123');
    const box = w.document.querySelector('textarea');
    let submits = 0;
    w.document.querySelector('form').onsubmit = e=>{e.preventDefault();submits++;};
    box.placeholder = 'Descreva uma imagem';
    assert.equal(run('send'),'image');
    assert.equal(box.value,'');
    box.placeholder = 'Ask Grok';
    box.value = 'other text';
    assert.equal(run('send'),'busy');
    assert.equal(submits,0);
    box.value = '';
    assert.equal(run('send'),'filled');
    assert.equal(box.value,'Revise a mensagem do tweet');
    assert.equal(run('confirm'),'sent');
    assert.equal(run('confirm'),'sent');
    assert.equal(submits,1);
    w.history.pushState({},'', '/c/123');
    assert.equal(run('send'),'wait');
    const main = w.document.querySelector('main');
    main.innerHTML = '<p>TW888INICIO Velha TW888FIM</p><p>TW123INICIO Nova</p>';
    assert.equal(run('reply'),'wait');
    main.lastChild.textContent += ' TW123FIM';
    assert.equal(run('reply'),'answer:Nova');
    w.history.pushState({},'', '/imagine');
    assert.equal(run('reply'),'wait');
    assert.equal(run('send'),'wait');
    console.log('Grok text flow: image mode, existing input, single send, reply isolation passed');
  } finally { w.close(); }
};

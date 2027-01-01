// Run the original web client with a slow, closed, or unresponsive PhoneKit.
'use strict';
const fs = require('node:fs'), vm = require('node:vm'), assert = require('node:assert/strict');
const source = fs.readFileSync(process.argv[2] || 'scripts/phone_kit/apps/connection/app.js','utf8');
const flush = () => new Promise(resolve => setImmediate(resolve));
class El {
  constructor() { this.children=[]; this.style={}; this.dataset={}; }
  append(...nodes) { this.children.push(...nodes); }
  replaceChildren(...nodes) { this.children=nodes; }
  contains(el) { return this===el || this.children.some(e=>e.contains(el)); }
  setAttribute() {}
  querySelectorAll() { return []; }
  find(title) { return this.textContent===title ? this : this.children.map(x=>x.find(title)).find(Boolean); }
}
async function launch(...replies) {
  const calls=[], timers=[], ui={}, handlers={}, settings=new El();
  settings.dataset.tab='settings';
  const document={createElement:()=>new El(),querySelectorAll:()=>[settings],querySelector:q=>ui[q]??=new El()};
  const phone={on:(k,f)=>handlers[k]=f,async call(method){
    calls.push(method);
    const next=replies.shift();
    if (next instanceof Error) throw next;
    return next;
  }};
  vm.runInNewContext(source,{phone,document,window:{addEventListener(){}},setInterval:()=>1,clearInterval(){},
    setTimeout:(f,ms)=>timers.push([f,ms])});
  await flush();
  return {calls,handlers,ui,settings,timers,async tick(delay){
    assert.equal(timers.length,1);
    const [f,d]=timers.shift();
    assert.equal(d,delay); f(); await flush();
  }};
}
(async()=>{
  const valid={contacts:[],deck:[],contactVersion:'ok',developer:false};
  const fail=Error('host not ready');
  let t=await launch(fail,null,valid,fail);
  assert.equal(t.calls.length,1); await t.tick(500); await t.tick(1500);
  assert.ok(t.ui['#content'].find('No new profiles'));
  assert.deepEqual(t.calls,Array(3).fill('connection.state'));
  t.settings.onclick();
  t.ui['#content'].find('Turn on developer mode').onclick();
  await flush();
  assert.equal(t.calls.length,4); assert.equal(t.calls.at(-1),'connection.developer');assert.equal(t.timers.length,0);
  t=await launch(fail,fail,fail,fail);
  await t.tick(500); await t.tick(1500);
  assert.match(t.ui['#status'].textContent,/Connection unavailable/);
  t.ui['#refresh'].onclick();await flush();
  assert.equal(t.calls.length,4);assert.equal(t.timers.length,0);
  t=await launch(fail,valid);
  t.ui['#refresh'].onclick();await flush();await t.tick(500);
  assert.equal(t.calls.length,2);
  t=await launch(fail,valid);
  t.handlers.close();await t.tick(500);assert.equal(t.calls.length,1);
  t=await launch(fail,fail,valid);
  t.handlers.close();t.handlers.open({});await flush();
  assert.equal(t.timers.length,2);t.timers.shift()[0]();await flush();assert.equal(t.calls.length,2);
  await t.tick(500);assert.equal(t.calls.length,3);assert.ok(t.ui['#content'].find('No new profiles'));
  t=await launch(fail,valid);
  t.settings.onclick();await flush();await t.tick(500);
  assert.equal(t.calls.length,2);
  console.log('PASS startup retries, failed host, single write and cancellation on refresh, navigation and reopen');
})().catch(e=>{console.error(e);process.exitCode=1});

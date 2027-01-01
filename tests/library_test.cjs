// node library_test.cjs scripts/phone_kit/apps/connection/app.js
// Execute the actual IIFE and its bridge calls, polling and action handlers.
'use strict';
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const source = fs.readFileSync(process.argv[2] || 'scripts/phone_kit/apps/connection/app.js','utf8');
const flush = () => new Promise(resolve => setImmediate(resolve));
class Element {
  constructor(tag) {
    this.tag = tag;
    this.children = [];
    this.hidden = this.disabled = false;
    this.className = this.textContent = '';
    this.attrs = new Map();
    this.dataset = {};
    this.style = {};
    this.scrollTop = this.scrollHeight = this.clientHeight = 0;
  }
  setAttribute(k,v) { this.attrs.set(k,v); }
  getAttribute(k) { return this.attrs.get(k) ?? null; }
  removeAttribute(k) { this.attrs.delete(k); }
  append(...nodes) { this.children.push(...nodes); }
  replaceChildren(...nodes) { this.children = nodes; }
  contains(el) { return el === this || this.children.some(e => e.contains(el)); }
  nodes() { return [this,...this.children.flatMap(x => x.nodes())]; }
  querySelectorAll(s) {
    assert.equal(s,'[data-action]');
    return this.nodes().filter(n => n.dataset.action);
  }
}
async function check(library,height=600) {
  const ui={}, calls=[], handlers={};
  const tabs=['discover','contacts','settings'].map(tab=>{
    const el=new Element('button'); el.dataset.tab=tab; return el;
  });
  const document={createElement:t=>new Element(t),querySelectorAll:()=>tabs,
    querySelector:k=>ui[k]??=new Element(k)};
  const phone={on:(k,f)=>handlers[k]=f,async call(name){
    calls.push(name); return {contacts:[],deck:[],developer:false,contactVersion:'v1'};
  }};
  const window={innerHeight:height,connectionLibrary:library,addEventListener:(k,f)=>handlers[k]=f};
  vm.runInNewContext(source,{document,phone,window,setInterval:()=>1,clearInterval:()=>{}});
  await flush();
  tabs[2].onclick();
  const nodes=()=>ui['#content'].nodes();
  const get=t=>nodes().find(e=>e.tag==='button'&&e.textContent===t);
  const has=t=>nodes().some(e=>e.textContent===t);
  const tap=t=>{const b=get(t);assert.ok(b&&!b.disabled,t);b.onclick();};
  const filter=key=>nodes().find(e=>e.dataset.filter===key).onclick();
  const rows=()=>nodes().filter(e=>e.className==='shelfRow');
  const back=()=>{let taken=false;handlers['phone-back']({preventDefault:()=>taken=true});assert.ok(taken);};
  const finish=()=>{back();assert.ok(get('Animation library'));assert.deepEqual(calls,['connection.state']);};
  tap('Animation library');
  assert.ok(ui.nav.hidden&&!ui['#back'].hidden);
  return {ui,calls,handlers,get,has,tap,filter,rows,back,finish};
}
async function test(){
  const empty=await check();
  assert.ok(empty.has('No animation index is available. Your chats and plans still work.'));
  empty.finish();
  const packs=[{name:'Stock',installed:1,access:'Installed'},{name:'Imports',installed:0,access:'Review'}];
  const original=['Indexed','Transition','Incomplete','Skipped'].map((status,i)=>
    ({id:'s'+i,category:'Walk',surface:'Ground',actors:2,status,pack:'Stock'}));
  const old=await check({version:'1',packs,scenes:original});
  assert.equal(old.rows().length,1);assert.ok(old.has('s0'));
  old.filter('status');old.tap('Skipped (1)');assert.ok(old.has('s3'));
  old.tap('Reset');assert.ok(old.has('s0'));
  old.rows()[0].onclick();assert.ok(!old.has('Flow')&&!old.has('Roles'));
  old.back();old.finish();
  const noFlow=await check({scenes:[{id:'a',status:'Inspect'}, {id:'b',status:'Catalogued'}]});
  assert.equal(noFlow.rows().length,2);noFlow.finish();
  const one=await check({scenes:[{id:'solo',status:'Single',flow:'Single pass → End'}, {id:'parked',status:'Catalogued'}]});
  one.filter('status');one.tap('Single (1)');assert.ok(one.has('solo')&&!one.has('parked'));
  one.rows()[0].onclick();assert.ok(one.has('Single pass → End'));one.back();one.finish();
  let reads=0;
  const scenes=Array.from({length:6114},(_,i)=>({
    id:'local_'+i,name:'Scene '+i,roles:i%2?'Alternate':'Pair',category:'Walk',actors:2,pack:'Imports',
    surface:i%4===0?'Floor':'Bench',flow:'Arrival → Greeting → End',notes:'Check spacing',
    get status(){reads++;return i<600?'Sequence':i<6000?'Catalogued':'Inspect';}
  }));
  const p=await check({version:'2',packs,scenes:[...original,...scenes]},480);
  assert.ok(p.has('600 results  /  6118 total')&&p.has('Scene 0'));
  assert.ok(p.ui['#status'].textContent.includes('114 to inspect'));
  assert.equal(p.rows().length,3);
  const first=p.get('Next'),count=reads;
  p.handlers.focus(first);first.onclick();
  assert.ok(p.has('Scene 3'));assert.equal(p.get('Next').getAttribute('autofocus'),'');
  first.onclick();assert.ok(p.has('Scene 3'),'stale pager');
  p.tap('+100');assert.ok(p.has('Scene 303'));
  p.tap('+100');assert.ok(p.has('Scene 599')&&p.get('Next').disabled);
  p.tap('−100');p.tap('−100');assert.ok(p.has('Scene 0')&&p.get('Prev').disabled);
  assert.ok(reads-count<100,'paging should not rescan the scene list');
  p.filter('surface');p.tap('Floor (150)');
  p.filter('roles');p.tap('Pair (150)');
  p.tap('Next');assert.ok(p.has('Scene 12'));
  const stale=p.rows()[0];stale.onclick();
  assert.ok(p.has('Arrival → Greeting → End')&&p.has('Check spacing')&&p.has('local_12'));
  p.back();stale.onclick();assert.ok(p.has('Scene 12')&&!p.has('Scene ID'));
  p.tap('Reset');assert.ok(p.has('6118 results  /  6118 total'));
  p.filter('roles');p.tap('Alternate (3057)');assert.ok(p.has('3057 results  /  6118 total'));
  p.filter('roles');p.tap('All roles');
  p.filter('status');p.tap('Inspect (114)');assert.ok(p.has('Scene 6000'));
  p.tap('+10');assert.ok(p.has('Scene 6030'));
  p.tap('Packs (2)');p.rows()[1].onclick();p.tap('Browse pack');
  assert.ok(p.has('6114 results  /  6118 total')&&p.has('Scene 0'));
  p.finish();
  console.log('PASS read-only library, legacy and 6114 imports, roles, surface, cached paging, focus and back');
}
test().catch(e=>{console.error(e);process.exitCode=1;});

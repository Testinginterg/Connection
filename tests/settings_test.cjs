// node settings_test.cjs scripts/phone_kit/apps/connection/app.js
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
async function test() {
 const ui={}, tabs=['discover','contacts','settings'].map(tab=>{
   const el=new Element('button'); el.dataset.tab=tab;return el;
 });
 const doc={createElement:tag=>new Element(tag),querySelectorAll:()=>tabs,
  querySelector:q=>ui[q]??=new Element(q)};
 const calls=[], handlers={};
 let current={contactVersion:'live',contacts:[],developer:false,deck:[],
  outfit:{revision:'A',mode:'auto',known:1,items:[{hash:'FF263EB5',label:'t-shirt'}],
    mix:{casual:65,sporty:15,smart:0,street:20}}};
 const phone={on:(k,f)=>handlers[k]=f,async call(name,...args){
  if(name!=='connection.state') calls.push([name,...args]);
  if(name==='connection.developer') {
   assert.equal(args[1],current.contactVersion);
   current.developer=args[0];current.contactVersion=args[0]?'test':'live';
   current.contacts=args[0]?[{id:'contact-800000000000001',name:'Taylor',points:100}]:[];
  }
  if(name==='connection.garment'){
   assert.equal(args[0],current.outfit.items[0].hash);
   assert.equal(args[1],current.outfit.revision);
   current.outfit.items[0].tag=args[2]==='auto'?null:args[2];
   current.outfit.revision+='x';
  }
  return structuredClone(current);
 }};
 vm.runInNewContext(source,{document:doc,phone,window:{addEventListener(){}},setInterval:()=>5,clearInterval:()=>{}});
 await flush();
 tabs[2].onclick();
 const contents=()=>ui['#content'].nodes(), value=s=>contents().some(n=>n.textContent===s);
 const button=s=>contents().find(n=>n.tag==='button'&&n.textContent===s);
 assert.ok(value('65%')&&value('0%')&&value('20%')&&value('15%'));
 button('Review items').onclick();
 contents().find(n=>n.className==='piece').onclick();
 const old=button('Smart');
 old.onclick(); old.onclick(); await flush();
 assert.deepEqual(calls,[['connection.garment','FF263EB5','A','smart']]);
 button('Reset to automatic').onclick();await flush();
 assert.deepEqual(calls.at(-1),['connection.garment','FF263EB5','Ax','auto']);
 const toggle=button('Turn on developer mode');
 assert.equal(toggle.getAttribute('role'),'switch');
 assert.equal(toggle.getAttribute('aria-checked'),'false');
 toggle.onclick(); await flush();
 assert.equal(ui['.brand'].dataset.testing,'yes');
 assert.ok(!button('Manage contacts') && button('Test contacts'));
 assert.equal(button('Turn off developer mode').getAttribute('aria-checked'),'true');
 old.onclick();toggle.onclick();
 assert.equal(calls.length,3);
 button('Test contacts').onclick();
 assert.ok(value('Taylor'));
 tabs[2].onclick();button('Turn off developer mode').onclick();await flush();
 assert.deepEqual(calls.at(-1),['connection.developer',false,'test']);
 assert.equal(ui['.brand'].dataset.testing,'no');
 assert.ok(button('Manage contacts'));
 console.log('PASS phone wardrobe, overrides, developer toggle, isolated controls and stale clicks');
}
test().catch(e=>{console.error(e);process.exitCode=1;});

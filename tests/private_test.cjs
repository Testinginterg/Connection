// node private_test.cjs scripts/phone_kit/apps/connection/app.js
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
const person = {id:'contact-a',name:'Taylor',points:72,canHangout:true,personality:'playful',
  style:'vintage',favorite:'music',messages:[{text:'See you there.'}],activity:false};
const meeting = {at:1250,open:true,hold:true,time:'20:50',hasPoint:true,place:'Canal Room'};
const scheduled = {...person,plan:'hangout',meeting,nearby:false,canJoin:false,
  atMeetingPin:false,meetingDistance:435,waitingAtVenue:false,arrivalStage:'summoning'};
const outing = {id:person.id,name:person.name,kind:'hangout',phase:'together',token:'activity.1',
  companion:'Walking with you',relaxed:false,waiting:false,canWait:true,checking:false};
async function open(initial) {
  let snapshot = initial, now = 1000, pulse;
  const ui = {}, handlers = {}, writes = [];
  const document = { createElement:tag=>new Element(tag), querySelectorAll:()=>[],
    querySelector:q=>ui[q] ??= new Element(q) };
  const phone = {
    on:(name,fn)=>handlers[name]=fn,
    async call(name,...args) {
      if (name === 'connection.profile') return structuredClone(snapshot);
      if (name !== 'connection.state') writes.push([name,...args]);
      return {contacts:[structuredClone(snapshot)],openContact:person.id,activity:structuredClone(snapshot.activity)};
    }
  };
  vm.runInNewContext(source,{document,phone,window:{addEventListener(){}},Date:{now:()=>now},
    setInterval:fn=>(pulse=fn,1), clearInterval:()=>pulse=null});
  await flush();
  const nodes = () => ui['#content'].nodes();
  const cls = name => nodes().find(n => n.className.split(' ').includes(name));
  const btn = name => nodes().find(n => n.tag === 'button' && n.textContent === name);
  assert.ok(btn('Plans'),ui['#status'].textContent);
  btn('Plans').onclick();
  assert.equal(cls('messages'),undefined,'no hidden chat tree in Plans');
  return {ui,cls,btn,writes,handlers,
    load: fresh => {snapshot=fresh;},
    async poll(fresh) {
      snapshot=fresh;
      now+=5000;
      pulse();
      await flush();
      assert.notEqual(ui['#status'].textContent,'Could not update. Select Refresh to try again.');
    }};
}
async function tests() {
  const ready={...person,canInvite:true,nearby:true,unlock:'Test scene',clockReady:true,secondsUntilText:0,remainingTexts:0,hourLimited:true,
    dialogue:{topics:[],choices:[],waiting:false}};
  for (const button of ['Private invitation','Ask for Test scene']) {
    const special=button!=='Private invitation';
    for (const guard of [{pendingReply:true},{privateBlock:'Wait before asking again.'},
      {dialogue:{active:{label:'Our dance',turn:2,total:3},topics:[],choices:[]}},
      {secondsUntilText:1},{clockReady:false}]) {
      const p=await open({...ready,...guard});
      if (special) p.btn('Profile').onclick();
      const blocked=p.btn(button);
      assert.ok(blocked,button+' missing');
      assert.equal(blocked.disabled,true,button+' permitted with '+JSON.stringify(guard));
      blocked.onclick();
      assert.equal(p.writes.length,0);
      await p.poll(ready);
      assert.equal(p.btn(button).disabled,false,'button not enabled after conversation');
      const old=p.btn(button);
      await p.poll({...ready,privateBlock:'Finish your conversation before inviting them.'});
      old.onclick();
      assert.equal(p.writes.length,0,'stale button wrote during a conversation');
    }
    const p=await open(ready);
    if (special) p.btn('Profile').onclick();
    p.btn(button).onclick();
    await flush();
    assert.deepEqual(p.writes,[[special?'connection.special':'connection.invite',ready.id]]);
  }
  console.log('PASS both private buttons respect active conversations, legacy quota removal, double taps and stale clicks');
}
tests().catch(e=>{console.error(e);process.exitCode=1;});

// node private_ui.cjs PATH_TO_APP.JS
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
      return {developer:snapshot.developer === true,contacts:[structuredClone(snapshot)],openContact:person.id,activity:structuredClone(snapshot.activity)};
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
const ready = {...person,canInvite:true,nearby:true,unlock:'Test scene',clockReady:true,
  secondsUntilText:0,dialogue:{topics:[],choices:[],waiting:false}};
const trial = {...ready,developer:true,activity:outing,testInviteToken:outing.token};
const date = {...outing, date:{title:'An evening out',completed:false,scenes:[],history:[]}};
const actions = [['Private invitation','invite'],['Ask for Test scene','special']];
function blocked(p,why) {
  for (const [name] of actions) {
    const b=p.btn(name);
    if (!b) continue;
    assert.ok(b.disabled, name+' permitted despite '+why);
    b.onclick();
  }
  assert.deepEqual(p.writes,[], why);
}
async function tests() {
  for (const [label,fn] of actions) {
    for (const activity of [outing,date]) {
      for (const showProfile of fn==='special'?[false,true]:[false]) {
        const p=await open({...trial,activity});
        if (showProfile) p.btn('Profile').onclick();
        const control=p.btn(label);
        assert.ok(control && !control.disabled,label+' unavailable during trial');
        control.onclick();
        control.onclick();
        await flush();
        assert.deepEqual(p.writes,[['connection.'+fn,person.id,activity.token]]);
      }
    }
    for (const developer of [false,true]) {
      const p=await open({...ready,developer});
      if (fn==='special') p.btn('Profile').onclick();
      p.btn(label).onclick();
      await flush();
      assert.deepEqual(p.writes,[['connection.'+fn,person.id]],'idle call signature changed');
    }
  }
  for (const activity of [outing,date]) {
    const p=await open({...trial,developer:false,outingInvites:true,activity});
    const invite=p.btn('Private invitation');
    assert.ok(invite && !invite.disabled);
    invite.onclick(); invite.onclick(); await flush();
    assert.deepEqual(p.writes,[['connection.invite',person.id,activity.token]]);
  }
  const past={...ready,perception:2,tastes:[{like:true,label:'Dancing',actions:'dance'}],
    shared:[{place:'The Pier',surface:'none',mood:'positive',minute:741,date:true,delta:2,appeal:2,steps:[{action:'dance',scene:'unlisted'}]}],
    followups:[{title:'Our dance',detail:'Remember our dance at the pier?',topic:'p:one',discussed:false},
    {title:'Old story',detail:'Yesterday',topic:'',discussed:true}]};
  const view=await open(past);
  view.btn('Profile').onclick();
  const contains=text=>view.ui['#content'].nodes().some(e=>e.textContent===text);
  assert.ok(contains('What they enjoy')&&contains('The Pier')&&contains('Dancing'));
  view.btn('History').onclick();
  const expand=view.btn('Follow-ups (1)');expand.onclick();
  assert.ok(contains('Yesterday')&&!view.btn('Old story'));
  const first=view.btn('Our dance');first.onclick();
  assert.deepEqual(view.writes,[]);assert.ok(contains('Remember our dance at the pier?'));
  const send=view.btn('Send message');
  send.onclick();send.onclick();first.onclick();await flush();
  assert.deepEqual(view.writes,[['connection.text',person.id,'p:one']]);
  const delayed=await open({...past,pendingCount:1});
  delayed.btn('History').onclick(); delayed.btn('Follow-ups (1)').onclick(); delayed.btn('Our dance').onclick();
  assert.ok(!delayed.btn('Send message') && !delayed.writes.length);
  for (const guard of [{developer:false},{canInvite:false},{nearby:false},{danceActive:true},
      {pendingReply:true},{pendingCount:1},{planPending:true},{typing:true},{branchPending:true},
      {privateBlock:'Finish texting first.'},{dialogue:{waiting:true,topics:[],choices:[]}},
      {dialogue:{active:{label:'About us',turn:2,total:3},topics:[],choices:[]}},
      {secondsUntilText:8},{clockReady:false},{testInviteToken:undefined},{testInviteToken:'wrong'},
      {activity:{...outing,id:'someone-else'}},{activity:{...outing,kind:'drive'}},
      {activity:{...outing,checking:true}},{activity:{...outing,waiting:true}},
      {activity:{...outing,handState:'holding'}},{activity:{...date,handState:'invited'}},
      ...['boarding','riding','following','separated','waiting'].map(phase=>({activity:{...date,phase}}))]) {
    const p=await open({...trial,...guard});
    blocked(p,JSON.stringify(guard));
    p.btn('Profile').onclick();
    blocked(p,'profile '+JSON.stringify(guard));
  }
  const locked=await open({...trial,unlock:undefined});
  assert.ok(!locked.btn(actions[1][0]) && !locked.btn(actions[0][0]).disabled,'special requires an unlock');
  for (const profile of [false,true]) {
    const p=await open({...trial,testInviteToken:null,testInviteHint:'Stand on level ground.'});
    if (profile) p.btn('Profile').onclick();
    const hasHint=text=>p.ui['#content'].nodes().some(n=>!n.hidden&&n.textContent===text);
    assert.ok(hasHint('Stand on level ground.'));
    blocked(p,'coordinator blocked');
    await p.poll({...trial,testInviteToken:null,testInviteHint:'Release hands first.'});
    assert.ok(hasHint('Release hands first.'),'stale coordinator hint');
    await p.poll(trial);
    const stale=p.btn(actions[1][0]);
    assert.equal(stale.disabled,false,'did not re-enable when ready');
    await p.poll({...trial,activity:{...outing,token:'new'},testInviteToken:'new'});
    stale.onclick();
    assert.deepEqual(p.writes,[],'old session sent an invitation');
    p.btn(actions[1][0]).onclick();
    await flush();
    assert.deepEqual(p.writes,[['connection.special',person.id,'new']]);
  }
  const countdown=await open({...trial,secondsUntilText:1});
  blocked(countdown,'text cooldown');
  await countdown.poll(trial);
  assert.equal(countdown.btn('Private invitation').disabled,false,'cooldown stayed blocked');
  const expired=await open(trial);
  const old=expired.btn('Private invitation');
  await expired.poll({...trial,testInviteToken:null});
  old.onclick();
  blocked(expired,'revoked invitation token');
  console.log('PASS developer invitations, ordinary calls, same-contact outing token, chat, clock, safety and live updates');
}
tests().catch(e=>{console.error(e);process.exitCode=1;});

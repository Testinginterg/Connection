-- Use the release's actual roster, scoring, developer, and storage code.
local Core,Store=modules.connection_core,modules.connection_store
local function noop() end
local function low() return 0 end
local function high() return .999 end
local currentPlayer="0xFBF1DAE41545B75D"
local state=Core.new()
local real=state
local stateByPlayer={[currentPlayer]=state}
local dirty,storeBlocked,gameMinute=false,false,745
local diagnosticTimes,diagnosticsClock,diagnostic={},1,noop
local serial,writes,smss,fail=0,0,0,false
local function token() serial+=1;return string.format("%032x",serial) end
local function version() return B.version(state,currentPlayer) end
local Phone={incoming=function()smss+=1;return true end}
local phoneLink={}
local vise={gameui={notice=noop},log=noop,storage={set=function(key,data)
 assert(key=="connection_v1" and Store.unpack(data))
 writes+=1;return not fail
end}}
local companion={unproject=noop,bonds=B}
local Arrival={canProxy=function(c)return c.matched and c.model=="civilian"end,cancel=noop}
local Names={fixed=function(x)return x=="named"end}
local Rendezvous={jason=function(m)return m==currentPlayer end,home=function(s,key,me,op)
 assert(s~=real and s~=state and key==currentPlayer and op=="set")
 if me=="unsafe" then return false end
 s.meetHome={x=5,y=0,z=-3};return true
end}
local dateEnv={busy=function()return false end}
local Portrait,Voice,SpeechScore,Beacon={cancel=noop},{cancel=noop},{clear=noop},{clear=noop}
local Greet,Discovery={new=function()return {}end},{new=function()return {}end}
local resetStreet,closeGroup,hidePrompt=noop,noop,noop
local selfie,arrivals={},{}
local activity,releaseRide,pendingInvite,meetJob,group,portraits,voice,speechScore,safe,pos,beacon
local handles,live,candidate,greet,discovery,speechTarget,speechUntil,openContact,openUntil,nextMessages,nextSync,nextPoll,nextStyle
-- SAVE
local status,backend
local function player()return "player"end
local who="guest"
local function liveFor(id,me) if me==player() and handles[who]==id then return who end end
local function hexHandle(h)return h end
local Selfie={cancel=noop}
-- TRIAL
local t=companion.trial
local function switch(enable)
 local note=t.set(enable,version())
 assert((state._trial~=nil)==enable,note)
end
local function add(m)
 local c=Core.profile(real,low,"app")
 c.model=m;c.outfit="32"
 return c
end
local a=add("civilian")
assert(Core.offer(real,a,"smart",low,nil,false,2))
a.memory={key="my-resident",count=1,score=3}
a.messages={{who="them",text="Real chat"}}
a.texting={lastMinute=740,nextAt=5,sends={740},queue={{topic="hello",text="Real reply",due=2}}}
real.styles={current="casual"}
real.garments={["aabbccdd"]="sporty"}
a.rewardCarry=399
local hidden=add("named")
local card=add("civilian")
local other=add("civilian")
other.mission=true
local original=version()
for _,bad in ipairs({"false",0,{},1}) do t.set(bad,original);assert(state==real) end
t.set(true,"stale");assert(state==real)
activity={};t.set(true,original);assert(state==real);activity=nil
releaseRide={};t.set(true,original);assert(state==real);releaseRide=nil
arrivals.bound={};t.set(true,original);assert(state==real);arrivals.bound=nil
storeBlocked=true;t.set(true,original);assert(state==real);storeBlocked=false
dirty=true;fail=true;t.set(true,original);assert(state==real and dirty and writes==1)
fail=false;switch(true)
assert(writes==2 and not dirty and version()~=original and #state.contacts==2)
assert(not Core.get(state,a.id) and not Core.get(state,card.id))
local c=Core.get(state,state.contacts[1])
assert(c.preferenceId==a.id and c.id~=a.id and c.messages~=a.messages and #c.messages==0)
assert(not c.memory and not c.texting and not c.meeting and not c.rewardCarry)
local function validID(id)
 assert(type(id)=="string" and #id<=24 and id:match("^contact%-[1-9]%d*$"))
 assert(tonumber(id:sub(9))>=8000000000000 and tonumber(id:sub(9))*19<2^52 and not real.profiles[id])
end
for _,id in ipairs(state.contacts) do validID(id) end
assert(state.contacts[1]~=state.contacts[2])
assert(state.garments~=real.garments and state.garments["aabbccdd"]=="sporty")
assert(Core.score(c)==100 and Core.can(c,"selfie") and Core.can(c,"hangout") and Core.can(c,"ask"))
assert(B.unlocked(c) and Core.public(c).canInvite)
-- Run the coordinator against the isolated roster and a synchronous mock bridge.
do
 local function notify(msg) status=msg end
 local ready=true
 local function gate() return ready end
 companion.handSafe=gate
 dateEnv.pairReady=gate;dateEnv.pair=gate;dateEnv.ready=gate
 dateEnv.busy=function()return pendingInvite~=nil end
 handles={[who]=c.id}
 local listener,requests,pumps,cancels=1,0,0,0
 local events={}
 vise.log=function(line)
  if line:find(" emit / ",1,true) then table.insert(events,line) end
 end
 local result
 vise.events={on=function(event,fn)
  if event=="connection.ostim.result" then result=fn end
 end,emit=function(event,p)
  if event=="connection.ostim.request" then
   assert(p.agreed and p.player==player() and p.partner==who)
   requests+=1
  elseif event=="connection.ostim.pump" then pumps+=1
  elseif event=="connection.ostim.cancel" then cancels+=1;return 0 end
  if listener=="throw" then error("mock native event error") end
  return listener
 end}
 -- BRIDGE
 local function reset(date)
  activity={id=c.id,me=player(),h=who,token=token(),kind="hangout",phase="together",proxy={}}
  if date then activity.date={} end
  state.clock+=5;diagnosticsClock+=5;c.messages={};c.texting=nil;c.lastPrivateInvite=nil
  return {c.id,activity.token}
 end
 local function send(a,special)
  assert(companion.testInvitation(c,who,activity)==a[2])
  companion.askPrivate(a,special)
  local q=assert(pendingInvite,status)
  assert(q.trialJob==activity and q.session==a[2] and q.agreed==nil)
  assert(q.packet.animation==(if special then B.unlocked(c) else nil))
  return q
 end
 for _,special in ipairs({false,true}) do
  local a=reset(special)
  companion.askPrivate({c.id,"old"},special);assert(not pendingInvite)
  companion.askPrivate({c.id},special);assert(not pendingInvite)
  ready=false;companion.askPrivate(a,special);assert(not pendingInvite);ready=true
  local q=send(a,special)
  local count=requests
  result({key=q.packet.key,state="active",message="premature"})
  assert(not q.active and stepInvite(player(),false,true) and requests==count)
  assert(stepInvite(player(),false,false) and requests==count+1)
  result({key="stale",state="failed",message="stale"});assert(pendingInvite==q)
  result({key=q.packet.key,state="active",message="playing"});assert(q.active)
  diagnosticsClock+=1
  assert(stepInvite(player(),false,false) and requests==count+1)
  result({key=q.packet.key,state="ended",message="ended"});assert(not pendingInvite)
 end
 assert(pumps==2)
 -- A native listener need not increment the Lua delivery count. The bridge
 -- may answer after several pumps, and only the current key can advance it.
 for _,special in ipairs({false,true}) do
  local q=send(reset(special),special)
  local count,prior,stops=requests,pumps,cancels
  events={}
  listener=0
  assert(stepInvite(player(),false,false) and pendingInvite==q and not q.active)
  local deadline=q.by
  result({key="old",state="active",message="stale"})
  result({state="ready",message="status"})
  assert(not q.active and not q.providerReplied)
  diagnosticsClock+=.25
  assert(stepInvite(player(),false,false) and pumps==prior+1 and pendingInvite==q)
  result({key=q.packet.key,state="pending",message="preparing"})
  assert(q.providerReplied and not q.active and q.by==deadline)
  diagnosticsClock=deadline-.25
  assert(stepInvite(player(),false,false) and q.by==deadline and requests==count+1)
  result({key=q.packet.key,state="active",message="playing"})
  diagnosticsClock+=1
  assert(stepInvite(player(),false,false) and q.active and pendingInvite==q)
  result({key=q.packet.key,state="ended",message="finished"})
  assert(not pendingInvite and cancels==stops and requests==count+1)
  assert(#events==2 and events[1]=="[Connection] private request emit / 0"
   and events[2]=="[Connection] private pump emit / 0")
 end
 for _,why in ipairs({"silent","pending","actor","throw","false","pump error"}) do
  local q=send(reset(true),false)
  local count,stops=requests,cancels
  events={}
  listener=0
  if why=="throw" then listener="throw"
  elseif why=="false" then listener=false
  else
   local start=diagnosticsClock
   assert(stepInvite(player(),false,false) and pendingInvite==q and q.by==start+15)
   if why=="actor" then handles[who]=nil
   elseif why=="pump error" then listener="throw";diagnosticsClock+=.25
   else
    result({key=if why=="pending" then q.packet.key else "stale",state="pending",message="waiting"})
    diagnosticsClock=start+14.75
    assert(stepInvite(player(),false,false) and q.by==start+15)
    diagnosticsClock=start+15
   end
  end
  assert(not stepInvite(player(),false,false) and not pendingInvite,why)
  assert(cancels==stops+1 and requests==count+1,why)
  if why=="silent" then assert(status=="No reply from the OStim bridge.")
  elseif why=="pending" then assert(status=="OStim did not start in time.")
  elseif why=="actor" then assert(status=="Your outing changed.")
  else
   assert(status=="OStim bridge unavailable.")
   if why=="pump error" then assert(#events==2 and events[2]=="[Connection] private pump emit / error")
   elseif why=="throw" then assert(#events==1 and events[1]=="[Connection] private request emit / error")
   else assert(#events==1 and events[1]=="[Connection] private request emit / false") end
  end
  result({key=q.packet.key,state="active",message="late"})
  assert(not pendingInvite and status~="late")
  listener=1;handles[who]=c.id
 end
 vise.log=noop
 print("PASS asynchronous native zero count, one request, silent expiry, actor loss and emit errors")
 for _,why in ipairs({"ended","changed","actor","unsafe","late","failure","timeout"}) do
  local a=reset(true)
  local q=send(a,false)
  if why=="ended" then activity=nil
  elseif why=="changed" then activity.token="next"
  elseif why=="actor" then handles[who]=nil
  elseif why=="unsafe" then ready=false
  elseif why=="late" then diagnosticsClock+=21
  elseif why=="failure" then
   assert(stepInvite(player(),false,false))
   result({key=q.packet.key,state="failed",message="provider failed"})
  else assert(stepInvite(player(),false,false));diagnosticsClock+=16 end
  assert(not stepInvite(player(),false,false) and not pendingInvite,why)
  ready=true;listener=1;handles[who]=c.id
 end
 local a=reset(true)
 activity.date.work={}
 companion.askPrivate(a,false);assert(not pendingInvite)
 activity.date.work=nil
 local originalTrial=state._trial
 state._trial=nil
 assert(t.dateRoll()==math.random)
 companion.askPrivate(a,false);assert(not pendingInvite)
 state._trial=originalTrial
 activity=nil
 print("PASS developer private invitation, phone close, stale outing, actor checks, missing bridge, failure, expiry and completion")
end

assert(t.incoming(c.id,"Test") and smss==0)
local initial=Core.textView(state,c,gameMinute,true).dialogue
assert(initial and initial.topics[1] and #initial.topics[1].id<=96)
assert(t.point("unsafe")==nil)
local p=t.point("safe")
assert(p.x==5 and p.place and not state.meetHome and not real.meetHome)
for _,kind in ipairs({"hangout","drive","date"}) do
 local sent
 if kind=="date" then sent=Core.phoneAsk(state,c,t.dateRoll(),gameMinute)
 else sent=Core.phonePlan(state,c,kind,low,gameMinute) end
 assert(sent)
 state.clock=c.texting.queue[1].due
 local message=assert(Core.advanceReply(state,c,gameMinute,p))
 assert(c.meeting.at>gameMinute)
 local reply=t.now(c,message)
 assert(c.meeting.at==gameMinute and c.messages[#c.messages].text==reply)
 assert(Core.meeting(c,gameMinute).open and (c.dateAccepted==true)==(kind=="date"))
 assert(Core.cancelPlan(c))
end
state.styles.current="street"
state.garments["aabbccdd"]="smart"
dirty=true;save()
assert(not dirty and writes==2 and real.styles.current=="casual")
assert(real.garments["aabbccdd"]=="sporty" and a.rewardCarry==399)
local packet=assert(Store.unpack(assert(Store.pack(stateByPlayer))))[currentPlayer]
assert(not packet._trial and #packet.contacts==1 and packet.profiles[a.id].messages[1].text=="Real chat")
companion.cleanupJob={};t.set(false,version());assert(state~=real);companion.cleanupJob=nil
local stale=version()
switch(false)
assert(state==real and version()==original and writes==2 and not Core.get(state,c.id))
assert(a.texting.queue[1].text=="Real reply" and a.memory.score==3 and Core.score(a)==2)
assert(not a.learnedPrivate and card.attempted==false)
assert(t.incoming(a.id,"Normal") and smss==1)
switch(true)
t.set(false,stale);assert(state~=real and not Core.get(state,c.id))
switch(false)
-- A first-time player can use Discover to build a temporary roster.
real=Core.new();state=real;stateByPlayer[currentPlayer]=real
switch(true)
assert(#state.contacts==0)
local d=Core.profile(state,low,"app")
t.identify(state,d)
validID(d.id)
d.rewardCarry=343
assert(t.offer(state,d,d.style,high,nil,false,1))
assert(Core.score(d)==100 and B.unlocked(d) and Core.public(d).canInvite and not d.rewardCarry)
switch(false)
assert(not next(real.profiles) and #real.contacts==0 and real.next==1)
print("PASS developer sandbox, isolated saves and SMS, instant plans, animation eligibility, fresh contacts and stale action guards")

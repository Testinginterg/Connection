
local M,N,V,G,X,Z=string.rep("M",16),string.rep("N",16),string.rep("V",16),string.rep("G",16),string.rep("X",16),string.rep("\0",16)
local function fixture()
 local j=H.new("c","drive",N,M,"0x2","9")
 j.token="test"
 local w={driver=M,vMe=V,vNpc=Z,slot=-2,group=Z,guard=false,seatAttempt=-2,aim=Z,speed=0,occupants={},logs={},calls={},target=false,unknown={},frightened=false}
 local d={me=M,partner=C,formationAvailable=true}
 d.valid=function(h) return type(h)=="string" and #h==16 and h~=Z end
 d.groupValid=d.valid
 d.bound=function(id,h)return id=="c" and h==N end
 d.distance=function()return 2 end
 d.model=function(h)return h==N and "0x2" or "0x9" end
 d.outfit=function(h)return "9" end
 d.safePed=function(h,me)return h==N and me==M end
 d.unarmed=function(me)return true end
 d.trace=function(key,msg)w.logs[#w.logs+1]=key.." "..msg end
 d.safe=function(name,sig,h,a,...)
   local k=name:match("::(.+)$")
   if w.unknown[k] then return nil end
   if k=="GET_VEHICLE_PED_IS_USING" then if h==N then return w.vNpc else return w.vMe end end
   if k=="IS_PED_SITTING_IN_VEHICLE" then if h==N then return w.slot>=0 else return w.vMe==V end end
   if k=="GET_ENTITY_SPEED" then return h==V and w.speed or 1 end
   if k=="IS_PED_ON_FOOT" then if h==N then return w.slot<0 else return w.vMe==Z end end
   if k=="GET_VEHICLE_PED_IS_ENTERING" then return h==N and w.aim or Z end
   if k=="GET_SEAT_PED_IS_TRYING_TO_ENTER" then return h==N and w.seatAttempt or -2 end
   if k=="IS_PED_FLEEING" then return h==N and w.frightened end
   if k=="_GET_PARTNER_PED" then return Z end
   if k=="GET_SCRIPT_TASK_STATUS" then return 7 end
   if k=="GET_PED_GROUP_INDEX" then if h==N then return w.group else return G end end
   if k=="DOES_GROUP_EXIST" then return h==G end
   if k=="GET_PED_AS_GROUP_LEADER" then return M end
   if k=="IS_PED_GROUP_MEMBER" then return w.group==a end
   if k=="_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS" then return w.guard end
   if k=="IS_ENTITY_A_VEHICLE" then return h==V end
   if k=="GET_ENTITY_MODEL" then return d.model(h) end
   if k=="IS_THIS_MODEL_A_CAR" or k=="IS_VEHICLE_DRIVEABLE" or k=="IS_VEHICLE_ON_ALL_WHEELS" then return true end
   if k=="GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS" then return 3 end
   if k=="GET_VEHICLE_MODEL_NUMBER_OF_SEATS" then return 4 end
   if k=="GET_DRIVER_OF_VEHICLE" then return w.driver end
   if k=="GET_PED_IN_VEHICLE_SEAT" then if a==-1 then return w.driver else return w.occupants[a] or (w.slot==a and N or Z) end end
   if k=="IS_VEHICLE_SEAT_FREE" then return not w.occupants[a] and a~=w.slot end
   if k=="GET_VEHICLE_DOOR_LOCK_STATUS" then return 1 end
   if k=="IS_PED_JACKING" then return w.jacking==true end
   return false
 end
 d.task=function(name,sig,h,a,...)
   local k=name:match("::(.+)$")
   w.calls[k]=(w.calls[k] or 0)+1
   if k=="SET_PED_AS_GROUP_MEMBER" and not w.delayed then w.group=a end
   if k=="REMOVE_PED_FROM_GROUP" and not w.failed then w.group=Z end
   if k=="SET_BLOCKING_OF_NON_TEMPORARY_EVENTS" then w.guard=a end
   return true
 end
 local function run(n)
  local a,b
  for i=1,n do a,b=H.tick(j,.25,d) end
  return a,b
 end
 return w,j,d,run
end
local function settle()
 local w,j,d,t=fixture()
 t(15)
 assert(j.formation and j.seat==0 and j.ride and w.guard)
 w.vNpc=V;w.slot=0;w.speed=8;t(1)
 assert(j.aboard and j.phase=='riding')
 return w,j,d,t
end

local function zero(w,k) assert((w.calls[k] or 0)==0,k) end

for _,gap in ipairs({"none","player","contact","vehicle","entry","foot","attempt"}) do
 local w,j,d,t=settle()
 local valid=d.valid
 d.valid=function(h)return h~=V and valid(h) end
 w.vNpc=Z;w.vMe=Z;w.slot=-2;w.speed=0
 if gap~="none" then
  if gap=="player" then w.vMe=nil end
  if gap=="contact" then w.vNpc=nil end
  if gap=="vehicle" then w.unknown.GET_VEHICLE_PED_IS_USING=true end
  if gap=="entry" then w.unknown.GET_VEHICLE_PED_IS_ENTERING=true end
  if gap=="foot" then w.unknown.IS_PED_ON_FOOT=true end
  if gap=="attempt" then w.aim=X end
  t(12)
  assert(j.ride==V and j.aboard and w.guard and not j.ended,gap)
  w.vNpc=Z;w.vMe=Z;w.aim=Z;w.unknown={}
 end
 t(4)
 assert(not j.ended and j.phase=="together" and not j.ride and not j.aboard and not j.rideTarget,gap)
 assert(not w.guard and not j.rideGuard and not j.rideCheck,gap)
 zero(w,"TASK_LEAVE_VEHICLE")
end
print("PASS 311 lost car, unknown reads and pending entry remain distinct")

do
 local w,j,d=settle()
 w.speed=0;w.unknown.GET_PED_GROUP_INDEX=true
 for _=1,239 do assert(not H.release(j,d,.25)) end
 w.speed=4
 for _=1,320 do assert(not H.release(j,d,.25)) end
 w.speed=0
 for _=1,239 do assert(not H.release(j,d,.25)) end
 assert(H.release(j,d,.25) and j.parkedTimeout)
 assert(not C.detach(j,d,"passenger released"))
 for _=1,23 do assert(not C.cleanup(j,d,.25)) end
 assert(C.cleanup(j,d,.25) and w.group==G and w.guard)
 zero(w,"REMOVE_PED_FROM_GROUP");zero(w,"TASK_LEAVE_VEHICLE")
end
for _,mode in ipairs({"temporary","transfer","during cleanup"}) do
 local w,j,d=settle()
 w.speed=0;w.unknown.GET_PED_GROUP_INDEX=true
 for _=1,12 do assert(not H.release(j,d,.25)) end
 if mode=="during cleanup" then
  for _=13,239 do assert(not H.release(j,d,.25)) end
  assert(H.release(j,d,.25))
  assert(not C.detach(j,d,"passenger released"))
  w.unknown={}
  assert(C.cleanup(j,d,.25) and not w.guard and w.group==Z)
  zero(w,"TASK_LEAVE_VEHICLE")
 elseif mode=="transfer" then
  w.unknown={};w.group=X
  assert(H.release(j,d,.25))
  assert(C.cleanup(j,d,.25) and w.guard and w.group==X)
  zero(w,"TASK_LEAVE_VEHICLE");zero(w,"REMOVE_PED_FROM_GROUP")
 else
  w.unknown={}
  for _=1,3 do assert(not H.release(j,d,.25)) end
  zero(w,"TASK_LEAVE_VEHICLE")
  assert(not H.release(j,d,.25) and w.calls.TASK_LEAVE_VEHICLE==1)
 end
end
print("PASS 311 continuously parked timeout, deferred restoration, temporary group gaps and transfer")

for _,grouped in ipairs({true,false}) do
 for _,mode in ipairs({"getter","setter","no effect","readback","permanent","external","transfer","exit pending"}) do
  local w,j,d,t=fixture()
  d.formationAvailable=grouped
  local safe,task=d.safe,d.task
  local reads,writes=0,0
  d.safe=function(name,sig,h,...)
   if name=="PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS" then
    reads+=1
    if mode=="permanent" or (reads==1 and (mode=="getter" or mode=="external" or mode=="transfer"))
      or (reads==2 and (mode=="readback" or mode=="exit pending")) then return nil end
   end
   return safe(name,sig,h,...)
  end
  d.task=function(name,sig,h,value,...)
   if name=="PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS" and value==true then
    writes+=1
    if writes==1 and mode=="setter" then return false end
    if writes==1 and mode=="no effect" then return true end
   end
   return task(name,sig,h,value,...)
  end
  t(1)
  assert(not j.rideCheck and not j.rideGuard,mode)
  if mode=="readback" or mode=="exit pending" then assert(j.ridePending and w.guard,mode) end
  if mode=="exit pending" then
   H.stop(j,nil)
   assert(C.cleanup(j,d,.25) and not j.ridePending and not w.guard)
  else
   if mode=="external" then w.guard=true end
   if mode=="transfer" then w.group=X end
   t(20)
   if mode=="permanent" then
    assert(reads>=2 and reads<=6 and writes==0 and not j.rideCheck and not j.rideGuard)
   elseif mode=="external" then
    assert(j.rideCheck and not j.rideGuard and writes==0 and C.detach(j,d,"end") and w.guard)
   elseif mode=="transfer" then
    assert(w.group==X and writes==0 and not w.guard and j.ended)
   else
    assert(j.rideCheck and j.rideGuard and w.guard and not j.ridePending,mode)
    if mode=="setter" or mode=="no effect" then assert(writes==2,mode) else assert(writes==1,mode) end
    assert(C.detach(j,d,"end") and not w.guard)
   end
  end
 end
end
print("PASS 311 passenger guard retry rate, write confirmation, fallback, foreign and pre-existing guards")

do
 local w,j,d,t=fixture()
 local r,visible=2,true
 d.distance=function()return r end
 d.inSight=function()return visible end
 w.vMe=Z;w.driver=Z;j.kind="hangout"
 t(2)
 assert(C.command(j,d,j.id,j.token,"wait"))
 for _,far in ipairs({60,55,25.01,math.huge}) do
  r=far
  assert(not C.command(j,d,j.id,j.token,"resume"))
  assert(j.waiting and not j.rejoining)
 end
 r=60;t(60)
 assert(not j.ended and j.waiting and j.phase=="holding")
 r=25
 assert(C.command(j,d,j.id,j.token,"resume"))
 assert(not C.reunited(j,d))
 t(1)
 assert(not j.ended and j.rejoining and not j.waiting and not C.reunited(j,d))
 r=2;visible=false;t(2)
 assert(not C.reunited(j,d))
 visible=true
 w.unknown.GET_VEHICLE_PED_IS_USING=true
 assert(not C.reunited(j,d))
 w.unknown={}
 assert(C.reunited(j,d))
 assert(C.command(j,d,j.id,j.token,"wait") and not j.rejoining)
 assert(not C.reunited(j,d))
 assert(C.command(j,d,j.id,j.token,"resume"))
 r=60;t(1)
 assert(j.ended and not C.reunited(j,d))
end
print("PASS 311 resume distance gate, visible reunion, fresh wait and failed return")

do
 local bonds=(function()
-- @bonds
 end)()
 local w,j,companion,t=fixture()
 companion.bonds=bonds
 companion.permit=function()return true end
 local state={contacts={"c","d"},profiles={c={id="c",matched=true},d={id="d",matched=true}}}
 local currentPlayer="p"
 local stateByPlayer={p=state}
 local writes,cancels=0,0
 local Store={pack=function(s)return s end,report=function()end}
 local vise={storage={set=function()writes+=1;return true end}}
 local Progress={reset=function()end}
 local Arrival={cancel=function()cancels+=1 end}
 local arrivals={seen={},bound={c=state.profiles.c}}
 local storeBlocked,status,dirty,openContact,openUntil,meetJob
 local activity,releaseRide,pendingDance,pendingInvite
 local dance,selfie,beacon={},{},{}
 local function syncPhone()end
 local function snapshot()return {} end
-- @finish
-- @remove
 local function remove(id)
  local v=bonds.version(state,currentPlayer)
  if id then return companion.removeContact("connection.deleteContact",{id,v}).removedCount end
  return companion.removeContact("connection.deleteAll",{v}).removedCount
 end
 t(6)
 w.failed=true
 companion.finish(j,"end")
 assert(companion.cleanupJob==j and j.formation)
 assert(remove("c")==0 and remove(nil)==0 and writes==0 and cancels==0)
 assert(remove("d")==1 and writes==1 and cancels==0)
 assert(state.profiles.c.matched and #state.contacts==1)
 w.failed=false
 assert(C.cleanup(j,companion,.25))
 companion.cleanupJob=nil
 assert(remove(nil)==1 and writes==2 and cancels==1 and #state.contacts==0)
end
print("PASS 311 actual Finish and Delete functions protect only the actor under cleanup")


-- Extend the passenger fixture with the on-foot readings used by both
-- the ordinary walk and the longer return. The mock never moves the NPC.
local function walkingPair(range)
 local w,j,d,tick=fixture()
 w.vMe=Z;w.driver=Z;w.distance=range;w.pace=1;w.routes={}
 j.kind="hangout"
 d.distance=function()return w.distance end
 d.permit=function(a)return a==j and not w.revoked end
 d.unarmed=function()return not w.armed end
 local read,task=d.safe,d.task
 d.safe=function(name,sig,h,...)
  if name=="ENTITY::GET_ENTITY_SPEED" and h==M then return w.pace end
  if name=="PED::GET_RELATIONSHIP_BETWEEN_PEDS" then
   if w.unreadable then return nil end
   return if w.hostile then 5 else 3
  end
  if name=="PED::IS_PED_IN_COMBAT" then return w.combat==true end
  if name=="PED::_IS_PED_INTIMIDATED" then return w.scared==true end
  if name=="PLAYER::_IS_SWITCH_PARTNER_ACTIVE" then return w.switch==true end
  return read(name,sig,h,...)
 end
 d.task=function(name,sig,h,a,...)
  if name=="TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY" then
   local x,y,z,speed,ms,tolerance=...
   if h~=N or a~=M or w.group~=Z or w.revoked or w.scared or w.combat or w.vMe~=Z or w.vNpc~=Z
     or j.waiting or j.motion or j.distress or j.ended or j.formation then w.unsafe=true end
   table.insert(w.routes,{speed=speed,t=j.t,ms=ms,radius=math.sqrt(x*x+y*y+z*z)+tolerance})
  end
  return task(name,sig,h,a,...)
 end
 return w,j,d,tick
end
do
 local w,j,d,t=walkingPair(6)
 t(1);assert(j.formation and w.group==G)
 w.pace=0
 for i=1,9 do w.distance=6-i*.3;t(1) end
 assert(w.group==G and #w.routes==0,"dismissed a guest still approaching")
 w.distance=1.8;t(6)
 assert(w.group==Z and not j.formation and j.phase=="together","standing invites blocked")
 w.distance=3.3;t(1)
 assert(#w.routes==1 and w.routes[1].radius<2.5 and not w.unsafe)
end
do
 local w,j,d,t=walkingPair(2)
 t(1);w.distance=9;t(1)
 assert(not j.formation and w.group==Z and j.offsetReturn and #w.routes==1)
 assert(w.routes[1].speed>2 and w.routes[1].ms<3000)
 w.distance=6;t(28)
 assert(not j.formation and w.calls.SET_PED_AS_GROUP_MEMBER==1 and #w.routes>=3)
 for i=2,#w.routes do
  local gap=w.routes[i].t-w.routes[i-1].t
  assert(gap>=1.5 and gap<w.routes[i-1].ms/1000,"task spam or idle gap")
 end
 w.distance=2;t(1)
 assert(j.formation and w.group==G and not j.offsetReturn and not w.unsafe)
end
do
 local w,j,d,t=walkingPair(2)
 t(1);local earned=j.seconds
 w.distance=48;t(1)
 assert(w.group==Z and #w.routes==1 and j.regrouping and C.label(j)=="Catching up")
 for i=1,64 do w.distance=48-i*.3;t(1) end
 assert(not j.ended and j.phase=="separated" and j.seconds==earned and not j.creditSent)
 w.distance=8;t(4)
 assert(j.phase=="following" and not j.formation and j.offsetReturn)
 w.distance=2;t(1)
 assert(j.phase=="together" and not j.regrouping and not j.offsetReturn and not w.unsafe)
 zero(w,"TASK_ENTER_VEHICLE");zero(w,"TASK_STAND_STILL")
end
for _,mode in ipairs({"stationary","sideways","slow"}) do
 local w,j,d,t=walkingPair(50)
 local limit=if mode=="slow" then 120 else 48
 for i=1,limit do
  w.distance=if mode=="slow" then 50-i*.1 elseif mode=="sideways" then 50+i%2*.5 else 50
  t(1)
  assert(j.ended==(if i==limit then true else nil),mode)
 end
 assert(not w.unsafe and j.seconds==0 and #w.routes>0 and #w.routes<limit/4)
end
for _,mode in ipairs({"wait","vehicle","entering","boarding","threat","combat","armed","hostile","unknown",
 "switch","date","handover","meeting","permission","foreign","uncertain","pause","boundary"}) do
 local w,j,d,t=walkingPair(34)
 if mode=="wait" then assert(C.command(j,d,j.id,j.token,"wait"))
 elseif mode=="vehicle" then w.vMe=V
 elseif mode=="entering" then w.aim=V
 elseif mode=="boarding" then j.enter=V
 elseif mode=="threat" then w.scared=true
 elseif mode=="combat" then w.combat=true
 elseif mode=="armed" then w.armed=true
 elseif mode=="hostile" then w.hostile=true
 elseif mode=="unknown" then w.unreadable=true
 elseif mode=="switch" then w.switch=true
 elseif mode=="date" then j.date={work={}}
 elseif mode=="handover" then j.motion="gift"
 elseif mode=="meeting" then j.meetingOnly=true
 elseif mode=="permission" then w.revoked=true
 elseif mode=="foreign" then w.group=X
 elseif mode=="uncertain" then w.unknown.GET_VEHICLE_PED_IS_ENTERING=true
 elseif mode=="pause" then d.paused=true
 else w.distance=55.1 end
 t(4)
 assert(#w.routes==0 and j.seconds==0 and not j.regrouping,mode)
 if mode=="wait" then assert(j.waiting and not j.ended and j.phase=="holding") end
 if mode=="threat" then
  assert(j.distress and j.phase=="space")
  w.scared=false;t(7);assert(#w.routes==0)
  t(1);assert(#w.routes==1 and not j.distress and not w.unsafe)
 end
 if mode=="combat" or mode=="foreign" or mode=="boundary" then assert(j.ended,mode) end
end
print("PASS on-foot regroup, standing invites, progress timeout, shared movement and safety gates")

-- The native follower AI can bring a passenger back while the driver
-- remains in the seat. Model the seat independently of task dispatch.
do
 local function hold(j,d,n)
  for _=1,n do assert(not H.release(j,d,.25),"release finished early") end
 end
 for _,mode in ipairs({"date","hangout","drive","reject","error","no group"}) do
  local w,j,d,t=settle()
  if mode=="date" then j.date={};j.kind="hangout" end
  if mode=="hangout" then j.kind="hangout" end
  if mode=="no group" then
   w.speed=0;assert(C.detach(j,d,"fixture"))
   w.speed=8;w.calls.REMOVE_PED_FROM_GROUP=nil
  end
  local joins,entries=w.calls.SET_PED_AS_GROUP_MEMBER,w.calls.TASK_ENTER_VEHICLE
  local task=d.task
  d.task=function(name,sig,h,v,...)
   if name=="TASK::TASK_LEAVE_VEHICLE" then
    if h~=N or v~=V or w.speed>0 or w.group~=Z or j.formation or w.slot~=0 then w.badExit=true end
    task(name,sig,h,v,...)
    if mode=="error" then error("host threw after dispatch") end
    return mode~="reject"
   end
   return task(name,sig,h,v,...)
  end
  hold(j,d,40)
  w.speed=0;hold(j,d,3)
  zero(w,"TASK_LEAVE_VEHICLE");zero(w,"REMOVE_PED_FROM_GROUP")
  hold(j,d,1)
  assert(not w.badExit and w.calls.TASK_LEAVE_VEHICLE==1 and not w.guard and w.group==Z,mode)
  if mode=="no group" then zero(w,"REMOVE_PED_FROM_GROUP")
  else assert(w.calls.REMOVE_PED_FROM_GROUP==1) end
  hold(j,d,36) -- more than two former retry intervals
  assert(w.calls.TASK_LEAVE_VEHICLE==1,mode)
  if mode=="reject" or mode=="error" then
   hold(j,d,11);assert(H.release(j,d,.25) and j.parkedTimeout)
  else
   w.vNpc=Z;w.slot=-2;w.aim=V
   hold(j,d,2) -- an entry target is not a confirmed dismount
   w.aim=Z;w.slot=0;w.vNpc=V;hold(j,d,4)
   w.slot=-2;w.vNpc=Z;assert(H.release(j,d,.25))
  end
  t(24)
  assert(w.calls.TASK_LEAVE_VEHICLE==1 and w.calls.TASK_ENTER_VEHICLE==entries
   and w.calls.SET_PED_AS_GROUP_MEMBER==joins and not j.formation,mode)
 end
 -- The group mutation can itself unseat the passenger or be delayed.
 for _,change in ipairs({"rolling","unseated","seat","foreign","delay","stale","uncertain"}) do
  local w,j,d=settle()
  local task=d.task
  d.task=function(name,...)
   local ok=task(name,...)
   if name=="PED::REMOVE_PED_FROM_GROUP" then
    if change=="rolling" then w.speed=5
    elseif change=="unseated" then w.vNpc=Z;w.slot=-2
    elseif change=="seat" then w.slot=1
    elseif change=="foreign" then w.group=X
    elseif change=="delay" then w.group=G
    elseif change=="stale" then j.token="replacement"
    else w.unknown.GET_PED_IN_VEHICLE_SEAT=true end
   end
   return ok
  end
  w.speed=0;hold(j,d,4)
  zero(w,"TASK_LEAVE_VEHICLE")
  if change=="delay" then
   w.group=Z;hold(j,d,5)
   assert(w.calls.TASK_LEAVE_VEHICLE==1 and w.calls.REMOVE_PED_FROM_GROUP==1)
  elseif change=="rolling" or change=="uncertain" then
   hold(j,d,12);zero(w,"TASK_LEAVE_VEHICLE")
  elseif change~="seat" then
   assert(H.release(j,d,.25),change)
  end
 end
 -- A native climb started before End may finish late. It must not start
 -- a second boarding task or cause an exit while the vehicle is moving.
 do
  local w,j,d,t=fixture()
  t(16)
  assert(not j.aboard and j.ride and w.calls.TASK_ENTER_VEHICLE==1)
  w.aim=V;hold(j,d,60)
  w.aim=Z;w.slot=0;w.vNpc=V;w.speed=8;hold(j,d,12)
  zero(w,"TASK_LEAVE_VEHICLE");zero(w,"REMOVE_PED_FROM_GROUP")
  w.speed=0;hold(j,d,4)
  assert(w.calls.TASK_LEAVE_VEHICLE==1 and w.calls.TASK_ENTER_VEHICLE==1 and w.group==Z)
 end
 print("PASS parked manual End, release before exit, no reboard, stale seat, late boarding and one-shot dispatch")
end

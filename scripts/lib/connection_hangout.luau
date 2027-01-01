-- Accepted outings may temporarily share an existing player formation. No story-partner changes.
-- Crew and Living Leonida supplied examples of the VISE native signatures.
local Hangout={}
local NONE=string.rep("\0",16)
local function number(v) return type(v)=="number" and v==v and v>=0 and v<math.huge end
local function present(v) return type(v)=="string" and #v>0 end

function Hangout.new(id,kind,h,me,model,outfit)
 if not present(id) or not present(h) or not present(me) or h==me or not present(model)
  or model:match("^0[xX]0+$") or not present(outfit) or (kind~="drive" and kind~="hangout") then return nil end
 return {id=id,kind=kind,h=h,me=me,model=model,outfit=outfit,seconds=0,phase="waiting",t=0,
         nextWalk=0,nextBoard=0,nextExit=0,away=0}
end

local function same(j,d)
 return d and d.me==j.me and d.valid(j.me) and d.safePed(j.h,j.me)
    and (not d.bound or d.bound(j.id,j.h)==true)
    and d.model(j.h)==j.model and d.outfit(j.h)==j.outfit
end
local function vehicle(d,h)
 local v=d.safe("PED::GET_VEHICLE_PED_IS_USING","h,b->h",h,false)
 if v and d.valid(v) then return v,true end
 return nil,v==NONE
end
local function seated(d,h,v)
 return d.safe("PED::IS_PED_SITTING_IN_VEHICLE","h,h->b",h,v)==true
end
local function still(d,v)
 local speed=d.safe("ENTITY::GET_ENTITY_SPEED","h->f32",v)
 return number(speed) and speed<=.05
end
-- Only active outings and pre-start walk-ins pass a coordinator. Legacy
-- standalone simulations without a token have no native group manager.
local function allowed(j,d)
 if d.permit and d.permit(j)~=true then return false end
 if not j.token and not j.meetingOnly then return true end
 return d.partner and d.partner.authorized and d.partner.authorized(j,d)==true
end
local function pauseCheck(j,d)
 if d.partner and d.partner.pauseCheck then d.partner.pauseCheck(j) end
end
local function authority(j,d,dt)
 if d.permit and d.permit(j)~=true then pauseCheck(j,d);return nil end
 if not j.token and not j.meetingOnly then return true end
 if not d.partner or not d.partner.check then return nil end
 return d.partner.check(j,d,dt)
end
local function canDirect(j,d)
 local n,h=d.safe,j.h
 if n("PLAYER::_GET_PARTNER_PED","->h")==h or n("PED::IS_PED_A_PLAYER","h->b",h)==true
   or (n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)==true and not (d.owns and d.owns(h)))
   or n("PED::_HAS_BUDDY_GROUP","h->b",h)==true then return false,"Contact is already busy." end
 if n("PED::IS_PED_DEAD_OR_DYING","h,b->b",j.me,true)==true then return false,"Player incapacitated." end
 if n("PED::IS_PED_IN_COMBAT","h,h->b",j.me,NONE)==true then return false,"Player in combat." end
 if n("PED::IS_PED_IN_COMBAT","h,h->b",h,NONE)==true then return false,"Contact in combat." end
 if n("PED::IS_PED_FLEEING","h->b",h)==true then return false,"Contact fled.",true end
 if n("PED::_IS_PED_INTIMIDATED","h->b",h)==true then return false,"Contact intimidated.",true end
 if n("PED::IS_PED_RESPONDING_TO_THREAT","h->b",h)==true then return false,"Contact reacting to danger.",true end
 local st=n("TASK::GET_SCRIPT_TASK_STATUS","h,u32,b->i32",h,0x3C,false)
 if st==0 or st==1 then
  if d.touch and d.touch.releasing(j) then return nil,"releasing walk" end
  if not d.touch or not d.touch.ownsFollow(j) then return false,"Contact is already following someone." end
 else j.walkRelease=nil end
 if (j.token or j.meetingOnly) and (not number(st) or st%1~=0
   or n("PED::IS_PED_RESPONDING_TO_THREAT","h->b",h)~=false
   or n("PED::IS_PED_FLEEING","h->b",h)~=false or n("PED::_IS_PED_INTIMIDATED","h->b",h)~=false
   or n("PED::IS_PED_IN_COMBAT","h,h->b",j.me,NONE)~=false
   or n("PED::IS_PED_IN_COMBAT","h,h->b",h,NONE)~=false
   or n("PED::IS_PED_DEAD_OR_DYING","h,b->b",j.me,true)~=false) then return nil end
 return true
end
-- Validate again before dispatch. A void task return is not proof of arrival.
local function available(j,d)
 local n,h=d.safe,j.h
 return same(j,d) and allowed(j,d) and n("PED::IS_PED_A_PLAYER","h->b",h)==false
  and (n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)==false or (d.owns and d.owns(h)))
  and n("PED::IS_PED_IN_COMBAT","h,h->b",h,NONE)==false
  and n("PED::IS_PED_FLEEING","h->b",h)==false
  and n("PED::IS_PED_RAGDOLL","h->b",h)==false
  and n("PED::IS_PED_FALLING","h->b",h)==false
  and n("PED::IS_PED_SWIMMING","h->b",h)==false
  and n("AUDIO::IS_ANY_SPEECH_PLAYING","h->b",h)~=true
end
local function task(j,d,name,sig,...)
 if not available(j,d) then return false end
 local ok,result=pcall(d.task or d.safe,name,sig,j.h,...)
 return ok and result~=false
end

-- A seat is observable only when both sources agree. The native's 16-byte
-- zero handle means empty. A missing native result never means empty.
local function occupant(n,v,i)
 return n("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",v,i)
end
local function seatKind(n,v,i)
 return n("VEHICLE::IS_TURRET_SEAT","h,i32->b",v,i)==false
    and n("VEHICLE::IS_SEAT_WARP_ONLY","h,i32->b",v,i)==false
end
local function cabin(j,d,v,boarding,exiting,desired)
 local n=d.safe
 if not v or not d.valid(v) or n("ENTITY::IS_ENTITY_A_VEHICLE","h->b",v)~=true
    or n("ENTITY::IS_ENTITY_DEAD","h->b",v)~=false then return nil,"Vehicle unavailable." end
 local m=n("ENTITY::GET_ENTITY_MODEL","h->u64",v)
 if not present(m) or m:match("^0[xX]0+$") or (j.ride==v and j.rideModel and m~=j.rideModel) then
  return nil,"Vehicle changed."
 end
 if n("VEHICLE::IS_THIS_MODEL_A_CAR","u64->b",m)~=true
    and n("VEHICLE::IS_THIS_MODEL_A_BIKE","u64->b",m)~=true then return nil,"Use a car or a motorcycle." end
 local driver=n("VEHICLE::GET_DRIVER_OF_VEHICLE","h->h",v)
 if not (driver==j.me or (exiting and driver==NONE)) or occupant(n,v,-1)~=driver then
  return nil,"Check the driver."
 end
 if boarding then
  local lock=n("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",v)
  if lock~=0 and lock~=1 then return nil,"Unlock the doors." end
  if n("VEHICLE::IS_VEHICLE_DRIVEABLE","h,b,b->b",v,false,false)~=true
     or n("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS","h->b",v)~=true then return nil,"Park safely first." end
 end
 local count=n("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS","h->i32",v)
 local total=n("VEHICLE::GET_VEHICLE_MODEL_NUMBER_OF_SEATS","u64->i32",m)
 if not number(count) or count%1~=0 or count<1 or count>15 or not number(total)
    or total%1~=0 or total<2 or total-1<count then return nil,"No confirmed passenger seat." end
 if desired~=nil and (not number(desired) or desired%1~=0 or desired>=count) then return nil,"Invalid passenger seat." end
 local reserved=if boarding then n("PED::GET_SEAT_PED_IS_TRYING_TO_ENTER","h->i32",j.me) else -1
 if type(reserved)~="number" or reserved%1~=0 then return nil,"Seat check unavailable." end
 local found,free
 for i=0,count-1 do
  local who=occupant(n,v,i)
  if who==j.h then
   if found or boarding or not seatKind(n,v,i)
      or n("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v,i)~=false then return nil,"Checking seat." end
   found=i
  elseif who~=NONE then return nil,"Need an empty passenger area."
  elseif boarding and i~=reserved and seatKind(n,v,i) then
   if n("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v,i)~=true then return nil,"Another seat is reserved." end
   if free==nil and (desired==nil or i==desired) then free=i end
  end
 end
 if boarding then
  if free==nil then return nil,"No confirmed passenger seat." end
  return free,nil,m
 end
 if found==nil then return nil,"Waiting for your companion to sit." end
 return found,nil,m
end
local function rideSafe(j,d)
 local n,h=d.safe,j.h
 return available(j,d) and canDirect(j,d) and n("PED::_HAS_BUDDY_GROUP","h->b",h)==false
  and n("PED::_IS_PED_INTIMIDATED","h->b",h)==false
  and n("TASK::IS_PED_GETTING_UP","h->b",h)==false
  and n("PED::IS_PED_IN_COMBAT","h,h->b",j.me,NONE)==false
  and n("PED::IS_PED_DEAD_OR_DYING","h,b->b",j.me,true)==false
end
local function parked(d,v)
 return still(d,v) and d.safe("VEHICLE::IS_VEHICLE_IN_BURNOUT","h->b",v)==false
end
local function driverClear(j,d,v,manual)
 if not j.token then return true end
 local n=d.safe
 if n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",j.me)~=false
   or n("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",j.me,false)~=NONE
   or n("PED::IS_PED_BEING_JACKED","h->b",j.me)~=false
   or n("PED::IS_PED_JACKING","h->b",j.h)~=false then return false end
 local driver=n("VEHICLE::GET_DRIVER_OF_VEHICLE","h->h",v)
 if manual and driver==j.me then return vehicle(d,j.me)==v and seated(d,j.me,v) end
 return driver==NONE and n("PED::IS_PED_ON_FOOT","h->b",j.me)==true
   and n("PED::GET_VEHICLE_PED_IS_USING","h,b->h",j.me,false)==NONE
end
local function left(j,d)
 local v,known=vehicle(d,j.h)
 return (known or not j.token) and v==nil and d.safe("PED::IS_PED_ON_FOOT","h->b",j.h)==true
  and d.safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",j.h)==false
end
-- Keep the terminal request bound to the original outing, even after
-- detaching the native group removes its identity snapshot.
local function sameRelease(j,q)
 return q==j.endingRide and q.me==j.me and q.h==j.h and q.id==j.id and q.token==j.token
  and q.proxy==j.proxy and q.car==j.ride and q.model==j.model and q.outfit==j.outfit
end
local function exitSeat(j,d)
 local v=j.ride
 if not v or j.meetingOnly or j.t<j.nextExit or not d.valid(v) or vehicle(d,j.h)~=v
    or not seated(d,j.h,v) or not parked(d,v) or not rideSafe(j,d) then return nil end
 local slot=cabin(j,d,v,false,true)
 if slot==nil or (j.token and (not j.aboard or not driverClear(j,d,v,j.releaseAge~=nil)
   or not parked(d,v))) then return nil end
 return slot
end
-- Manual End is terminal. A grouped passenger can be ordered back into
-- the driver's car by native follow AI between two exit observations.
local function leave(j,d)
 local q,v=j.endingRide,j.ride
 if q and (q.sent or not sameRelease(j,q)) then return false end
 local slot=exitSeat(j,d)
 if slot==nil then return false end
 if q then
  if not sameRelease(j,q) or j.seat~=slot then return false end
  if j.formation then
   if not d.partner or not d.partner.detach or not d.partner.detach(j,d,"end ride")
     or j.formation or not sameRelease(j,q) then return false end
   -- Detach may take several native calls or itself start a dismount.
   if exitSeat(j,d)~=slot or not sameRelease(j,q) then return false end
  end
  if j.formation or not available(j,d) or d.safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",j.h)~=false
    or d.safe("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",j.h,false)~=NONE
    or not parked(d,v) then return false end
  -- A void native may already have dispatched when its wrapper reports
  -- failure. Spend this request once, then only observe the passenger.
  q.sent=true;j.parkedRelease=0
 end
 if j.token and d.trace then d.trace("ride",j.id.." passenger exit while stopped, seat="..slot) end
 j.aboard=true;j.seat=slot;j.nextExit=j.t+4
 return task(j,d,"TASK::TASK_LEAVE_VEHICLE","h,h,i32,h,u64,i32->",v,0,NONE,0,0)
end
local function close(j,reason)
 -- Follow and entry expire on their own. No generic task wipe, teleport,
 -- despawn or rewrite of another mod's combat, partner or mission state.
 j.ended=true;j.phase="ended";j.reason=reason
 j.ride=nil;j.seat=nil;j.enter=nil;j.h=nil
 return "cancelled",reason
end
function Hangout.stop(j,d)
 if not j or j.ended then return end
 if d and not d.paused and not d.blocked and not d.suspended and j.ride and same(j,d) and canDirect(j,d) then
  leave(j,d)
 end
 close(j,"Hangout ended.")
end
-- Manual End can race a pending climb. Observe it for the whole entry
-- window. Only the original verified passenger may be asked to step out.
function Hangout.release(j,d,dt)
 if not j or j.ended or not j.ride or j.meetingOnly or not d or d.blocked or j.me~=d.me then return true end
 j.endingRide=j.endingRide or {id=j.id,token=j.token,me=j.me,h=j.h,proxy=j.proxy,
  car=j.ride,model=j.model,outfit=j.outfit}
 local q=j.endingRide
 if not sameRelease(j,q) then return true end
 if d.paused or d.suspended then j.parkedRelease=0;j.stoppedFor=0;return false end
 dt=if number(dt) then math.min(dt,1) else 0
 local function wait()
  j.stoppedFor=0;return false
 end
 local owned=authority(j,d,dt)
 if owned==false then return true end
 if not same(j,d) or not d.valid(j.ride) then return true end
 -- A group read can fail while the car is observably stationary. Keep
 -- timing that stop, but never act on the passenger without authority.
 if parked(d,j.ride) then
  j.parkedRelease=(j.parkedRelease or 0)+dt
  if j.parkedRelease>=(if q.sent then 12 else 60) then
   if q.sent and d.trace then d.trace("ride",j.id.." passenger exit unconfirmed / no retry") end
   j.parkedTimeout=true;return true
  end
 else j.parkedRelease=0 end
 if not owned then return wait() end
 j.releaseAge=(j.releaseAge or 0)+dt
 j.t+=dt
 local v,known=vehicle(d,j.h)
 if j.token and not known then return wait() end
 if v and v~=j.ride then return true end
 if not v or not seated(d,j.h,v) then
  wait()
  return left(j,d) and (not j.token or d.safe("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",j.h,false)==NONE)
   and (j.aboard or j.releaseAge>18)
 end
 if q.sent then return false end
 if not canDirect(j,d) or not parked(d,v) or not driverClear(j,d,v,true) then return wait() end
 local slot=cabin(j,d,v,false,true)
 if slot==nil then return wait() end
 j.aboard=true;j.seat=slot
 j.stoppedFor=(j.stoppedFor or 0)+dt
 if j.stoppedFor>=1 then leave(j,d) end
 return false
end
local function setPhase(j,p)
 if j.phase~=p then j.phase=p end
end
local function together(j,dt)
 if j.creditSent then return nil end
 j.seconds=math.min(30,j.seconds+dt)
 if j.seconds>=30 then
  j.creditSent=true
  return "earned","Time together reached."
 end
 return nil
end
local function catchUp(j,d,r,dt)
 if r<=4.5 then j.stuck=nil;j.mark=nil;j.best=nil;return true end
 local x,y,z
 if d.pos then x,y,z=d.pos(j.h) end
 local moved=false
 if type(x)=="number" and type(y)=="number" and type(z)=="number" then
  local m=j.mark
  moved=not m or (x-m[1])^2+(y-m[2])^2+(z-m[3])^2>=1
  if moved then j.mark={x,y,z} end
 end
 if moved or not j.best or r<=j.best-0.8 then j.stuck=0;j.best=r end
 j.stuck=(j.stuck or 0)+dt
 return j.stuck<18
end
-- Give the ordinary guest enough margin to reach the interaction radius.
-- Refresh just before each short task expires, including at low tick rates.
local function followFoot(j,d,r)
 if j.t<j.nextWalk or j.formation or j.motion or j.controlLost then return false end
 local speed=if r<=7 then d.safe("ENTITY::GET_ENTITY_SPEED","h->f32",j.me) else nil
 local pace=if r>7 then 2.5 else math.clamp((if number(speed) then speed else 1)+.5,1.25,2.35)
 j.nextWalk=j.t+(if r>7 then 1.75 else 2.1)
 return task(j,d,"TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY","h,h,v3,f32,i32,f32,b,b,b,b,b->",
  j.me,1.35,-.55,0,pace,2600,.48,false,false,false,false,false)
end
local function clearRide(j)
 j.offsetReturn=nil
 j.ride=nil;j.rideModel=nil;j.enter=nil;j.seat=nil;j.aboard=nil;j.leaveAt=nil
 j.parkSince=nil;j.parkLast=nil;j.rideReason=nil;j.climb=nil;j.entryAt=nil
 j.uncertainAt=nil;j.groupGrace=nil;j.approachSince=nil;j.tries=0;j.nextBoard=0;j.nextExit=0
end
local function waitCar(j,why)
 j.parkSince=nil;j.parkLast=nil;j.rideReason=why
 setPhase(j,"waiting")
end
-- Native groups may start their own entry before a script sees the climb.
-- A changing driver read is not an instruction for the passenger to get out.
local function observe(j,d,msg)
 if j.rideNote~=msg then
  j.rideNote=msg
  if d.trace then d.trace("ride",j.id.." "..msg) end
 end
end
local function enteringVehicle(n,d,h)
 local v=n("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",h,false)
 if v and d.valid(v) then return v,true end
 return nil,v==NONE
end
local function rideTransition(j,d,mine,theirs,r)
 if not j.token or j.meetingOnly or not d.partner or not d.partner.protect then return false end
 local n,h,me=d.safe,j.h,j.me
 local getting=n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",me)
 local trying=n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)
 if type(getting)~="boolean" or type(trying)~="boolean" then waitCar(j,"Checking vehicle.");return true end
 local requested,known=enteringVehicle(n,d,me)
 if (getting or mine or theirs or j.ride) and not known then waitCar(j,"Checking vehicle.");return true end
 local v=mine or requested or theirs or j.ride
 if not v or not d.valid(v) or n("ENTITY::IS_ENTITY_A_VEHICLE","h->b",v)~=true then
  if not (getting or trying or mine or theirs or requested) then
   -- An unloaded car is not proof of an exit. Require both actual vehicle
   -- handles and both pending entry handles to be explicitly empty.
   if j.ride then
    if (j.entryAt and j.t-j.entryAt<=18) or not d.partner.footPair(d,j) then
     waitCar(j,"Checking vehicle.");return true
    end
   end
   if (j.rideCheck or j.rideProbe or j.rideGuard or j.ridePending) and not d.partner.restore(j,d) then waitCar(j,"Checking companion.");return true end
   if j.controlLost then return close(j,"Companion ownership changed.") end
   if j.ride then clearRide(j) end
   return false
  end
  waitCar(j,"Checking vehicle.");return true
 end
 if theirs and theirs~=v then return close(j,"Contact chose a different vehicle.") end
 local driver=n("VEHICLE::GET_DRIVER_OF_VEHICLE","h->h",v)
 local confirmed=mine==v and not getting and driver==me and occupant(n,v,-1)==me and seated(d,me,v)
 local seatedNPC=theirs==v and seated(d,h,v)
 local aim,read=nil,true
 if not seatedNPC then aim,read=enteringVehicle(n,d,h) end
 if not read then waitCar(j,"Checking passenger.");return true end
 if aim and aim~=v then return close(j,"Contact chose a different vehicle.") end
 local slot=if aim==v then n("PED::GET_SEAT_PED_IS_TRYING_TO_ENTER","h->i32",h) else nil
 local jack=n("PED::IS_PED_JACKING","h->b",h)
 local victim=n("PED::IS_PED_BEING_JACKED","h->b",me)
 if type(jack)~="boolean" or type(victim)~="boolean" then waitCar(j,"Checking driver.");return true end
 local jacking=jack or (victim and n("PED::GET_PEDS_JACKER","h->h",me)==h)
 local stopped=parked(d,v)
 local passenger,model
 local badSeat=slot==-1
 if aim==v and number(slot) and slot%1==0 and slot<15 then
  local count=n("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS","h->i32",v)
  if number(count) and count%1==0 and count<=15 and slot<count then
   local who=occupant(n,v,slot)
   badSeat=who~=NONE and who~=h and type(who)=="string" and #who==16
   if confirmed and stopped and not badSeat then
    local index,_,m=cabin(j,d,v,true,false,slot)
    passenger=index;model=m
   end
  end
 end
 local conflict=jacking or victim or badSeat or (getting and not confirmed and not trying)
 if not seatedNPC and conflict then
  local reason=if jack then "jacking" elseif victim then "driver" elseif badSeat then "seat" else "entry"
  if j.conflictReason~=reason then j.holds=0;j.conflictReason=reason end
  j.conflictAt=j.conflictAt or j.t
  if j.t-j.conflictAt>=12 then return close(j,"Boarding conflict. Meet up to retry.") end
  if (jacking or badSeat or getting) and not trying and stopped and not theirs and r<=12
    and n("PED::IS_PED_ON_FOOT","h->b",h)==true and j.t>=(j.boardHold or 0) and (j.holds or 0)<5 then
   j.boardHold=j.t+1.1;j.holds=(j.holds or 0)+1
   task(j,d,"TASK::TASK_STAND_STILL","h,i32->",1250)
  end
  observe(j,d,if jacking then "intercepted jacking" elseif badSeat then "refused seat "..tostring(slot) else "yielding to driver")
  waitCar(j,"Waiting for the driver's seat to settle.");return true
 end
 j.conflictAt=nil;j.holds=nil
 if jack or victim then waitCar(j,"Checking driver.");return true end
 if getting or confirmed or j.ride==v or j.rideTarget==v then
  local had=j.formation~=nil
  local group=d.partner.protect(j,d,v,r,confirmed,not had and not aim and not trying and not theirs and not seatedNPC
     and stopped and not requested and not j.entryAt and n("PED::IS_PED_ON_FOOT","h->b",h)==true
     and rideSafe(j,d) and cabin(j,d,v,true,false)~=nil)
  if j.formation and j.formation.pending then setPhase(j,"waiting");return true end
  if (had and not group) or not allowed(j,d) then waitCar(j,"Checking companion.");return true end
  if group then
   j.rideTarget=v
   if not had then j.groupGrace=j.t+1.5 end
  end
 end
 if not seatedNPC and (trying or aim) then
  if aim and aim~=v then return close(j,"Contact chose a different vehicle.") end
  observe(j,d,"observing entry seat="..tostring(slot).." driver="..tostring(confirmed))
  if passenger~=nil then
   j.ride=v;j.rideModel=model;j.seat=passenger
  end
  j.climb=j.climb or j.t
  if j.t-j.climb>18 then return close(j,"Boarding timed out. Meet up to retry.") end
  setPhase(j,"boarding");return true
 end
 if not seatedNPC and j.groupGrace and j.t<j.groupGrace then setPhase(j,"waiting");return true end
 if seatedNPC then
  if confirmed then
   j.leaveAt=nil
  elseif mine==v or getting or not stopped or driver~=NONE or n("PED::IS_PED_ON_FOOT","h->b",me)~=true or enteringVehicle(n,d,me) then
   j.leaveAt=nil
   observe(j,d,"keeping passenger seated, waiting for driver confirmation")
   waitCar(j,"Waiting for the driver.");return true
  elseif not j.aboard then
   -- A native climb while the player is swapping seats is not a completed ride.
   j.uncertainAt=j.uncertainAt or j.t
   if j.t-j.uncertainAt<6 then setPhase(j,"waiting");return true end
  end
 elseif getting then setPhase(j,"waiting");return true end
 return false
end

local function board(j,d,v,r)
 local n,h=d.safe,j.h
 if j.enter~=v then clearRide(j);j.enter=v end
 local entering=n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)
 if entering==true then
  local target=n("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",h,false)
  if target and d.valid(target) and target~=v then return close(j,"Contact chose a different vehicle.") end
  j.climb=j.climb or j.t
  if j.t-j.climb>18 then return close(j,"Boarding timed out. Meet up to retry.") end
  setPhase(j,"boarding");return
 end
 if j.entryAt then
  -- A slow door animation can temporarily look like standing on foot.
  -- Do not reissue the task, change seats or put them back in the car.
  if j.t-j.entryAt>16 then return close(j,"Unable to board. Meet up to retry.") end
  setPhase(j,"boarding");return
 end
 if entering~=false or not parked(d,v) or not rideSafe(j,d)
    or n("PED::IS_PED_ON_FOOT","h->b",h)~=true then
  waitCar(j,"Park nearby and wait.");return
 end
 if not j.parkLast or j.t-j.parkLast>1 then j.parkSince=j.t end
 j.parkLast=j.t
 if j.t-j.parkSince<(if j.kind=="drive" then 1 else 3) then
  j.rideReason="Stay parked for a moment.";setPhase(j,"waiting");return
 end
 if j.t<j.nextBoard then return end
 local slot,why,model=cabin(j,d,v,true,false)
 if slot==nil then
  j.seat=nil;j.nextBoard=j.t+1;j.rideReason=why;setPhase(j,"no_seat");return
 end
 if r>15 then
  -- Finite, on-foot approach. No unbounded follow and no 'any means' task.
  j.approachSince=j.approachSince or j.t
  if j.t-j.approachSince>=12 then return close(j,"Park closer and meet up to retry.") end
  j.rideReason="Park closer to your companion.";setPhase(j,"waiting")
  if j.t>=j.nextWalk then
   j.nextWalk=j.t+2.75
   task(j,d,"TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY","h,h,v3,f32,i32,f32,b,b,b,b,b->",
     j.me,1.8,-2.3,0,2.0,2600,2.5,false,false,false,false,false)
  end
  return
 end
 if j.tries>=3 then return close(j,"Couldn't reach a passenger seat. Meet up to retry.") end
 if j.token then
  local target,known=enteringVehicle(n,d,h)
  if not known or target or n("PED::IS_PED_JACKING","h->b",h)~=false or n("PED::IS_PED_BEING_JACKED","h->b",j.me)~=false
   or n("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",j.me,false)~=NONE
   or n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",j.me)~=false or n("VEHICLE::GET_DRIVER_OF_VEHICLE","h->h",v)~=j.me
   or occupant(n,v,-1)~=j.me or slot<0 or occupant(n,v,slot)~=NONE or not parked(d,v)
   or n("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",v,slot)~=true or not rideSafe(j,d) then
   waitCar(j,"Waiting for clear seats.");return
  end
  observe(j,d,"request passenger seat="..slot.." driver verified")
 end
 j.tries+=1;j.rideReason=nil
 if task(j,d,"TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",v,8000,slot,2.0,1) then
  j.ride=v;j.rideModel=model;j.seat=slot;j.entryAt=j.t;setPhase(j,"boarding")
 else
  j.nextBoard=j.t+2;waitCar(j,"Waiting for a clear path.")
 end
end
function Hangout.tick(j,dt,d)
 if not j or j.ended then return "cancelled",j and j.reason or "Hangout unavailable." end
 if j.endingRide then return end
 if not d or d.me~=j.me or d.blocked then return close(j,"Hangout interrupted.") end
 if d.paused then pauseCheck(j,d);setPhase(j,"suspended");return end
 if not same(j,d) then return close(j,"That contact is no longer available.") end
 if d.suspended then pauseCheck(j,d);setPhase(j,"suspended");return end
 dt=if number(dt) then math.min(1,dt) else 0
 if dt<=0 then return end
 local own=authority(j,d,dt)
 if own==false then return close(j,"Companion ownership changed.") end
 if not own then waitCar(j,"Checking companion.");return end
 local ok,reason,scared=canDirect(j,d)
 if ok==nil and reason=="releasing walk" then return end
 if ok==nil then waitCar(j,"Checking companion safety.");return end
 if not ok and not (scared and j.token and not j.meetingOnly) then return close(j,reason) end
 -- Leave a startled contact alone. Long or repeated distress ends this outing.
 if scared or j.ridePanic then
  local theirCar,seen=vehicle(d,j.h)
  local car=theirCar or j.ride or j.rideTarget
  local uncertain=(car and (not seen or not parked(d,car) or (j.aboard and vehicle(d,j.me)==car)))
    or d.safe("PED::IS_PED_ON_FOOT","h->b",j.h)~=true
    or d.safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",j.h)~=false
  if scared and uncertain then
   observe(j,d,"passenger startled; waiting for a safe stop")
   j.ridePanic=0;j.leaveAt=nil;setPhase(j,"space");return
  elseif j.ridePanic and not scared then
   j.ridePanic+=dt
   if j.ridePanic<2 then setPhase(j,"space");return end
   j.ridePanic=nil
  else j.ridePanic=nil end
 end
 if scared or j.distress then
  if j.formation then d.partner.detach(j,d,"safety") end
  if (j.scene or j.exchange) and d.interrupt then d.interrupt(j,d) end
  if scared then
   if not j.distress and d.trace then d.trace("safety",j.id.." "..reason) end
   j.distress=reason;j.calm=0;j.alarmed=(j.alarmed or 0)+dt
   if j.alarmed>=7 then return close(j,reason) end
  else j.calm=(j.calm or 0)+dt end
  if (j.calm or 0)<2 then setPhase(j,"space");return end
  j.distress=nil;j.alarmed=nil;j.calm=nil
  -- An interrupted entry attempt is not a reason to chase someone into a car.
  if j.enter and not j.aboard and not j.entryAt then return close(j,"Contact declined the ride.") end
 end
 local n,h,me=d.safe,j.h,j.me
 local r=d.distance(me,h)
 if not number(r) or r>(if j.waiting then 95 else 55) then return close(j,"Contact is out of range.") end
 j.t+=dt
 if j.waiting then
  if j.formation then d.partner.detach(j,d,"holding");return end
  if vehicle(d,h) or n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)==true then return close(j,"Contact chose to leave.") end
  setPhase(j,"holding")
  if j.t>=(j.nextHold or 0) and n("PED::IS_PED_ON_FOOT","h->b",h)==true then
   j.nextHold=j.t+3.25
   task(j,d,"TASK::TASK_STAND_STILL","h,i32->",3500)
  end
  return
 end
 if r>25 then
  if j.formation then d.partner.detach(j,d,"out of range") end
  if d.interrupt and (j.scene or j.exchange) then d.interrupt(j,d) end
  j.away+=dt;setPhase(j,"separated")
  j.awayTotal=(j.awayTotal or 0)+dt
  -- Only a shrinking gap buys more time. No task can grant credit or
  -- extend this window by merely returning success or moving sideways.
  local recover=d.partner and d.partner.canRegroup and d.partner.canRegroup(j,d)
  if recover and (not j.awayBest or r<=j.awayBest-1) then
   if j.awayBest then j.away=0 end
   j.awayBest=r
  end
  if j.away>=12 or j.awayTotal>=30 then return close(j,"Too far apart. Meet up to retry.") end
  if recover then
   if not j.offsetReturn then j.nextWalk=0;j.stuck=nil;j.mark=nil;j.best=nil end
   j.offsetReturn=true
   if j.t>=j.nextWalk then
    local sent=followFoot(j,d,r)
    if sent and not j.regrouping and d.trace then
     d.trace("companion",j.id.." regroup on foot / "..string.format("%.1f m",r))
    end
    j.regrouping=sent
   end
  else j.regrouping=nil end
  return
 end
 j.away=0;j.awayBest=nil;j.awayTotal=nil;j.regrouping=nil
 if r<=2.7 then j.offsetReturn=nil end
 local mine,seenMe=vehicle(d,me)
 local theirs,seenThem=vehicle(d,h)
 if j.token and (not seenMe or not seenThem) and (mine or theirs or j.ride or j.enter or j.rideTarget
   or n("PED::IS_PED_ON_FOOT","h->b",h)~=true or n("PED::IS_PED_ON_FOOT","h->b",me)~=true) then
  j.leaveAt=nil;waitCar(j,"Checking vehicle.");return
 end
 local handled,note=rideTransition(j,d,mine,theirs,r)
 if handled=="cancelled" then return handled,note end
 if handled then return end
 if j.meetingOnly and (mine or theirs) then setPhase(j,"waiting");return end
 if (mine or theirs) and d.interrupt and (j.scene or j.exchange) then d.interrupt(j,d) end
 if j.ride and theirs and theirs~=j.ride then return close(j,"Contact chose another vehicle.") end
 if theirs and seated(d,h,theirs) then
  j.stuck=nil;j.mark=nil;j.best=nil
  if mine==theirs and seated(d,me,mine) then
   local slot,why,m=cabin(j,d,mine,false,false)
   if slot==nil then
    if j.entryAt and j.t-j.entryAt>18 then return close(j,"Unable to confirm a passenger seat.") end
    waitCar(j,why);return
   end
   if not j.aboard then observe(j,d,"passenger confirmed seat="..slot) end
   j.uncertainAt=nil
   j.ride=mine;j.rideModel=m;j.aboard=true;j.seat=slot;j.enter=nil;j.tries=0
   j.leaveAt=nil;j.nextBoard=0;j.climb=nil;j.entryAt=nil;j.rideReason=nil
   setPhase(j,"riding");j.roadTrip=true
   local speed=n("ENTITY::GET_ENTITY_SPEED","h->f32",mine)
   if j.kind=="hangout" or (number(speed) and speed>=2) then return together(j,dt) end
   return
  end
  if theirs~=j.ride then return close(j,"Contact is in another vehicle.") end
  if mine==theirs then setPhase(j,"waiting");return end
  j.leaveAt=j.leaveAt or j.t+1.5
  setPhase(j,"leaving")
  if j.t>=j.leaveAt then leave(j,d) end
  if j.t-j.leaveAt>=15 then return close(j,"Contact couldn't get out safely.") end
  return
 end
 if j.ride and j.aboard then
  if left(j,d) then
   if mine==j.ride then return close(j,"Your companion got out.") end
   clearRide(j)
  else
   j.leaveAt=j.leaveAt or j.t
   if j.t-j.leaveAt>15 then return close(j,"Lost the passenger seat.") end
   setPhase(j,"leaving");return
  end
 end
 if j.ride and mine~=j.ride then
  -- A driver may step back out or switch cars during the approach.
  if j.entryAt and j.t-j.entryAt<=18 then setPhase(j,"waiting");return end
  if not left(j,d) then return close(j,"Unable to confirm boarding.") end
  clearRide(j)
 end
 if mine then
  if not seated(d,me,mine) or n("VEHICLE::GET_DRIVER_OF_VEHICLE","h->h",mine)~=me then
   waitCar(j,"Take the driver's seat first.");return
  end
  return board(j,d,mine,r)
 end
 if theirs then setPhase(j,"waiting");return end
 if j.enter or j.ride then clearRide(j) end
 if n("PED::IS_PED_RAGDOLL","h->b",h)==true or n("PED::IS_PED_FALLING","h->b",h)==true
   or n("PED::IS_PED_SWIMMING","h->b",h)==true then
  if d.interrupt and (j.scene or j.exchange) then d.interrupt(j,d) end
  setPhase(j,"waiting");return
 end
 if n("PED::IS_PED_ON_FOOT","h->b",me)~=true or n("PED::IS_PED_ON_FOOT","h->b",h)~=true
   or n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)==true
   or n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",me)==true then
  if d.interrupt and (j.scene or j.exchange) then d.interrupt(j,d) end
  setPhase(j,"waiting");return
 end
 -- Pair movement and native handovers own the foot task, never the safety or ride logic.
 if j.motion then
  setPhase(j,if r>2.7 then "following" else "together")
  if j.motion=="walk" and r<=4.5 and j.kind=="hangout" then return together(j,dt) end
  return
 end
 if j.formation and (j.scene or j.exchange or j.dateWorld) then d.partner.detach(j,d,"activity") end
 if d.mingle and not j.formation and (j.relaxed or j.dateWorld) then
  local ok,busy=pcall(d.mingle,j,d,r,dt)
  if not ok then
   if d.trace then d.trace("paused",busy) end
   if d.interrupt then d.interrupt(j,d) end
   j.relaxed=false
  elseif busy then
   setPhase(j,"together")
   if r<=4.5 and j.kind=="hangout" then return together(j,dt) end
   return
  end
 end
 if not catchUp(j,d,r,dt) then return close(j,"Contact couldn't catch up. Meet up to retry.") end
 local native=false
 if d.partner and j.token and not j.meetingOnly and not j.scene and not j.exchange then
  native=d.partner.walk(j,d,r)
  if j.controlLost then return close(j,"Companion ownership changed.") end
  if j.formation and j.formation.pending then setPhase(j,"waiting");return end
 end
 -- No constant retasking in formation. A short lateral walk is the fallback.
 if not native and j.t>=j.nextWalk then
  if j.token and not j.meetingOnly then
   if r>2.5 then followFoot(j,d,r) end
  elseif r>2.7 then
   j.nextWalk=j.t+(if j.token then 2.85 else 2.25)
   task(j,d,"TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY","h,h,v3,f32,i32,f32,b,b,b,b,b->",
    me,1.15,-.35,0,if r>7 then 1.85 else 1.15,2600,1.15,false,false,false,false,false)
  end
 end
 setPhase(j,if r>2.7 then "following" else "together")
 if not j.meetingOnly and r<=4.5 and j.kind=="hangout" then return together(j,dt) end
 return nil
end
return Hangout

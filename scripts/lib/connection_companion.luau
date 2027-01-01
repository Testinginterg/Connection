-- Free-roam companion controls. No protagonist switch, never-leave flags,
-- relationship changes, global talk targets, or replacement of an existing party.
local P={}
local ZERO=string.rep("\0",16)
local function id(h) return type(h)=="string" and #h==16 and h~=ZERO end
local function trace(d,j,s)
 if d.trace then d.trace("companion",j.id.." "..s) end
end

function P.checking(j)
 local a=j and j.formation
 return (j and (j.controlLost or j.busyTime or j.checkNote or
  (a and (a.recheck~=nil or a.pending~=nil or a.removing)))) and true or false
end
function P.canWait(j)
 return j~=nil and not j.motion and not P.checking(j) and j.token~=nil and not j.ended and not j.meetingOnly and not j.ride and not j.enter
  and not j.distress and not (j.date and j.date.work) and (j.waiting==true or
   j.phase=="together" or j.phase=="following" or j.phase=="waiting" or j.phase=="separated")
end
function P.label(j)
 if j.distress then return "Giving them space" end
 if j.waiting then return "Waiting here" end
 if j.rideReason and j.phase~="riding" and (j.enter or j.ride or j.phase=="no_seat") then return j.rideReason end
 if j.phase=="riding" then return "Riding together" end
 if j.phase=="boarding" then return "Getting in" end
 if j.phase=="no_seat" then return "No free passenger seat" end
 if j.phase=="leaving" then return "Getting out" end
 if j.phase=="separated" then return if j.regrouping then "Catching up" else "Too far apart" end
 if j.leisure then return j.leisure end
 if j.phase=="following" then return if j.formation then "Walking together" else "Catching up" end
 if j.phase=="together" then return "Together" end
 return "Waiting nearby"
end

-- The player must already lead a group. Add only a previously ungrouped
-- contact and confirm the exact membership before yielding to native movement.
local function belongs(d,h,g)
 return d.safe("PED::GET_PED_GROUP_INDEX","h->h",h)==g and
  d.safe("PED::IS_PED_GROUP_MEMBER","h,h,b->b",h,g,false)==true
end
local function leads(d,me,g)
 return d.groupValid(g)==true and d.safe("PED::DOES_GROUP_EXIST","h->b",g)==true and
  d.safe("PED::GET_PED_AS_GROUP_LEADER","h->h",g)==me
end
-- Distinguish a confirmed transfer from a transient missing native read.
-- Membership in an existing group never grants script control.
local function subject(d,a)
 if not a or not id(a.h) or not id(a.me) or a.h==a.me then return false,"invalid participant" end
 if not d.bound(a.id,a.h) then return false,"contact binding changed" end
 if not a.boundRead then
  if not d.valid(a.h) then return nil,"handle unavailable" end
  local model,outfit=d.model(a.h),d.outfit(a.h)
  if not model or model=="" then return nil,"model unavailable" end
  if not outfit or outfit=="" then return nil,"outfit unavailable" end
  if model~=a.model then return false,"model changed" end
  if outfit~=a.outfit then return false,"outfit changed" end
 end
 local n=d.safe
 local player=n("PED::IS_PED_A_PLAYER","h->b",a.h)
 local mission=n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",a.h)
 if mission==true and d.owns and d.owns(a.h)==true then mission=false end
 local buddy=n("PED::_HAS_BUDDY_GROUP","h->b",a.h)
 local partner=n("PLAYER::_GET_PARTNER_PED","->h")
 if player==true then return false,"player actor" end
 if mission==true then return false,"mission actor without script ownership" end
 if buddy==true then return false,"buddy group" end
 if partner==a.h then return false,"story partner" end
 if player~=false then return nil,"player flag unavailable" end
 if mission~=false then return nil,"mission flag unavailable" end
 if buddy~=false then return nil,"buddy flag unavailable" end
 if partner~=ZERO and not id(partner) then return nil,"partner unavailable" end
 return true
end
local function party(d,a)
 local own,why=subject(d,a)
 if own~=true then return own,why end
 local n=d.safe
 local g=n("PED::GET_PED_GROUP_INDEX","h->h",a.h)
 if g==ZERO then return true,"alone" end
 if not id(g) then return nil,"group index unavailable" end
 if not a.group or g~=a.group then return false,"foreign group" end
 if not d.groupValid or d.groupValid(g)~=true then return nil,"group handle unavailable" end
 if n("PED::DOES_GROUP_EXIST","h->b",g)~=true then return nil,"group existence unconfirmed" end
 local leader=n("PED::GET_PED_AS_GROUP_LEADER","h->h",g)
 if leader~=a.me then
  if id(leader) then return false,"group leader changed" end
  return nil,"group leader unavailable"
 end
 local member=n("PED::IS_PED_GROUP_MEMBER","h,h,b->b",a.h,g,false)
 if member==false then return nil,"group index and membership disagree" end
 if member~=true then return nil,"membership unavailable" end
 return true,"ours"
end
local function snapshot(j)
 return {id=j.id,h=j.h,me=j.me,model=j.model,outfit=j.outfit,token=j.token,
  proxy=j.proxy,owned=j.proxy and j.proxy.owned}
end
local function matches(j,a,closing)
 -- Hangout.close clears j.h. Only a retained cleanup snapshot may outlive it.
 if a.id~=j.id or (a.h~=j.h and not (closing and j.ended and j.h==nil)) or a.me~=j.me
  or a.model~=j.model or a.outfit~=j.outfit or a.token~=j.token or a.proxy~=j.proxy then return false end
 local p=a.proxy
 return p==nil or (type(p)=="table" and p.proxy==true and p.owned==a.owned and p.h==a.h
  and p.result==a.h and p.me==a.me and p.model==a.model and p.actualOutfit==a.outfit)
end
-- Public and read-only. Preflight does not yet have an activity token.
function P.authorized(j,d)
 if not j or not d or j.controlLost or j.checkNote then return false end
 local a=j.formation
 if a and (a.rejected or not matches(j,a) or a.pending or a.removing or a.recheck) then return false end
 local ok,kind=party(d,a or j)
 return ok==true and kind==(a and "ours" or "alone") and j.formation==a and (not a or matches(j,a))
end
-- Record a reason once per transition. These fields live only on the outing.
local function note(j,d,key,msg)
 if j[key]~=msg then j[key]=msg;trace(d,j,msg) end
end
-- A zero group index can occur just after a verified join. This exception only
-- retires our local formation record. It never removes or rejoins a group.
local function lostFoot(j,d,a)
 local p=j.proxy
 if a.confirmed~=true or not a.walk or not p or p.owned~=true
   or not j.token or j.ended or j.meetingOnly or j.waiting or j.distress
   or j.scene or j.exchange or j.dateWorld or j.releaseAge or j.nativeBlocked
   or d.me~=j.me or d.blocked or d.paused or d.suspended then return false,"inactive or changed foot proxy" end
 if j.ride or j.enter or j.aboard or j.rideTarget or j.rideGuard or j.ridePending or j.rideCheck or j.rideJoin
   or j.boardHold or j.ridePanic or j.climb or j.entryAt or j.leaveAt or j.groupGrace or j.seat~=nil
   then return false,"vehicle or ride guard active" end
 if not d.permit or d.permit(j)~=true or not d.owns or d.owns(j.h)~=true
   or not d.safePed or d.safePed(j.h,j.me)~=true or d.valid(j.me)~=true then return false,"proxy permission unconfirmed" end
 local n=d.safe
 local block=n("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h->b",j.h)
 if block~=false and not (block==true and j.spaceGuard and matches(j,j.spaceGuard)) then return false,"event guard present or unavailable" end
 if not d.unarmed or d.unarmed(j.me)~=true or n("PLAYER::_IS_SWITCH_PARTNER_ACTIVE","->b")~=false
   then return false,"player unavailable" end
 for _,h in ipairs({j.h,j.me}) do
  if n("PED::IS_PED_ON_FOOT","h->b",h)~=true or n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false
    or n("PED::GET_VEHICLE_PED_IS_USING","h,b->h",h,false)~=ZERO
    or n("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",h,false)~=ZERO then return false,"on foot unconfirmed" end
 end
 local g=n("PED::GET_PED_GROUP_INDEX","h->h",j.me)
 if g==a.group then
  if not leads(d,j.me,g) or n("PED::IS_PED_GROUP_MEMBER","h,h,b->b",j.h,g,false)~=false
    then return false,"original group release unconfirmed" end
 elseif g~=ZERO or n("PED::DOES_GROUP_EXIST","h->b",a.group)~=false then
  return false,"player group changed or unavailable"
 end
 return true
end
-- Zero is a blocked state, not permission. A gap requires three fresh samples.
function P.pauseCheck(j)
 local a=j and j.formation
 if a and a.recheck~=nil then a.recheck=0;a.endAge=nil end
end
local function footPair(d,j)
 for _,h in ipairs({j.me,j.h}) do
  if d.safe("PED::IS_PED_ON_FOOT","h->b",h)~=true
   or d.safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false
   or d.safe("PED::GET_VEHICLE_PED_IS_USING","h,b->h",h,false)~=ZERO
   or d.safe("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",h,false)~=ZERO then return false end
 end
 return true
end
P.footPair=footPair
function P.check(j,d,dt)
 if j.controlLost then return false end
 local a=j.formation
 local function reject(reason)
  j.controlLost=reason
  local retained=a or j.rideGuard or j.ridePending
  if retained then retained.rejected=reason end
  note(j,d,"checkNote","check rejected / "..reason)
  return false
 end
 if a and a.rejected then return false end
 if a and not matches(j,a) then return reject("formation identity changed") end
 local ok,kind=party(d,a or j)
 if j.formation~=a or (a and not matches(j,a)) then
  return reject("formation identity changed")
 end
 if ok==false then return reject(kind) end
 if ok~=true then
  P.pauseCheck(j)
  -- t is frozen until a complete sample. Count only confirmed active foot time.
  if j.token and not j.meetingOnly and not (d.paused or d.blocked or d.suspended or
    j.ride or j.rideTarget or j.rideGuard or j.ridePending or j.aboard or j.enter or j.rideCheck)
    and footPair(d,j) then
   j.unconfirmedAge=(j.unconfirmedAge or 0)+math.clamp(dt or 0,0,1)
   if j.unconfirmedAge>=6 then trace(d,j,"check timeout / "..kind);return false end
  end
  note(j,d,"checkNote","check waiting / "..kind)
  return ok
 end
 j.checkNote=nil;j.unconfirmedAge=nil
 if not a then return true end
 if a.removing then P.detach(j,d,"pending removal");return nil end
 if a.pending then
  if kind=="ours" then
   a.pending=nil;a.confirmed=true;a.next=j.t+1;j.progressUntil=j.t+5
   trace(d,j,"delayed membership confirmed")
   return true
  end
  a.pending+=dt
  if a.pending<1.5 then return nil end
  j.nativeBlocked=true;j.formation=nil
  trace(d,j,"group join declined")
  return true
 end
 if kind=="ours" then
  if a.recheck then a.recheck=nil;trace(d,j,"membership reconfirmed") end
  return true
 end
 local safe,why=lostFoot(j,d,a)
 if not safe then trace(d,j,"check rejected / group lost / "..why);return false end
 -- Hangout freezes j.t on a nil result. Wait for two further matching
 -- samples at its 250ms cadence before allowing the ordinary foot path.
 if a.recheck==nil then trace(d,j,"group lost / rechecking on foot") end
 a.recheck=(a.recheck or 0)+1
 if a.recheck<3 then return nil end
 if d.permit(j)~=true or j.formation~=a or not matches(j,a) then
  return reject("foot binding changed during sample")
 end
 j.formation=nil;j.nativeBlocked=true;j.idleSince=nil
 trace(d,j,"group still absent / resuming foot follow")
 return true
end
local function owner(d,a)
 return subject(d,a)==true
end
-- The group is ours only if we added this exact actor and the game still
-- reports the player as its leader. No existing group can be taken over.
function P.protect(j,d,v,r,driverReady,allowJoin)
 if not j.token or j.meetingOnly or not v or not d.valid(v) or
   d.safe("ENTITY::IS_ENTITY_A_VEHICLE","h->b",v)~=true then return false end
 if not j.formation and driverReady and allowJoin and r<=10 and not j.aboard then
  -- A pedestrian stop may have just detached us. Permit a single immediate
  -- formation request at this car, then respect the normal retry interval.
  if j.rideJoin~=v then j.rideJoin=v;j.nextGroup=j.t end
  P.walk(j,d,r,true)
 end
 local a=j.formation or j.rideProbe
 if a and (not matches(j,a) or not P.authorized(j,d)) then return false end
 -- Mirror the reversible PE event block, only on a participating contact.
 -- Restore only a flag changed here. Never rewrite a flee or combat trait.
 if not a and driverReady and allowJoin and r<=10 then
  local person=snapshot(j)
  if P.authorized(j,d) then a=person end
 end
 if a and j.spaceGuard then
  -- Boarding can start between two proximity samples. Hand back our
  -- temporary flag first so the passenger guard can own its own lifecycle.
  if not P.releaseSpace(j,d,"boarding") or j.controlLost or not matches(j,a) then return false end
 end
 if a and not j.rideCheck and j.t>=(j.rideRetry or 0) then
  -- A fallback passenger may no longer be eligible to join the group
  -- on the next tick. Retry only on this exact participant.
  j.rideProbe=a;j.rideRetry=j.t+1
  local old=d.safe("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h->b",a.h)
  if old==true then
   -- A pre-existing flag belongs to someone else. Only a prior write
   -- from this outing may be promoted from pending to confirmed.
   j.rideGuard=j.ridePending;j.ridePending=nil;j.rideCheck=true
   j.rideProbe=nil;j.rideRetry=nil
  elseif old==false then
   j.ridePending=nil
   local ok,kind=party(d,j.formation or a)
   if ok==false then j.controlLost=kind end
   if not matches(j,a) then j.controlLost="ride participant changed" end
   if ok~=true or j.controlLost or (d.permit and d.permit(j)~=true) or not P.authorized(j,d)
     or not matches(j,a) or j.ended or d.paused or d.suspended or d.blocked then
    j.rideCheck=nil;return false
   end
  end
  if old==false and d.task("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",a.h,true) then
   local value=d.safe("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h->b",a.h)
   if value==true then
    j.rideGuard=a;j.rideCheck=true;j.rideProbe=nil;j.rideRetry=nil
    trace(d,j,"ride event guard true")
   elseif value~=false then
    j.ridePending=a
   end
  end
 end
 if a then j.idleSince=nil;j.progressUntil=j.t+5 end
 return j.formation~=nil
end
local function forget(j)
 j.ridePending=nil;j.rideProbe=nil;j.rideRetry=nil
 j.rideGuard=nil;j.rideCheck=nil;j.rideTarget=nil;j.rideJoin=nil;j.boardHold=nil;j.rideNote=nil
end
function P.restore(j,d)
 local a=j.rideGuard or j.ridePending
 if not a then forget(j);return true end
 local retained=j.formation or a
 if j.controlLost or a.rejected or retained.rejected or not matches(j,a,true) then return false end
 local ok,kind=party(d,retained)
 if ok==false then j.controlLost=kind;retained.rejected=kind;forget(j);return true end
 if ok~=true then return false end
 local function read()
  return d.safe("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h->b",a.h)
 end
 local old=read()
 if old==true then
  if d.permit and d.permit(j)~=true then return false end
  ok,kind=party(d,retained)
  if ok==false then j.controlLost=kind;retained.rejected=kind end
  if ok~=true or (j.rideGuard or j.ridePending)~=a or not matches(j,a,true) then return false end
  if not d.task("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",a.h,false) or read()~=false then return false end
  trace(d,j,"ride event guard restored")
 elseif old~=false then return false end
 forget(j)
 return true
end
-- A release is not permission to remove membership in motion. Only
-- positively identified walkers or stable passengers can be detached.
local function safeStop(d,a)
 local n=d.safe
 if n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",a.h)~=false then return false end
 local v=n("PED::GET_VEHICLE_PED_IS_USING","h,b->h",a.h,false)
 if v==ZERO or v==nil then return n("PED::IS_PED_ON_FOOT","h->b",a.h)==true end
 if not id(v) or not d.valid(v) or n("ENTITY::IS_ENTITY_A_VEHICLE","h->b",v)~=true then return false end
 local speed=n("ENTITY::GET_ENTITY_SPEED","h->f32",v)
 return type(speed)=="number" and speed>=0 and speed<=.05
   and n("VEHICLE::IS_VEHICLE_IN_BURNOUT","h->b",v)==false
end
function P.detach(j,d,why)
 if not j then return true end
 why=why or "detach"
 local a=j.formation or j.rideGuard or j.ridePending
 if not a then forget(j);return true end
 local function defer(reason)
  note(j,d,"detachNote","detach waiting / "..reason.." / "..why)
  return false
 end
 local function verify()
  local ok,kind=false,a.rejected or j.controlLost
  if not kind then
   if d.permit and d.permit(j)~=true then return defer("permission unavailable") end
   ok,kind=party(d,a)
  end
  if (j.formation or j.rideGuard or j.ridePending)~=a then return defer("participant snapshot changed") end
  if not matches(j,a,true) then ok=false;kind="formation identity changed" end
  if ok==false then
   j.controlLost=kind;forget(j);j.formation=nil;j.nativeBlocked=true
   trace(d,j,"released local tracking only / "..kind.." / "..why)
   return false
  end
  if ok~=true then return defer(kind) end
  if kind=="alone" then
   if a.pending then return defer("pending join") end
   if a.recheck~=nil and (a.endAge or 0)<1.5 then return defer("membership recheck") end
  end
  return kind
 end
 local kind=verify()
 if not kind then return false end
 if not safeStop(d,a) then return defer("safe stop unconfirmed") end
 if not P.restore(j,d) then return defer("ride guard restore unconfirmed") end
 -- The stop and guard queries can outlast our original group observation.
 if j.formation then
  local fresh=verify()
  if not fresh then return false end
  if fresh~=kind then return defer("membership changed before release") end
 end
 if kind=="ours" and j.formation==a then
  -- Restoring the guard can span a change of speed during a manual End.
  if j.endingRide and not safeStop(d,a) then return defer("vehicle moving before release") end
  a.pending=nil;a.removing=true
  d.task("PED::REMOVE_PED_FROM_GROUP","h->",a.h)
  local released=d.safe("PED::GET_PED_GROUP_INDEX","h->h",a.h)
  if j.formation~=a then return defer("participant snapshot changed") end
  if released==a.group then return defer("still in player group") end
  if released~=ZERO then
   if id(released) then
    j.controlLost="foreign group after removal";j.formation=nil;j.nativeBlocked=true
    trace(d,j,"released local tracking only / foreign group after removal / "..why)
    return false
   end
   return defer("removal readback unavailable")
  end
 end
 j.detachNote=nil;j.formation=nil;j.idleSince=nil;j.nextGroup=j.t+6
 trace(d,j,"group left / "..why.." / "..kind)
 return true
end
-- End may coincide with a delayed group response. Only the retained
-- participant snapshot may be inspected here, never a nearby substitute.
function P.cleanup(j,d,dt)
 if not j then return true end
 if j.spaceGuard and not P.releaseSpace(j,d,"cleanup") then
  j.spaceRetry=(j.spaceRetry or 0)+math.clamp(dt or 0,0,1)
  if j.spaceRetry<6 then return false end
  trace(d,j,"spacing cleanup unconfirmed / no forced change");j.spaceGuard=nil
 end
 if not (j.formation or j.rideGuard or j.ridePending) then return true end
 if d.paused or d.suspended or d.blocked then return false end
 local a=j.formation or j.rideGuard or j.ridePending
 if d.me~=a.me or not d.bound(a.id,a.h) or not d.valid(a.h) then return true end
 dt=math.clamp(dt or 0,0,1)
 -- A transient zero at End must not discard ownership of a returning member.
 if a.recheck~=nil then a.endAge=(a.endAge or 0)+dt end
 if a.pending then
  a.pending+=dt
  if a.pending>=1.5 then a.pending=nil end
 end
 if P.detach(j,d,"cleanup") or not (j.formation or j.rideGuard or j.ridePending) then return true end
 if j.parkedTimeout or safeStop(d,a) then
  j.cleanupAge=(j.cleanupAge or 0)+dt
  if j.cleanupAge>=6 then trace(d,j,"cleanup unavailable / no forced change");return true end
 end
 return false
end

function P.walk(j,d,r,boarding,hand)
 if not d.formationAvailable or j.meetingOnly or not j.token or j.controlLost then return false end
 local n=d.safe
 local a=j.formation
 if not a and (j.nativeBlocked or j.t<(j.nextGroup or 0) or r>10
   or (j.offsetReturn and r>2.7 and not boarding and not hand)) then return false end
 -- Pin this outing before authorization or any native read. Replacement
 -- proxies can have the same handle, model and outfit as the old contact.
 local joining,permit=nil,d.permit
 if not a then joining=snapshot(j) end
 if not P.authorized(j,d) then return false end
 local speed=n("ENTITY::GET_ENTITY_SPEED","h->f32",j.me)
 -- An explicit hand offer can start at rest and retain a confirmed
 -- formation. It is still a foot join, with all the usual group checks.
 if not boarding and type(speed)~="number" then return a~=nil end
 local resting=not boarding and not hand and speed<.45
 if resting and not a then return false end
 if resting and r<=2.7 then
  -- Retain the normal idle window for standing invites and mingling.
  -- Only count stopped time once the guest is close enough to interact.
  j.idleSince=j.idleSince or j.t
  a.best=r;j.progressUntil=j.t+5
  if j.t-j.idleSince>=1.25 then P.detach(j,d,"stopped") end
  return j.formation~=nil
 end
 j.idleSince=nil
 if a then
  -- Don't release an approaching companion just because the player stops.
  -- If the group instead drifts away, hand off to a finite foot task.
  if not boarding and not hand and (r>12 or (r>7 and r>(a.best or r)+2)) then
   if P.detach(j,d,"regroup") then j.offsetReturn=true;j.nextWalk=0 end
   return j.formation~=nil
  end
  if j.t<a.next then return true end
  a.next=j.t+1
  if j.nativeBlocked or not owner(d,a) or not leads(d,a.me,a.group) or not belongs(d,a.h,a.group)
    or n("PLAYER::_IS_SWITCH_PARTNER_ACTIVE","->b")~=false then
   P.detach(j,d,"formation changed");j.nativeBlocked=true
  elseif (not resting and r<=4) or r<(a.best or 100)-.5 then a.best=r;j.progressUntil=j.t+5
  elseif j.t>(j.progressUntil or 0)-(if resting then 2.5 else 0) then
   if P.detach(j,d,"regroup") then j.offsetReturn=true;j.nextWalk=0 end
  end
  return j.formation~=nil
 end
 j.nextGroup=j.t+8
 if n("PLAYER::_IS_SWITCH_PARTNER_ACTIVE","->b")~=false or not d.unarmed(j.me)
  or n("PED::GET_PED_GROUP_INDEX","h->h",j.h)~=ZERO then return false end
 local g=n("PED::GET_PED_GROUP_INDEX","h->h",j.me)
 if not id(g) or not leads(d,j.me,g) or n("PED::IS_PED_GROUP_MEMBER","h,h,b->b",j.h,g,false)~=false then return false end
 local partner=n("PLAYER::_GET_PARTNER_PED","->h")
 if partner~=ZERO then
  if not id(partner) or partner==j.h then return false end
  local pg=n("PED::GET_PED_GROUP_INDEX","h->h",partner)
  if pg~=ZERO and (not id(pg) or pg==g) then return false end
 end
 a=joining
 a.group=g;a.next=j.t+1;a.best=r;a.walk=not boarding
 local ok,kind=party(d,a)
 -- A transfer is terminal for this outing. A missing permission or
 -- changed player group alone is a reason to skip this join.
 local loss
 if ok==false then loss=kind
 elseif ok==true and kind~="alone" then loss="group acquired before join" end
 local ready=ok==true and kind=="alone" and (not d.permit or d.permit(j)==true)
  and n("PED::GET_PED_GROUP_INDEX","h->h",a.me)==g and leads(d,a.me,g)
 if ready then
  local current=n("PED::GET_PED_GROUP_INDEX","h->h",a.h)
  if id(current) then loss="group acquired before join" end
  ready=current==ZERO
 end
 if not matches(j,a) then loss="formation identity changed" end
 if loss then
  j.controlLost=loss;j.nativeBlocked=true
  trace(d,j,"join rejected / "..loss)
  return false
 end
 if not ready or d.permit~=permit or j.formation or j.controlLost or j.ended or j.meetingOnly or j.nativeBlocked
   or not d.formationAvailable or d.me~=a.me or d.blocked or d.paused or d.suspended then return false end
 if not d.task("PED::SET_PED_AS_GROUP_MEMBER","h,h->",a.h,g) then
  j.nativeBlocked=true;return false
 end
 if not belongs(d,j.h,g) then
  j.formation=a;a.pending=0
  trace(d,j,"checking delayed membership")
  return true
 end
 a.confirmed=true;j.formation=a;j.progressUntil=j.t+5
 trace(d,j,"native player formation confirmed")
 return true
end

function P.command(j,d,key,token,op)
 if not P.canWait(j) or key~=j.id or type(token)~="string" or token~=j.token or
   not ((op=="wait" and not j.waiting) or (op=="resume" and j.waiting)) then
  return false,"That hangout changed."
 end
 if not P.authorized(j,d) or not d.bound(key,j.h) or not d.safePed(j.h,j.me) or d.model(j.h)~=j.model or d.outfit(j.h)~=j.outfit
  or d.safe("PED::IS_PED_ON_FOOT","h->b",j.h)~=true
  or d.safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",j.h)~=false then
  return false,"Wait for them to be on foot."
 end
 if op=="resume" then
  local r=d.distance(j.me,j.h)
  if type(r)~="number" or not (r>=0 and r<=25) then
   return false,"Move within 25 m. They'll wait here."
  end
 end
 if j.exchange or j.scene then d.interrupt(j,d) end
 if not P.detach(j,d,"wait") then return false,"Wait for them to stop." end
 j.rejoining=op=="resume"
 j.waiting=op=="wait";j.waitAge=0;j.away=0;j.stuck=nil;j.mark=nil;j.best=nil
 j.offsetReturn=nil;j.regrouping=nil;j.awayBest=nil;j.awayTotal=nil
 j.nextHold=0;j.nextWalk=0;j.phase=if j.waiting then "holding" else "waiting"
 j.nextLeisure=j.t+5
 trace(d,j,op)
 return true,if j.waiting then "They'll wait here." else "Coming along."
end
-- Called only after a successful hangout tick and a fresh authority check.
function P.reunited(j,d)
 if not j.rejoining or j.ended or j.waiting or j.distress or j.controlLost or j.me~=d.me then return false end
 if j.phase=="riding" and j.aboard and j.ride then return true end
 if j.phase~="together" or j.ride or j.enter or j.rideTarget then return false end
 local r=d.distance(j.me,j.h)
 return type(r)=="number" and r>=0 and r<=2.7 and footPair(d,j) and d.inSight(j.me,j.h)==true
end
-- Only an active, script-owned meetup actor may use the native event filter.
-- This is separate from the passenger guard. Keep the snapshot through a
-- greeting even when native group movement is suspended or detached.
local function spaceOwner(j,d,a,closing)
 if j.controlLost or not matches(j,a,closing) or not a.proxy or a.owned~=true or d.me~=a.me
   or not d.owns or d.owns(a.h)~=true or not d.permit or d.permit(j)~=true then return false end
 local group=j.formation
 if group and (not matches(j,group,closing) or group.rejected) then return false end
 local ok,why=party(d,group or a)
 if ok==false then j.controlLost=why end
 return ok==true and j.formation==group and matches(j,a,closing)
  and d.bound(a.id,a.h) and d.model(a.h)==a.model and d.outfit(a.h)==a.outfit
end
local function spaceRead(d,a)
 return d.safe("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h->b",a.h)
end
function P.releaseSpace(j,d,why)
 local a=j.spaceGuard
 if not a then return true end
 if j.controlLost or not matches(j,a,true) or not d.bound(a.id,a.h) then
  trace(d,j,"spacing identity changed / no write");j.spaceGuard=nil;return true
 end
 if not d.valid(a.h) or not spaceOwner(j,d,a,true) then return false end
 local value=spaceRead(d,a)
 if value==true then
  if j.spaceGuard~=a or not spaceOwner(j,d,a,true) then return false end
  if not d.task("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",a.h,false)
   or spaceRead(d,a)~=false then return false end
 elseif value~=false then return false end
 j.spaceGuard=nil;j.spaceRetry=nil
 trace(d,j,"spacing restored / "..why)
 return true
end
local function calmPair(j,d)
 local n=d.safe
 local level=n("PED::GET_RELATIONSHIP_BETWEEN_PEDS","h,h->u32",j.h,j.me)
 return type(level)=="number" and level>=0 and level<5 and level%1==0 and d.unarmed and d.unarmed(j.me)==true and d.safePed and d.safePed(j.h,j.me)==true
  and n("PED::IS_PED_IN_COMBAT","h,h->b",j.me,ZERO)==false
  and n("PED::IS_PED_IN_COMBAT","h,h->b",j.h,ZERO)==false
  and n("PED::IS_PED_FLEEING","h->b",j.h)==false
  and n("PED::_IS_PED_INTIMIDATED","h->b",j.h)==false
  and n("PED::IS_PED_RESPONDING_TO_THREAT","h->b",j.h)==false
  and footPair(d,j)
end
-- Recovery beyond ordinary follow range must never start a vehicle task,
-- take a new actor, override a date or pursue somebody reacting to danger.
function P.canRegroup(j,d)
 return j.token~=nil and not j.ended and not j.meetingOnly and not j.waiting and not j.formation
  and not j.motion and not j.scene and not j.exchange and not j.dateWorld and not (j.date and j.date.work)
  and not j.ride and not j.enter and not j.rideTarget and not j.aboard and not j.rideGuard and not j.ridePending
  and not j.rideCheck and not j.ridePanic and not j.distress and not P.checking(j)
  and d.me==j.me and not d.paused and not d.blocked and not d.suspended
  and d.safe("PLAYER::_IS_SWITCH_PARTNER_ACTIVE","->b")==false and calmPair(j,d)
  and d.permit~=nil and d.permit(j)==true and P.authorized(j,d)
end
function P.space(j,d)
 if j.ended or not j.token or j.meetingOnly or d.blocked or d.paused or j.controlLost
   or not j.proxy or not j.proxy.owned or not j.h or d.me~=j.me or j.rideGuard or j.ridePending or j.rideCheck
   or j.distress or j.ride or j.rideTarget or j.aboard or j.enter or j.ridePanic then
  return P.releaseSpace(j,d,"inactive")
 end
 local a=j.spaceGuard or snapshot(j)
 local r=d.distance(j.me,j.h)
 if type(r)~="number" or not (r>=0 and r<=(if j.spaceGuard then 4.25 else 3.25)) then
  j.spaceExternal=nil
  return P.releaseSpace(j,d,"separated")
 end
 if not calmPair(j,d) then return P.releaseSpace(j,d,"safety or boarding") end
 if j.spaceExternal or not spaceOwner(j,d,a,false) then return false end
 local old=spaceRead(d,a)
 if j.spaceGuard then
  if old==false then
   -- Someone else cleared it. Do not fight them for the flag.
   j.spaceGuard=nil;j.spaceExternal=true;trace(d,j,"spacing cleared externally")
  end
  return old==true
 end
 if old~=false then
  if old==true then j.spaceExternal=true end
  note(j,d,"spaceNote",if old==true then "spacing pre-existing / unchanged" else "spacing unavailable")
  return false
 end
 if not calmPair(j,d) or not P.authorized(j,d) or not spaceOwner(j,d,a,false) or j.controlLost
   or j.ended or j.rideGuard or j.ridePending or j.rideCheck or j.ride or j.enter or j.aboard or j.rideTarget
   or not matches(j,a) then return false end
 if not d.task("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",a.h,true) then
  j.spaceExternal=true;trace(d,j,"spacing unavailable / setter declined");return false
 end
 j.spaceGuard=a
 local state=spaceRead(d,a)
 if state==false then j.spaceGuard=nil;j.spaceExternal=true end
 trace(d,j,"spacing "..(if state==true then "confirmed" else "unconfirmed").." / "..string.format("%.1f m",r))
 return state==true
end

return P

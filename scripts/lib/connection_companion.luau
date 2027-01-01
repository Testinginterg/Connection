-- Free-roam companion controls. No protagonist switch, never-leave flags,
-- relationship changes, global talk targets, or replacement of an existing party.
local P={}
local ZERO=string.rep("\0",16)
local function id(h) return type(h)=="string" and #h==16 and h~=ZERO end
local function trace(d,j,s)
 if d.trace then d.trace("companion",j.id.." "..s) end
end

function P.canWait(j)
 return j~=nil and j.token~=nil and not j.ended and not j.meetingOnly and not j.ride and not j.enter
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
 if j.phase=="separated" then return "Too far apart" end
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
 if not a or not id(a.h) or not id(a.me) or a.h==a.me or not d.bound(a.id,a.h) then return false end
 if not a.boundRead then
  if not d.valid(a.h) then return nil end
  local model,outfit=d.model(a.h),d.outfit(a.h)
 if not model or model=="" or not outfit or outfit=="" then return nil end
  if model~=a.model or outfit~=a.outfit then return false end
 end
 local n=d.safe
 local player=n("PED::IS_PED_A_PLAYER","h->b",a.h)
 local mission=n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",a.h)
 if mission==true and d.owns and d.owns(a.h) then mission=false end
 local buddy=n("PED::_HAS_BUDDY_GROUP","h->b",a.h)
 local partner=n("PLAYER::_GET_PARTNER_PED","->h")
 if player==true or mission==true or buddy==true or partner==a.h then return false end
 if player~=false or mission~=false or buddy~=false or not (partner==ZERO or id(partner)) then return nil end
 return true
end
local function party(d,a)
 local own=subject(d,a)
 if own~=true then return own end
 local n=d.safe
 local g=n("PED::GET_PED_GROUP_INDEX","h->h",a.h)
 if g==ZERO then return true,"alone" end
 if not id(g) then return nil end
 if not a.group or g~=a.group then return false end
 if not d.groupValid or d.groupValid(g)~=true or n("PED::DOES_GROUP_EXIST","h->b",g)~=true then return nil end
 local leader=n("PED::GET_PED_AS_GROUP_LEADER","h->h",g)
 if leader~=a.me then return if id(leader) then false else nil end
 if n("PED::IS_PED_GROUP_MEMBER","h,h,b->b",a.h,g,false)~=true then return nil end
 return true,"ours"
end
local function matches(j,a)
 return a.id==j.id and a.h==j.h and a.me==j.me and a.model==j.model and a.outfit==j.outfit
end
-- Public and read-only. Preflight does not yet have an activity token.
function P.authorized(j,d)
 if not j or not d then return false end
 local a=j.formation
 if a and (not matches(j,a) or a.pending or a.removing) then return false end
 local ok,kind=party(d,a or j)
 return ok==true and kind==(if a then "ours" else "alone")
end
-- Retry a delayed native join without placing a second order during the gap.
function P.check(j,d,dt)
 local a=j.formation
 if a and not matches(j,a) then return false end
 local ok,kind=party(d,a or j)
 if ok~=true or not a then return ok end
 if a.removing then P.detach(j,d,"pending removal");return nil end
 if a.pending then
  if kind=="ours" then
   a.pending=nil;a.next=j.t+1;j.progressUntil=j.t+5
   trace(d,j,"delayed membership confirmed")
   return true
  end
  a.pending+=dt
  if a.pending<1.5 then return nil end
  j.nativeBlocked=true;j.formation=nil
  trace(d,j,"group join declined")
  return true
 end
 return kind=="ours"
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
 local a=j.formation
 if a and not P.authorized(j,d) then return false end
 -- Mirror the reversible PE event block, only on a participating contact.
 -- Restore only a flag changed here. Never rewrite a flee or combat trait.
 if not a and driverReady and allowJoin and r<=10 then
  local person={id=j.id,h=j.h,me=j.me,model=j.model,outfit=j.outfit}
  if P.authorized(j,d) then a=person end
 end
 if a and not j.rideCheck then
  j.rideCheck=true
  local old=d.safe("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h->b",a.h)
  if old==false and d.task("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",a.h,true) then
   j.rideGuard=a
   trace(d,j,"ride event guard "..tostring(d.safe("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h->b",a.h)))
  end
 end
 if a then j.idleSince=nil;j.progressUntil=j.t+5 end
 return j.formation~=nil
end
local function forget(j)
 j.rideGuard=nil;j.rideCheck=nil;j.rideTarget=nil;j.rideJoin=nil;j.boardHold=nil;j.rideNote=nil
end
function P.restore(j,d)
 local a=j.rideGuard
 if not a then forget(j);return true end
 local ok=party(d,j.formation or a)
 if ok==false then forget(j);return true end
 if ok~=true then return false end
 local function read()
  return d.safe("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h->b",a.h)
 end
 local old=read()
 if old==true then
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
 local a=j.formation or j.rideGuard
 if not a then forget(j);return true end
 local ok,kind=party(d,a)
 if ok==false then
  forget(j);j.formation=nil;j.nativeBlocked=true
  trace(d,j,"released local tracking only / identity or party changed")
  return false
 end
 if ok~=true or (a.pending and kind=="alone") or not safeStop(d,a) then return false end
 if not P.restore(j,d) then return false end
 if kind=="ours" and j.formation then
  a.pending=nil;a.removing=true
  d.task("PED::REMOVE_PED_FROM_GROUP","h->",a.h)
  local released=d.safe("PED::GET_PED_GROUP_INDEX","h->h",a.h)
  if released==a.group or (released~=ZERO and not id(released)) then return false end
 end
 j.formation=nil;j.nextGroup=j.t+6
 trace(d,j,"group left / "..why)
 return true
end
-- End may coincide with a delayed group response. Only the retained
-- participant snapshot may be inspected here, never a nearby substitute.
function P.cleanup(j,d,dt)
 if not j or not (j.formation or j.rideGuard) then return true end
 if d.paused or d.suspended or d.blocked then return false end
 local a=j.formation or j.rideGuard
 if d.me~=a.me or not d.bound(a.id,a.h) or not d.valid(a.h) then return true end
 dt=math.clamp(dt or 0,0,1)
 if a.pending then
  a.pending+=dt
  if a.pending>=1.5 then a.pending=nil end
 end
 if P.detach(j,d,"cleanup") or not (j.formation or j.rideGuard) then return true end
 if safeStop(d,a) then
  j.cleanupAge=(j.cleanupAge or 0)+dt
  if j.cleanupAge>=6 then trace(d,j,"cleanup unavailable / no forced change");return true end
 end
 return false
end

function P.walk(j,d,r,boarding)
 if not d.formationAvailable or j.meetingOnly or not j.token or not P.authorized(j,d) then return false end
 local n=d.safe
 local a=j.formation
 if not a and (j.nativeBlocked or j.t<(j.nextGroup or 0) or r>10) then return false end
 local speed=n("ENTITY::GET_ENTITY_SPEED","h->f32",j.me)
 if not boarding and (type(speed)~="number" or speed<.45) then
  if a then
   j.idleSince=j.idleSince or j.t
   if j.t-j.idleSince>=1.25 then P.detach(j,d,"stopped") end
  end
  return j.formation~=nil
 end
 j.idleSince=nil
 if a then
  if j.t<a.next then return true end
  a.next=j.t+1
  if j.nativeBlocked or not owner(d,a) or not leads(d,a.me,a.group) or not belongs(d,a.h,a.group)
    or n("PLAYER::_IS_SWITCH_PARTNER_ACTIVE","->b")~=false or r>12 or j.t>(j.progressUntil or 0) then
   P.detach(j,d,"formation changed");j.nativeBlocked=true
  elseif r<=4 or r<(a.best or 100)-.5 then a.best=r;j.progressUntil=j.t+5 end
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
 a={me=j.me,h=j.h,id=j.id,model=j.model,outfit=j.outfit,group=g,next=j.t+1,best=r}
 if not owner(d,a) or not d.task("PED::SET_PED_AS_GROUP_MEMBER","h,h->",j.h,g) then
  j.nativeBlocked=true;return false
 end
 if not belongs(d,j.h,g) then
  j.formation=a;a.pending=0
  trace(d,j,"checking delayed membership")
  return true
 end
 j.formation=a;j.progressUntil=j.t+5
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
 if j.exchange or j.scene then d.interrupt(j,d) end
 if not P.detach(j,d,"wait") then return false,"Wait for them to stop." end
 j.waiting=op=="wait";j.waitAge=0;j.away=0;j.stuck=nil;j.mark=nil;j.best=nil
 j.nextHold=0;j.nextWalk=0;j.phase=if j.waiting then "holding" else "waiting"
 j.nextLeisure=j.t+5
 trace(d,j,op)
 return true,if j.waiting then "They'll wait here." else "Coming along."
end
return P

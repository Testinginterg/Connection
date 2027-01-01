-- Short, finite ambient tasks for a verified, already-bound companion.
-- Installed references: npc_director (hash ABI), leonida_dance (type readback
-- and civilian scenarios), camp_life_guests (exact scenario point task).
local World={}
local ZERO=string.rep("\0",16)
local TYPE="TASK::_GET_SCENARIO_TYPE_OF_POINT_PED_IS_USING"
local standing={drink="stand_drink", dance="stand_dance_hiphop_med", relax="stand_armscrossed"}
local spots={
 sit={"sit_chair","sit_chair_noback","sit_armchair","sit_sofa_middle","sit_sofa_leftside","sit_sofa_rightside","sit_barstool_atbar_waiting"},
 lean={"lean_railing","lean_railing_front","lean_railing_onback","lean_counter","lean_wall_back","lean_bar_front"},
 counter={"sit_barstool_atbar_drink","sit_barstool_withback_atbar_drink","lean_bar_onback_drink",
     "lean_bar_onleft_drink","lean_bar_onright_drink"},
}
local function finite(x) return type(x)=="number" and math.abs(x)<1e6 end
local function idle(x) return x==0 or x==0x6C8555B7 end
local function hash(name)
 if not vise or type(vise.joaat)~="function" then return nil end
 local ok,v=pcall(vise.joaat,name)
 if not ok or type(v)~="number" then return nil end
 local h=bit32.band(v,0xFFFFFFFF)
 return if idle(h) then nil else h
end
-- Only already-supported seat, railing and bar scenarios are eligible.
-- Cache names, not handles. The dispatch call must find its own free point.
function World.postures(d)
 if not d.postures then
  local list={}
  for _,k in ipairs({"sit","lean"}) do
   for _,name in ipairs(spots[k]) do
    local key=hash(name)
    if key then list[key]=k end
   end
  end
  d.postures=list
 end
 return d.postures
end
local function propLabel(name)
 if name:find("barstool") then return "On a bar stool" end
 if name:find("sofa") then return "On the sofa" end
 if name:find("railing") then return "At the railing" end
 if name:find("lean_bar") then return "At the bar" end
 if name=="lean_counter" then return "At the counter" end
 if name=="sit_armchair" then return "In an armchair" end
 return nil
end
local function onFoot(n,h,still)
 if n("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",h,true,false,false)~=false
   or n("PED::IS_PED_IN_COMBAT","h,h->b",h,ZERO)~=false
   or n("PED::IS_PED_FLEEING","h->b",h)~=false
   or n("PED::IS_PED_RAGDOLL","h->b",h)~=false
   or n("PED::IS_PED_FALLING","h->b",h)~=false
   or n("PED::IS_PED_SWIMMING","h->b",h)~=false then return false end
 if not still then return true end
 local speed=n("ENTITY::GET_ENTITY_SPEED","h->f32",h)
 return finite(speed) and speed>=0 and speed<=.6
end
local function allowed(j,kind,d,first)
 if not d or d.blocked or d.paused or d.suspended or not j or j.ended
  or (j.kind~="hangout" and not (j.kind=="drive" and j.roadTrip==true))
  or d.me~=j.me or not d.valid(j.me) or not d.safePed(j.h,j.me) or j.h==j.me
  or not d.bound or d.bound(j.id,j.h)~=true or j.model=="" or j.outfit==""
  or d.model(j.h)~=j.model or d.outfit(j.h)~=j.outfit then return false end
 local n,h=d.safe,j.h
 local r=d.distance(j.me,h)
 if not finite(r) or r<0 or r>9 or not d.venue or d.venue(j,kind)~=true then return false end
 local partner=n("PLAYER::_GET_PARTNER_PED","->h")
 if type(partner)~="string" or partner==h
   or n("PED::IS_PED_A_PLAYER","h->b",h)~=false
   or (n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)~=false and not (d.owns and d.owns(h)))
   or n("PED::_HAS_BUDDY_GROUP","h->b",h)~=false
   or n("PED::IS_PED_DEAD_OR_DYING","h,b->b",j.me,true)~=false then return false end
 if first then
  local st=n("TASK::GET_SCRIPT_TASK_STATUS","h,u32,b->i32",h,0x3C,false)
  if not finite(st) or st==0 or st==1 or n("AUDIO::IS_ANY_SPEECH_PLAYING","h->b",h)~=false then return false end
 end
 return onFoot(n,j.me,true) and onFoot(n,h,first)
end
local function within(x,y,z,p,r)
 return finite(x) and finite(y) and finite(z) and math.abs(p.z-z)<1.7
   and (x-p.x)^2+(y-p.y)^2+(z-p.z)^2<=r*r
end
local function point(j,d,names,probe)
 local n=d.safe
 local x,y,z=d.pos(j.h)
 local mx,my,mz=d.pos(j.me)
 if not finite(x) or not finite(y) or not finite(z) then return nil end
 local best,dist=nil,math.huge
 for _,name in ipairs(names) do
  local key=hash(name)
  if not key then continue end
  local h=n("TASK::FIND_SCENARIO_OF_TYPE_HASH","v3,u32,f32,b,b->h",x,y,z,key,4.5,false,false)
  if type(h)~="string" or #h~=16 or h==ZERO or n("TASK::DOES_SCENARIO_POINT_EXIST","h->b",h)~=true
    or n("TASK::_IS_SCENARIO_OCCUPIED","h,b->b",h,false)~=false then continue end
  local a,b,c=n("TASK::_SCENARIO_POINT_GET_COORDS","h,b->v3",h,true)
  if not finite(a) or not finite(b) or not finite(c) then continue end
  local p={x=a,y=b,z=c,handle=h,hash=key}
  if within(x,y,z,p,4.5) and within(mx,my,mz,p,8) then
   -- Do not target the player's position, even on a stale occupancy read.
   local near=(a-mx)^2+(b-my)^2+(c-mz)^2
   if j.token and near<.45^2 then continue end
   p.label=propLabel(name)
   -- A menu only needs a yes or no. Dispatch still ranks every valid spot.
   if probe then return p end
   local r=(a-x)^2+(b-y)^2+(c-z)^2
   if j.area and j.area.beside and j.area.beside==World.postures(d)[key] then
    r=near*3+r*.25
   else
    if key==j.lastProp then r+=3 end
    if name:find("sofa") and (j.date or j.personality=="relaxed") then r-=2 end
    if name:find("railing") and j.personality=="creative" then r-=2 end
   end
   if r<dist then dist=r;best=p end
  end
 end
 return best
end
function World.free(j,kind,d)
 return spots[kind]~=nil and point(j,d,spots[kind],true)~=nil
end
function World.start(j,kind,d)
 if not standing[kind] and not spots[kind] then return nil,"Unknown activity." end
 if not allowed(j,kind,d,true) then return nil,"Stop together on foot at the activity spot." end
 if not idle(d.safe(TYPE,"h->u32",j.h)) then return nil,"Your companion is busy." end
 local p,key
 if spots[kind] then
  p=point(j,d,spots[kind])
  if not p or d.safe("TASK::_IS_SCENARIO_OCCUPIED","h,b->b",p.handle,false)~=false then
   return nil,"No free spot close enough on this floor."
  end
  key=p.hash
 elseif kind=="dance" and j.area and j.area.match and d.venueTypes and
   d.venueTypes.dancers[j.area.match] and d.safe(TYPE,"h->u32",j.me)==j.area.match then
  key=j.area.match
 else key=hash(standing[kind]) end
 if not key then return nil,"Activity unavailable." end
 local ok,accepted
 if p then
  ok,accepted=pcall(d.task,"TASK::TASK_USE_SCENARIO_POINT","h,h,i32,i32,b,b,u32,b,f32,b,b->",
     j.h,p.handle,0,8000,true,false,0,false,-1.0,false,false)
 else
  ok,accepted=pcall(d.task,"TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",
     j.h,key,9000,true,0,0.0,false)
 end
 if not ok or accepted~=true then return nil,"Activity unavailable." end
 return {source=j,id=j.id,h=j.h,me=j.me,model=j.model,outfit=j.outfit,kind=kind,
   label=if p then p.label elseif kind=="dance" and j.area and j.area.match==key then "Joining your dance" else nil,
   hash=key,point=p,phase="pending",age=0,seconds=0}
end
-- No blanket clears, ownership changes or forced exits. The bounded native task
-- expires on its own, even if combat or a different script took over meanwhile.
function World.suspend(w)
 -- Keep the bounded native task, but require a fresh continuous observation.
 if w and not w.ended and w.phase=="active" and not w.gap then
  w.gap=true;w.seconds=0
 end
end
function World.stop(w,d)
 if not w or w.ended then return end
 w.phase="cancelled";w.ended=true
end
local function cancel(w,why) World.stop(w);return "cancelled",why end
function World.tick(w,dt,d)
 if not w or w.ended then return "cancelled","Activity ended." end
 local j=w.source
 if j.id~=w.id or j.h~=w.h or j.me~=w.me or j.model~=w.model or j.outfit~=w.outfit
  or not allowed(j,w.kind,d,false) then return cancel(w,"Activity interrupted.") end
 local step=if finite(dt) then math.clamp(dt,0,.5) else 0
 w.age+=step
 local n,p=d.safe,w.point
 local actual=n(TYPE,"h->u32",w.h)
 if actual~=w.hash and not idle(actual) then return cancel(w,"Another activity took over.") end
 local confirmed=actual==w.hash
 if p then
  if n("TASK::DOES_SCENARIO_POINT_EXIST","h->b",p.handle)~=true then return cancel(w,"Spot unavailable.") end
  local x,y,z=d.pos(w.h)
  confirmed=confirmed and within(x,y,z,p,1.6) and n("TASK::_IS_SCENARIO_OCCUPIED","h,b->b",p.handle,false)==true
 end
 if confirmed then
  if w.phase=="active" and not w.gap then w.seconds+=step end
  w.gap=nil
  w.phase="active"
 elseif w.phase=="pending" then
  if w.age>=(if p then 7 else 4) then return cancel(w,"Activity could not start here.") end
  return "pending"
 elseif not idle(actual) or w.seconds<3 then return cancel(w,"Activity interrupted.") end
 if not confirmed or w.seconds>=(if p then 8 else 9) then
  w.phase="complete";w.ended=true
  return "complete"
 end
 return "active"
end
return World

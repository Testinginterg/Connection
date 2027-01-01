-- Small, lazy sample of the immediate surroundings. Never enumerate the population.
local Venue={}
local none=string.rep("\0",16)
local barNames={"sit_barstool_atbar_drink","lean_bar_front","sit_barstool_atbar_waiting",
 "sit_barstool_withback_atbar_drink","lean_bar_onback_drink","lean_bar_onleft_drink","lean_bar_onright_drink"}
local djNames={"prop_djbooth_hiphop","prop_djbooth_techno","prop_djbooth_latin","prop_djbooth_joh","dance_dj_hiphop"}
local staffLabels={[0x5E83DE48]=true,[0x85D5545C]=true,[0xCE2E650D]=true}
local function room(d,h)return d.safe("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",h) end
local function using(d,h)return d.safe("TASK::_GET_SCENARIO_TYPE_OF_POINT_PED_IS_USING","h->u32",h) end
local function classify(d)
 local cache=d.venueTypes
 if not cache then
  cache={bar={},dj={},dancers={},checks={}}
  for _,kind in ipairs({"bar","dj"}) do
   for _,name in ipairs(if kind=="bar" then barNames else djNames) do
    local hash=d.hash(name)
    cache[kind][hash]=true
    table.insert(cache.checks,{hash,kind})
   end
  end
  for _,style in ipairs({"hiphop","techno","rock","latin","techno_handsinair"}) do
   for _,speed in ipairs({"low","med","high","max"}) do cache.dancers[d.hash("stand_dance_"..style.."_"..speed)]=true end
  end
  d.venueTypes=cache
 end
 return cache
end
local function staff(d,p)
 local label=d.safe("PLAYER::GET_DISCOVERABLE_NAME_HASH_AND_TYPE_FOR_ENTITY","h,buf->u32",p,buffer.create(8))
 if staffLabels[label] then return true end
 return staffLabels[d.safe("PLAYER::_GET_STANDARD_NAME_HASH_FOR_PED_MODEL","u64->u32",d.model(p))]==true
end
function Venue.near(j,d,p,r)
 return p and p~=j.h and p~=j.me and d.safePed(p,j.me) and d.distance(j.h,p)<=r
   and room(d,p)==j.area.room and d.safe("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",j.h,p,true,true)==true
end
function Venue.guest(j,d,p)
 local n=d.safe
 if j.token then
  local partner=n("PLAYER::_GET_PARTNER_PED","->h")
  if type(partner)~="string" or #partner~=16 or partner==p
     or n("PED::GET_PED_GROUP_INDEX","h->h",p)~=none
     or n("PED::_HAS_BUDDY_GROUP","h->b",p)~=false
     or n("PED::_IS_PED_INTIMIDATED","h->b",p)~=false
     or n("PED::IS_PED_RESPONDING_TO_THREAT","h->b",p)~=false then return false end
 end
 return Venue.near(j,d,p,3.8) and d.stranger(p) and n("PED::IS_PED_A_PLAYER","h->b",p)==false
   and n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",p)==false
   and n("PED::IS_PED_ON_FOOT","h->b",p)==true and n("PED::IS_PED_IN_COMBAT","h,h->b",p,none)==false
   and n("PED::IS_PED_FLEEING","h->b",p)==false and n("PED::IS_PED_RAGDOLL","h->b",p)==false
   and n("PED::_HAS_BUDDY_GROUP","h->b",p)~=true and n("PLAYER::_GET_PARTNER_PED","->h")~=p
   and (n("ENTITY::GET_ENTITY_SPEED","h->f32",p) or 10)<.6
end
local function scanPed(j,d,a,t,x,y,z,r)
 a.dir=(a.dir+3)%8
 local angle=a.dir*math.pi/4
 local b=a.slot
 buffer.fill(b,0,0)
 if not d.safe("PED::GET_CLOSEST_PED","v3,f32,b,b,buf,b,b,b,b->b",x+math.cos(angle)*r,y+math.sin(angle)*r,z,r+.4,true,true,b,true,true,true,true) then return end
 local p=buffer.readstring(b,0,16)
 if not Venue.near(j,d,p,12) then return end
 local scenario=using(d,p)
 if t.dj[scenario] then a.club=j.t+16
 elseif t.dancers[scenario] then
  if a.dancer and a.dancer~=p and j.t<a.dancerUntil then a.club=j.t+14 end
  a.dancer=p;a.dancerUntil=j.t+6
 elseif t.bar[scenario] then a.bar=j.t+18
 elseif d.distance(p,j.h)<=4.5 then
  if staff(d,p) then a.server=p;a.bar=j.t+18
  elseif Venue.guest(j,d,p) and d.safe("AUDIO::IS_ANY_SPEECH_PLAYING","h->b",p)==false then
   a.guest=p;a.guestModel=d.model(p)
  end
 end
end
function Venue.scan(j,d)
 local x,y,z=d.pos(j.h)
 local interior=room(d,j.h)
 if type(interior)~="number" or room(d,j.me)~=interior or not x or not y or not z then j.area=nil;return end
 local a=j.area
 if not a or a.room~=interior or (x-a.x)^2+(y-a.y)^2+(z-a.z)^2>36 then
  a={x=x,y=y,z=z,room=interior,slot=buffer.create(16),dir=0,check=0,bar=0,club=0}
  j.area=a
 end
 local t=classify(d)
 -- Only use a nearby point with a confirmed position on the same floor.
 for _=1,3 do
  a.check=a.check%#t.checks+1
  local def=t.checks[a.check]
  local p=d.safe("TASK::FIND_SCENARIO_OF_TYPE_HASH","v3,u32,f32,b,b->h",x,y,z,def[1],def[2]=="dj" and 12 or 7,false,false)
  if type(p)=="string" and #p==16 and p~=none then
   local u,v,w=d.safe("TASK::_SCENARIO_POINT_GET_COORDS","h,b->v3",p,true)
   if u and v and w and math.abs(z-w)<2.2 and (x-u)^2+(y-v)^2<=(if def[2]=="dj" then 144 else 49) then
    if def[2]=="dj" then a.club=j.t+18 else a.bar=j.t+18 end
   end
  end
 end
 local pose=using(d,j.me)
 a.pose=pose
 a.match=if t.dancers[pose] then pose else nil
 if a.match then a.club=j.t+12 end
 scanPed(j,d,a,t,x,y,z,2.2)
 scanPed(j,d,a,t,x,y,z,5)
 return a
end
function Venue.permits(j,k)
 local a=j.area
 if not a then return false end
 if k=="drink" or k=="counter" then return j.t<a.bar end
 if k=="dance" then return j.t<a.club end
 return true
end
function Venue.server(j,d)
 local p=j.area and j.area.server
 if p and Venue.near(j,d,p,4.5) and staff(d,p) then return p end
end
function Venue.shared(j,d)
 return j.area and room(d,j.me)==j.area.room and room(d,j.h)==j.area.room
end
return Venue

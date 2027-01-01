-- Runs only on the normal companion tick. No polling when the player is away.
local World=require("connection_world")
local Venue=require("connection_venue")
local Outing={}
local none=string.rep("\0",16)
local labels={counter="At the bar",drink="Having a drink",dance="Dancing",sit="Taking a seat",
 lean="Leaning nearby",relax="Taking a break",socialize="Saying hello",order="At the counter"}
local kindMap={counter="drink",dance="dancefloor"}
local function stop(j,d,delay)
 if j.scene then World.stop(j.scene,d) end
 j.scene=nil;j.exchange=nil;j.leisure=nil;j.still=0;j.area=nil;j.nextLeisure=j.t+delay
 j.nextWalk=0;j.mark=nil;j.best=nil;j.stuck=nil
end
function Outing.stop(j,d)if j then stop(j,d,6) end end
function Outing.suspend(j,d)
 if not j then return end
 if j.exchange then stop(j,d,6)
 elseif j.scene then World.suspend(j.scene) end
end
function Outing.canToggle(j,id)
 if not j or j.id~=id or j.ended or j.ride or j.enter or (j.kind=="drive" and not j.roadTrip) then return nil end
 if j.phase=="together" or j.phase=="following" or j.leisure or j.phase=="waiting" then return j.relaxed==true end
 return nil
end
function Outing.toggle(j,id,d)
 local curr=Outing.canToggle(j,id)
 if curr==nil then return "Meet your companion on foot first." end
 j.relaxed=not curr
 stop(j,d,1)
 return if j.relaxed then "They can mingle when you stop." else "They'll stay close."
end
function Outing.begin(j,c)
 j.relaxed=true;j.personality=c.personality;j.music=c.favorite=="music"
 j.favorite=c.favorite;j.visits={}
 j.cool={};j.still=0;j.lastLeisure=c.lastLeisure
 j.nextLeisure=0;j.once={};j.due=0
end
local function success(j,k,d)
 local kind=kindMap[k] or k
 local delay=if kind=="drink" then 150 elseif kind=="dancefloor" then 60 else 90
 j.cool[k]=j.t+delay
 if kind=="drink" then j.cool.drink=j.t+delay;j.cool.counter=j.t+delay end
 j.previousLeisure=j.lastLeisure;j.lastLeisure=kind
 j.visits[kind]=(j.visits[kind] or 0)+1
 if j.scene and j.scene.point then j.lastProp=j.scene.point.hash end
 -- Do not offer a freshly completed autonomous beat as the next date idea.
 if j.date and not j.dateWorld and j.date.cool then
  local id=if kind=="dancefloor" then "dance" else kind
  j.date.cool[id]=math.max(j.date.cool[id] or 0,j.cool[k])
 end
 if j.dateWorld and d.onDateWorld then d.onDateWorld(j,kind) end
 if not j.once[kind] then
  j.once[kind]=true
  if d.remember then d.remember(j,kind) end
 end
 stop(j,d,if j.personality=="outgoing" then 11 else 17)
end
local function launch(j,k,d)
 local w,why=World.start(j,k,d)
 if not w then
  j.cool[k]=j.t+12
  if d.trace then d.trace(k,why) end
  return false
 end
 j.scene=w;j.leisure=if w.point then "Heading to a spot" else "Settling in"
 return true
end
local function quiet(d,p)return d.safe("AUDIO::IS_ANY_SPEECH_PLAYING","h->b",p)==false end
local function ambient(d,h)
 -- GENERIC_GREET, standard priority on that actor's own bank. No forced take.
 local req=buffer.create(128)
 buffer.writeu32(req,0x10,0x9C023ECA)
 buffer.writeu32(req,0x1C,0x3CA9FB81)
 return d.safe("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE","h,sbuf->b",h,req)==true
end
local function observed(d,h)
 return d.safe("AUDIO::_GET_PLAYING_SPEECH_CONTEXT","h->u32",h)==0x57E9B79C
end
local function face(j,k,d,p)
 if not p or not quiet(d,p) or not quiet(d,j.h) then return false end
 local idle=d.safe("TASK::_GET_SCENARIO_TYPE_OF_POINT_PED_IS_USING","h->u32",j.h)
 if idle~=0 and idle~=0x6C8555B7 then return false end
 if not d.task("TASK::TASK_TURN_PED_TO_FACE_ENTITY","h,h,i32,u32,f32,u32->",j.h,p,1500,0,0,0) then return false end
 j.exchange={peer=p,kind=k,model=d.model(p),time=j.t,step=1}
 j.leisure=labels[k]
 return true
end
local function exchange(j,d)
 local e=j.exchange
 local p=e.peer
 if not d.safePed(p,j.me) or d.model(p)~=e.model or not quiet(d,j.me) then return false end
 local age=j.t-e.time
 if e.kind=="order" then
  -- A short acknowledgement of an actual server, then a real drinking scenario.
  if Venue.server(j,d)~=p or age>6 then return false end
  if e.step==1 and age>.7 then
   e.step=2
   if quiet(d,p) and quiet(d,j.h) then ambient(d,j.h) end
  end
  if age<1.8 or not quiet(d,j.h) then return true end
  j.exchange=nil
  return launch(j,"counter",d) or launch(j,"drink",d)
 end
 if age>8 or not Venue.guest(j,d,p) then return false end
 if age<.9 then return true end
 if e.step==1 then
  if not quiet(d,p) or not quiet(d,j.h) or not ambient(d,j.h) then return false end
  e.step=2
 end
 if e.step==2 then
  if observed(d,j.h) then e.step=3 end
  return age<3
 end
 if e.step==3 then
  if not quiet(d,j.h) then return true end
  if quiet(d,p) then
   if not ambient(d,p) then return false end
  end
  e.step=4
 end
 if observed(d,p) then success(j,"socialize",d);return true end
 return true
end
local function uninterrupted(j,d)
 return d.safe("AUDIO::_IS_ANY_SCRIPTED_CONVERSATION_PLAYING","b->b",true)==false and quiet(d,j.me)
end
local function eligible(j,d)
 local n,h=d.safe,j.h
 return n("PED::IS_PED_A_PLAYER","h->b",h)==false and (n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)==false or (d.owns and d.owns(h)))
  and n("PED::_HAS_BUDDY_GROUP","h->b",h)==false and n("PED::IS_PED_IN_COMBAT","h,h->b",h,none)==false
  and n("PED::IS_PED_FLEEING","h->b",h)==false and n("PED::IS_PED_RAGDOLL","h->b",h)==false
  and n("PED::IS_PED_FALLING","h->b",h)==false and n("PED::IS_PED_SWIMMING","h->b",h)==false
  and uninterrupted(j,d)
end
-- Rank actions only, never queue a native handle or an instruction for later.
-- A missing prop falls through to the next idea in this same idle window.
local tastes={
 outgoing={dance=12,socialize=10,drink=8,sit=3,lean=5},
 reserved={sit=12,lean=10,drink=5,dance=4,socialize=1},
 creative={lean=12,dance=10,sit=8,drink=6,socialize=4},
 competitive={dance=11,lean=10,socialize=7,drink=6,sit=4},
 relaxed={sit=11,lean=10,drink=9,socialize=6,dance=4},
}
local function choose(j,d,a)
 a.beside=World.postures(d)[a.pose]
 local menu={}
 local taste=tastes[j.personality] or tastes.relaxed
 local function ready(k)return (j.cool[k] or 0)<=j.t end
 local function offer(k,bonus)
  if not ready(k) or not Venue.permits(j,k) then return end
  local kind=kindMap[k] or k
  local weight=(taste[k] or 0)+bonus
  if kind==j.lastLeisure then weight-=32 end
  if kind==j.previousLeisure then weight-=9 end
  weight-=math.min(3,j.visits[kind] or 0)*6
  local i=#menu+1
  while i>1 and menu[i-1].weight<weight do i-=1 end
  table.insert(menu,i,{kind=k,weight=weight})
 end
 -- The player's current scenario is a stronger cue than the venue alone.
 offer("dance",(if a.match then 18 else 3)+(if j.music then 9 else 0))
 offer("drink",if j.favorite=="food" then 11 else 3)
 if a.guest and not j.date then offer("socialize",0) end
 offer("sit",if a.beside=="sit" then 18 elseif j.roadTrip then 2 else 0)
 offer("lean",if a.beside=="lean" then 18 elseif j.favorite=="travel" then 4 else 0)
 for _,v in ipairs(menu) do
  local k=v.kind
  if k=="drink" then
   local p=if ready("counter") then Venue.server(j,d) else nil
   if p and face(j,"order",d,p) then return true end
   if ready("counter") and launch(j,"counter",d) then return true end
   if launch(j,"drink",d) then return true end
  elseif k=="socialize" then
   local p=a.guest
   if Venue.guest(j,d,p) and d.model(p)==a.guestModel and face(j,k,d,p) then return true end
  elseif launch(j,k,d) then return true end
 end
 -- A quiet break is a fallback, never a substitute for an occupied prop.
 if ready("relax") and j.still>=10 and launch(j,"relax",d) then return true end
 return false
end
local function controlled(j,d)
 if j.ended or j.waiting or j.distress or j.ride or j.enter or j.formation or j.meetingOnly
  or d.blocked or d.paused or d.suspended then return false end
 if not j.token then return true end
 return d.me==j.me and d.permit and d.permit(j)==true and d.partner and d.partner.authorized(j,d)==true
end
-- Returning true yields normal follow only while an activity actually owns this turn.
function Outing.tick(j,d,r,dt)
 if (not j.relaxed and not j.dateWorld) or (j.kind=="drive" and not j.roadTrip) or j.t<j.nextLeisure then return false end
 local holding=j.exchange or j.scene
 if (j.date and not j.dateWorld and (j.date.work or j.date.offer)) or (holding and not controlled(j,d)) then
  if holding then stop(j,d,6) else j.still=0 end
  return false
 end
 if r>(if holding then 9 else 2.7) or (d.safe("ENTITY::GET_ENTITY_SPEED","h->f32",j.me) or 20)>.6
   or (holding and not Venue.shared(j,d)) then
  if holding then stop(j,d,6) else j.still=0;j.area=nil end
  return false
 end
 if not holding and ((d.safe("ENTITY::GET_ENTITY_SPEED","h->f32",j.h) or 20)>.6 or j.t<j.nextWalk+.35) then
  j.still=0;return false
 end
 j.still+=dt
 if j.still<1 then return false end
 if not holding and j.t<j.due then return false end
 if j.scene then
  -- World.tick performs fresh actor, mission, combat and movement checks.
  -- Retain the two speech gates and refuse any mismatched tracking object.
  if j.exchange or j.scene.source~=j or not uninterrupted(j,d) then stop(j,d,4);return false end
 elseif not eligible(j,d) then stop(j,d,4);return false end
 if j.exchange then
  if exchange(j,d) then return true end
  if j.exchange and j.exchange.kind=="order" then j.cool.counter=j.t+30
  elseif j.exchange then j.cool.socialize=j.t+30 end
  stop(j,d,7);return false
 end
 if j.scene then
  local k=j.scene.kind
  local e,reason=World.tick(j.scene,dt,d)
  if e=="active" then j.leisure=j.scene.label or labels[k]
  elseif e=="complete" then success(j,k,d)
  elseif e~="pending" then
   if d.trace then d.trace(k,reason) end
   j.cool[k]=j.t+30;stop(j,d,6);return false
  end
  return true
 end
 j.due=j.t+1
 local a=Venue.scan(j,d)
 if not a or j.still<(if j.personality=="reserved" then 8 else 5) then return false end
 if not quiet(d,j.h) then return false end
 if controlled(j,d) and choose(j,d,a) then return true end
 if j.still>10 then stop(j,d,10) end
 return false
end
-- Availability is checked twice. Never store a native point in a menu ticket.
function Outing.probe(j,d)
 local opts={relax=j.t>=(j.cool.relax or 0)}
 if j.t>=(j.date.scan or 0) then
  local ok=pcall(Venue.scan,j,d)
  j.date.scan=j.t+1
  if not ok then j.area=nil end
 end
 opts.dance=Venue.permits(j,"dance")
 opts.drink=Venue.permits(j,"drink") and j.t>=(j.cool.drink or 0)
 for _,k in ipairs({"sit","lean"})do
  local ok,free=pcall(World.free,j,k,d)
  opts[k]=ok and free==true and j.t>=(j.cool[k] or 0)
 end
 return opts
end
function Outing.request(j,k,d)
 if not (k=="sit" or k=="lean" or k=="drink" or k=="relax") or not j.date or j.scene or j.exchange then return false end
 if not controlled(j,d) or not Venue.scan(j,d) or not Venue.permits(j,k) or not eligible(j,d) then return false end
 if (j.cool[k] or 0)>j.t then return false end
 if (k=="drink" and launch(j,"counter",d)) or launch(j,k,d) then
  j.nextLeisure=0;j.still=6;return true
 end
 return false
end

function Outing.configure(d)
 d.venue=Venue.permits
 d.hash=function(name)return bit32.band(vise.joaat(name),0xFFFFFFFF) end
end
return Outing

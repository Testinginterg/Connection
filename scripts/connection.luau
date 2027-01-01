-- Connection: independent social system with native prompts and phone-kit handset UI.
local Core=require("connection_core")
local Store=require("connection_store")
local Portrait=require("connection_portrait")
local portraitModels=require("connection_portrait_models")
local portraits=Portrait.new()
local Discovery=require("connection_discovery")
local discovery=Discovery.new()
local storeBlocked=false
local nextMessages=0
local gameMinute=nil
local Appearance=require("connection_appearance")
local Characters=require("connection_characters")
local Names=require("connection_names")
local nextNameCheck=0
local openContact=nil
local openUntil=0
local styleKey=nil
local nextStyle=0
local Greet=require("connection_greet")
local Voice=require("connection_voice")
local SpeechScore=require("connection_speech_scores")
local scoreIndex=require("connection_score_index")
local speechAliases=require("connection_speech_aliases")
local speechScore=SpeechScore.new()
local speechTarget=nil
local speechUntil=0
local speechNext=0
local voiceCatalog=require("connection_voice_catalog")
local voice=Voice.new()
local greet=Greet.new()
local Selfie=require("connection_selfie")
local selfie=Selfie.new()
local selfieClock=0
local N=vise.native
local Identity=require("connection_identity")
local Memory=require("connection_memory")
local Feedback=require("connection_feedback")
local Branches=require("connection_branches")
local Gestures=require("connection_gestures")
local gestures=Gestures.new()
local Rendezvous=require("connection_rendezvous")
local Arrival=require("connection_arrival")
local arrivals=Arrival.new()
local mem=Memory.new(vise)
local recognize=nil
local meetJob=nil
local stateByPlayer={}
local currentPlayer=nil
local state=nil
local candidate=nil
local handles={}
local live={}
local requestQueue={}
-- Native lists exclusively own their buttons. The overlay only runs on open failure.
local group=nil
local groupData=nil
local groupActions=nil
local groupOpenedAt=0
local gate={untilTime=0,latched=false,hide=true}
local Hangout=require("connection_hangout")
local activity=nil
local saveTimer=0
local dirty=false
local style="casual"
local Phone=require("connection_phone")
local phoneLink=Phone.new()
local nextSync=0
local nextPoll=0
local pendingInvite=nil
local poseKey=nil
local serial=0
local function token()
 serial+=1
 return string.format("%08x%08x%08x%08x",math.floor(vise.time.clock()*1000)%4294967296,serial%4294967296,math.random(1,99999999),math.random(1,99999999))
end
local function cancelInvite()
 local q=pendingInvite;pendingInvite=nil
 if q and q.sent then pcall(vise.events.emit,"connection.ostim.cancel",q.packet) end
end
local backend="OStimGTA not detected"
local status="Meet someone nearby or browse profiles."

local observationTimer=0
local activityTimer=0
local buf=buffer.create(16)
local function safe(name,sig,...) local ok,a,b,c=pcall(N.call,name,sig,...);if ok then return a,b,c end;return nil end
local function valid(h) return type(h)=="string" and N.handle_valid(h) and safe("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true end
local function player() return safe("PLAYER::PLAYER_PED_ID","->h") end
local function model(h) return valid(h) and tostring(safe("ENTITY::GET_ENTITY_MODEL","h->u64",h) or "") or "" end
local function outfit(h) local n=valid(h) and safe("PED::_GET_EQUIPPED_OUTFIT_FOR_PED","h->u32",h);return type(n)=="number" and tostring(n) or "" end
local function look(h) return model(h)..":"..outfit(h) end
local function pos(h) return safe("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true) end
local function distance(a,b) local x,y,z=pos(a);local X,Y,Z=pos(b);if not x or not X then return math.huge end;return math.sqrt((x-X)^2+(y-Y)^2+(z-Z)^2) end
local function safePed(h,me) return valid(h) and h~=me and safe("PED::IS_PED_HUMAN","h->b",h)==true and safe("PED::IS_PED_DEAD_OR_DYING","h,b->b",h,true)==false end
local diagnosticTimes={}
local diagnosticsClock=0
local function diagnostic(key,detail)
 if diagnosticsClock-(diagnosticTimes[key] or -30)>=10 or key=="talk pressed" then
  vise.log("[Connection] interaction "..key..": "..detail)
  diagnosticTimes[key]=diagnosticsClock
 end
end
local function eligible(h,me)
 return safePed(h,me) and distance(h,me)<=4.0
end
local function target(me)
 local index=safe("PLAYER::GET_PLAYER_INDEX","->i32")
 if type(index)~="number" then return nil end
 for _,name in ipairs({"PLAYER::GET_PLAYER_TARGET_ENTITY","PLAYER::GET_ENTITY_PLAYER_IS_FREE_AIMING_AT"}) do
  buffer.fill(buf,0,0)
  if safe(name,"i32,buf->b",index,buf)==true then
   local h=buffer.readstring(buf,0,16)
   if eligible(h,me) then return h end
  end
 end
 return nil
end
local function nearAt(me,x,y,z,r,includeBusy)
 buffer.fill(buf,0,0)
 if safe("PED::GET_CLOSEST_PED","v3,f32,b,b,buf,b,b,b,b->b",x,y,z,r,true,true,buf,includeBusy,includeBusy,includeBusy,includeBusy)==true then
  local h=buffer.readstring(buf,0,16)
  if eligible(h,me) then return h end
 end
 return nil
end
local function closest(me)
 local h=target(me);if h then return h end
 local x,y,z=pos(me);if type(x)~="number" then return nil end
 local fx,fy,fz=safe("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",me)
 if type(fx)=="number" and type(fy)=="number" then
  h=nearAt(me,x+fx*1.6,y+fy*1.6,z,2.6,true)
  if h then return h end
 end
 h=nearAt(me,x,y,z,4.0,true) or nearAt(me,x,y,z,4.0,false)
 return h
end
local greetControl=vise.joaat("INPUT_INTERACT_LOCKON_POS")
local aimControl=vise.joaat("INPUT_AIM")
local prevPlayerSpeech=false

local Dance=require("connection_dance")
local dance=Dance.new()
local pendingDance=nil
vise.events.on("connection.dance.result",function(e)Dance.reply(dance,e)end)
local Menu=require("connection_menu")
local panel=Menu.new(safe,diagnostic)
local pad,edge=panel.pad,panel.edge
local street={}
local function resetStreet()
 table.clear(street);Greet.cancel(greet);prevPlayerSpeech=false
end
local function keyDown(k)
 local ok,down=pcall(vise.input.is_down,k)
 return ok and down==true
end
local function inputBusy()
 return pad("CROSS") or pad("CIRCLE") or pad("DPAD_RIGHT") or keyDown(13) or keyDown(27) or keyDown(71) or keyDown(8)
end
local function unarmed(me)
 return safe("WEAPON::IS_PED_ARMED","h,i32->b",me,6)==false
end
local function focusHeld()
 local aim=safe("PAD::IS_CONTROL_PRESSED","i32,u32->b",0,aimControl)==true
 local lt=pad("L2") or pad("LT")
 if not aim and not lt then
  local ok,axis=pcall(vise.input.pad_axis,"LT")
  if not ok or type(axis)~="number" or axis<=0.35 then
   ok,axis=pcall(vise.input.pad_axis,"LEFT_TRIGGER")
   if not ok or type(axis)~="number" or axis<=0.35 then
    local mouse,down=pcall(vise.input.is_down,"RMB")
    return mouse and down==true
   end
  end
 end
 return true
end
local function nativeFocus(me,mapped,held)
 if not mapped and not (if held~=nil then held else focusHeld()) then return nil end
 local index=safe("PLAYER::GET_PLAYER_INDEX","->i32") or 0
 for _,alt in ipairs({false,true}) do
  buffer.fill(buf,0,0)
  if safe("PLAYER::GET_PLAYER_INTERACTION_TARGET_ENTITY","i32,buf,b,b->b",index,buf,alt,alt)==true then
   local h=buffer.readstring(buf,0,16)
   if safePed(h,me) and distance(h,me)<5 then return h end
   return nil,true
  end
 end
 -- A native prompt may retain the target for a few frames after lock-on drops.
 -- Only consider it while actively focusing or using the greet control.
 local h=safe("PLAYER::_GET_PROMPT_TARGET_ENTITY","->h")
 if safePed(h,me) and distance(h,me)<5 and (mapped or handles[h] or safe("PLAYER::IS_PLAYER_TARGETTING_ENTITY","i32,h,b->b",index,h,false)==true) then return h end
 return nil
end
local function save()
 if not dirty or not state or storeBlocked then return end
 local packet,why=Store.pack(stateByPlayer)
 if not packet then diagnostic("save postponed",why);return end
 local ok,result,err=pcall(vise.storage.set,"connection_v1",packet)
 if ok and result then
  dirty=false
  if not diagnosticTimes["saved"] then vise.log("[Connection] compact relationship save OK");diagnosticTimes["saved"]=diagnosticsClock end
 else diagnostic("save failed",tostring(err or result)) end
end
local function notify(text) status=text;pcall(vise.gameui.notice,"toast","Connection",text,nil,3) end
local function hexHandle(h)
 local b=buffer.fromstring(h)
 return string.format("%08x%08x%08x%08x",buffer.readu32(b,4),buffer.readu32(b,0),buffer.readu32(b,12),buffer.readu32(b,8))
end
local function syncPhone()
 local contacts=Core.list(state)
 for _,row in ipairs(contacts) do
  local c=Core.get(state,row.id)
  if c and type(c.portrait)=="string" and string.match(c.portrait,"^p%d+_%d+%.png$") then row.portrait=c.portrait end
 end
 local ok,why=pcall(Phone.sync,phoneLink,contacts,currentPlayer)
 if not ok then diagnostic("phone sync",tostring(why)) end
 nextSync=diagnosticsClock+5
end
local function forward(c,old)
 if not c or not c.matched or not c.messages or c.messages[#c.messages]==old then return end
 syncPhone()
 local start=#c.messages
 if start>1 and c.messages[start-1]~=old and c.messages[start-1].who=="you" then start-=1 end
 for i=math.max(1,start),#c.messages do
  local m=c.messages[i]
  local send=if m.who=="you" then Phone.outgoing else Phone.incoming
  if send then pcall(send,phoneLink,c.id,m.text) end
 end
end
local function hidePrompt() panel.prompt=nil end
local function closeGroup(consumed)
 recognize=nil
 if group then
  panel.close(consumed)
  gate.latched=true;gate.untilTime=diagnosticsClock+.35;gate.hide=true
  resetStreet();candidate=nil
 end
 group=nil;groupData=nil;groupActions=nil
end
-- The coordinator owns actor bindings. Only a new activity uses the 5 m conversation radius.
local Outing=require("connection_outing")
local Progress=require("connection_progress")
local companion={stranger=function(h)return handles[h]==nil and not Names.fixed(model(h)) end,safe=safe,task=function(name,sig,...)
 local ok,why=pcall(N.call,name,sig,...)
 if not ok then diagnostic("companion task",name.." "..tostring(why)) end
 return ok and why~=false
end,valid=valid,model=model,outfit=outfit,distance=distance,safePed=safePed,pos=pos,
 bound=function(id,h) return handles[h]==id and live[id]~=nil and live[id].h==h end}
companion.bonds=require("connection_bonds")
companion.partner=require("connection_companion")
companion.unarmed=unarmed
companion.groupValid=N.handle_valid
function companion.config()
 if type(N.resolve)~="function" then return false end
 for _,n in ipairs({"PED::GET_PED_GROUP_INDEX","PED::DOES_GROUP_EXIST","PED::GET_PED_AS_GROUP_LEADER",
   "PED::IS_PED_GROUP_MEMBER","PED::SET_PED_AS_GROUP_MEMBER","PED::REMOVE_PED_FROM_GROUP","PLAYER::_IS_SWITCH_PARTNER_ACTIVE"}) do
  local ok,key=pcall(N.resolve,n)
  if not ok or type(key)~="string" or key=="" or key=="0x0000000000000000" then return false end
 end
 return true
end
Outing.configure(companion)
companion.trace=function(k,msg)
 if k=="companion" or k=="safety" then vise.log("[Connection] "..k.." "..tostring(msg))
 else diagnostic("outing "..k,tostring(msg)) end
end
companion.mingle=Outing.tick;companion.interrupt=Outing.stop
local Beacon=require("connection_beacon")
local beacon=Beacon.new()
companion.marker=Beacon.new()
local releaseRide=nil
-- Pure synchronous query. No native calls, event emissions or nested exports.
function companion.reserved(h)
 if type(h)~="string" then return nil end
 if #h==32 and h:match("^%x+$") then h=h:gsub("%x%x",function(x)return string.char(tonumber(x,16))end) end
 if #h~=16 or h==string.rep("\0",16) then return nil end
 local function holds(j)
  return j and (j.h==h or (j.formation and j.formation.h==h) or (j.rideGuard and j.rideGuard.h==h))
 end
 return Arrival.reserved(arrivals,h) or holds(arrivals.bound) or companion.arriving==h
  or holds(meetJob) or holds(activity) or holds(releaseRide) or holds(companion.cleanupJob) or false
end
if vise.exports and vise.exports.provide then
 local ok,err=pcall(vise.exports.provide,"connection.actor_reserved_v1",companion.reserved)
 if not ok or err==false then vise.log("[Connection] actor reservation export unavailable") end
end
function companion.free(h)
 local api=vise.exports
 if not api then return true end
 local ok,free=pcall(function()
  local exists=api.has("camp_life.mine")
  return exists==false or (exists==true and api.call("camp_life.mine",h)==false)
 end)
 return ok and free==true
end
-- The profile owns the invitation. Only the fresh result of this particular
-- create request can represent it. Never write a native handle into a save.
function companion.wants(c,allowExpired)
 if not c or not c.meeting or c.archived or not Arrival.canProxy(c) or Names.fixed(c.model)
  or not Core.can(c,"hangout") or Core.get(state,c.id)~=c or not currentPlayer
  or (c.memory and c.memory.player and c.memory.player~=currentPlayer:upper()) then return false end
 local v=Core.meeting(c,gameMinute)
 return v and v.hasPoint and (not v.expired or allowExpired==true) and (c.plan=="drive" or c.plan=="hangout")
end
function companion.resumable(c)
 local v=Core.meeting(c,gameMinute)
 return gameMinute and v and v.expired and v.hasPoint and not activity and not storeBlocked
  and not companion.booking and not releaseRide and not companion.cleanupJob and not Core.planPending(c)
  and companion.wants(c,true)
end
function companion.reserve(c)
 if not companion.wants(c) then return end
 if not c.meeting.hold then c.meeting.hold=true;dirty=true end
 local prior=companion.booking
 if not prior or prior.world~=state or prior.c.meeting~=prior.m or not companion.wants(prior.c) then
  companion.booking={world=state,c=c,m=c.meeting}
  companion.meetTimer=.4
  if not arrivals.appointments then arrivals.appointments=setmetatable({},{__mode="k"}) end
  if arrivals.appointments[c]~=c.meeting then arrivals.seen[c]=nil;arrivals.appointments[c]=c.meeting end
  vise.log("[Connection] meetup "..c.id.." / venue reserved")
 end
end
function companion.represents(c,h)
 local x=companion.projection
 return x~=nil and state==x.world and x.c==c and x.h==h and Core.get(state,c.id)==c and x.j==arrivals.bound
  and x.j.h==h and h==x.j.result and x.j.model==c.model and x.j.outfit==c.outfit
  and currentPlayer==x.player and x.j.proxy and companion.bound(c.id,h) and live[c.id].proxy==x.j
end
function companion.owns(h)
 local x=companion.projection
 return x~=nil and companion.represents(x.c,h) and Arrival.owns(arrivals,h)
end
function companion.approved(c,me,h)
 if not companion.represents(c,h) then return false end
 local x=companion.projection
 if x.j.me~=me or not valid(h) or model(h)~=c.model or outfit(h)~=x.j.actualOutfit then return false end
 if x.j.owned then
  if not Arrival.owns(arrivals,h) then return false end
 elseif safe("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)~=false then return false end
 return Memory.control(mem,nil,h)
end
-- A released portrayal can remain visible until the engine streams it out.
-- Do not turn it into a second discovery card or assign it to a different contact.
function companion.isRetired(h)
 local retired=arrivals.retired
 if not retired then return false end
 for i=#retired,1,-1 do
  local r=retired[i]
  if r.h==h then
   local m=model(h)
   if m==r.model or m=="" then return true end
   table.remove(retired,i)
  end
 end
 return false
end
function companion.unproject()
 local x=companion.projection
 if not x or arrivals.bound==x.j then return end
 companion.projection=nil;companion.arriving=nil;meetJob=nil
 Beacon.clear(beacon)
 if x.world~=state then return end
 local id=x.c.id
 if handles[x.h]==id then handles[x.h]=nil end
 if live[id] and live[id].proxy==x.j then live[id]=nil end
 local prior=x.prior
 if prior and not live[id] and not handles[prior.h] and Core.get(state,id)==x.c and not x.c.archived
    and valid(prior.h) and model(prior.h)==prior.model and outfit(prior.h)==prior.outfit then
  live[id]=prior;handles[prior.h]=id
 end
 vise.log("[Connection] meetup "..id.." / venue actor released")
end

function companion.preflight(c,me,h,seen)
 if not h or not c or not currentPlayer or not companion.bound(c.id,h)
  or not companion.partner.authorized({id=c.id,h=h,me=me,model=c.model,outfit=live[c.id].outfit,boundRead=true},companion)
  or not companion.free(h) then return false end
 if live[c.id].proxy then return companion.approved(c,me,h) end
 if companion.wants(c) then return false end
 if c.memory and c.memory.key then
  if c.memory.player~=currentPlayer:upper() then return false end
  local ref=seen
  if seen==nil then ref=Memory.resident(mem,c) end
  if not ref or ref.h~=h or (ref.outfit or c.outfit)~=live[c.id].outfit then return false end
  return true,ref.generation
 end
 return Memory.control(mem,c,h)
end
function companion.permit(j)
 local c=Core.get(state,j.id)
 local h=j.h or (j.formation and j.formation.h) or (j.rideGuard and j.rideGuard.h)
 if j.proxy or (c and live[c.id] and live[c.id].proxy) then
  return c and h and j.me==companion.me and j.proxy==arrivals.bound and companion.free(h) and companion.approved(c,j.me,h)
 end
 return c and h and j.me==companion.me and companion.bound(j.id,h) and companion.free(h)
  and (c.memory and c.memory.key or nil)==j.residentKey
  and (not j.residentKey or c.memory.player==string.upper(currentPlayer))
  and Memory.control(mem,c,h,j.claimGeneration)
end
function companion.finish(j,why)
 if not (j.formation or j.rideGuard) then return end
 if not companion.permit(j) or not companion.partner.detach(j,companion,why) then
  if j.formation or j.rideGuard then companion.cleanupJob=j;companion.retry=0 end
 end
end
local function endActivity(reason)
 if reason~="manual" and releaseRide then
  companion.finish(releaseRide,"release interrupted");releaseRide=nil
 end
 if not activity then return end
 local j=activity;activity=nil;activityTimer=0
 Beacon.clear(companion.marker)
 if reason~="manual" or not j.ride or j.ended then companion.finish(j,"end") end
 Outing.stop(j,companion)
 if j.date then
  if pendingInvite and pendingInvite.dateTask then cancelInvite() end
  if selfie.id==j.id and j.date.work and j.date.work.kind=="selfie" then Selfie.cancel(selfie) end
  if dance.job and dance.job.dateTask then Dance.cancel(dance) end
  if voice.job and voice.job.dateTask then Voice.cancel(voice) end
  local c=Core.get(state,j.id)
  if c and reason=="manual" then c.dateAccepted=nil;dirty=true end
 end
 if reason=="manual" and j.ride and not j.ended then
  releaseRide=j;vise.log("[Connection] release passenger when stopped "..j.id);return
 end
 local ok,why=pcall(Hangout.stop,j,nil)
 vise.log("[Connection] hangout end "..j.id.." "..tostring(reason).." cleanupCallOk="..tostring(ok))
 if not ok then diagnostic("release companion",tostring(why)) end
end
local function selectPlayer(me)
 local m=model(me);if m=="" then return false end
 if m~=currentPlayer then
  if currentPlayer~=nil then
   Beacon.clear(beacon);hidePrompt();closeGroup();endActivity("player switch");companion.cleanupJob=nil;companion.arriving=nil;Gestures.cancel(gestures);Arrival.cancel(arrivals);companion.unproject();companion.booking=nil;meetJob=nil
   for _,e in ipairs(requestQueue) do
    pcall(vise.events.emit,"phone_kit.reply",{id=e.id,ok=false,v="Character changed. Reopen Connection."})
   end
   requestQueue={};status="Character changed. Open Connection again."
  end
  resetStreet();save();Portrait.cancel(portraits);discovery=Discovery.new();gameMinute=nil;nextMessages=0;openContact=nil;styleKey=nil;nextStyle=0;nextSync=0;poseKey=nil;cancelInvite();pendingDance=nil;Dance.cancel(dance);Selfie.cancel(selfie);currentPlayer=m;if type(stateByPlayer[m])~="table" or stateByPlayer[m].schema~=1 or type(stateByPlayer[m].profiles)~="table" then stateByPlayer[m]=Core.new() end;state=stateByPlayer[m];Core.packScope(state,m,token());handles={};live={};candidate=nil;activity=nil;greet=Greet.new();Voice.cancel(voice);SpeechScore.clear(speechScore);speechTarget=nil;speechUntil=0;prevPlayerSpeech=false end
 return true
end
local function queuePortrait(c,h,me,replace)
 if not c or not h or not me or (c.portrait and not replace) then return false end
 local kind=portraitModels[c.model]
 if kind~="f" and kind~="m" then return false end
 return Portrait.queue(portraits,c,h,me,diagnosticsClock)
end
-- Refresh at most one due identity at a time. No handles or names are shared across profiles.
local function refreshName(me)
 if diagnosticsClock<nextNameCheck then return end
 nextNameCheck=diagnosticsClock+0.25
 local due=nil
 for id,a in pairs(live) do
  if a.nameAt and a.nameAt<=diagnosticsClock and (not due or a.nameAt<live[due].nameAt) then due=id end
 end
 if not due then return end
 local a=live[due];local c=Core.get(state,due)
 if not c or not safePed(a.h,me) or not Characters.check(handles,live,due,a.h,model(a.h),outfit(a.h)) then
  Characters.unbind(handles,live,due);return
 end
 if distance(me,a.h)>20 then a.nameAt=diagnosticsClock+10;return end
 -- A generated meeting actor already has an owner. An ambient scanner
 -- cannot rename it or claim it before both sides acknowledge the link.
 if a.generated then a.nameAt=nil;return end
 local name,source=Names.lookup(a.h,a.model,safe)
 if not c.person then
  local key=Identity.person(a.h,safe)
  if key then c.person=key;dirty=true end
 end
 if not c.memory or not c.memory.key then
  local ref=Memory.resolve(mem,a.h)
  if ref and (not ref.profile or ref.profile==c.id) and Memory.bind(mem,c,a.h,ref) then dirty=true end
 end
 Names.schedule(a,diagnosticsClock,source)
 if source~="pending" and Names.update(c,name,source) then
  dirty=true;nextSync=0
  if groupData==c and panel.page=="root" then panel.title=c.name end
  vise.log("[Connection] existing name resolved "..c.id.." source="..source)
 end
end
local function grade(c,kind,score)
 if not c then return end
 local a=live[c.id]
 local h=a and handles[a.h]==c.id and valid(a.h) and model(a.h)==a.model and outfit(a.h)==a.outfit and a.h or nil
 if a and (a.proxy or (a.generated and not (c.memory and c.memory.key))) then h=nil end
 local ok,where=Feedback.commit(Memory,mem,c,h,state.clock,kind,score)
 if ok then
  dirty=true
  Progress.record(c,kind,score,gameMinute or state.gameMinute)
  vise.log("[Connection] memory "..c.id.." "..kind.." "..tostring(score).." "..tostring(where))
 end
end
-- Keep a single dated memory for each observed activity in an outing. Idling
-- or repeatedly buying a drink never adds points. One shared highlight at most.
companion.remember=function(j,kind)
 local c=Core.get(state,j.id)
 if j~=activity or not c or handles[j.h]~=c.id then return end
 local shared=(kind=="dancefloor" or kind=="drink") and distance(j.me,j.h)<=4.5
 local value=0
 if shared and not j.highlight and state.clock-(c.lastHighlight or -1000)>=300 then
  value=1;c.lastHighlight=state.clock;j.highlight=true
 end
 c.lastLeisure=kind;c.outingTopic=kind;dirty=true
 grade(c,kind,value)
end
local function attach(c,h,m,o,name,nameSource,person,ref,spawned)
 if not c or (live[c.id] and live[c.id].proxy) or not Characters.bind(handles,live,c,h,m,o) then return nil end
 if person then c.person=person end
 if name and nameSource~="pending" then Names.update(c,name,nameSource) end
 if ref and (not ref.profile or ref.profile==c.id) then
  Memory.bind(mem,c,h,ref)
  if Names.clean(ref.name) and not Names.fixed(m) and (not nameSource or nameSource=="pending") and (not c.nameSource or c.nameSource=="pending") then
   c.name=Names.clean(ref.name);c.nameSource="resident"
  end
 end
 if not spawned and not c.person and not Names.fixed(m) and not (c.memory and c.memory.key) then
  c.arrivalEligible=Arrival.eligible(c,h)==true
 end
 Names.schedule(live[c.id],diagnosticsClock,nameSource)
 if not portraitModels[m] then
  local male=safe("PED::IS_PED_MALE","h->b",h)
  if type(male)=="boolean" then c.appearance=if male then "m" else "f" end
 end
 dirty=true;nextSync=0
 return c
end
local function showRecognition(r,offset)
 groupActions=Identity.choices(r.rows,offset)
 group=panel.open("identify","Recognize someone?",groupActions,1,diagnosticsClock)
 if group then recognize=r;groupOpenedAt=diagnosticsClock;groupData={id="identify"};hidePrompt()
 else groupActions=nil end
end
local function getStreet(h,source,forceNew)
 local x=companion.projection
 if Arrival.reserved(arrivals,h) or (x and x.prior and h==x.prior.h) then return nil end
 if x and x.h==h then return if companion.approved(x.c,player(),h) then x.c else nil end
 if companion.isRetired(h) then return nil end
 local id=handles[h];local c=id and Core.get(state,id)
 local m,o=model(h),outfit(h)
 if m=="" then return nil end
 if c and Characters.check(handles,live,id,h,m,o) then return c end
 if id then Characters.unbind(handles,live,id) end
 local name,nameSource=Names.lookup(h,m,safe)
 local person=Identity.person(h,safe)
 local ref=Memory.resolve(mem,h)
 if ref and ref.player~=string.upper(currentPlayer) then ref=nil end
 local found,rows,why=Identity.find(state,h,m,o,person,ref,Names.fixed,live,valid,name,nameSource)
 if why=="already active" then return nil end
 if found then
  vise.log("[Connection] recognized "..found.id)
  return attach(found,h,m,o,name,nameSource,person,ref,false)
 end
 if rows and not forceNew then
  if (source=="identify" or source=="greet") and not group then
   showRecognition({rows=rows,h=h,m=m,o=o,person=person,me=player()},1)
  end
  return nil
 end
 if source=="identify" then return nil end
 if source=="greet" then source="street" end
 c=Core.profile(state,math.random,source or "street",function(key)
  local a=live[key]
  return (a~=nil and valid(a.h)) or (groupData and groupData.id==key) or (voice.job and voice.job.id==key) or (dance.job and dance.job.id==key)
 end,function(key)
  Characters.unbind(handles,live,key)
 end,name,nameSource)
 if attach(c,h,m,o,name,nameSource,person,ref,false) then
  if nameSource then vise.log("[Connection] name source "..c.id.." "..nameSource) end
  if source=="app" and not portraits.job and not group then queuePortrait(c,h,player(),false) end
 end
 return c
end
local function decorate(a,c)
 if not c then return a end
 a.appearance=string.lower(portraitModels[c.model] or c.appearance or "u")
 if type(c.portrait)=="string" and string.match(c.portrait,"^p%d+_%d+%.png$") then
  a.photo="photos/live/"..c.portrait;a.photoExact=true
 end
 return a
end
local function present(c)
 local a=Core.public(c);a.affinity=Core.affinity(c,style);return decorate(a,c)
end
local function deck()
 local a={}
 -- New portraits appear first. One card per observed identity.
 for pass=1,2 do
  for i=#state.deck,1,-1 do
   local c=Core.get(state,state.deck[i])
   if c and c.source=="app" and not c.attempted and ((c.portrait~=nil)==(pass==1)) then
    table.insert(a,decorate({id=c.id,name=c.name,personality=c.personality,style=c.style,favorite=c.favorite,
      activity=c.activity,affinity=Core.affinity(c,style)},c))
    if #a==8 then return a end
   end
  end
 end
 return a
end
local function liveFor(id,me)
 local a=live[id];if a and handles[a.h]==id and safePed(a.h,me) and model(a.h)==a.model and outfit(a.h)==a.outfit and distance(me,a.h)<5 then return a.h end
 return nil
end
local function boundActor(c,me)
 local a=c and live[c.id]
 if not a or handles[a.h]~=c.id or not safePed(a.h,me) or model(a.h)~=a.model or outfit(a.h)~=a.outfit then return nil end
 return a.h
end
function companion.inSight(me,h)
 local _,_,mz=pos(me)
 local _,_,hz=pos(h)
 if type(mz)~="number" or type(hz)~="number" or not (math.abs(hz-mz)<=1.8) then return false end
 local a=safe("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",me)
 local b=safe("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",h)
 return type(a)=="number" and a==b and safe("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",me,h,true,true)==true
end
-- Caller just verified the actor, model and outfit. Never substitute a
-- nearby ped. Rate-limit the diagnostic only, not the safety decision.
companion.alertAt=setmetatable({},{__mode="k"})
function companion.alert(c,me,h,active)
 if not c or not h or not companion.bound(c.id,h) then return nil end
 local why=Arrival.danger(me,h,active)
 if not why then return nil end
 if diagnosticsClock>=(companion.alertAt[c] or 0) then
  companion.alertAt[c]=diagnosticsClock+8
  vise.log("[Connection] safety "..c.id.." / "..why.." / "..(if active then "outing stopped" else "meetup deferred"))
 end
 if why=="hostile disposition" then return "Contact is hostile. Back away and try meeting another time." end
 if why=="fleeing" or why=="intimidated" or why=="threat" then
  return "Contact is alarmed. Give them space and try again when calm."
 end
 return "Combat nearby. Move to safety and try again after the fight."
end
-- Actions must recheck the binding, range, time window and visibility on every use.
local function canJoin(c,me)
 local h=liveFor(c.id,me)
 if not h or not Rendezvous.atSite(c,Core.meeting(c,gameMinute),me,pos) then return false end
 return (not c.meeting or companion.inSight(me,h)) and not companion.alert(c,me,h) and companion.preflight(c,me,h)
end
-- Pair checks run only for a date in progress. The phone never supplies a handle or clip name.
local dateEnv={nextCheck=0,dates=require("connection_dates"),social={},token=token,score=Core.score,random=math.random,
 clock=function()return state.clock end,minute=function()return gameMinute end,changed=function()dirty=true end}
function dateEnv.same(j)
 return activity==j and not j.ended and j.me==player() and companion.bound(j.id,j.h)
  and safePed(j.h,j.me) and model(j.h)==j.model and outfit(j.h)==j.outfit
end
function dateEnv.busy()
 return pendingInvite or pendingDance or dance.job or selfie.id or voice.job or gestures.job
end
function dateEnv.ready(j)
 if j.waiting or j.distress or j.formation or not dateEnv.same(j) then return false end
 return dateEnv.pairReady(j)
end
function dateEnv.pairReady(j)
 if j.ride or j.enter or j.scene or j.exchange or j.phase~="together" or
  not unarmed(j.me) or (j.kind=="drive" and not j.roadTrip) or distance(j.h,j.me)>3.2 then return false end
 local focus,invalid=nativeFocus(j.me)
 if invalid or (focus and focus~=j.h) then return false end
 local room=safe("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",j.me)
 if type(room)~="number" or room~=safe("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",j.h)
  or safe("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",j.me,j.h,true,true)~=true
  or safe("PED::IS_PED_A_PLAYER","h->b",j.h)~=false
  or (safe("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",j.h)~=false and not companion.owns(j.h))
  or safe("PED::_HAS_BUDDY_GROUP","h->b",j.h)~=false
  or safe("PLAYER::_GET_PARTNER_PED","->h")==j.h then return false end
 for _,h in ipairs({j.me,j.h}) do
  if safe("PED::IS_PED_ON_FOOT","h->b",h)~=true or
    safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false or
    safe("PED::IS_PED_IN_COMBAT","h,h->b",h,string.rep("\0",16))~=false or
    safe("PED::IS_PED_RAGDOLL","h->b",h)~=false or safe("PED::IS_PED_FALLING","h->b",h)~=false or
    safe("PED::IS_PED_SWIMMING","h->b",h)~=false or safe("PED::IS_PED_DEAD_OR_DYING","h,b->b",h,true)~=false or
    (safe("ENTITY::GET_ENTITY_SPEED","h->f32",h) or 99)>.6 then return false end
 end
 return safe("PED::IS_PED_FLEEING","h->b",j.h)==false
end
function dateEnv.pair(j)
 local a=safe("PED::IS_PED_MALE","h->b",j.me)
 local b=safe("PED::IS_PED_MALE","h->b",j.h)
 if type(a)~="boolean" or type(b)~="boolean" or a==b then return false end
 local x,y,z=pos(j.me);local X,Y,Z=pos(j.h)
 return type(x)=="number" and type(y)=="number" and type(z)=="number"
  and type(X)=="number" and type(Y)=="number" and type(Z)=="number"
  and math.abs(z-Z)<=.45 and (x-X)^2+(y-Y)^2+(z-Z)^2<=2.5^2
end
function dateEnv.valid(j,k)
 if k=="talk" then return Voice.available(voice,j.id,diagnosticsClock) end
 if k=="selfie" then return Core.can(Core.get(state,j.id),"selfie") end
 if k=="scene" then return dateEnv.pair(j) end
 if dateEnv.dates.isScene(k) then return dateEnv.social[k]==true and dateEnv.pair(j) end
 if k=="dance" or k=="drink" then return companion.venue(j,k)==true end
 return k=="relax" or k=="sit" or k=="lean"
end
function dateEnv.actions(j,c)
 local a=Outing.probe(j,companion)
 a.talk=dateEnv.valid(j,"talk");a.selfie=Core.can(c,"selfie")
 return a
end
function dateEnv.hint(j,title)
 if j.date.hints and j.date.hints>=3 then return end
 j.date.hints=(j.date.hints or 0)+1
 pcall(vise.gameui.notice,"tip","Date",title.."   /   Focus + D-pad Right or G",nil,3)
 vise.log("[Connection] date idea "..j.id.." "..j.date.offer.id)
end
function dateEnv.remember(j,k)
 local c=Core.get(state,j.id)
 if not c then return end
 -- Other actions already have their own verified memory callbacks.
 if dateEnv.dates.isScene(k) or k=="selfie" then
  local bonus=not j.date.bonus and state.clock-(c.lastDateMoment or -1000)>=300
  if bonus then
   c.lastDateMoment=state.clock;j.date.bonus=true
   c.trust=math.min(100,c.trust+1)
   c.attraction=math.min(100,c.attraction+1)
   dirty=true
  end
  grade(c,k,if bonus then 2 else 0)
 end
 vise.log("[Connection] confirmed date activity "..j.id.." "..k)
end
function dateEnv.running(j,t)
 if t.kind=="selfie" then return selfie.id==j.id and poseKey==t.pose end
 if t.kind=="dance" then return (dance.job and dance.job.dateTask==t) or false end
 if t.kind=="talk" then return (voice.job and voice.job.dateTask==t) or false end
 if dateEnv.dates.isScene(t.kind) then return pendingInvite and pendingInvite.dateTask==t end
 return j.scene and j.dateWorld==t
end
function dateEnv.finish(t,ok,message)
 local j=activity
 if not j or not j.date or not t or j.date.work~=t then return end
 dateEnv.dates.finish(j,t,ok,dateEnv,message)
 status=j.date.status
end
companion.mingle=function(j,d,r,dt)
 if j.date and not j.dateWorld and (j.date.work or j.date.offer or (j.t<=7 and not j.scene)) then return false end
 return Outing.tick(j,d,r,dt)
end
function companion.canWait(j)
 return companion.partner.canWait(j) and not dateEnv.busy()
end
local function activityView()
 local j=activity
 local c=j and Core.get(state,j.id)
 if not c then return false end
 return {id=j.id,name=c.name,kind=j.kind,date=dateEnv.dates.view(j),
   token=j.token,companion=companion.partner.label(j),canWait=companion.canWait(j),waiting=j.waiting==true,progress=math.floor(j.seconds),relaxed=if j.date and j.date.work then nil else Outing.canToggle(j,c.id),leisure=j.leisure,phase=j.phase or "waiting",awarded=j.awarded==true}
end
local function snapshot()
 local me=player()
 local contacts=Core.list(state)
 for _,a in ipairs(contacts) do
  local contact=Core.get(state,a.id)
  decorate(a,contact)
  local nearActor=liveFor(a.id,me)
  a.nearby=nearActor~=nil
  Feedback.read(contact,a)
  Rendezvous.details(a,contact,me,pos,Core.meeting(contact,gameMinute),a.nearby)
  if a.canJoin and (companion.alert(contact,me,nearActor) or not companion.preflight(contact,me,nearActor)) then a.canJoin=false end
  local head=contact and contact.texting and contact.texting.queue and contact.texting.queue[1]
  if head then
   a.pendingReply=true;a.typing=head.due-state.clock<=3
   a.planPending=Core.planPending(contact)
  end
 end
 return {homeSupported=Rendezvous.jason(currentPlayer) and not storeBlocked,homeSaved=Rendezvous.jason(currentPlayer) and state.meetHome~=nil,contactVersion=companion.bonds.version(state,currentPlayer),contacts=contacts,deck=deck(),status=status,style=style,backend=backend,activity=activityView()}
end
function companion.removeContact(fn,args)
 local single=fn=="connection.deleteContact"
 if storeBlocked or (single and type(args[1])~="string") then
  status="Contact list unavailable.";return snapshot()
 end
 local rows,note,count=companion.bonds.remove(stateByPlayer,state,currentPlayer,if single then args[1] else false,
  args[if single then 2 else 1],function(id)
   return (activity and activity.id==id) or (releaseRide and releaseRide.id==id) or
    (pendingDance and pendingDance.id==id) or (dance.job and dance.job.id==id) or
    (pendingInvite and pendingInvite.id==id) or selfie.id==id
  end,Store.pack,vise.storage.set)
 status=note
 if rows then
  dirty=false
  for id,c in pairs(rows) do
   Progress.reset(c)
   arrivals.seen[c]=nil
   if openContact==id then openContact=nil;openUntil=0 end
   if beacon.contact==id then Beacon.clear(beacon) end
   if meetJob and meetJob.id==id then meetJob=nil end
   if (arrivals.job and arrivals.job.c==c) or (arrivals.bound and arrivals.bound.c==c) then Arrival.cancel(arrivals) end
  end
  syncPhone()
 end
 local reply=snapshot();reply.removedCount=count or 0;return reply
end
local function handle(fn,args,inPerson)
 if fn=="connection.state" then
  local result=snapshot()
  if diagnosticsClock<openUntil and openContact then result.openContact=openContact end
  openContact=nil;openUntil=0
  return result
 end
 if fn=="connection.deleteContact" or fn=="connection.deleteAll" then return companion.removeContact(fn,args) end
 if fn=="connection.style" and Appearance.set(state,look(player()),args[1]) then style=args[1];styleKey=look(player());dirty=true;status="Style saved for this outfit." end
 if fn=="connection.home" then
  if inPerson or storeBlocked then status="Entrance settings unavailable.";return snapshot() end
  local ok,why=Rendezvous.home(state,currentPlayer,player(),args[1],safe,pos)
  if ok then dirty=true end
  status=why;return snapshot()
 end
 if fn=="connection.repin" then
  local c=Core.get(state,args[1])
  if inPerson or storeBlocked or activity or not Core.can(c,"hangout") or Core.planPending(c) then
   status="Can't update this plan right now.";return snapshot()
  end
  if companion.resumable(c) and args[2]==c.plan and args[3]==c.meeting.at then
   -- A fresh schedule token invalidates clicks retained from an expired card.
   local old=c.meeting
   c.meeting={at=gameMinute,kind=c.plan,mode=old.mode,place=old.place,category=old.category,
    x=old.x,y=old.y,z=old.z,date=old.date,hold=true}
   companion.reserve(c);dirty=true;status="Plan resumed. Head to the same meeting point."
   return snapshot()
  end
  local m,err=Rendezvous.repin(c,currentPlayer,state,gameMinute,player(),pos,safe,args[2],args[3])
  if not m then status=err;return snapshot() end
  local view=Core.meeting(c,gameMinute)
  local line="Let's meet "..(if m.category=="home" then "outside your place" else "by "..m.place).." at "..view.time..". I sent the pin."
  Core.received(c,line);dirty=true;status="Meeting point saved. Open Plans for directions."
  return snapshot()
 end
 if fn=="connection.profile" then
  local c=Core.get(state,args[1]);if not c then return false end

  if c.archived then return false end
  local result=present(c)
  companion.bonds.describe(c,result)
  result.favoriteActivity=result.activity;result.activity=activityView()
  -- One validated actor snapshot per profile read. Never reuse it for another request.
  local me=player()
  local h=boundActor(c,me)
  if companion.wants(c) and not companion.represents(c,h) then h=nil end
  local dist=if h then distance(me,h) else math.huge
  result.nearby=dist<5
  result.danceActive=dance.job~=nil or pendingDance~=nil
  local view=Core.textView(state,c,gameMinute,true)
  for k,v in pairs(view) do result[k]=v end
  result.planPending=Core.planPending(c)
  result.branches=if c.topicSerial then {} else Branches.options(c,true)
  result.history=Progress.view(c,true);result.gameMinute=gameMinute or state.gameMinute
  local here=Rendezvous.details(result,c,me,pos,view.meeting,result.nearby)
  result.canResume=companion.resumable(c)==true
  result.canRepin=not storeBlocked and not activity and Core.can(c,"hangout") and not result.planPending and Rendezvous.repairable(c,gameMinute)
  if c.meeting and c.plan then
   result.arrivalStage=Arrival.stage(arrivals,c)
   if h and dist<math.huge then result.contactDistance=math.ceil(dist) end
  end
  local alarm=if h and (result.canJoin or (here and c.meeting)) then companion.alert(c,me,h) else nil
  if not alarm and h and (result.canJoin or (here and c.meeting)) and not companion.preflight(c,me,h) then
   alarm="Contact is busy. Your plan is still saved."
  end
  if alarm then result.canJoin=false;result.arrivalStage="busy"
  elseif result.canJoin and c.meeting then result.canJoin=companion.inSight(me,h) end
  if c.meeting and c.plan and result.meeting and not result.meeting.expired then
   local j=arrivals.bound
   if alarm then result.arrivalHint=alarm
   elseif companion.wants(c) then
    if not companion.booking or companion.booking.c~=c then result.arrivalHint="Finish your other meetup first."
    elseif h and j and j.waitingHere then
     result.arrivalHint=c.name.." is waiting at "..c.meeting.place..". Walk up and put your phone away to start."
    elseif h and dist<5 then result.arrivalHint="Get on the same level, in sight, and close the phone to start."
    elseif h and dist<math.huge then result.arrivalHint=c.name.." is "..math.ceil(dist).." m away. Walk up to meet them."
    elseif arrivals.job and arrivals.job.c==c then result.arrivalHint="Checking the arrival at "..c.meeting.place.."."
    elseif arrivals.seen[c]==c.meeting.at then result.arrivalHint="Arrival unconfirmed. Waiting for the location to update."
    else result.arrivalHint="Head toward "..c.meeting.place..". Checking for a clear spot at the entrance." end
   elseif not result.meeting.open then result.arrivalHint="Scheduled for "..result.meeting.time.."."
   elseif result.canJoin then result.arrivalHint=c.name.." is here. Start from Plans."
   else result.arrivalHint="Meet "..c.name.." in person at the agreed place." end
  end
  Feedback.read(c,result)
  local first=c.texting and c.texting.queue and c.texting.queue[1]
  result.typing=first~=nil and first.due-state.clock<=3
  return result
 end
 if activity and activity.date and activity.date.work and table.find({"connection.dance","connection.invite","connection.selfie","connection.regroup"},fn) then
  status="Finish the date activity first.";return snapshot()
 end
 local special=fn=="connection.special"
 if special then fn="connection.invite" end
 if fn=="connection.startPlan" then
  -- Starting a specific schedule must never fall through to sending a new invitation.
  local c=Core.get(state,args[1])
  local m=c and c.meeting
  if not m or type(args[3])~="number" or m.at~=args[3] or m.kind~=args[2] or c.plan~=m.kind then
   status="Plans changed. Check the latest message.";return snapshot()
  end
  fn="connection.activity"
 end
 if pendingInvite and table.find({"connection.dance","connection.invite","connection.selfie","connection.activity"},fn) then
  status="A private invitation is in progress.";return snapshot()
 end
 if (pendingDance or dance.job) and table.find({"connection.dance","connection.invite","connection.selfie","connection.activity"},fn) then
  status="Finish the dance invitation first.";return snapshot()
 end
 if fn=="connection.date" then
  local c=Core.get(state,args[1])
  status=dateEnv.dates.select(activity,c,args[1],args[2],args[3],dateEnv)
  return snapshot()
 end
 if fn=="connection.swipe" then local c=Core.get(state,args[1]);if c and c.source=="app" and not c.attempted then if args[2]==true then local _,msg=Core.offer(state,c,style,math.random,look(player()));status=msg else c.attempted=true;status="Profile skipped." end;dirty=true end end
 if fn=="connection.route" then
  local c=Core.get(state,args[1])
  status=Rendezvous.route(c,Core.meeting(c,gameMinute),N.call)
 end
 if fn=="connection.text" then
  local sent,msg=Core.text(state,args[1],args[2],math.random,gameMinute,Branches)
  status=msg;if sent then dirty=true end
 end
 if fn=="connection.ask" then
  local contact=Core.get(state,args[1])
  if activity or (contact and (contact.plan or contact.meeting)) then status="Finish your plans first.";return snapshot() end
  local ok,msg
  if inPerson then ok,msg=Core.ask(state,args[1],math.random,true)
  else ok,msg=Core.phoneAsk(state,Core.get(state,args[1]),math.random,gameMinute) end
  status=msg;if ok or inPerson then dirty=true end
 end
 if fn=="connection.cancelPlan" then
  local c=Core.get(state,args[1])
  local token=args[2]
  if token~=nil and not ((token=="pending" and c and not c.plan and Core.planPending(c)) or
    (type(token)=="number" and c and c.meeting and token==c.meeting.at)) then
   status="Plans changed. Check the latest message.";return snapshot()
  end
  local running=c and activity and activity.id==c.id;local isDate=running and activity.date~=nil
  local datePlan=c and c.dateAccepted and c.plan
  local ok,msg=Core.cancelPlan(c)
  if ok and not running and companion.booking and companion.booking.c==c then
   companion.booking=nil;companion.arriving=nil;meetJob=nil
   if arrivals.bound and arrivals.bound.c==c then Arrival.cancel(arrivals);companion.unproject() end
  end
  if ok and datePlan then c.dateAccepted=nil end
  if running or (c and beacon.contact==c.id) then Beacon.clear(beacon) end
  if running then endActivity("manual");msg=if isDate then "Date ended." else "Hangout ended." end
  if ok then dirty=true end
  status=msg
 end
 if fn=="connection.companion" then
  if activity and companion.canWait(activity) and activity.me==player() and companion.permit(activity) and companion.partner.authorized(activity,companion) and not companion.blocked and not companion.paused then
   local ok,note=companion.partner.command(activity,companion,args[1],args[2],args[3])
   status=note
   if ok then activity.token=token() end
  else status="Finish the current activity first." end
  return snapshot()
 end
 if fn=="connection.regroup" then
  if activity and (not companion.permit(activity) or not companion.partner.authorized(activity,companion)) then status="Contact unavailable.";return snapshot() end
  status=Outing.toggle(activity,args[1],companion)
  return snapshot()
 end
 if fn=="connection.activity" then
  local c=Core.get(state,args[1]);local kind=args[2]
  -- Both in-person actions and the phone Start button reach here.
  -- Recheck before Core.plan can record or consume anything.
  local admitted,gen
  if releaseRide or companion.cleanupJob then status="Finishing the last hangout. Stop safely first.";return snapshot() end
  if not activity and c and (inPerson or c.plan) then
   local me=player()
   admitted=liveFor(c.id,me)
   local alarm=companion.alert(c,me,admitted)
   if not alarm then
    local allowed,g=companion.preflight(c,me,admitted)
    if not allowed then status="Contact is unavailable. Try again nearby.";return snapshot() end
    gen=g
   end
   if alarm then status=alarm;return snapshot() end
  end
  if activity and (not c or activity.id~=c.id or activity.kind~=kind) then status="End the current hangout first."
  elseif activity then status="Already together."
  elseif c and c.meeting and not canJoin(c,player()) then status="Meet at the agreed place during the pickup window."
  elseif not inPerson and c and not c.plan then
   local ok,msg=Core.phonePlan(state,c,kind,math.random,gameMinute)
   status=msg;if ok then dirty=true end
  else
   local ok,msg=Core.plan(state,c,kind,inPerson);status=msg
   if ok then
    dirty=true
    local me=player();local h=liveFor(c.id,me)
    if h then
     companion.me=me
     if h~=admitted then return snapshot() end
     activity=Hangout.new(c.id,kind,h,me,model(h),outfit(h));activityTimer=0
      if activity then
       activity.token=token();activity.waiting=false
       activity.proxy=live[c.id].proxy;activity.claimGeneration=gen;activity.residentKey=c.memory and c.memory.key or nil
       companion.arriving=nil
       companion.formationAvailable=companion.config()
       Beacon.clear(beacon);Outing.begin(activity,c);dateEnv.dates.begin(activity,c)
      if activity.date then
       dateEnv.social={};dateEnv.nextCheck=diagnosticsClock+15;pcall(vise.events.emit,"connection.ostim.status",{})
      end
      c.meeting=nil;meetJob=nil
      status=if activity.date then "Date started. Stop together for date ideas." elseif kind=="drive" then "Get in a car with a free passenger seat." else "Stop together to let them mingle."
      vise.log("[Connection] hangout start "..c.id.." "..kind)
     end
    end
   end
  end
 end
 if fn=="connection.dance" then
  local c=Core.get(state,args[1]);local me=player();local h=c and liveFor(c.id,me)
  if not c or not c.matched or not h then status="Meet this contact in person to dance."
  elseif pendingInvite or selfie.id or voice.job then status="Finish your current interaction first."
  else
   pendingDance={id=c.id,h=h,me=me,untilTime=diagnosticsClock+20}
   status="Close the phone and hold L2 or LT on "..c.name.." in a dance area."
  end
 end
 if fn=="connection.selfie" then
  local c=Core.get(state,args[1]);if Core.can(c,"selfie") and liveFor(c.id,player()) then poseKey=token();Selfie.arm(selfie,c.id);status="Open the native phone camera, switch to selfie mode, then press L3 for partner pose." else status="Selfies unlock at 30 points and require a nearby contact." end
 end
 if fn=="connection.invite" then
  if activity and activity.date then status="End the date before a private invitation.";return snapshot() end
  Selfie.cancel(selfie)
  local c=Core.get(state,args[1]);local h=c and liveFor(c.id,player())
  if c and h and not pendingInvite then
   local alias,label
   if special then
    alias,label=companion.bonds.unlocked(c)
    local pair={me=player(),h=h,phase="together"}
    if not alias or activity or releaseRide or not dateEnv.pairReady(pair) or not dateEnv.pair(pair) then
     status="Discover the preference, reach 100 and stand together on level ground.";return snapshot()
    end
   end
   local accepted,msg=Core.invite(state,c.id,math.random,label);status=msg;dirty=true;if accepted then
    local me=player()
    pendingInvite={id=c.id,h=h,me=me,by=diagnosticsClock+20,next=0,
     packet={key=token(),player=hexHandle(me),partner=hexHandle(h),agreed=true,animation=alias}}
    if alias then pendingInvite.special={me=me,h=h,phase="together"} end
   end
  else status="Complete a date, reach 70 points and meet in person first." end
 end
 if fn=="connection.backend" then vise.events.emit("connection.ostim.status",{});status="Checking OStimGTA..." end
 return snapshot()
end
local function dispatch(fn,args,inPerson)
 local c=Core.get(state,args[1]);local last=c and c.messages[#c.messages]
 local result=handle(fn,args,inPerson)
 if not inPerson and c and fn~="connection.invite" and fn~="connection.profile" then forward(c,last) end
 return result
end
do
 local ok,data,err=pcall(vise.storage.get,"connection_v1")
 if ok and data~=nil then
  local loaded,why=Store.unpack(data)
  if loaded then
   stateByPlayer=loaded;dirty=data.format~="Connection/2"
   vise.log("[Connection] loaded "..(if dirty then "legacy" else "compact").." relationships")
  else storeBlocked=true;vise.log("[Connection] save protected, read failed "..tostring(why)) end
 elseif not ok or (err~=nil and err~="not_found") then
  storeBlocked=true;vise.log("[Connection] save protected, storage unavailable "..tostring(err or data))
 end
end
-- A clean script replacement can carry the clock and undelivered replies.
-- Never transfer native handles, prompts or an animation in progress.
if vise.hot and not storeBlocked then
 local ok,prior=pcall(vise.hot.take)
 if ok and type(prior)=="table" and prior.schema=="street2" then
  local old=Store.unpack(prior.packet)
  if old then stateByPlayer=old;dirty=true end
 end
 pcall(vise.hot.keep,function()
  if not state then return nil end
  local packet=Store.pack(stateByPlayer)
  if packet then return {schema="street2",packet=packet} end
  return nil
 end)
end
-- The save codec already runs in the scheduled save callback.
-- Resolve labels once after loading and leave serialization to that callback.
if not storeBlocked and Rendezvous.resume(stateByPlayer) then dirty=true end
local pendingNames=not storeBlocked
vise.events.on("phone_kit.call",function(e) if type(e)=="table" and e.app=="connection" and type(e.fn)=="string" and #requestQueue<20 then table.insert(requestQueue,e) end end)
vise.events.on("connection.ostim.result",function(e)
 if type(e)~="table" or type(e.message)~="string" then return end
 if not e.key or e.key=="" then
  backend=e.message;dateEnv.social={}
  if e.state=="ready" and type(e.social)=="table" then
   for _,k in ipairs({"hands","hug","kiss"}) do dateEnv.social[k]=e.social[k]==true end
  end
  return
 end
 local q=pendingInvite
 if not q or q.packet.key~=e.key then return end
 backend=e.message;status=e.message
 if q.dateTask and not q.sent then return end
 if e.state=="active" then q.active=true;q.startedAt=q.startedAt or diagnosticsClock
 elseif e.state=="failed" or e.state=="ended" or e.state=="cancelled" then
  pendingInvite=nil
  if q.dateTask then
   local ended=q.active and e.state=="ended" and activity and q.h==activity.h and q.me==activity.me
   dateEnv.finish(q.dateTask,ended,e.message)
  else notify(e.message) end
 end
end)
function gestures.check(key) return vise.events.emit("connection.ostim.posecheck",{key=key}) end
vise.events.on("connection.ostim.posecheck.result",function(e)
 Gestures.onCheck(gestures,e)
 if type(e)=="table" and selfie.id and poseKey and e.key==poseKey then Selfie.onCheck(selfie,e.allowed==true) end
end)
local function stepInvite(me,blocked,phone)
 local q=pendingInvite;if not q then return false end
 if q.special and not q.active and (not phone or q.sent) then
  local c=Core.get(state,q.id)
  if blocked or activity or not c or q.packet.animation~=companion.bonds.unlocked(c)
    or (c.dates or 0)<1 or not dateEnv.pairReady(q.special) or not dateEnv.pair(q.special) then
   cancelInvite();status="Invitation cancelled.";return false
  end
 end
 if q.dateTask then
  local j=activity
  if blocked or not j or not j.date or j.date.work~=q.dateTask or q.me~=me or not dateEnv.same(j)
   or (not q.active and (not dateEnv.ready(j) or not dateEnv.pair(j)))
   or (q.active and diagnosticsClock-q.startedAt>15) then
   cancelInvite();dateEnv.finish(q.dateTask,false,"Animation cancelled.");return false
  end
 end
 if not q.active and (blocked or (q.sent and phone) or q.me~=me or diagnosticsClock>=q.by or liveFor(q.id,me)~=q.h or handles[q.h]~=q.id) then
  cancelInvite();status="Invitation cancelled.";return false
 end
 if not q.sent then
  if phone then return true end
  q.sent=true;q.next=diagnosticsClock+0.25;q.by=diagnosticsClock+15
  status="Checking with OStimGTA..."
  vise.events.emit("connection.ostim.request",q.packet)
 elseif diagnosticsClock>=q.next then
  q.next=diagnosticsClock+0.25
  vise.events.emit("connection.ostim.pump",q.packet)
 end
 return true
end
-- No transcripts or unavailable topics. The live pair must support each named option.
local function reviewed(c,h,me,topic)
 if not h or not Core.canStreetTalk(c,topic,state.clock) then return nil end
 return Voice.pick(voiceCatalog,topic,Core.dialogueMood(c,topic),model(h),model(me))
end
local Actions=require("connection_actions")
local function talkMenu(c,page,returning)
 local me=player();local h=liveFor(c.id,me)
 if not h or not unarmed(me) then closeGroup();return end
 local photo=portraitModels[c.model]
 local items,title,first=Actions.build(c,page,returning,{
  canWait=companion.canWait(activity),waiting=activity and activity.waiting==true,
  core=Core,activity=activity,date=if activity and activity.id==c.id then dateEnv.dates.view(activity) else nil,relaxed=if activity and activity.date and activity.date.work then nil else Outing.canToggle(activity,c.id),
  leisure=if activity and activity.id==c.id then activity.leisure else nil,clock=state.clock,playerModel=currentPlayer,canJoin=canJoin(c,me),
  canTalk=Voice.available(voice,c.id,diagnosticsClock),
  canPhoto=photo and string.lower(photo)==photo,
  reviewed=function(k)return reviewed(c,h,me,k)end
 })
 groupData=c;groupActions=items;groupOpenedAt=diagnosticsClock
 group=panel.open(page,title,items,first,diagnosticsClock)
 if not group then closeGroup();return end
 vise.log("[Connection] menu "..page.." "..tostring(group).." "..c.id)
end
local function askDance(c,me,h)
 if not c or not h or h~=liveFor(c.id,me) then notify("This person is no longer nearby.");return end
 if voice.job or pendingInvite or selfie.id or not Dance.arm(dance,c.id,h,me,diagnosticsClock,hexHandle) then
  notify("Finish the current interaction first.");return
 end
 hidePrompt();SpeechScore.clear(speechScore);speechTarget=nil;speechUntil=0
 notify("Hold L2, LT or right mouse on "..c.name.." in a dance area.")
end
local function updateDance(me,paused,mission,phone)
 local p=pendingDance
 if p then
  if paused or mission or selfie.opened or p.me~=me or diagnosticsClock>=p.untilTime or liveFor(p.id,me)~=p.h then
   pendingDance=nil;status="Dance invitation cancelled."
  elseif not phone then pendingDance=nil;askDance(Core.get(state,p.id),me,p.h) end
 end
 if not dance.job then return false end
 local blocked=paused or mission or phone or selfie.opened
 local j=dance.job
 local busy=Dance.tick(dance,diagnosticsClock,me,not blocked and nativeFocus(me) or nil,liveFor(j.id,me),blocked,function(reason)
  status=reason
  if j.state~=3 and j.state~=6 and not string.find(string.lower(reason),"declin") then
   if string.find(reason,"L2") or string.find(reason,"location") then notify(reason) end
  end
 end)
 if dance.job==j and j.accepted and j.state==9 and not j.remembered and (j.ms or 0)>=4000 then
  local c=Core.get(state,j.id)
  if c then
    c.lastDance=state.clock;dirty=true;j.remembered=true;dateEnv.finish(j.dateTask,true)
    if (j.ms or 0)>=4000 and Core.sharedDance(c,state.clock) then grade(c,"dance",2) end
   end
 end
 return busy
end
local function selfieTick(me,dt)
 local function frontCamera()
  if safe("MOBILE::_IS_CELL_CAM_ACTIVE_FOR_PED","h->b",me)~=true then return false end
  if safe("PED::IS_PED_IN_ANY_VEHICLE","h,b->b",me,false)~=false then return false end
  local x,y,z=pos(me);local cx,cy,cz=safe("CAMERA::GET_FINAL_RENDERED_CAM_COORD","->v3");local fx,fy=safe("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",me)
  if not x or not cx or not fx then return false end
  local dx,dy,dz=cx-x,cy-y,cz-z
  return dx*fx+dy*fy>0.08 and dx*dx+dy*dy+dz*dz<16
 end
 local driver={partner=function(id)return liveFor(id,me) end,selfie=frontCamera,
  hint=function() pcall(vise.gameui.notice,"tip","Connection","L3 / Z: Partner pose",nil,3) end,
  check=function() if selfieClock>=0.3 then selfieClock=0;vise.events.emit("connection.ostim.posecheck",{key=poseKey}) end end,
  pressed=function()return vise.input.pad_just_pressed("L3") or vise.input.just_pressed("Z") end,
  unavailable=function()status="Partner pose unavailable; check animation backend." end,
  face=function(h)local x,y,z=safe("CAMERA::GET_FINAL_RENDERED_CAM_COORD","->v3");if x then safe("TASK::TASK_TURN_PED_TO_FACE_COORD","h,v3,i32->",h,x,y,z,800) end end,
  apply=function(h,bones)
   if distance(me,h)>2.5 or not vise.anim or not vise.anim.pose then return false end
   local ok,res=pcall(vise.anim.pose.set_many,h,bones,{additive=true,weight=0.75,ttl_ms=250})
   local t=activity and activity.date and activity.date.work
   if ok and res==true and t and t.pose and t.pose==poseKey and t.actor==h then dateEnv.finish(t,true) end
   return ok and res==true
  end}
 selfieClock+=dt;Selfie.tick(selfie,dt,driver)
end
local function topicResponse(c,topic,me)
 local h=liveFor(c.id,me)
 if not h or not Voice.available(voice,c.id,diagnosticsClock) then return end
 local started=false
 if Voice.isAmbient(topic) then
  started=Voice.exchange(voice,c.id,diagnosticsClock,h,me,model(h),model(me),topic)
 else
  local row=reviewed(c,h,me,topic)
  if row then started=Voice.start(voice,row,c.id,topic,diagnosticsClock,h,me) end
 end
 if started then
  SpeechScore.clear(speechScore);speechTarget=nil;speechUntil=0
  vise.log("[Connection] voice queued "..topic.." "..c.id)
 end
end
function dateEnv.start(j,t,c)
 if dateEnv.busy() or activity~=j or not dateEnv.same(j) then return false,"Finish the current interaction first." end
 local k=t.kind
 if k=="dance" then
  askDance(c,j.me,j.h)
  if not dance.job then return false,"Dance invitation unavailable." end
  dance.job.dateTask=t
  return true,"Hold focus on your date to dance."
 elseif k=="selfie" then
  poseKey=token();t.pose=poseKey;Selfie.arm(selfie,j.id)
  pcall(vise.gameui.notice,"tip","Selfie","Front camera   /   L3 or Z to pose",nil,3)
  return true,"Open the selfie camera and press L3 or Z to pose."
 elseif k=="talk" then
  topicResponse(c,"small",j.me)
  if not voice.job then return false,"No voice response available." end
  voice.job.dateTask=t
  return true,"Talking together"
 elseif dateEnv.dates.isScene(k) then
  pendingInvite={id=j.id,h=j.h,me=j.me,by=diagnosticsClock+12,next=0,dateTask=t,
   packet={key=token(),player=hexHandle(j.me),partner=hexHandle(j.h),agreed=true,animation=k}}
  return true,"Waiting for OStimGTA."
 end
 local ok=Outing.request(j,k,companion)
 if ok then j.dateWorld=t end
 return ok,if ok then j.leisure else "No free place nearby."
end
local Speaker=require("connection_speaker")
local speaker=Speaker.new({
 safe=safe,hexHandle=hexHandle,
 valid=function(j)
  local me=player()
  if me~=j.player or liveFor(j.id,me)~=j.npc or not Core.get(state,j.id) then return false end
  local f,invalid=nativeFocus(me)
  return not invalid and (not f or f==j.npc) and unarmed(me)
   and live[j.id].model==j.row.npcModel and currentPlayer==j.row.playerModel
   and safe("AUDIO::_IS_ANY_SCRIPTED_CONVERSATION_PLAYING","b->b",true)~=true
 end,
 finish=function(j,ok,why)
  local c=Core.get(state,j.id)
  if ok and c and not j.ambient then
    local _,mood=Core.streetTalk(c,j.topic,state.clock,j.row.mood,true)
    if mood then grade(c,"talk",if mood=="positive" then 2 elseif mood=="negative" then -2 else 0);dirty=true end
   elseif ok and c and j.ambient and why=="observed small" then
    grade(c,"talk",1)
   end
  if j.dateTask then dateEnv.finish(j.dateTask,ok and why=="observed small",if ok then "Conversation ended." else nil) end
  vise.log("[Connection] voice finished "..j.id.." "..tostring(why))
 end
})
local negativeControl=vise.joaat("INPUT_INTERACT_LOCKON_NEG")
-- Require current speech and the recorded context to agree before scoring.
local function scoreContext(role,speaker,speaking)
 if speaking==false then return 0 end
 if speaking==true then
  local current=safe("AUDIO::_GET_PLAYING_SPEECH_CONTEXT","h->u32",speaker)
  local last=safe("AUDIO::_GET_LAST_PLAYED_SPEECH_FOR_PED","h->u32",speaker)
  if type(current)=="number" and current>0 and current==last then return current end
 end
 -- Exclude this onset and the late catch-up sample from the scoring state.
 speechScore.actors[role]=nil
 return nil
end
local function scoreNativeSpeech(me,focused,positivePressed)
 local negativePressed=safe("PAD::IS_CONTROL_JUST_PRESSED","i32,u32->b",0,negativeControl)==true
 if focused and (positivePressed or negativePressed) then
  if speechTarget~=focused then SpeechScore.clear(speechScore) end
  speechTarget=focused;speechUntil=diagnosticsClock+8
 end
 if speechTarget and focused~=speechTarget then
  SpeechScore.clear(speechScore);speechTarget=nil;speechUntil=0
 end
 if not speechTarget or diagnosticsClock>speechUntil or not eligible(speechTarget,me) then
  speechTarget=nil;SpeechScore.clear(speechScore);return
 end
 if diagnosticsClock<speechNext or voice.job then return end
 speechNext=diagnosticsClock+0.12
 local h=speechTarget
 if not focused then return end
 local c=getStreet(h)
 if not c then return end
 for _,role in ipairs({"npc","player"}) do
  local speaker=if role=="npc" then h else me
  local speaking=safe("AUDIO::IS_AMBIENT_SPEECH_PLAYING","h->b",speaker)
  local hash=scoreContext(role,speaker,speaking)
  local delta,textHash=SpeechScore.observe(speechScore,role,c.id,model(speaker),hash,speaking,diagnosticsClock,scoreIndex,speechAliases)
  if delta~=0 and Core.applySpeech(c,delta) then
   dirty=true;grade(c,"speech",delta)
   vise.log("[Connection] speech score "..tostring(delta).." role="..role.." npc="..c.id.." speech="..string.format("%08X",hash%4294967296).." text="..string.format("%08X",textHash))
  end
 end
end
local function tickStreet(me)
 if voice.job then resetStreet();hidePrompt();closeGroup();return end
 if group then
  local r=recognize
  local h=if r then r.h else liveFor(groupData.id,me)
  if r and (me~=r.me or not safePed(h,me) or distance(me,h)>=5 or model(h)~=r.m or outfit(h)~=r.o or
   Identity.person(h,safe)~=r.person) then closeGroup();return end
  local focus,invalid=nativeFocus(me)
  local kOK,escape=pcall(vise.input.just_pressed,27)
  if not h or invalid or (focus and focus~=h) or not unarmed(me) or diagnosticsClock-groupOpenedAt>=20 or (kOK and escape) then
   closeGroup();diagnostic("group dismissed","cancel, timeout or target left");return
  end
  local owner,answer=panel.poll(diagnosticsClock)
  if not owner then closeGroup();return end
  group=owner
  if type(answer)=="number" and groupActions[answer] then
   if r then
    local choice=groupActions[answer]
    closeGroup(true)
    if choice.action=="next" then showRecognition(r,choice.offset);return end
    if choice.action=="new" then getStreet(h,"street",true);return end
    if choice.action~="remember" then return end
    local contact=Core.get(state,choice.id)
    if not contact or (live[contact.id] and valid(live[contact.id].h)) then return end
    local name,source=Names.lookup(h,r.m,safe)
    local ref=Memory.resolve(mem,h)
    if ref and (ref.player~=string.upper(currentPlayer) or ref.profile and ref.profile~=contact.id or
        contact.memory and contact.memory.key and contact.memory.key~=ref.key) then return end
    if not Identity.compatible(contact,ref,r.person) then return end
    if attach(contact,h,r.m,r.o,name,source,r.person,ref,false) then
     vise.log("[Connection] confirmed returning contact "..contact.id)
     if contact.greeted or contact.matched then contact.greeted=true;talkMenu(contact,"root") end
    end
    return
   end
   local c=groupData;local action=groupActions[answer].action
   local returning=if groupActions[answer].label=="Back" then panel.page else nil
   closeGroup(true)
   diagnostic("group selected",action)
   if Actions.isPage(action) then talkMenu(c,action,returning)
    elseif action:sub(1,5)=="date|" then
     local op,ticket=action:match("^date|(%a+)|(%x+)$")
     dispatch("connection.date",{c.id,ticket,op},true)
   elseif action=="dance" then askDance(c,me,h)
   elseif action=="portrait" then
    if queuePortrait(c,h,me,true) then notify("Keep their face in view.") end
   elseif action=="close" then return
   elseif Voice.isAmbient(action) then topicResponse(c,action,me)
   elseif string.sub(action,1,6)=="topic:" then topicResponse(c,string.sub(action,7),me)
   elseif action=="contact" then
    local reconnect=c.archived
    local matched,msg=Core.offer(state,c,style,math.random,look(me),true)
    status=msg;dirty=true
    if matched then if not reconnect then grade(c,"contact",1) end;syncPhone();topicResponse(c,"thanks",me) end
   elseif action=="hangout" or action=="drive" then dispatch("connection.activity",{c.id,action},true)
   elseif (action=="waitHere" or action=="comeAlong") and activity and activity.id==c.id then
    dispatch("connection.companion",{c.id,activity.token,if action=="waitHere" then "wait" else "resume"},true)
   elseif action=="regroup" then dispatch("connection.regroup",{c.id},true)
   elseif action=="cancelPlan" then dispatch("connection.cancelPlan",{c.id},true)
   elseif action=="selfie" then dispatch("connection.selfie",{c.id},true);notify("Selfie camera   L3   Partner pose")
   elseif action=="ask" then
    dispatch("connection.ask",{c.id},true)
    if c.dateAccepted then topicResponse(c,"thanks",me) end
   end
  end
  return
 end
 local now=diagnosticsClock
 local mapped=safe("PAD::IS_CONTROL_JUST_PRESSED","i32,u32->b",0,greetControl)==true
 if gate.latched then
  hidePrompt()
  if now<gate.untilTime or mapped or inputBusy() or edge("DPAD_RIGHT",71) or edge("CROSS",13) then return end
  gate.latched=false;return
 end
 local held=focusHeld()
 if not held then gate.hide=false end
 local h,invalid=nativeFocus(me,mapped,held)
 if h and not unarmed(me) then resetStreet();hidePrompt();return end
 if not h and not mapped and not held and not street.pin and not speechTarget then
  prevPlayerSpeech=false;candidate=nil;hidePrompt();return
 end
 local speaking=safe("AUDIO::IS_AMBIENT_SPEECH_PLAYING","h->b",me)
 if speaking~=true and (street.pin or h or mapped) and safe("AUDIO::IS_ANY_SPEECH_PLAYING","h->b",me)==true then
  speaking=true
 end
 if invalid then resetStreet();hidePrompt();candidate=nil;return end
 -- Some native greet presses consume focus before the next script tick.
 -- Bridge a short dropout only for a mapped greet on a verified identity.
 local recent=street.recent
 if h then
  if not recent or recent.h~=h or now-recent.at>=0.1 then
   street.recent={h=h,me=me,at=now,m=model(h),o=outfit(h)}
  end
 elseif mapped and recent and me==recent.me and now-recent.at<=0.35
  and safePed(recent.h,me) and distance(me,recent.h)<5
  and recent.m~="" and model(recent.h)==recent.m and outfit(recent.h)==recent.o then
  h=recent.h
 end
 local pinned=street.pin
 if pinned and (me~=pinned.me or (h and h~=pinned.h) or liveFor(pinned.id,me)~=pinned.h or now>pinned.by) then
  vise.log("[Connection] pending conversation cleared "..pinned.id)
  resetStreet();pinned=nil
 end
 if h~=candidate then hidePrompt();candidate=h end
 local pressed=mapped or (h~=nil and edge("CROSS"))
 local c=if h then Core.get(state,handles[h]) elseif pinned then Core.get(state,pinned.id) else nil
 local request=not pinned and h and held and not pressed and speaking~=true and not pad("CROSS") and not pad("CIRCLE") and edge("DPAD_RIGHT",71)
 if not pinned and h and not c and (request or pressed) then
  c=getStreet(h,if request then "identify" else "greet")
  if recognize then return end
 end
 if request and c and (c.greeted or c.matched) and liveFor(c.id,me)==h then
  resetStreet();hidePrompt();gate.hide=true;talkMenu(c,"root");return
 end
 scoreNativeSpeech(me,h,pressed)
 if h and pressed and not pinned and not (c and c.greeted) then
  c=getStreet(h)
   if c and not c.greeted and Greet.press(greet,c.id,now,prevPlayerSpeech) then
   queuePortrait(c,h,me,false)
   pinned={id=c.id,h=h,me=me,by=now+2.5}
   street.pin=pinned
   vise.log(string.format("[Connection] greeting pressed %s %.1fm",c.id,distance(me,h)))
  end
 end
 prevPlayerSpeech=speaking==true
 if pinned and c then
  hidePrompt()
  if not pinned.ready then
   local result=Greet.tick(greet,c.id,now,speaking)
   if result=="expired" then street.pin=nil
   elseif type(result)=="number" then
    vise.log("[Connection] confirmed "..c.id.." "..tostring(result).."/2")
    if result>=2 and not c.greeted then
     c.greeted=true;dirty=true;grade(c,"greet",0)
     pinned.ready=true;pinned.by=now+12
    else street.pin=nil end
   end
  elseif speaking==false and not pressed and not inputBusy() and unarmed(me) then
   -- Let the game complete the actual second greeting and its answer first.
   pinned.quiet=pinned.quiet or now
   if safe("AUDIO::IS_AMBIENT_SPEECH_PLAYING","h->b",pinned.h)==true or safe("AUDIO::IS_ANY_SPEECH_PLAYING","h->b",pinned.h)==true then
    pinned.replied=true;return
   end
   if not pinned.replied and now-pinned.quiet<0.85 then return end
   street.pin=nil;gate.hide=true
   vise.log(string.format("[Connection] first menu %s %.1fm",c.id,distance(me,pinned.h)))
   talkMenu(c,"root")
  end
  return
 end
 -- A hint is passive. Neither a focus transition nor another greet can open the menu.
 if not h or not c or not held or not (c.greeted or c.matched) or gate.hide or pressed or speaking or liveFor(c.id,me)~=h then hidePrompt();return end
 if not panel.prompt and panel.enabled and not panel.error then
  local ok,family=pcall(vise.input.pad_type)
  panel.prompt=if ok and family=="none" then "G     Interact" else "D-pad Right   Interact"
 end
end
companion.onDateWorld=function(j,k)
 if j==activity and j.dateWorld and j.dateWorld.kind==k then dateEnv.finish(j.dateWorld,true) end
end
local function tickActivity(me,dt)
 local j=activity
 if not j then return end
 companion.me=me
 if not companion.permit(j) then
  j.busyTime=(j.busyTime or 0)+dt
  if j.busyTime>=6 then endActivity("ownership unavailable");status="Contact unavailable. Hangout stopped." end
  return
 end
 j.busyTime=nil
 -- Let the existing passenger path handle vehicle entry, rides and
 -- release. Stop on-foot tasks before following, joining a group or credit.
 if j.me==me and not j.ride and not j.enter and not j.aboard and not j.rideTarget then
  local person=Core.get(state,j.id)
  if person and boundActor(person,me)==j.h and j.model==person.model and live[j.id] and j.outfit==live[j.id].outfit then
   local alarm=companion.alert(person,me,j.h,true)
   if alarm then endActivity("unsafe contact");status=alarm;return end
  end
 end
 local ok,event,reason=pcall(Hangout.tick,j,dt,companion)
 if not ok or event=="cancelled" then
  endActivity(if ok then reason else event)
  status=if ok and type(reason)=="string" then reason else "Hangout stopped. Meet again to resume your plan."
  return
 end
 if j.phase~=j.lastPhase then
  j.lastPhase=j.phase
  vise.log("[Connection] hangout "..j.id.." "..tostring(j.phase).." "..companion.partner.label(j))
 end
 if not j.markerAt or diagnosticsClock>=j.markerAt then
  local c=Core.get(state,j.id)
  if c and companion.bound(j.id,j.h) then Beacon.set(companion.marker,j.h,c.name) end
  j.markerAt=diagnosticsClock+2
 end
 if j.waiting or j.distress or not companion.partner.authorized(j,companion) then return end
 if j.date then
  local ok,why=pcall(dateEnv.dates.tick,j,Core.get(state,j.id),dateEnv)
  if not ok then
   diagnostic("date",tostring(why));dateEnv.finish(j.date.work,false,"Date option unavailable.")
  end
 end
 if (event=="earned" or (j.creditSent and j.phase=="together" and j.t>=(j.retryCredit or math.huge))) and not j.awarded then
  j.retryCredit=j.t+10
  j.awarded=Core.activity(state,j.id,j.kind,true)==true
  if j.awarded then
   local c=Core.get(state,j.id);dirty=true
   local discovery=companion.bonds.reveal(c)
   if discovery then
    Progress.record(c,discovery,0,gameMinute or state.gameMinute)
    status="You learned something about "..c.name..". Check their profile."
   else status="Time together recorded." end
   grade(c,if j.date then "date" else j.kind,3)
  end
  vise.log("[Connection] hangout milestone "..j.id.." awarded="..tostring(j.awarded))
 end
end
-- Time of day controls reply latency. The per-contact quota advances with
-- game minutes, including midnight and calendar changes, never wall time.
local function readTime()
 local hour=safe("CLOCK::GET_CLOCK_HOURS","->i32")
 local minute=safe("CLOCK::GET_CLOCK_MINUTES","->i32")
 if type(hour)~="number" or type(minute)~="number" or hour<0 or hour>23 or minute<0 or minute>59 then return nil end
 local wall=hour*60+minute
 local prev=state.gameMinute
 local today=safe("CLOCK::GET_CLOCK_DAY_OF_MONTH","->i32")
 local day=type(today)=="number" and today>=1 and today<=31 and today or nil
 if not prev then prev=wall end
 local now=math.floor(prev/1440)*1440+wall
 if (day and state.gameDay and day~=state.gameDay) or prev-now>720 then
  now+=1440
 end
 state.gameDay=day
 state.gameMinute=math.max(prev,now)
 return state.gameMinute
end
local function messagesTick(me,allowStarter)
 if diagnosticsClock<nextMessages then return end
 nextMessages=diagnosticsClock+0.4
 gameMinute=readTime()
 if not gameMinute then diagnostic("game clock","unavailable, messages held");return end
 local quiet=allowStarter==true
 for _,id in ipairs(state.contacts) do
  local c=Core.get(state,id)
  if c and c.texting and c.texting.queue and #c.texting.queue>0 then
   local head=c.texting.queue[1]
   local point={}
   if head and head.due<=state.clock and (head.topic=="plan_drive" or head.topic=="plan_hangout" or head.topic=="ask_yes") then
    point=Rendezvous.destination(c,currentPlayer,state,gameMinute,me,pos,safe)
   end
   local text,mood,topic,weight=Core.advanceReply(state,c,gameMinute,point)
   if text then
    if c.meeting and (topic=="plan_hangout" or topic=="plan_drive" or topic=="ask_yes") then
     companion.reserve(c)
     vise.log("[Connection] meetup "..c.id.." booked "..tostring(c.meeting.category or "local").." / "..tostring(c.meeting.place).." at "..tostring(c.meeting.at))
    end
    quiet=false
    Branches.delivered(c,topic,mood)
    local k,value=Progress.delivered(c,topic,mood,gameMinute,state.clock)
    if not k then k,value=Feedback.reply(topic,mood,weight) end
    grade(c,k,value)
    dirty=true
    local ok,result=pcall(Phone.incoming,phoneLink,c.id,text)
    if not ok or result==false then diagnostic("SMS incoming","local conversation retained") end
    status=c.name.." replied."
   end
  end
 end
 if quiet and not storeBlocked then
  local prior=state.helloAt
  local c,text,topic=Core.initiate(state,gameMinute,math.random,true)
  if prior==nil and state.helloAt then dirty=true end
  if c then
   Branches.delivered(c,topic,"neutral")
   Progress.delivered(c,topic,"neutral",gameMinute,state.clock)
   grade(c,"text",0)
   dirty=true;nextSync=0
   local ok,result=pcall(Phone.incoming,phoneLink,c.id,text)
   if not ok or result==false then diagnostic("SMS incoming","starter stored in conversation") end
   vise.log("[Connection] first text "..c.id.." topic="..topic.." warmth="..tostring(c.texting.lastHeat))
  end
 end
end
-- Wait for the agreed time and the actual actor. Approach never earns relationship credit.
-- Hand off a verified, exact tracked result only. Recheck at outbox drain.
mem.checked=setmetatable({},{__mode="k"})
mem.nextAudit=0
mem.review=function(c,h,urgent)
 if c and ((live[c.id] and live[c.id].proxy) or companion.wants(c)) then return end
 if not (c and c.source=="app" and c.arrivalEligible==true and c.matched and c.memory) or Names.fixed(c.model) then return end
 local a=mem.checked[c]
 if a and a.player==currentPlayer and a.h==h and diagnosticsClock<a.at and not (urgent and not a.urgent) then return end
 local changed,result=Memory.sync(mem,c,currentPlayer,h)
 local delay=if changed or result=="paired" then 25 elseif result=="pending" then 0.75 else 3
 mem.checked[c]={at=diagnosticsClock+delay,h=h,player=currentPlayer,urgent=urgent,result=result}
 if changed then dirty=true;nextSync=0 end
 if changed or (h and (not a or a.result~=result or a.h~=h)) then
  vise.log("[Connection] identity "..c.id.." / "..tostring(result or "not paired").." / "..tostring(c.memory.key or c.memory.quarantined or "unlinked"))
 end
end
mem.pairValid=function(c,h)
 local j=arrivals.bound
 return j~=nil and not j.proxy and j.h==h and j.c==c and j.m==c.meeting and not j.generation
  and live[c.id] and live[c.id].generated and Core.get(state,c.id)==c
  and currentPlayer and j.me==player() and handles[h]==c.id and valid(h)
  and model(h)==c.model and outfit(h)==c.outfit and not Arrival.danger(j.me,h) and companion.preflight(c,j.me,h)
end
companion.meetTimer=0
local function rendezvousTick(me,dt,blocked,phoneOpen)
 companion.meetTimer+=dt
 if companion.meetTimer<.35 then return end
 dt=math.min(companion.meetTimer,.6);companion.meetTimer=0
 companion.unproject()
 companion.arriving=nil
 local b=companion.booking
 if b and (b.world~=state or b.c.meeting~=b.m or not companion.wants(b.c)) then
  companion.booking=nil;b=nil
 end
 if not b and not blocked and gameMinute and not storeBlocked then
  -- Recover saved invitations in a deterministic order. One companion at a time.
  local nextContact
  for _,id in ipairs(state.contacts) do
   local c=Core.get(state,id)
   if companion.wants(c) and (not nextContact or c.meeting.at<nextContact.meeting.at) then nextContact=c end
  end
  if nextContact then companion.reserve(nextContact);b=companion.booking end
 end
 local selected=b and b.c
 local function spawnable(c)
  return b~=nil and c==selected and b.m==c.meeting and companion.wants(c)
   and safe("PED::IS_PED_DEAD_OR_DYING","h,b->b",me,true)==false
   and safe("PED::IS_PED_IN_COMBAT","h,h->b",me,string.rep("\0",16))==false
 end
 local function heldBy(j,c,h)
  return j and j.id==c.id and (j.h==h or (j.formation and j.formation.h==h) or (j.rideGuard and j.rideGuard.h==h))
 end
 Arrival.tick(arrivals,dt,{c=selected,me=me,point=b and b.m,pin=true,proxy=true,preload=true,
  blocked=blocked or not gameMinute or storeBlocked or (selected~=nil and not spawnable(selected)),phoneOpen=phoneOpen,
  canSpawn=spawnable,
  free=function(h)return not handles[h] and companion.free(h) and Memory.control(mem,nil,h) end,
  keep=function(c,h)
   local j=arrivals.bound
   if not companion.represents(c,h) or j.me~=me then return false end
   if heldBy(activity,c,h) or heldBy(releaseRide,c,h) or heldBy(companion.cleanupJob,c,h) then return true end
   if c~=selected or c.meeting~=j.m then return false end
   -- An unknown native result is not proof that a new actor is needed.
   j.gone=if safe("ENTITY::DOES_ENTITY_EXIST","h->b",h)==false then (j.gone or 0)+1 else 0
   return j.gone<3
  end,
  arrived=function(c,h,_,look)
   local j=arrivals.job
   if not j or not j.proxy or j.result~=h or j.h~=h or j.c~=c or j.me~=me or j.m~=c.meeting
    or not spawnable(c) or companion.projection or handles[h] or not companion.free(h) or not Memory.control(mem,nil,h)
    or not safePed(h,me) or model(h)~=c.model or outfit(h)~=look or j.actualOutfit~=look
    or (j.owned and not Arrival.owns(arrivals,h)) then return false end
   local prior=live[c.id]
   if prior and (prior.h==h or prior.proxy) then return false end
   if prior and handles[prior.h]==c.id then handles[prior.h]=nil end
   companion.projection={world=state,player=currentPlayer,c=c,h=h,prior=prior,j=j}
   live[c.id]={h=h,model=c.model,outfit=look,generated=true,proxy=j}
   handles[h]=c.id
   vise.log("[Connection] meetup "..c.id.." / tracked venue actor linked")
   return true
  end})
 companion.unproject()
 if blocked or not selected or not gameMinute or storeBlocked then Beacon.clear(beacon);meetJob=nil;return end
 local h=boundActor(selected,me)
 if not h or not companion.represents(selected,h) or companion.alert(selected,me,h) or not companion.preflight(selected,me,h) then
  Beacon.clear(beacon);meetJob=nil;return
 end
 companion.arriving=h
 local r=distance(me,h)
 if r<=130 then
  if beacon.contact~=selected.id or diagnosticsClock>=(beacon.refresh or 0) then
   Beacon.set(beacon,h,selected.name);beacon.contact=selected.id;beacon.refresh=diagnosticsClock+1
  end
 else Beacon.clear(beacon) end
 local onSite=(Rendezvous.distance(selected,me,pos) or math.huge)<=18
 local walking=safe("PED::IS_PED_ON_FOOT","h->b",me)==true and safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",me)==false
 local j=arrivals.bound
 if not onSite or not walking or phoneOpen then
  meetJob=nil
  j.waitingHere=Arrival.waitAtPin(arrivals,selected,me,h,dt,nil)
  local chat=selected.texting
  if j.waitingHere and not b.m.notified then
   local msg="I'm at "..b.m.place..". I'll wait here for you."
   b.m.notified=true;dirty=true
   -- A logistics alert must never replace a conversation's expected last line.
   -- Use the native inbox and Plans even when the active branch owns the log.
   local activeTurn=selected.branchStep or selected.contextStep or (chat and
    (chat.pack or chat.story or chat.waiting or (chat.queue and #chat.queue>0)))
   if not activeTurn then Core.received(selected,msg) end
   local sent,ok=pcall(Phone.incoming,phoneLink,selected.id,msg)
   if not sent or ok~=true then notify(selected.name.." is waiting at "..b.m.place..".") end
   vise.log("[Connection] meetup "..selected.id.." / waiting at venue")
  end
  return
 end
 j.waitingHere=nil
 if r<5 and companion.inSight(me,h) then
  meetJob=nil
  if safe("PED::IS_PED_ON_FOOT","h->b",h)~=true or safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false then return end
  if diagnosticsClock<(j.nextStart or 0) then return end
  j.nextStart=diagnosticsClock+2
  Arrival.confirm(arrivals,selected,me,h)
  dispatch("connection.startPlan",{selected.id,selected.plan,b.m.at},true)
  if activity and activity.h==h then
   companion.booking=nil
   vise.log("[Connection] meetup "..selected.id.." / automatic start at "..math.ceil(r).." m")
  end
  return
 end
 -- Approach only with the generated actor. No follow, group or car command
 -- while waiting at the venue. Retry a bad floor out of view.
 if Arrival.guide(arrivals,selected,me,h,r,dt,nil,true) or r<=4.5 or r>25 then meetJob=nil;return end
 if not meetJob or meetJob.h~=h or meetJob.id~=selected.id then
  meetJob=Hangout.new(selected.id,selected.plan,h,me,model(h),outfit(h))
 end
 if meetJob then
  meetJob.meetingOnly=true;meetJob.proxy=j
  companion.me=me;companion.blocked=false;companion.paused=false;companion.suspended=false
  local ok,event=pcall(Hangout.tick,meetJob,dt,companion)
  if not ok or event=="cancelled" then meetJob=nil end
 end
end

local function photoTick(me,blocked)
 if not portraits.job then return end
 local ok,id,file=pcall(Portrait.tick,portraits,diagnosticsClock,blocked,me,liveFor)
 if not ok then Portrait.cancel(portraits);diagnostic("portrait",tostring(id));return end
 if id and file then
  local c=Core.get(state,id)
  if c then c.portrait=file;dirty=true;diagnostic("portrait saved",id) end
 end
end
vise.on_tick(function(dt)
 diagnosticsClock+=math.max(0,math.min(dt or 0,0.2))
 if not N.available() then Beacon.clear(beacon);endActivity("native unavailable");Gestures.cancel(gestures);Arrival.cancel(arrivals);Voice.cancel(voice);resetStreet();cancelInvite();pendingDance=nil;Dance.cancel(dance);hidePrompt();closeGroup();diagnostic("blocked","native bridge unavailable");return end
 Beacon.tick(beacon);Beacon.tick(companion.marker)
 local me=player();if not valid(me) then Beacon.clear(beacon);endActivity("player unavailable");Gestures.cancel(gestures);Arrival.cancel(arrivals);Voice.cancel(voice);resetStreet();cancelInvite();pendingDance=nil;Dance.cancel(dance);hidePrompt();closeGroup();diagnostic("blocked","player handle unavailable");return end;if not selectPlayer(me) then Beacon.clear(beacon);endActivity("player model unavailable");Gestures.cancel(gestures);Arrival.cancel(arrivals);Voice.cancel(voice);resetStreet();cancelInvite();pendingDance=nil;Dance.cancel(dance);hidePrompt();closeGroup();diagnostic("blocked","player model unavailable");return end
 if pendingNames then
  pendingNames=false
  local changed=Names.migrate(stateByPlayer,Core.generatedName)
  local dedup=0
  for _,world in pairs(stateByPlayer) do dedup+=Identity.compact(world,Names.fixed) end
  if dedup>0 then dirty=true;vise.log("[Connection] retired "..tostring(dedup).." duplicate discovery cards") end
  if changed>0 then
   dirty=true;nextSync=0
   vise.log("[Connection] restored "..tostring(changed).." story names")
  end
 end
 if diagnosticsClock>=nextStyle then
  styleKey=look(me);style=Appearance.get(state,styleKey);nextStyle=diagnosticsClock+1
  for id,a in pairs(live) do
   if not a.proxy and (not valid(a.h) or model(a.h)~=a.model or outfit(a.h)~=a.outfit) then Characters.unbind(handles,live,id) end
  end
 end
 local flags=safe("MISC::_GET_PAUSE_STATE_FLAGS","->i32")
 local paused=flags~=0 or safe("GRAPHICS::_IS_ANIMPOSTFX_STACKHASH_PLAYING","u32->b",0xF4089660)==true
 local mission=false;local mo,mv=pcall(vise.gameui.mission_flag);if mo then mission=mv==true end
 local phoneOpen=false;local pOK,p=pcall(vise.gameui.phone.is_open);if pOK then phoneOpen=p==true end
 dt=math.max(0,math.min(dt or 0,0.2));saveTimer+=dt
 if not paused then Core.advance(state,dt) end
 if not paused and not mission then refreshName(me) end
 if diagnosticsClock>=nextSync then syncPhone() end
 if diagnosticsClock>=nextPoll then
  nextPoll=diagnosticsClock+0.12
  local ok,id=pcall(Phone.poll,phoneLink)
  local c=ok and Core.get(state,id)
  if c and c.matched then openContact=id;openUntil=diagnosticsClock+90;status="Open Plenty of Flakes to message "..c.name.."." end
 end
 if paused or mission then gameMinute=nil;nextMessages=0 else
  local quiet=pOK and mo and not phoneOpen and not group and not activity and not releaseRide
   and not pendingInvite and not pendingDance and not dance.job and not selfie.id and not selfie.opened
   and not street.pin and not voice.job and not gestures.job and not arrivals.job and not meetJob
   and #requestQueue==0 and (not openContact or diagnosticsClock>=openUntil)
  if quiet and diagnosticsClock>=mem.nextAudit and #state.contacts>0 then
   mem.nextAudit=diagnosticsClock+2
   mem.cursor=(mem.cursor or 0)%#state.contacts+1
   local contact=Core.get(state,state.contacts[mem.cursor])
   if contact and not live[contact.id] then mem.review(contact,nil,false) end
  end
  messagesTick(me,quiet)
 end
  if activity and activity.date and not paused and not mission and not pendingInvite and diagnosticsClock>=dateEnv.nextCheck then
   dateEnv.nextCheck=diagnosticsClock+20;pcall(vise.events.emit,"connection.ostim.status",{})
  end
 if #requestQueue>0 then
  -- Replies may enqueue another call. Defer it to the following tick.
  local queue=requestQueue;requestQueue={}
  for _,e in ipairs(queue) do local ok,val=pcall(dispatch,e.fn,type(e.args)=="table" and e.args or {});pcall(vise.events.emit,"phone_kit.reply",{id=e.id,ok=ok,v=ok and val or "Request failed"}) end
 end
 if paused or mission then Selfie.cancel(selfie) elseif selfie.id then selfieTick(me,dt) end
 local privateBusy=stepInvite(me,paused or mission,phoneOpen)
 local dancing=updateDance(me,paused,mission,phoneOpen)
 local busy=paused or phoneOpen or mission or selfie.opened or dancing or privateBusy
 if busy then
  Gestures.cancel(gestures)
  gate.latched=true;gate.hide=true;resetStreet();Voice.cancel(voice);SpeechScore.clear(speechScore);speechTarget=nil;speechUntil=0;prevPlayerSpeech=false
  if diagnosticsClock-(diagnosticTimes.blocked or -30)>=10 then
   diagnostic("blocked", "pause="..tostring(paused).." phone="..tostring(phoneOpen).." mission="..tostring(mission).." selfie="..tostring(selfie.opened))
  end
  hidePrompt();closeGroup() else
  tickStreet(me);if voice.job then Voice.tick(voice,diagnosticsClock,speaker) end
  if gestures.job or Gestures.supports(voice.job) then
   local turn=voice.job
   local blocked=not pOK or not mo or group or pendingDance or dance.job or pendingInvite or selfie.id or releaseRide
    or (activity and (not turn or activity.id~=turn.id or activity.h~=turn.npc or activity.me~=turn.player
     or activity.scene or activity.exchange or activity.ride or activity.enter or activity.phase~="together"))
   local ok=pcall(Gestures.sync,gestures,turn,diagnosticsClock,safe,blocked)
   if not ok then Gestures.cancel(gestures);diagnostic("gesture","pose unavailable") end
  end
  observationTimer+=dt;if observationTimer>=3 then observationTimer=0;local h=Discovery.pick(discovery,diagnosticsClock,me,closest,nearAt,pos,eligible,safe,model,portraitModels,handles,state.profiles)
   if h and not handles[h] then getStreet(h,"app")
   elseif h and not portraits.job and not group then
    local c=Core.get(state,handles[h])
    if c and c.source=="app" and not c.attempted then queuePortrait(c,h,me,false) end
   end
  end
 end
 local noMeet=companion.cleanupJob~=nil or paused or mission or selfie.opened or dancing or privateBusy or activity~=nil or releaseRide~=nil or group~=nil or voice.job~=nil or gestures.job~=nil or street.pin~=nil
 -- Plans can remain open while an accepted contact walks to the pin.
 -- Keep the on-foot menu blocked by the phone and all mission guards intact.
 rendezvousTick(me,dt,noMeet or not mo or not pOK,phoneOpen)
 if activity or releaseRide or companion.cleanupJob then
  companion.me=me
  companion.paused=paused
  companion.blocked=mission
  companion.suspended=not mo or not pOK or phoneOpen or selfie.opened or dancing or privateBusy or group~=nil or voice.job~=nil or gestures.job~=nil or street.pin~=nil or dance.job~=nil
  if (mission or paused or companion.suspended) and activity and (activity.exchange or activity.scene) then Outing.suspend(activity,companion) end
  if activity and activity.formation and (mission or ((paused or companion.suspended)
    and not activity.ride and not activity.enter and not activity.rideTarget)) then
   if companion.permit(activity) then companion.partner.detach(activity,companion,"interruption") end
  end
  if mission then endActivity("mission")
  elseif not paused and not companion.suspended then
   activityTimer+=dt
   if activityTimer>=0.25 then
    if releaseRide then
     local ok,done=true,false
     if not companion.permit(releaseRide) then
      releaseRide.busyTime=(releaseRide.busyTime or 0)+activityTimer
      releaseRide.stoppedFor=0
      done=releaseRide.busyTime>=6
     else
      releaseRide.busyTime=0
      ok,done=pcall(Hangout.release,releaseRide,companion,activityTimer)
     end
     if not ok or done then
      vise.log("[Connection] passenger cleanup ended "..releaseRide.id)
      companion.finish(releaseRide,"passenger released")
      releaseRide=nil
     end
    end
    if companion.cleanupJob then
     local j=companion.cleanupJob
     if companion.permit(j) then
      companion.retry=0
      if companion.partner.cleanup(j,companion,activityTimer) then companion.cleanupJob=nil end
     else
      companion.retry+=activityTimer
      if companion.retry>=6 then companion.cleanupJob=nil end
     end
    end
    if activity then tickActivity(me,activityTimer) end
    activityTimer=0
   end
  else activityTimer=0 end
 end
 photoTick(me,paused or mission or phoneOpen or selfie.id~=nil or group~=nil or dance.job~=nil or pendingDance~=nil or pendingInvite~=nil or voice.job~=nil or not pOK or not mo)
 if saveTimer>=5 then saveTimer=0;save() end
end)
vise.events.emit("connection.ostim.status",{})
vise.on_unload(function(reason)
 Beacon.clear(beacon);Gestures.cancel(gestures);endActivity("unload");Arrival.cancel(arrivals);companion.unproject();save();cancelInvite();Dance.cancel(dance)
 if reason~="shutdown" then hidePrompt();closeGroup();pcall(Phone.reset,phoneLink) end
end)
vise.log("[Connection] v2.9.6-preview ready. Cooperative NPC ownership and passenger safety. 255 character SMS. Personality SMS with seven tiers and six reply styles. Native list="..tostring(panel.native).." fallback HUD="..tostring(panel.enabled).."  Audio only. Focus + D-pad Right / G.")

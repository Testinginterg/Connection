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
local function nativeFocus(me,mapped,held,strict)
 if not mapped and not (if held~=nil then held else focusHeld()) then return nil end
 local index=safe("PLAYER::GET_PLAYER_INDEX","->i32") or 0
 for _,alt in ipairs({false,true}) do
  buffer.fill(buf,0,0)
  local found=safe("PLAYER::GET_PLAYER_INTERACTION_TARGET_ENTITY","i32,buf,b,b->b",index,buf,alt,alt)
  if strict and type(found)~="boolean" then return nil,true end
  if found==true then
   local h=buffer.readstring(buf,0,16)
   if safePed(h,me) and distance(h,me)<5 then return h end
   return nil,true
  end
 end
 -- A native prompt may retain the target for a few frames after lock-on drops.
 -- Only consider it while actively focusing or using the greet control.
 local h=safe("PLAYER::_GET_PROMPT_TARGET_ENTITY","->h")
 if safePed(h,me) and distance(h,me)<5 and (mapped or handles[h] or safe("PLAYER::IS_PLAYER_TARGETTING_ENTITY","i32,h,b->b",index,h,false)==true) then return h end
 if strict and h~=string.rep("\0",16) then return nil,true end
 return nil
end
-- Announce transitions once. A failed write keeps dirty state available for retry.
function Store.report(warning)
 if Store.warning==warning then return end
 local previous=Store.warning
 Store.warning=warning
 if warning then
  pcall(vise.gameui.notice,"toast","Connection",warning,nil,7)
 elseif previous then
  pcall(vise.gameui.notice,"toast","Connection","Relationship progress saved.",nil,3)
 end
end
local function save()
 if state and state._trial then dirty=false;return end
 if not dirty or not state or storeBlocked then return end
 local packet,why=Store.pack(stateByPlayer)
 if not packet then
  diagnostic("save postponed",why)
  Store.report(if string.find(why or "","storage full",1,true) then
   "Storage full. Recent changes are unsaved. Free space in Contacts before closing."
   else "Progress unsaved. Check the Connection log before closing.")
  return
 end
 local ok,result,err=pcall(vise.storage.set,"connection_v1",packet)
 if ok and result then
  dirty=false
  Store.report(if packet.bytes>=58500 then "Save nearly full. New discovery paused. Review your contacts." else nil)
  if not diagnosticTimes["saved"] then vise.log("[Connection] compact relationship save OK");diagnosticTimes["saved"]=diagnosticsClock end
 else
  diagnostic("save failed",tostring(err or result))
  Store.report("Progress unsaved. Retrying the save. Check storage before closing.")
 end
end
local function notify(text) status=text;pcall(vise.gameui.notice,"toast","Connection",text,nil,3) end
local function hexHandle(h)
 local b=buffer.fromstring(h)
 return string.format("%08x%08x%08x%08x",buffer.readu32(b,4),buffer.readu32(b,0),buffer.readu32(b,12),buffer.readu32(b,8))
end
local function syncPhone()
 if state._trial then return end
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
 if state._trial then return end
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
Progress.award=Core.award
local companion={stranger=function(h)return handles[h]==nil and not Names.fixed(model(h)) end,safe=safe,task=function(name,sig,...)
 local ok,why=pcall(N.call,name,sig,...)
 if not ok then diagnostic("companion task",name.." "..tostring(why)) end
 return ok and why~=false
end,valid=valid,model=model,outfit=outfit,distance=distance,safePed=safePed,pos=pos,
 bound=function(id,h) return handles[h]==id and live[id]~=nil and live[id].h==h end}
companion.bonds=require("connection_bonds")
companion.bonds.award=Core.award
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
  return j and (j.h==h or (j.formation and j.formation.h==h) or (j.rideGuard and j.rideGuard.h==h) or (j.ridePending and j.ridePending.h==h) or (j.spaceGuard and j.spaceGuard.h==h))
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
 local h=j.h or (j.formation and j.formation.h) or (j.rideGuard and j.rideGuard.h) or (j.ridePending and j.ridePending.h) or (j.spaceGuard and j.spaceGuard.h)
 if j.proxy or (c and live[c.id] and live[c.id].proxy) then
  return c and h and j.me==companion.me and j.proxy==arrivals.bound and companion.free(h) and companion.approved(c,j.me,h)
 end
 return c and h and j.me==companion.me and companion.bound(j.id,h) and companion.free(h)
  and (c.memory and c.memory.key or nil)==j.residentKey
  and (not j.residentKey or c.memory.player==string.upper(currentPlayer))
  and Memory.control(mem,c,h,j.claimGeneration)
end
function companion.finish(j,why)
 if not (j.formation or j.rideGuard or j.ridePending or j.spaceGuard) then return end
 if not companion.permit(j) or not companion.partner.releaseSpace(j,companion,why)
   or not companion.partner.detach(j,companion,why) then
  if j.formation or j.rideGuard or j.ridePending or j.spaceGuard then companion.cleanupJob=j;companion.retry=0 end
 end
end
local function endActivity(reason)
 if reason~="manual" and releaseRide then
  companion.finish(releaseRide,"release interrupted");releaseRide=nil
 end
 companion.touch.reset()
 if not activity then return end
 local j=activity
 if pendingInvite and pendingInvite.trialJob==j then cancelInvite();vise.log("[Connection] private cancelled / outing ended") end
 if pendingInvite and pendingInvite.handJob==j then companion.endHand(pendingInvite,false,"Outing ended.") end
 activity=nil;activityTimer=0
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
  resetStreet();save();Portrait.cancel(portraits);discovery=Discovery.new();gameMinute=nil;nextMessages=0;openContact=nil;styleKey=nil;nextStyle=0;nextSync=0;poseKey=nil;cancelInvite();pendingDance=nil;Dance.cancel(dance);Selfie.cancel(selfie);currentPlayer=m;if type(stateByPlayer[m])~="table" or stateByPlayer[m].schema~=1 or type(stateByPlayer[m].profiles)~="table" then stateByPlayer[m]=Core.new() end;state=stateByPlayer[m];Core.packScope(state,m,token());if Core.resumeThreads(state) then dirty=true end;handles={};live={};candidate=nil;activity=nil;greet=Greet.new();Voice.cancel(voice);SpeechScore.clear(speechScore);speechTarget=nil;speechUntil=0;prevPlayerSpeech=false end
 return true
end
local function queuePortrait(c,h,me,replace)
 if state._trial then return false end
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
  if not state._trial and ref and (not ref.profile or ref.profile==c.id) and Memory.bind(mem,c,a.h,ref) then dirty=true end
 end
 Names.schedule(a,diagnosticsClock,source)
 if source~="pending" and Names.update(c,name,source) then
  dirty=true;nextSync=0
  if groupData==c and panel.page=="root" then panel.title=c.name end
  vise.log("[Connection] existing name resolved "..c.id.." source="..source)
 end
end
-- Outing history is private to the exact profile. Only bounded event tags and
-- serials go into the save. The current outing tracks repeated observations.
function companion.moment(j,kind)
 if not j or j~=activity or j.ended or not j.token or j.meetingOnly or not j.h or not companion.bound(j.id,j.h) then return end
 local c=Core.get(state,j.id)
 if not c or not c.matched or c.archived or j.controlLost then return end
 j.observed=j.observed or {}
 if j.observed[kind] then return end
 j.observed[kind]=true
 local book=c.outingMemories
 if type(book)~="table" or book.profile~=c.id or type(book.events)~="table" then
  book={profile=c.id,events={}};c.outingMemories=book
 end
 local list=book.events
 local n=0
 for i=#list,1,-1 do
  local e=list[i]
  if type(e)~="table" or type(e.serial)~="number" or e.serial<0 or e.serial%1~=0 or e.serial>9007199254740990
   or type(e.kind)~="string" then table.remove(list,i)
  else
   n=math.max(n,e.serial)
   if e.kind==kind then table.remove(list,i) end
  end
 end
 if #list>=6 then
  local index=1
  for i,e in ipairs(list) do
   if e.used then index=i;break end
   if e.kind=="meetup" or e.kind=="greet" then index=i end
  end
  table.remove(list,index)
 end
 table.insert(list,{serial=n+1,kind=kind})
 dirty=true
 vise.log("[Connection] moment "..j.id.." "..kind)
end

function companion.recordInteraction(c,kind)
 local j=activity
 if not j or not c or c.id~=j.id then return end
 if kind=="greet" or kind=="talk" or kind=="dance" or kind=="hands" or kind=="hug" or kind=="kiss"
   or kind=="drink" or kind=="sit" or kind=="lean" or kind=="relax" or kind=="socialize"
   or kind=="pool" or kind=="basketball" or kind=="race" or kind=="drive" then companion.moment(j,kind)
 elseif kind=="selfie" then companion.moment(j,"photo") end
end
local function grade(c,kind,score)
 companion.recordInteraction(c,kind)
 if not c then return end
 local a=live[c.id]
 local h=a and handles[a.h]==c.id and valid(a.h) and model(a.h)==a.model and outfit(a.h)==a.outfit and a.h or nil
 if a and (a.proxy or (a.generated and not (c.memory and c.memory.key))) then h=nil end
 local ok,where=Feedback.commit(Memory,if state._trial then nil else mem,c,h,state.clock,kind,score)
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
  if not state._trial then Memory.bind(mem,c,h,ref) end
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
 -- Existing identities can still be recognized. Do not allocate new records
 -- under storage pressure, especially in the background discovery scan.
 if storeBlocked or Store.warning then
  if source~="app" then status=Store.warning or "Save unavailable." end
  return nil
 end
 if source=="greet" then source="street" end
 c=Core.profile(state,math.random,source or "street",function(key)
  local a=live[key]
  return (a~=nil and valid(a.h)) or (groupData and groupData.id==key) or (voice.job and voice.job.id==key) or (dance.job and dance.job.id==key)
 end,function(key)
  Characters.unbind(handles,live,key)
 end,name,nameSource)
 if c and state._trial then companion.trial.identify(state,c) end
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
-- Freeze the opening when the conversation starts, never when a background
-- scan sees a ped. The contact owns it through wardrobe and actor changes.
companion.closet={}
function companion.readStyle()
 local r=companion.closet
 local view=Appearance.score(state,styleKey,r.worn or {})
 view.source=r.source or "scanning"
 view.checking=r.job~=nil
 view.revision=token()
 style=view
end
function companion.wardrobe(me)
 local r=companion.closet
 if r.world~=state or r.me~=me or r.key~=styleKey then
  table.clear(r);r.me=me;r.key=styleKey;r.world=state
  if not Rendezvous.jason(currentPlayer) then r.source="unavailable" end
  companion.readStyle()
 end
 if not Rendezvous.jason(currentPlayer) then return end
 if Appearance.scan(r,me,styleKey,diagnosticsClock,safe) then
  if player()~=me or look(me)~=styleKey then
   table.clear(r);nextStyle=0;style={items={},mode="unknown"};return
  end
  local keys={}
  for _,id in ipairs(r.worn or {}) do table.insert(keys,string.format("%08X",id)) end
  table.sort(keys)
  local signature=r.source..":"..table.concat(keys,",")
  if r.signature~=signature then
   r.signature=signature;companion.readStyle()
   vise.log("[Connection] wardrobe "..signature.." recognized="..style.known)
  end
 end
 style.checking=r.job~=nil
end
-- Only the active player's current build affects a new positive award.
-- Multiple reads in one phone refresh share a single short-lived snapshot.
function companion.tryWardrobe(me)
 if diagnosticsClock<(companion.retryWardrobe or 0) then return end
 local ok,why=pcall(companion.wardrobe,me)
 if not ok then
  table.clear(companion.closet)
  style={items={},known=0,mode="unknown",source="unavailable"}
  companion.retryWardrobe=diagnosticsClock+6
  diagnostic("wardrobe unavailable",tostring(why))
 end
end
function Core.resolveReward(c)
 if not state or not Rendezvous.jason(currentPlayer) then return 100 end
 local r=companion.closet
 local me=player()
 if r.world~=state or r.me~=me or not me then return 100 end
 if not r.sampleAt or diagnosticsClock>=r.sampleAt then
  r.sampleAt=diagnosticsClock+1
  r.stats=if model(me)==currentPlayer then companion.playerStats(me) else nil
 end
 return companion.bonds.multiplier(c,r.stats,Core.affinity(c,style))
end
function companion.introduction(c,me)
 if not Core.fresh(c) or not me or not Rendezvous.jason(currentPlayer)
  or me~=player() or model(me)~=currentPlayer then return nil end
 local data=companion.playerStats(me)
 if not data then return nil end
 local opening=companion.bonds.initial(c,data)
 local function present(k) return if data[k]~=nil then "1" else "0" end
 vise.log("[Connection] impression "..c.id.." base="..opening.." profile="..present("crime")
  .." build="..present("weight")..present("height")..present("muscle")
  .." meters="..present("health")..present("stamina")..present("focus")
  .." fat="..(if data.fatProxy then "tier" elseif data.fat then "provider" else "unknown"))
 return opening
end
function companion.playerStats(me)
 local extra
 if vise.exports and vise.exports.has and vise.exports.call then
  local ok,v=pcall(function()
   if vise.exports.has("connection.player_build_v1") then
    return vise.exports.call("connection.player_build_v1",currentPlayer)
   end
  end)
  if ok and type(v)=="table" then extra=v end
 end
 local data,peak=companion.bonds.sample(me,safe,extra,state.focusPeak)
 if me~=player() or model(me)~=currentPlayer then return nil end
 if peak then state.focusPeak=peak end
 return data
end
local function present(c)
 local a=Core.public(c);a.affinity=Core.affinity(c,style);a.rewardPercent=Core.rewardPercent(c);return decorate(a,c)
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
 if j.motion or j.waiting or j.distress or j.formation or not dateEnv.same(j) then return false end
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
   Core.award(c,0,1,1)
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
-- A request belongs to one live pair. Never persist the scene handle or
-- borrow a nearby actor. The bridge verifies the clip and both participants.
function companion.handToken(j)
 j.token=token()
 if j.spaceGuard then j.spaceGuard.token=j.token end
end
function companion.handSafe(j)
 if not j or activity~=j or j.motion or j.ended or j.meetingOnly or j.waiting or j.distress or j.ride or j.enter
  or j.rideTarget or j.aboard or j.formation or j.rideGuard or j.ridePending or j.scene or j.exchange
  or j.controlLost or companion.blocked or companion.paused or companion.partner.checking(j)
  or not dateEnv.same(j) or not companion.permit(j) or not companion.partner.authorized(j,companion)
  or Arrival.danger(j.me,j.h,true) or not unarmed(j.me) or distance(j.me,j.h)>3.5 then return false end
 for _,h in ipairs({j.me,j.h}) do
  if safe("PED::IS_PED_ON_FOOT","h->b",h)~=true
   or safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)~=false
   or safe("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",h,false)~=string.rep("\0",16)
   or safe("PED::IS_PED_IN_COMBAT","h,h->b",h,string.rep("\0",16))~=false
   or safe("PED::IS_PED_DEAD_OR_DYING","h,b->b",h,true)~=false then return false end
 end
 return safe("PED::IS_PED_FLEEING","h->b",j.h)==false and safe("PED::_IS_PED_INTIMIDATED","h->b",j.h)==false
  and safe("PED::IS_PED_RESPONDING_TO_THREAT","h->b",j.h)==false
end
function companion.handView(j)
 if not j or activity~=j or j.ended or not j.token or j.meetingOnly or (j.kind~="hangout" and not j.date) then return {} end
 local q=pendingInvite
 if q and q.handJob==j then
  return {handState=if q.active then "holding" else "invited",canHold=false,
   handHint=if q.active then "Holding hands" elseif q.sent then "Starting the animation" else "Close the phone to continue"}
 end
 local c=Core.get(state,j.id)
 local v={handState="off",canHold=false}
 if not c or c.matched~=true or dateEnv.score(c)<55 then v.handHint="Unlocks at 55 points"
 elseif j.handDeclined or (j.date and j.date.declined.hands) then v.handHint="They declined this time"
 elseif dateEnv.social.hands~=true then v.handHint="OStim hand hold unavailable"
 elseif (c.lastSocial and dateEnv.clock()-c.lastSocial<25) or (j.date and j.t<j.date.invite) then v.handHint="Give it a moment"
 elseif (j.date and j.date.work) or dateEnv.busy() or j.waiting then v.handHint="Finish the current activity"
 elseif not companion.handSafe(j) or not dateEnv.ready(j) then v.handHint="Stop together on foot"
 elseif safe("PED::IS_PED_MALE","h->b",j.me)==safe("PED::IS_PED_MALE","h->b",j.h) then v.handHint="No matching pair animation"
 elseif not dateEnv.pair(j) then v.handHint="Stand within 2.5 m on level ground"
 else v.canHold=true;v.handHint="Offer your hand" end
 return v
end
function companion.queueHand(j,t,agreed)
 companion.handToken(j)
 local q={id=j.id,h=j.h,me=j.me,handJob=j,session=j.token,proxy=j.proxy,person=Core.get(state,j.id),
  by=diagnosticsClock+20,next=0,dateTask=t,agreed=agreed,
  packet={key=token(),player=hexHandle(j.me),partner=hexHandle(j.h),animation="hands"}}
 pendingInvite=q
 vise.log("[Connection] hands "..j.id.." offered")
end
function companion.endHand(q,completed,message)
 if not q or pendingInvite~=q or not q.handJob then return end
 local j=q.handJob
 local same=activity==j and not j.ended and j.token==q.session and j.id==q.id and j.h==q.h and j.me==q.me
  and j.proxy==q.proxy and Core.get(state,j.id)==q.person
 local ok=completed and same and q.active and q.agreed and q.sent
 -- Drop the reference before emitting. A synchronous acknowledgement must
 -- never grade the interaction twice or terminate a subsequent session.
 pendingInvite=nil
 if q.sent and not completed and not q.terminal then pcall(vise.events.emit,"connection.ostim.cancel",q.packet) end
 if same then
  companion.handToken(j)
  if q.dateTask then dateEnv.finish(q.dateTask,ok,message)
  elseif ok and not j.handRemembered then
   j.handRemembered=true
   local bonus=not j.highlight and state.clock-(q.person.lastHighlight or -1000)>=300
   if bonus then j.highlight=true;q.person.lastHighlight=state.clock end
   grade(q.person,"hands",if bonus then 1 else 0);dirty=true
  end
  status=if ok then "Held hands." else message
 end
 local why=if ok then "completed" elseif q.terminal then q.terminal elseif j.handDeclined then "declined" elseif q.active then "released" elseif q.sent then "unconfirmed" else "cancelled"
 if same and not ok and not q.active and message then
  pcall(vise.gameui.notice,"tip","Hold hands",message,nil,3)
 end
 vise.log("[Connection] hands "..q.id.." "..why)
end
function companion.handCommand(args)
 local j=activity
 if not j or j.id~=args[1] or type(args[2])~="string" or j.token~=args[2] then
  status="That outing changed.";return
 end
 local q=pendingInvite
 if args[3]=="release" then
  if q and q.handJob==j and q.session==j.token then companion.endHand(q,false,if q.active then "Let go." else "Offer cancelled.") end
  return
 end
 local v=companion.handView(j)
 if not v.canHold then status=v.handHint or "Hand holding unavailable.";return end
 local t
 if j.date then
  local d=j.date
  t={kind="hands",actor=j.h,me=j.me,key=token(),started=true}
  d.work=t;d.options={};d.recommended=nil;d.offer=nil;d.expires=nil;d.ticket=nil
  d.status="Offering a hand"
 end
 companion.queueHand(j,t,false)
 status="Close the phone to continue."
end
function companion.stepHand(q,me,blocked,phone)
 local j=q.handJob
 if blocked or me~=q.me or activity~=j or j.token~=q.session or j.id~=q.id or j.h~=q.h or j.me~=q.me
  or j.proxy~=q.proxy or Core.get(state,j.id)~=q.person or (q.dateTask and (not j.date or j.date.work~=q.dateTask))
  or diagnosticsClock>=q.by then
  companion.endHand(q,false,"Hand hold cancelled.");return false
 end
 if not q.sent and phone then return true end
 if not phone and q.active and not q.terminal then
  local ok,pressed=pcall(vise.input.pad_just_pressed,"L3")
  local k,down=pcall(vise.input.just_pressed,71)
  if (ok and pressed) or (k and down) then companion.endHand(q,false,"Let go.");return true end
 end
 if diagnosticsClock<q.next and not q.terminal then return true end
 q.next=diagnosticsClock+.20
 if not companion.handSafe(j) or (not q.active and
    (not dateEnv.ready(j) or not dateEnv.pair(j) or not dateEnv.social.hands)) then
  companion.endHand(q,false,"Stop close together on level ground.");return false
 end
 if q.terminal then
  companion.endHand(q,q.terminal=="ended",if q.terminal=="cancelled" then "Let go." else "Hand hold ended.")
  return false
 end
 local event="connection.ostim.pump"
 if not q.sent then
  local c=q.person
  if not q.agreed then
   if not c.matched or dateEnv.score(c)<55 or (c.lastSocial and dateEnv.clock()-c.lastSocial<25) then
    companion.endHand(q,false,"Offer unavailable.");return false
   end
   c.lastSocial=dateEnv.clock();dateEnv.changed()
   local odds=math.clamp(.72+(dateEnv.score(c)-55)*.008+(c.personality=="outgoing" and .06 or 0),.55,.96)
   if not state._trial and dateEnv.random()>=odds then
    j.handDeclined=true;companion.moment(j,"declined")
    if j.date then j.date.declined.hands=true;j.date.invite=j.t+75 end
    companion.endHand(q,false,"They declined. Give them space.");return false
   end
   q.agreed=true
  end
  q.packet.agreed=true;q.sent=true;q.by=diagnosticsClock+15
  event="connection.ostim.request"
 end
 local ok,accepted=pcall(vise.events.emit,event,q.packet)
 if not ok or accepted==false then companion.endHand(q,false,"Hand holding unavailable.");return false end
 return true
end
function companion.handResult(q,e)
 if not q.sent or not q.agreed or q.terminal then return end
 local j=q.handJob
 if e.state=="active" and not q.active and j==activity and j.token==q.session then
  q.active=true;q.by=diagnosticsClock+15
  companion.handToken(j);q.session=j.token
  status="Holding hands"
  pcall(vise.gameui.notice,"tip","Holding hands","L3 or G to let go",nil,3)
  vise.log("[Connection] hands "..j.id.." active")
 elseif e.state=="ended" or e.state=="failed" or e.state=="cancelled" then q.terminal=e.state end
end
function companion.handDate(j)
 local view=dateEnv.dates.view(j)
 if view and view.scenes then
  for i=#view.scenes,1,-1 do
   if view.scenes[i].label=="Offer your hand" then table.remove(view.scenes,i) end
  end
  if view.scene and view.scene.label=="Offer your hand" then view.scene=view.scenes[1] end
 end
 return view
end

-- Each frame supplies two world-space hand targets. The game still owns
-- locomotion. Stop calling frame to let the native blend the arms back.
companion.reach=(function()
 local R={}
 local ZERO=string.rep("\0",16)
 -- VISE GET_PED_BONE_COORDS expects signed 32-bit SKEL_* tags.
 local LH,RH=0xA49BBD43-0x100000000,0xB35ABA83-0x100000000
 local LS,RS=0x3363E579,0x0295D8F8
 local function finite(v) return type(v)=="number" and math.abs(v)<1000000 end
 local function point(x,y,z) return finite(x) and finite(y) and finite(z) end
 local function sq(x,y,z) return x*x+y*y+z*z end
 local function forward(d,p)
  local x,y=d.safe("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",p)
  if not finite(x) or not finite(y) then return nil end
  local length=math.sqrt(x*x+y*y)
  if length<.5 or length>1.1 then return nil end
  return x/length,y/length
 end
 local function relative(d,me,h)
  local x,y,z=d.pos(me)
  local u,v,w=d.pos(h)
  local fx,fy=forward(d,me)
  if not fx or not point(x,y,z) or not point(u,v,w) then return nil end
  return (u-x)*fy-(v-y)*fx,x,y,z,u,v,w,fx,fy
 end
 -- Select once at the start of a hold. Positive is on the player's right.
 function R.side(d,me,h)
  local ok,lateral=pcall(relative,d,me,h)
  if ok and lateral and lateral<0 then return -1 end
  return 1
 end
 local function bone(d,p,tag)
  local x,y,z=d.safe("PED::GET_PED_BONE_COORDS","h,i32,v3->v3",p,tag,0,0,0)
  if point(x,y,z) and (x~=0 or y~=0 or z~=0) then return x,y,z end
  return nil
 end
 local function shoulder(x,y,z,a,b,c,fx,fy,side)
  local dx,dy=a-x,b-y
  return c-z>.12 and c-z<.90 and dx*dx+dy*dy<.55*.55 and side*(dx*fy-dy*fx)>.04
 end
 local function arm(d,p,part,x,y,z)
  return d.task("PED::SET_IK_TARGET","h,i32,h,i32,v3,i32,i32,i32->",
   p,part,ZERO,-1,x,y,z,0,250,250)==true
 end
 -- Read the game's own pose without pinning a side or writing IK. Use the
 -- two inside wrists, reject missing bones and implausible world positions.
 function R.contact(d,me,h)
  local lateral,x,y,z,u,v,w,fx,fy=relative(d,me,h)
  if not lateral or math.abs(lateral)<.30 or math.abs(lateral)>1.36
    or math.abs(w-z)>.40 or math.abs((u-x)*fx+(v-y)*fy)>.78 then return nil end
  local gx,gy=forward(d,h)
  if not gx or fx*gx+fy*gy<.35 then return nil end
  local right=lateral>0
  local px,py,pz=bone(d,me,right and RH or LH)
  local qx,qy,qz=bone(d,h,right and LH or RH)
  if not px or not qx or sq(px-qx,py-qy,pz-qz)>.155^2 or math.abs(pz-z)>.62 or math.abs(qz-w)>.62
    or sq(px-x,py-y,0)>.91^2 or sq(qx-u,qy-v,0)>.91^2 then return nil end
  local s=if right then 1 else -1
  if s*((px-x)*fy-(py-y)*fx)<.08 or s*((qx-u)*gy-(qy-v)*gx)>-.08 then return nil end
  return s
 end
 local function frame(d,me,h,side,phase)
  if (side~=1 and side~=-1) or not me or not h or me==h or me==ZERO or h==ZERO then return "failed" end
  local lateral,x,y,z,u,v,w,fx,fy=relative(d,me,h)
  if not lateral then return "failed" end
  local dx,dy=u-x,v-y
  if side*lateral<.48 or side*lateral>1.18 or math.abs(dx*fx+dy*fy)>.45 or math.abs(w-z)>.32 then
   return "apart"
  end
  local gx,gy=forward(d,h)
  if not gx then return "failed" end
  if fx*gx+fy*gy<.65 or side*(dx*gy-dy*gx)<.32 then return "apart" end
  local right=side==1
  local ax,ay,az=bone(d,me,right and RS or LS)
  local bx,by,bz=bone(d,h,right and LS or RS)
  if not ax or not bx then return "failed" end
  if not shoulder(x,y,z,ax,ay,az,fx,fy,side) or not shoulder(u,v,w,bx,by,bz,gx,gy,-side)
   or math.abs(az-bz)>.37 then return "apart" end
  -- Use shoulders, never the previous IK result, to avoid feedback drift.
  -- Intersect two reach spheres and prefer waist height a little forward.
  local lead=.04+.017*math.sin(phase or 0)
  local tx,ty=(ax+bx)*.5+(fx+gx)*lead,(ay+by)*.5+(fy+gy)*lead
  local ra=.64*.64-sq(tx-ax,ty-ay,0)
  local rb=.64*.64-sq(tx-bx,ty-by,0)
  if ra<=0 or rb<=0 then return "apart" end
  local tz=math.max((az+bz)*.5-.47+.012*math.sin(2*(phase or 0)),az-math.sqrt(ra),bz-math.sqrt(rb))
  if tz>math.min(az,bz)-.23 then return "apart" end
  -- The setters return no pose data. Measure the live hands before writing.
  local px,py,pz=bone(d,me,right and RH or LH)
  local qx,qy,qz=bone(d,h,right and LH or RH)
  if not px or not qx then return "failed" end
  local lengthA,lengthB=sq(px-ax,py-ay,pz-az),sq(qx-bx,qy-by,qz-bz)
  if lengthA<.12*.12 or lengthB<.12*.12 or lengthA>.90*.90 or lengthB>.90*.90 then return "apart" end
  local linked=sq(px-qx,py-qy,pz-qz)<=.135*.135 and
   sq(px-tx,py-ty,pz-tz)<=.16*.16 and sq(qx-tx,qy-ty,qz-tz)<=.16*.16
  -- Issue the guest side first. Never reach with the player after a refusal.
  if d.allow(me,h)~=true or not arm(d,h,right and 3 or 4,tx,ty,tz)
   or d.allow(me,h)~=true or not arm(d,me,right and 4 or 3,tx,ty,tz) then return "failed" end
  if linked then return "linked" end
  return "reaching"
 end
 function R.frame(d,me,h,side,phase)
  local ok,result=pcall(frame,d,me,h,side,phase)
  if not ok then return "failed" end
  return result
 end
 return R
end)()

-- Connection's L2 action uses the native social handover for the current hand item.
-- Only the coordinator can admit the two actors. Never detach, create or delete props.
companion.give=(function()
 local Give={}
 local ITEM="TASK::GET_ITEM_INTERACTION_ITEM_ID"
 local OPTION="TASK::_HAS_SOCIAL_INTERACTION_OPTION"
 local PASS="TASK::_HANDOVER_ITEM_TO_PED"
 local OBJECT="TASK::_GET_ITEM_INTERACTION_ENTITY_FROM_PED"
 local EMPTY=string.rep("\0",16)
 local tickets=setmetatable({},{__mode="k"})
 local active
 local function read(fn,...)
  if type(fn)~="function" then return nil end
  local ok,value=pcall(fn,...)
  if ok then return value end
  return nil
 end
 local function resolved(d,name)
  local key=read(d.resolve or (vise and vise.native and vise.native.resolve),name)
  return type(key)=="string" and key~="" and key~="0x0000000000000000"
 end
 local function allowed(d,me,h)
  return type(d)=="table" and me and h and me~=h and read(d.allow,me,h)==true
 end
 -- The game exposes two views of a hand interaction. Never treat a
 -- failed primary read as evidence of an empty hand. Adapters can opt
 -- into comparing both views when a prop is in transition.
 function Give.item(d,ped)
  local id=read(d.safe,ITEM,"h,b->u32",ped,true)
  if type(id)~="number" or not (id>=0 and id<4294967295 and id%1==0) then return nil end
  if d.both then
   local other=read(d.safe,ITEM,"h,b->u32",ped,false)
   if type(other)~="number" or not (other>=0 and other<4294967295 and other%1==0)
    or (id>0 and other>0 and id~=other) then return nil end
   if id==0 then return other end
  end
  return id
 end
 local item=Give.item
 local function object(d,ped,id)
  -- Some VISE builds expose only the interaction item ID. Where a prop handle
  -- exists, also require the very same instance at selection and receipt.
  if not resolved(d,OBJECT) then return nil end
  local ref=read(d.safe,OBJECT,"h,u32->h",ped,id)
  if type(ref)=="string" and #ref==16 and ref~=EMPTY then return ref end
  return nil
 end
 local function held(d,me,h)
  if not allowed(d,me,h) or type(d.task)~="function" then return nil end
  local id=item(d,me)
  if not id or id==0 then return nil,"No transferable item detected." end
  if item(d,h)~=0 then return nil,"Your companion needs a free hand." end
  if not resolved(d,PASS) then return nil,"Item handover unavailable." end
  -- Option 1 asks the engine about hand items. Carry slots and loot bags use
  -- a different transaction and are deliberately excluded.
  local ok=read(d.safe,OPTION,"h,h,i32->b",me,h,1)
  if ok~=true then return nil,if ok==false then "The game won't allow this handoff." else "Can't check this item." end
  return id,object(d,me,id)
 end
 function Give.offer(d,me,h)
  if active then return nil end
  local id,ref=held(d,me,h)
  if not id then return nil,ref end
  local offer={label="Give to",kind="item",me=me,h=h,item=id,object=ref}
  tickets[offer]={me=me,h=h,item=id,object=ref}
  return offer
 end
 local function stillHeld(d,offer,original)
  local me,h=original.me,original.h
  local id,ref=held(d,me,h)
  return id~=nil and id==original.item and ref==original.object and offer.me==me and offer.h==h
   and offer.item==id and offer.object==ref and allowed(d,me,h)
 end
 function Give.valid(d,offer)
  local original=tickets[offer]
  return not active and original~=nil and stillHeld(d,offer,original)
 end
 function Give.start(d,offer)
  local original=tickets[offer]
  if active or not original then return nil,"Offer expired." end
  -- Spend every outstanding prompt once, including if the host throws after
  -- dispatching a void native. There is no automatic retry of a write.
  tickets=setmetatable({},{__mode="k"})
  local me,h=original.me,original.h
  if not stillHeld(d,offer,original) then return nil,"The item or recipient changed." end
  local job={me=me,h=h,item=original.item,object=original.object,kind="item"}
  active={job=job,source=original,elapsed=0}
  if read(d.task,PASS,"h,h,i32->",me,h,1)~=true then
   active=nil
   return nil,"Handover unavailable."
  end
  return job,"Offering item."
 end
 function Give.cancel(job)
  if active and active.job==job then active=nil end
 end
 function Give.tick(d,job,dt)
  local check=active
  if not check or check.job~=job then return "failed","No active handover." end
  local o=check.source
  if not allowed(d,o.me,o.h) or type(dt)~="number" or not (dt>=0 and dt<math.huge) then
   Give.cancel(job)
   return "failed","Handover interrupted."
  end
  check.elapsed=check.elapsed+dt
  local from,to=item(d,o.me),item(d,o.h)
  -- A disappearing drink, an accepted command, or a missing read is never
  -- enough. Check that the original recipient has the item and the player lost it.
  if check.elapsed<=6 and from==0 and to==o.item
    and (not o.object or object(d,o.h,to)==o.object) and allowed(d,o.me,o.h) then
   Give.cancel(job)
   return "given","Item given."
  end
  if check.elapsed>=6 or (to and to~=0 and to~=o.item) or (from and from~=0 and from~=o.item) then
   Give.cancel(job)
   return "failed","Handover unconfirmed."
  end
  return "pending","Offering item."
 end
 return Give
end)()

-- The coordinator supplies the verified companion while L2 is held. On every
-- unfocused or blocked frame it calls drop, even if the last removal failed.
companion.prompts=(function()
 local P={}
 local api,id,actor,caption,tip,tipAt
 local armed,fired=false,false
 local function try(fn,...)
  if type(fn)~="function" then return nil end
  local ok,value=pcall(fn,...)
  if ok then return value end
  return nil
 end
 local function helpers()
  if api then return api end
  local found=try(require,"prompt_helpers")
  if type(found)=="table" and type(found.on)=="function" and type(found.pressed)=="function"
   and type(found.remove)=="function" and type(found.exists)=="function" then api=found end
  return api
 end
 local function clearTip()
  if tip~=nil then
   local ui=vise and vise.gameui
   try(ui and ui.cancel,tip)
   tip=nil
  end
 end
 local function hint()
  local clock=vise and vise.time
  local now=try(clock and clock.clock)
  if type(now)~="number" or not (now>=0 and now<math.huge) then now=0 end
  if tipAt and now<tipAt then return end
  clearTip()
  tipAt=now+5
  local ui=vise and vise.gameui
  local ticket=try(ui and ui.notice,"tip","Connection",caption.."   /   D-pad Right or G",nil,2)
  if type(ticket)=="number" then tip=ticket end
 end
 function P.drop()
  -- Invalidate input immediately. An orphaned native prompt must never be
  -- allowed to trigger an action on a different actor, even during a retry.
  actor,caption,armed,fired=nil,nil,false,false
  clearTip()
  tipAt=nil
  if id~=nil then
   if try(api.remove,id)~=true and try(api.exists,id)~=false then return false end
   id=nil
  end
  return true
 end
 function P.show(h,label,manual)
  if type(h)~="string" or h=="" or h==string.rep("\0",16) or type(label)~="string" or not label:find("%S") then
   P.drop()
   return false
  end
  if actor==h and caption==label then
   if fired then return true end
   if id==nil then hint();return true end
   local live=try(api.exists,id)
   if live==true then if manual then hint() end;return true end
   if live==false then id=nil end
  end
  if not P.drop() then return false end
  actor,caption=h,label
  local helper=helpers()
  local made=try(helper and helper.on,h,label,0,0,0)
  -- VISE returns signed prompt IDs. Only zero is the null handle.
  if type(made)=="number" and made~=0 and made>=-2147483648 and made<=2147483647 and made%1==0 then
   id=made
  end
  if not id or manual then hint() end
  return true
 end
 function P.hit(manual)
  if not actor or fired then return false end
  local pressed=id~=nil and try(api.pressed,id)==true
  -- A registered prompt may be hidden by another interaction. Both routes
  -- share the same release latch and spend the same one-use offer.
  if not id or manual then
   local input=vise and vise.input
   if input then
    pressed=pressed or try(input.pad_just_pressed,"DPAD_RIGHT")==true or try(input.just_pressed,71)==true
     or try(input.pad_is_down,"DPAD_RIGHT")==true or try(input.is_down,71)==true
   end
  end
  -- Wait for neutral after acquiring a new target. Both keyboard and
  -- controller feed the same one-shot action, including overlapping presses.
  if not armed then armed=not pressed;return false end
  if not pressed then return false end
  fired=true
  return true
 end
 return P
end)()

-- Physical interactions share one input owner. All handles, offers and pose
-- instructions live only on this outing and are checked before each write.
companion.touch=(function()
 local T={}
 local armed,claimed=false,false
 local windup=nil
 local held=0
 local owner=nil
 local nextProbe=0
 local empty=string.rep("\0",16)
 local function log(j,msg)vise.log("[Connection] touch "..j.id.." "..msg)end
 local function hint(text)pcall(vise.gameui.notice,"tip","Connection",text,nil,3)end
 local function feedback(j,key,message)
  if j.touchReason==key and diagnosticsClock<(j.touchAgain or 0) then return end
  j.touchReason=key;j.touchAgain=diagnosticsClock+6
  log(j,key)
  if message and diagnosticsClock>=(j.touchTip or 0) then hint(message);j.touchTip=diagnosticsClock+2 end
 end
 local mask={}
 for _,name in ipairs({"INPUT_ATTACK","INPUT_ATTACK2","INPUT_MELEE_ATTACK_LIGHT","INPUT_MELEE_ATTACK_HEAVY"}) do
  table.insert(mask,vise.joaat(name))
 end
 local drinks={[0x560BCF31]=true,[0x6761F7F5]=true,[0x6BD13AB5]=true,[0xCFC9952A]=true,[0xDE112231]=true}
 local function trigger()
  if pad("R2") or pad("RT") then return true end
  -- Some controllers report zero on RT and map only RIGHT_TRIGGER.
  -- Use a lower release threshold to prevent flutter during a held walk.
  local threshold=if claimed then .19 else .36
  for _,key in ipairs({"RT","RIGHT_TRIGGER"}) do
   local ok,v=pcall(vise.input.pad_axis,key)
   if ok and type(v)=="number" and v>threshold then return true end
  end
  return false
 end
 local function eligible(j,me)
  return j and j==activity and j.me==me and not j.ended and not j.meetingOnly and j.token
   and (j.kind=="hangout" or j.date or j.roadTrip) and not (j.waiting or j.distress or j.ride or j.enter
    or j.rideTarget or j.aboard or j.rideGuard or j.ridePending or j.scene or j.exchange or j.dateWorld or j.controlLost
    or (j.date and j.date.work) or companion.partner.checking(j))
   and (j.phase=="together" or j.phase=="following") and companion.bound(j.id,j.h)
 end
 local function authority(j,me,h)
  return j~=nil and j==activity and not j.ended and not j.controlLost and j.me==me and j.h==h
   and j.token and companion.me==me and companion.bound(j.id,h)
   and companion.permit(j)==true and companion.partner.authorized(j,companion)
 end
 local function upright(h)
  return safe("PED::IS_PED_ON_FOOT","h->b",h)==true and safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)==false
   and safe("PED::GET_VEHICLE_PED_IS_ENTERING","h,b->h",h,false)==empty
   and safe("PED::IS_PED_DEAD_OR_DYING","h,b->b",h,true)==false and safe("PED::IS_PED_IN_COMBAT","h,h->b",h,empty)==false
   and safe("PED::IS_PED_RAGDOLL","h->b",h)==false and safe("PED::IS_PED_FALLING","h->b",h)==false
   and safe("PED::IS_PED_SWIMMING","h->b",h)==false
 end
 local function check(j,maxDist)
  return eligible(j,j.me) and distance(j.me,j.h)<=maxDist and unarmed(j.me)
   and dateEnv.same(j) and companion.inSight(j.me,j.h) and upright(j.me) and upright(j.h)
   and not Arrival.danger(j.me,j.h,false) and authority(j,j.me,j.h)
 end
 local function same(a,me,h)
  local j=a.j
  return owner==a and j==activity and j.token==a.token and j.proxy==a.proxy and h==a.h and me==a.me
   and j.id==a.id and j.h==h and j.me==me and not j.controlLost and not j.ended and companion.bound(a.id,h)
 end
 local function heldItem(h)
  return companion.give.item({safe=safe,both=true},h)
 end
 local function freeHands(h)
  return heldItem(h)==0
   and safe("PED::GET_VEHICLE_PED_IS_USING","h,b->h",h,false)==empty
 end
 local function walkReady(j,me,h)
  return eligible(j,me) and unarmed(me)
   and freeHands(me) and freeHands(h) and upright(me) and upright(h)
   and not Arrival.danger(me,h,false) and authority(j,me,h)
 end
 -- Use the stock paired gait on the two live handles. Never set a player
 -- partner, enable buddy mode or keep a task after the outing. The three
 -- config bits are the 1.0.2.1 community preset, not model identifiers.
 local FOLLOW="TASK::TASK_FOLLOW_AND_CONVERSE_WITH_PED"
 local STATUS="TASK::GET_SCRIPT_TASK_STATUS"
 local READ="PED::GET_PED_CONFIG_FLAG"
 local WRITE="PED::SET_PED_CONFIG_FLAG"
 local KEEP="PED::_SET_PED_KEEP_PARTNER_MOTION"
 local STOP="TASK::TASK_STAND_STILL"
 local function resolves(name)
  local ok,v=pcall(N.resolve,name)
  return ok and type(v)=="string" and v~="" and v~="0x0000000000000000"
 end
 local function following(h)
  local s=safe(STATUS,"h,u32,b->i32",h,0x3C,false)
  if type(s)~="number" or s<0 or s%1~=0 then return nil end
  return s==0 or s==1
 end
 local function setting(h,key)
  return safe(READ,"h,i32->b",h,key)
 end
 local function current(a)
  return same(a,a.me,a.h) and dateEnv.same(a.j) and authority(a.j,a.me,a.h)
 end
 local function freeStory(me,h)
  if safe("PLAYER::_IS_SWITCH_PARTNER_ACTIVE","->b")~=false then return false end
  local other=safe("PLAYER::_GET_PARTNER_PED","->h")
  if other==empty then return true end
  if not other or other==me or other==h or not companion.valid(other) then return false end
  local group=safe("PED::GET_PED_GROUP_INDEX","h->h",other)
  local ours=safe("PED::GET_PED_GROUP_INDEX","h->h",me)
  local r=distance(me,other)
  return group~=nil and ours~=nil and (group==empty or group~=ours) and r>12 and r<math.huge
 end
 -- Only this live receipt can exempt 0x3C from the foreign-follower rule.
 function T.ownsFollow(j)
  local a=owner
  return a~=nil and a.j==j and a.native~=nil and a.native.started==true and j.motion=="walk"
   and a.native.group==j.formation and current(a)
 end
 -- Keep a short receipt across a missing flag read or failed restore.
 -- A foreign value is final, and no subsequent offer may inherit a repair.
 local repairs={}
 local function restoreFlag(a,b)
  if b.h==a.me then
   local me=safe("PLAYER::PLAYER_PED_ID","->h")
   if me~=a.me then return me~=nil and me~=empty end
  else
   local j=a.j
   if j~=activity or j.token~=a.token or j.proxy~=a.proxy or j.id~=a.id or j.ended or j.controlLost
    or j.h~=a.h or j.me~=a.me then return true end
   if not dateEnv.same(j) or not authority(j,a.me,a.h) then return false end
  end
  local observed=setting(b.h,b.key)
  if type(observed)~="boolean" then return false end
  if observed~=b.value then return true end
  return companion.task(WRITE,"h,i32,b->",b.h,b.key,b.was) and setting(b.h,b.key)==b.was
 end
 local function repairFlags()
  for i=#repairs,1,-1 do
   local r=repairs[i]
   if r.b.h~=r.a.me and (activity~=r.a.j or activity.ended or activity.token~=r.a.token
    or activity.proxy~=r.a.proxy or activity.h~=r.a.h) then
    table.remove(repairs,i)
   elseif diagnosticsClock>=r.untilTime or r.tries>=10 then
    log(r.a.j,"restore unconfirmed "..r.b.key)
    table.remove(repairs,i)
   elseif diagnosticsClock>=r.next then
    if restoreFlag(r.a,r.b) then table.remove(repairs,i)
    else r.tries+=1;r.next=diagnosticsClock+.08 end
   end
  end
 end
 local function leaveNative(a)
  local n=a.native
  if not n then return end
  a.native=nil
  local j=a.j
  -- A short, non-persistent replacement ends our own follow task. Never
  -- clear the player's tasks or cancel an unrelated task on the guest.
  -- If the player releases during initial dispatch, supersede the queued
  -- walk immediately. Do not claim a later task as our own.
  local submitted=n.started and j.formation==n.group and current(a)
  local running=if submitted then following(a.h) else nil
  if submitted and (running==true or (running==false and not n.seen and diagnosticsClock<n.by))
    and upright(a.h) and not Arrival.danger(a.me,a.h,false) and current(a) then
   if companion.task(STOP,"h,i32->",a.h,180) then
    j.walkRelease={h=a.h,me=a.me,token=a.token,proxy=a.proxy,untilTime=diagnosticsClock+.65}
   end
  end
  if n.motion and current(a) then companion.task(KEEP,"h,b->",a.h,false) end
  -- Roll back partial setup in reverse order. Do not undo a later external
  -- change, transfer player flags to a replacement, or touch a lost guest.
  for i=#n.changes,1,-1 do
   local b=n.changes[i]
   if not restoreFlag(a,b) then
    table.insert(repairs,{a=a,b=b,untilTime=diagnosticsClock+1.25,next=diagnosticsClock,tries=0})
   end
  end
  if j.formation and j.formation==n.group then j.progressUntil=j.t+5;j.idleSince=nil end
 end
 function T.releasing(j)
  local q=j.walkRelease
  return q and q.h==j.h and q.me==j.me and q.token==j.token and q.proxy==j.proxy
    and diagnosticsClock<q.untilTime
 end
 local function presetReady(j)
  if #repairs>0 then return false end
  for _,name in ipairs({FOLLOW,STATUS,READ,WRITE,STOP}) do if not resolves(name) then return false end end
  return freeStory(j.me,j.h) and setting(j.me,927)==false
 end
 local function startNative(a)
  local j,me,h=a.j,a.me,a.h
  if j.formation and not j.formation.confirmed then return false end
  local setup={{h=h,key=745,value=true},{h=me,key=836,value=false},{h=me,key=927,value=true}}
  for _,b in ipairs(setup) do
   b.was=setting(b.h,b.key)
   if type(b.was)~="boolean" or (b.key==927 and b.was) then return false end
  end
  local n={changes={},group=j.formation}
  a.native=n
  local function canStart()
   return n.group==j.formation and current(a) and walkReady(j,me,h)
    and freeStory(me,h) and following(h)==false
  end
  for _,b in ipairs(setup) do
   if b.was~=b.value then
    if not canStart() or setting(b.h,b.key)~=b.was then return false end
    table.insert(n.changes,b)
    if not companion.task(WRITE,"h,i32,b->",b.h,b.key,b.value) or setting(b.h,b.key)~=b.value then return false end
   end
  end
  -- This setter has no readable previous value. Only use it on an actor
  -- created by Connection, never on an existing pedestrian.
  if companion.owns and companion.owns(h) and resolves(KEEP) and canStart() then
   n.motion=companion.task(KEEP,"h,b->",h,true)
  end
  if not canStart() then return false end
  n.started=companion.task(FOLLOW,"h,h,b,b,f32,f32,u64,f32,f32,f32,f32,i32,h->",
   h,me,false,false,-1,.25,0x680,0,0,1.5,2,4,empty)
  if not n.started then return false end
  n.by=diagnosticsClock+.85
  log(j,"native paired walk requested")
  return true
 end
 local function offsetReady(a,why)
  local j=a.j
  if not current(a) or (j.formation and not companion.partner.detach(j,companion,"activity"))
    or not current(a) then return false end
  a.side=companion.reach.side(a.d,a.me,a.h)
  a.link=0;a.gap=0;a.nextMove=0;a.lastStep=nil;a.phase=0
  log(j,"side walk / "..why)
  return true
 end
 local function fallback(a,why)
  leaveNative(a)
  if a.status and following(a.h)~=false then
   if not T.releasing(a.j) then return false end
   a.pendingOffset=why
   return true
  end
  return offsetReady(a,why)
 end
 local function begin(j,k)
  local a={j=j,id=j.id,token=j.token,me=j.me,h=j.h,proxy=j.proxy,kind=k}
  owner=a
  a.d={safe=safe,task=companion.task,pos=pos,resolve=N.resolve,both=true,
   allow=function(me,h)
    if not same(a,me,h) then return false end
    if a.kind=="walk" then return a.valid==true and (not j.formation or a.native~=nil)
     and walkReady(j,me,h) and same(a,me,h) end
    return check(j,if a.job then 4 else 2.6) and same(a,me,h)
   end}
  j.motion=k
  return a
 end
 local function clear(reason)
  companion.prompts.drop()
  local a=owner
  if a and a.native then leaveNative(a) end
  owner=nil
  if not a then return end
  local j=a.j
  if a.job then companion.give.cancel(a.job) end
  j.motion=nil;j.nextWalk=0;j.nextLeisure=j.t+3;j.still=0;j.stuck=nil;j.mark=nil;j.best=nil
  if a.kind=="walk" then
   log(j,"released / "..(reason or "trigger up")..(if a.verified then " / confirmed" else " / no contact"))
  elseif a.job then log(j,"handoff closed / "..(reason or "done")) end
 end
 function T.reset(why)
  clear(why or "outing reset");held=0;armed=false;windup=nil;nextProbe=0
 end
 local function gift(j,dt)
  local a=owner
  if not a or not a.job then return false end
  -- A host prompt can survive the first removal. Its input is already
  -- disarmed, but keep retrying even during the asynchronous handover.
  companion.prompts.drop()
  local result,message=companion.give.tick(a.d,a.job,dt)
  if result=="pending" then return true end
  if result=="given" and same(a,j.me,j.h) then
   local k=if drinks[a.job.item] then "giveDrink" else "gift"
   companion.moment(j,k)
   local c=Core.get(state,j.id)
   if c then Progress.record(c,k,0,gameMinute or state.gameMinute);dirty=true end
   log(j,"confirmed "..k);hint(if k=="giveDrink" then "Drink handed over." else "Item handed over.")
  else feedback(j,"handoff unconfirmed",message) end
  clear();nextProbe=diagnosticsClock+.6
  return true
 end
 local function protect(j)
  if j.ride or j.aboard or j.enter or j.rideTarget or not unarmed(j.me)
   or safe("PED::IS_PED_ON_FOOT","h->b",j.me)~=true
   or safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",j.me)~=false
   or safe("PED::GET_VEHICLE_PED_IS_USING","h,b->h",j.me,false)~=empty then
   claimed=false
   return false
  end
  claimed=j
  for _,key in ipairs(mask) do safe("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,key,false) end
  return true
 end
 -- No lock-on is common while using a drink. The fallback is limited to
 -- the visible outing partner in front of Jason, never a nearest-ped scan.
 local function selected(j)
  local focus,invalid=nativeFocus(j.me,false,true,true)
  if invalid or (focus and focus~=j.h) then return false,"other target" end
  if focus then return true,"focused" end
  local x,y,z=pos(j.me)
  local u,v,w=pos(j.h)
  local fx,fy=safe("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",j.me)
  if not (x and y and z and u and v and w and fx and fy) then return false,"position unavailable" end
  local dx,dy=u-x,v-y
  local r2,len=dx*dx+dy*dy,fx*fx+fy*fy
  return r2>.01 and r2<=4 and math.abs(w-z)<.65 and len>.25 and len<1.3
   and (dx*fx+dy*fy)>.45*math.sqrt(r2*len),"nearby"
 end
 local function offer(j,down)
  local a=owner
  if a and a.kind=="walk" then clear("focus");a=nil end
  if not a and diagnosticsClock<nextProbe then companion.prompts.drop();return false end
  local target,route=selected(j)
  if not target then
   if a or diagnosticsClock>=nextProbe then
    nextProbe=diagnosticsClock+.1
    if unarmed(j.me) and (heldItem(j.me) or 0)>0 then
     feedback(j,"give / "..route.." out of focus",if route=="nearby" then "Face your companion within 2 m." else nil)
    end
   end
   clear();return false
  end
  if not a or diagnosticsClock>=nextProbe then
   nextProbe=diagnosticsClock+.15
   local item=heldItem(j.me)
   if not item or item==0 then
    feedback(j,if item then "give / empty hand" else "give / item read uncertain")
    clear();return false
   end
   if not check(j,2.6) then
    feedback(j,"give / pair not ready","Get close on foot with your weapon put away.")
    clear();return false
   end
   if not a then a=begin(j,"offer") end
   local candidate,why=companion.give.offer(a.d,j.me,j.h)
   if not candidate or candidate.item~=item or (a.offer and (candidate.item~=a.offer.item or candidate.object~=a.offer.object)) then
    feedback(j,"give / "..(why or "item changed"),why)
    clear();return false
   end
   if not a.offer then log(j,"give prompt / "..route) end
   a.offer=candidate
  end
  if not companion.prompts.show(j.h,if drinks[a.offer.item] then "Give drink" else "Give item",true) then
   clear();return false
  end
  if down and not claimed and not protect(j) then clear();return false end
  if companion.prompts.hit(true) then
   companion.prompts.drop()
   if not selected(j) or not companion.give.valid(a.d,a.offer)
    or (j.formation and not companion.partner.detach(j,companion,"activity")) or not selected(j) then
    feedback(j,"give / selection changed","Offer changed. Focus again.")
    clear();return true
   end
   local why
   a.job,why=companion.give.start(a.d,a.offer)
   if not a.job then feedback(j,"give / start failed",why);clear();nextProbe=diagnosticsClock+.65;return true end
   j.motion="gift";log(j,"handoff requested")
  end
  return true
 end
 local function speedOK(speed)
  return type(speed)=="number" and speed>=0 and speed<=2.4
 end
 local function observe(a,dt,linked)
  local j,me,h=a.j,a.me,a.h
  if not linked then
   a.link=0;a.gap+=dt
   return true
  end
  local x,y=pos(me)
  local u,v=pos(h)
  if not (x and y and u and v) then return false end
  if a.link==0 or (x-a.x)^2+(y-a.y)^2>1 or (u-a.u)^2+(v-a.v)^2>1 then
   a.link=0;a.sx=x;a.sy=y;a.su=u;a.sv=v
  end
  a.x=x;a.y=y;a.u=u;a.v=v
  a.link+=dt;a.gap=0
  if a.link>=.65 and not a.verified and (x-a.sx)^2+(y-a.sy)^2>=.16
   and (u-a.su)^2+(v-a.sv)^2>=.16 and (x-a.sx)*(u-a.su)+(y-a.sy)*(v-a.sv)>0 then
   if not a.d.allow(me,h) then return false end
   a.verified=true
   hint("Holding hands. Release R2 / RT to let go.")
   log(j,if a.native then "native walking contact confirmed" else "side walking contact confirmed")
   if not j.walkRemembered then
    j.walkRemembered=true;companion.moment(j,"walkHands")
    local c=Core.get(state,j.id)
    if c then Progress.record(c,"walkHands",0,gameMinute or state.gameMinute);dirty=true end
   end
  end
  return true
 end
 local function walk(j,dt)
  local a=owner
  if a and a.kind~="walk" then clear();return false end
  local me,h=j.me,j.h
  if not a then
   if not armed then return false end
   if not unarmed(me) then armed=false;return false end
   if distance(me,h)>5 then
    armed=false;feedback(j,"walk / too far","Move within 5 m and hold R2 / RT again.");return false
   end
   if windup and (windup.j~=j or windup.token~=j.token or windup.proxy~=j.proxy or windup.h~=h
    or windup.me~=me or windup.id~=j.id) then armed=false;return false end
   windup=windup or {j=j,token=j.token,proxy=j.proxy,h=h,me=me,id=j.id}
  end
  if not claimed and not protect(j) then armed=false;return false end
  held+=dt
  if not a then
   if held<.22 then return true end
   armed=false
   local c=Core.get(state,j.id)
   if not c or c.archived or not c.matched or not check(j,5) then
    feedback(j,"walk / pair not ready","Stand together on foot, then hold R2 / RT.");return true
   end
   if not speedOK(safe("ENTITY::GET_ENTITY_SPEED","h->f32",me)) then
    feedback(j,"walk / too fast","Slow to a walk and hold R2 / RT again.");return true
   end
   if Core.score(c)<55 then feedback(j,"walk / locked","Hold hands unlocks at 55 points.");return true end
   if j.handDeclined or (j.date and j.date.declined.hands) then
    feedback(j,"walk / declined","They declined this time.");return true
   end
   if not freeHands(me) or not freeHands(h) then
    feedback(j,"walk / hands busy","Both of you need empty hands.");return true
   end
   local hasStatus=resolves(STATUS)
   if hasStatus and following(h)~=false then
    feedback(j,"walk / follow busy","Wait for your companion to stop, then try again.");return true
   end
   j.walkRelease=nil
   if not j.walkAgreed then
    local odds=math.clamp(.72+(Core.score(c)-55)*.008+(c.personality=="outgoing" and .06 or 0),.55,.96)
    if not state._trial and dateEnv.random()>=odds then
     j.handDeclined=true
     if j.date then j.date.declined.hands=true end
     companion.moment(j,"declined");feedback(j,"offer declined","They declined this time.");return true
    end
    j.walkAgreed=true
   end
   -- If the companion is trailing, walk them into reach immediately.
   -- Starting the paired task from several metres away can leave both
   -- walkers in ordinary follow until the player gives up on the trigger.
   local alongside=distance(me,h)<=1.55
   local tryNative=alongside and presetReady(j)
   if tryNative and not j.formation and companion.formationAvailable then
    companion.partner.walk(j,companion,distance(me,h),false,true)
    if j.formation and j.formation.pending then
     windup.join=j.formation;windup.by=diagnosticsClock+1.9
     return true
    end
   end
   if not authority(j,me,h) then return false end
   a=begin(j,"walk");a.gap=0;a.link=0;a.status=hasStatus
   if not tryNative or not startNative(a) then
    if not fallback(a,if not alongside then "approach" elseif tryNative then "preset unavailable" else "native unavailable") then
     clear("approach unavailable");return false
    end
   end
  end
  if not a.told then
   a.told=true;hint("Keep holding R2 / RT and walk slowly side by side.")
  end
  local speed=safe("ENTITY::GET_ENTITY_SPEED","h->f32",me)
  a.valid=same(a,me,h) and speedOK(speed) and distance(me,h)<=5 and dateEnv.same(j)
   and companion.inSight(me,h)
  local c=Core.get(state,j.id)
  if not a.valid or not c or c.archived or not c.matched or Core.score(c)<55 or j.handDeclined
   or (j.date and j.date.declined.hands) or not j.walkAgreed then
   local reason=if not speedOK(speed) then "speed" elseif distance(me,h)>5 then "distance"
    elseif not companion.inSight(me,h) then "sight" else "pair changed"
   clear(reason);return false
  end
  if a.native then
   local n=a.native
   if j.formation~=n.group or not walkReady(j,me,h) or not freeStory(me,h) then
    clear("movement or ownership changed");return false
   end
   if setting(me,927)~=true or setting(h,745)~=true or setting(me,836)~=false then
    clear("partner flags changed");return false
   end
   local active=following(h)
   if active==nil then clear("task read failed");return false end
   if active then
    n.seen=true
    local side=companion.reach.contact(a.d,me,h)
    if side and side~=a.side then a.side=side;a.link=0 end
    if not observe(a,dt,side~=nil) then clear();return false end
    -- Allow the stock motion to settle. Stop waiting sooner when the game
    -- sent the guest back into a distant following position.
    if a.gap<(if distance(me,h)>1.55 then .65 else 1.35) then return true end
   elseif not n.seen and diagnosticsClock<n.by then return true end
   if not fallback(a,if active then "no native contact" else "gait unavailable") then clear("fallback unavailable");return false end
   -- Let the native unwind before the first IK or offset write.
   return true
  end
  if a.status and following(h)~=false then
   if a.pendingOffset and T.releasing(j) and walkReady(j,me,h) then return true end
   clear("other follow task");return false
  end
  j.walkRelease=nil
  if a.pendingOffset then
   if not walkReady(j,me,h) or not offsetReady(a,a.pendingOffset) then clear();return false end
   a.pendingOffset=nil
  end
  if j.formation then clear();return false end
  -- A little forward and vertical motion, phase driven by actual travel.
  local x,y=pos(me)
  if not x or not y then clear();return false end
  if a.lastStep then
   local travel=math.sqrt((x-a.lastStep)^2+(y-a.lastY)^2)
   if travel<.55 and speed>.1 then a.phase=(a.phase+travel*4.4)%(math.pi*2) end
  end
  a.lastStep=x;a.lastY=y
  local stateIK=companion.reach.frame(a.d,me,h,a.side,a.phase)
  if stateIK=="failed" or (stateIK=="apart" and not a.d.allow(me,h)) or not observe(a,dt,stateIK=="linked") then
   clear("arm target / "..stateIK);return false
  end
  if a.gap>=6 then
   feedback(j,"reach not confirmed","Stand side by side on level ground and try again.")
   clear("out of reach");return false
  end
  local moving=speed>.10
  local restart=moving and a.stopped
  a.stopped=not moving
  if (restart or diagnosticsClock>=a.nextMove) and (moving or stateIK=="apart") then
   local catching=distance(me,h)>1.4
   a.nextMove=diagnosticsClock+(if catching then 1.2 else 2.1)
   if not a.d.allow(me,h) or
    not companion.task("TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY","h,h,v3,f32,i32,f32,b,b,b,b,b->",
     h,me,a.side*.84,.07,0,math.clamp(speed+(if catching then .60 else .18),1.12,2.55),
     if catching then 1450 else 2350,.16,false,false,false,false,false) then
    clear("offset rejected");return false
   end
  end
  return true
 end
 function T.tick(me,dt,blocked)
  repairFlags()
  local j=activity
  if not j or j.me~=me or j.ended then claimed=false;T.reset();return false end
  local down=trigger()
  if not down or claimed~=j then claimed=false end
  -- A voice or gesture may suspend the interaction mid-press. Retain only
  -- that existing unarmed claim. Never transfer it to another outing.
  if claimed and not protect(j) then T.reset("weapon or vehicle");return false end
  -- Group membership can arrive on a later simulation tick. Preserve this
  -- exact press while the normal hangout checks finish. No pose writes yet.
  if windup and windup.join then
   local q=windup
   if blocked or not down or focusHeld() or not claimed or j~=q.j or j.h~=q.h or j.id~=q.id or j.me~=q.me
     or j.token~=q.token or j.proxy~=q.proxy or j.formation~=q.join or j.controlLost
     or diagnosticsClock>=q.by or not upright(q.h) or not freeHands(me) or not freeHands(q.h)
     or not dateEnv.same(j) or not companion.inSight(me,q.h) or Arrival.danger(me,q.h,false) then
    T.reset();return false
   end
   if q.join.pending then return true end
   if not q.join.confirmed then T.reset();return false end
   q.join=nil;armed=true
  end
  if blocked or not eligible(j,me) or (owner and not same(owner,me,j.h)) then
   T.reset(if blocked then "menu or activity" else "pair / "..tostring(j.phase));return false
  end
  if owner and owner.job then
   if down and not claimed then protect(j) end
   return gift(j,dt)
  end
  if not down then armed=true;held=0;windup=nil end
  if focusHeld() then
   if down then armed=false end
   return offer(j,down)
  end
  if owner and owner.kind=="offer" then clear() else companion.prompts.drop() end
  if down then return walk(j,dt) end
  clear();return false
 end
 return T
end)()

local function activityView()
 local j=activity
 local c=j and Core.get(state,j.id)
 if not c then return false end
 local checking=companion.partner.checking(j)==true
 local hand=companion.handView(j)
 local view=companion.handDate(j)
 return {id=j.id,name=c.name,kind=j.kind,date=view,checking=checking,
   handState=hand.handState,handHint=hand.handHint,canHold=hand.canHold,
   token=j.token,companion=companion.partner.label(j),canWait=not checking and companion.canWait(j),waiting=j.waiting==true,progress=math.floor(j.seconds),relaxed=if checking or (pendingInvite and pendingInvite.handJob==j) or (j.date and j.date.work) then nil else Outing.canToggle(j,c.id),leisure=j.leisure,phase=j.phase or "waiting",awarded=j.awarded==true}
end
-- Developer mode gets a separate roster. It never enters stateByPlayer,
-- the hot-reload packet, the native phone, or Perpetuity's memory outbox.
companion.trial=(function()
 local T={}
 local function yes() return 0 end
 local function unlock(c)
  c.friendship=100;c.trust=100;c.attraction=100;c.dates=1;c.rewardCarry=nil
  c.matched=true;c.greeted=true;c.attempted=true
  companion.bonds.reveal(c);companion.bonds.reveal(c)
 end
 -- Use the stock contact shape, in a session-specific range of exactly
 -- representable integers. Never reuse an id held by a real or trial actor.
 function T.identify(s,c)
  local id=c.id
  c.preferenceId=id
  local root=stateByPlayer[currentPlayer]
  repeat
   s._trialNext+=1
   c.id=string.format("contact-%.0f",s._trialNext)
  until not s.profiles[c.id] and not root.profiles[c.id]
  s.profiles[id]=nil;s.profiles[c.id]=c
  local i=table.find(s.deck,id)
  if i then s.deck[i]=c.id end
 end
 function T.offer(s,c,fit,random,key,streetOffer,opening)
  if not s._trial then return Core.offer(s,c,fit,random,key,streetOffer,opening) end
  local ok,msg=Core.offer(s,c,fit,yes,key,streetOffer,opening)
  if ok then unlock(c) end
  return ok,msg
 end
 function T.dateRoll()
  return if state._trial then yes else math.random
 end
 local function world(real)
  local t=Core.new()
  t._trial=token()
  t.removalRevision=t._trial
  -- Keep seed * 19 exact in dialogue variations and the ID under 24 bytes.
  local serial=tonumber(t._trial:sub(9,16),16)%10000
  local salt=tonumber(t._trial:sub(-8),16)%100000
  t._trialNext=8000000000000+(serial%1000)*1000000000+salt*10000
  t.next=real.next;t.clock=real.clock;t.gameMinute=real.gameMinute
  t.focusPeak=real.focusPeak
  if real.styles then t.styles=table.clone(real.styles) end
  if real.garments then t.garments=table.clone(real.garments) end
  Core.packScope(t,currentPlayer,t._trial)
  -- No mutable references, real threads, resident keys or pending invitations.
  local function add(id)
   local source=Core.get(real,id)
   if not source or source.archived or source.story or source.mission or source.missionEntity
    or source.persistent or not source.model or Names.fixed(source.model) then return false end
   local c={id=id,messages={},lastText=-1000,lastInvite=-1000,matched=true}
   for _,k in ipairs({"name","nameSource","source","model","outfit","person","portrait",
    "appearance","personality","activity","style","favorite","disliked","learnedLike","learnedPrivate","opening"}) do
    local value=source[k]
    if type(value)=="string" or type(value)=="number" then c[k]=value end
   end
   if not Arrival.canProxy(c) then return false end
   T.identify(t,c);unlock(c);table.insert(t.contacts,c.id)
   return true
  end
  for _,id in ipairs(real.contacts) do add(id) end
  local added=0
  for i=#real.deck,1,-1 do
   local c=Core.get(real,real.deck[i])
   if c and not c.matched and not c.attempted and c.source=="app" and add(c.id) then
    added+=1
    if added==3 then break end
   end
  end
  return t
 end
 function T.set(enabled,version)
  if type(enabled)~="boolean" or version~=companion.bonds.version(state,currentPlayer)
   or enabled==(state._trial~=nil) then return "Refresh Settings before switching modes." end
  if activity or releaseRide or companion.cleanupJob or dateEnv.busy() or group or selfie.opened then
   return "Finish your interaction and wait for your companion to leave first."
  end
  local base=stateByPlayer[currentPlayer]
  if not base or base._trial or (enabled and state~=base) then return "Reload Connection before testing." end
  local nextWorld=base
  if enabled then
   if storeBlocked or not Rendezvous.jason(currentPlayer) or not gameMinute then
    return "Testing needs Jason, free roam and a working save."
   end
   if companion.booking or arrivals.job or arrivals.bound or companion.projection or meetJob then
    return "Finish or cancel your meetup first."
   end
   save()
   if dirty or Store.warning then return "Save your current progress before testing." end
   nextWorld=world(base)
  end
  -- No live actor is transferred between modes. Reacquire each partner using
  -- the normal ownership and safety checks or a fresh tracked meetup.
  Arrival.cancel(arrivals);companion.unproject();companion.booking=nil
  companion.arriving=nil;meetJob=nil
  Beacon.clear(beacon);hidePrompt();closeGroup();resetStreet();Portrait.cancel(portraits)
  Voice.cancel(voice);SpeechScore.clear(speechScore);speechTarget=nil;speechUntil=0
  handles={};live={};candidate=nil;greet=Greet.new();discovery=Discovery.new()
  openContact=nil;openUntil=0;nextMessages=0;nextSync=0;nextPoll=0;nextStyle=0
  state=nextWorld;dirty=false
  if not enabled then return "Testing off. Original contacts restored." end
  if #state.contacts==0 then return "Testing on. Walk past civilians, then like a profile in Discover." end
  return "Testing on. Choose a chat and open Plans. Changes are temporary."
 end
 -- Use the same sidewalk checks as the entrance picker without changing the
 -- player's saved entrance. Fall back to normal venues if the spot is unsafe.
 function T.point(me)
  local temp={}
  if not Rendezvous.home(temp,currentPlayer,me,"set",safe,pos) then return nil end
  local p=temp.meetHome
  p.mode="meet";p.place="the sidewalk by you"
  return p
 end
 function T.now(c,text)
  local m=c.meeting
  if not m or not m.x or not m.y or not m.z or not gameMinute then return text end
  m.at=gameMinute
  local line=if m.date then "It's a date. " elseif c.plan=="drive" then "Pick me up now. " else "I'm in. "
  line..=if m.place=="the sidewalk by you" then "Meet me on the sidewalk now." else "Meet me now by "..m.place.."."
  local last=c.messages[#c.messages]
  if last and last.who=="them" and last.text==text then last.text=line end
  return line
 end
 function T.incoming(id,text)
  if state._trial then return true,true end
  return pcall(Phone.incoming,phoneLink,id,text)
 end
 return T
end)()
-- Only the bridge can attest the completed path. Never infer a scene from
-- a date, a positive invitation, a button label or the poll's end state.
function companion.completedSteps(q,e)
 if type(e.trace)~="string" or #e.trace>190 or type(e.actions)~="string" or #e.actions>100 then return end
 local index,surface,path=e.trace:match("^([01])|([a-z]+)|([a-z0-9_,]+)$")
 if not index or not ({none=true,bed=true,bench=true,chair=true})[surface] then return end
 local scenes=string.split(path,",")
 local actions=string.split(e.actions,",")
 if #scenes>5 or #scenes~=#actions then return end
 local steps={}
 if q.special then
  local stock={
   ["pref:cling"]={"ostim2pstandingcuddlefrombehindmf","cling"},
   ["pref:guide"]={"ostim2pstandingholdingchinkissmf","guide"},
   ["pref:feet"]={"ostim2pmissionarykissfootmf","feet"},
   ["pref:lead"]={"ostim2pcowgirlholdinghipmf","lead"},
   ["pref:embrace"]={"ostim2pstandingkissembracemf","embrace"}}
  local match=stock[q.packet.animation]
  if not match or #scenes~=1 or scenes[1]~=match[1] or actions[1]~=match[2] or surface~="none" then return end
 elseif q.packet.animation~=nil then return end
 for i,scene in ipairs(scenes) do
  if not q.special and (#scene~=27 or not scene:match("^cn_[a-f0-9]+$")) then return end
  table.insert(steps,{action=actions[i],scene=scene,slot=tonumber(index),surface=surface})
 end
 return steps
end
function companion.rememberPrivate(q,e)
 if e.ok~=true or not q.active or q.dateTask or q.handJob or q.packet.agreed~=true or q.packet.key~=e.key or e.state~="ended"
  or not q.place or not q.minute or storeBlocked or not state or state~=q.world or currentPlayer~=q.owner
  or not Rendezvous.jason(currentPlayer) or (not state._trial and stateByPlayer[currentPlayer]~=state)
  or state._trial~=q.trial or q.me~=player() or handles[q.h]~=q.id or q.h~=liveFor(q.id,q.me) then return end
 local c=Core.get(state,q.id)
 if not c or c~=q.person or not c.matched or c.archived then return end
 local j=q.trialJob
 if j then
  if j~=activity or j.ended or j.controlLost or j.token~=q.session or j.proxy~=q.proxy
   or j.h~=q.h or j.me~=q.me or j.id~=q.id or j.date~=q.dateContext then return end
 elseif activity then return end
 local steps=companion.completedSteps(q,e)
 if not steps then return end
 local staged=table.clone(c)
 local accepted,points=companion.bonds.encounter(staged,{key=e.key,player=currentPlayer,partner=c.id,name=c.name,
  date=q.dateContext~=nil and q.dateContext~=false,place=q.place,minute=q.minute,steps=steps,completed=true})
 if not accepted then return end
 local memory=table.clone(c.memory or {})
 if memory.recent then memory.recent=table.clone(memory.recent) end
 staged.memory=memory
 if c.customTitles then staged.customTitles=table.clone(c.customTitles) end
 local last=staged.encounters[#staged.encounters]
 local grade=({positive=2,negative=-1,mixed=0,neutral=0})[last.mood] or 0
 -- Keep the details inside this contact's own save. Do not broadcast private
 -- action names, places or participant IDs through the shared memory outbox.
 if not Memory.record(nil,staged,nil,"Private time",points,e.key,grade) then return end
 Progress.record(staged,"Private time",grade,q.minute)
 if not state._trial then
  local world=table.clone(state);world.profiles=table.clone(state.profiles);world.profiles[c.id]=staged
  local nextSave=table.clone(stateByPlayer);nextSave[currentPlayer]=world
  local packet=Store.pack(nextSave)
  if not packet then return false end
  local ok,written=pcall(vise.storage.set,"connection_v1",packet)
  if not ok or not written then return false end
 end
 -- Preserve references held by the active outing and the identity resolver.
 table.clear(c)
 for k,v in pairs(staged) do c[k]=v end
 nextSync=0
 return true
end
-- The phone gets a session token only for its own eligible outing companion.
-- Re-read the actor and the safety gates on dispatch and again at phone close.
function companion.testInvitation(c,h,j)
 if (not state._trial and (not Rendezvous.jason(currentPlayer) or state~=stateByPlayer[currentPlayer]))
   or not j or j~=activity or j.ended or j.meetingOnly or not j.token or j.controlLost
   or not c or j.id~=c.id or j.h~=h or (not j.date and j.kind~="hangout") then
  return nil,"Meet this contact on a date or hangout."
 end
 if releaseRide or companion.cleanupJob or dateEnv.busy() or (j.date and j.date.work) then
  return nil,"Finish the current activity first."
 end
 if not companion.handSafe(j) or not dateEnv.ready(j) then return nil,"Stop together on foot with both hands free." end
 if not dateEnv.pair(j) then return nil,"Stand within 2.5 m on level ground with a compatible partner." end
 return j.token
end
function companion.askPrivate(args,special)
 local function reject(why)
  status=why
  vise.log("[Connection] private blocked / "..why)
 end
 local me=player()
 local c=Core.get(state,args[1])
 local h=c and liveFor(c.id,me)
 local j=activity
 local trialJob
 if args[2]~=nil or j then
  local session,why=companion.testInvitation(c,h,j)
  if not session or session~=args[2] then return reject(why or "That outing changed.") end
  trialJob=j
 end
 if not c or not h or pendingInvite or releaseRide or companion.cleanupJob then
  return reject("Meet in person after completing a date.")
 end
 local alias,label
 if special then
  alias,label=companion.bonds.unlocked(c)
  local pair={me=me,h=h,phase="together"}
  if not alias or (j and not trialJob) or not dateEnv.pairReady(pair) or not dateEnv.pair(pair) then
   return reject("Discover the preference, reach 100 and stand together on level ground.")
  end
 end
 Selfie.cancel(selfie)
 local accepted,msg=Core.invite(state,c.id,companion.trial.dateRoll(),label,gameMinute)
 dirty=true
 if not accepted then return reject(msg) end
 status=msg
 pendingInvite={id=c.id,h=h,me=me,by=diagnosticsClock+20,next=0,
  trialJob=trialJob,session=args[2],person=c,proxy=trialJob and trialJob.proxy,world=state,
  owner=currentPlayer,trial=state._trial,dateContext=trialJob and trialJob.date,
  packet={key=token(),player=hexHandle(me),partner=hexHandle(h),agreed=true,animation=alias}}
 if alias then pendingInvite.special={me=me,h=h,phase="together"} end
 vise.log("[Connection] private accepted / "..(if trialJob then (if state._trial then "test outing" else "outing") else "nearby").." / waiting for phone close")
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
 return {homeSupported=Rendezvous.jason(currentPlayer) and not storeBlocked,homeSaved=Rendezvous.jason(currentPlayer) and state.meetHome~=nil,developer=state._trial~=nil,contactVersion=companion.bonds.version(state,currentPlayer),contacts=contacts,deck=deck(),status=Store.warning or status,saveWarning=Store.warning,style=if type(style)=="table" then style.fallback else style,outfit=style,backend=backend,activity=activityView()}
end
function companion.removeContact(fn,args)
 local single=fn=="connection.deleteContact"
 if storeBlocked or (single and type(args[1])~="string") then
  status="Contact list unavailable.";return snapshot()
 end
 local savedBytes
 local rows,note,count=companion.bonds.remove(stateByPlayer,state,currentPlayer,if single then args[1] else false,
  args[if single then 2 else 1],function(id)
   return (activity and activity.id==id) or (releaseRide and releaseRide.id==id) or
    (companion.cleanupJob and companion.cleanupJob.id==id) or
    (pendingDance and pendingDance.id==id) or (dance.job and dance.job.id==id) or
    (pendingInvite and pendingInvite.id==id) or selfie.id==id
  end,function(world)
   local packet=Store.pack(world)
   if packet then savedBytes=packet.bytes end
   return packet
  end,vise.storage.set)
 status=note
 if rows then
  dirty=false
  Store.report(if savedBytes and savedBytes>=58500 then "Save nearly full. New discovery paused. Review your contacts." else nil)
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
 if fn=="connection.outfit" then return style end
 if fn=="connection.developer" then
  local prior=state
  if not inPerson then status=companion.trial.set(args[1],args[2]) end
  if state~=prior then companion.tryWardrobe(player()) end
  return snapshot()
 end
 if state._trial and (fn=="connection.deleteContact" or fn=="connection.deleteAll" or fn=="connection.home") then
  status="Leave developer mode to edit saved settings."
  local result=snapshot();result.removedCount=0;return result
 end
 if fn=="connection.state" then
  local result=snapshot()
  if diagnosticsClock<openUntil and openContact then result.openContact=openContact end
  openContact=nil;openUntil=0
  return result
 end
 if fn=="connection.deleteContact" or fn=="connection.deleteAll" then return companion.removeContact(fn,args) end
 if fn=="connection.style" or fn=="connection.garment" then
  local me=player()
  local ok=false
  if not storeBlocked and not inPerson and me==companion.closet.me and state==companion.closet.world
    and type(style)=="table" and styleKey==look(me) and args[2]==style.revision then
   if fn=="connection.garment" then
    ok=Appearance.tag(state,style,args[1],args[3])
   elseif style.known==0 then
    ok=Appearance.set(state,styleKey,args[1])
   end
  end
  if ok then dirty=true;companion.readStyle() end
  status=if ok then (if state._trial then "Test style updated." else "Style updated.") else "Refresh your outfit and try again."
  return snapshot()
 end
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
  Core.pinNotice(c,line);dirty=true;status="Meeting point saved. Open Plans for directions."
  return snapshot()
 end
 if fn=="connection.profile" then
  local c=Core.get(state,args[1]);if not c then return false end

  if c.archived then return false end
  local result=present(c)
  companion.bonds.describe(c,result)
  if c.matched and c.encounters then
   result.shared={}
   for i=#c.encounters,1,-1 do
    local e=c.encounters[i]
    if e.partner==c.id and e.player==currentPlayer then
     local steps={}
     for _,step in ipairs(e.steps) do table.insert(steps,{action=step.action,scene=step.scene}) end
     table.insert(result.shared,{date=e.date,place=e.place,minute=e.minute,mood=e.mood,
      delta=e.delta,appeal=e.appeal,steps=steps,surface=e.steps[1].surface})
    end
   end
  end
  result.favoriteActivity=result.activity;result.activity=activityView()
  -- One validated actor snapshot per profile read. Never reuse it for another request.
  local me=player()
  local h=boundActor(c,me)
  if companion.wants(c) and not companion.represents(c,h) then h=nil end
  local dist=if h then distance(me,h) else math.huge
  result.nearby=dist<5
  if activity and activity.id==c.id then
   result.outingInvites=not state._trial and (activity.date~=nil or activity.kind=="hangout") and result.canInvite or false
   result.testInviteToken,result.testInviteHint=companion.testInvitation(c,h,activity)
  end
  result.danceActive=dance.job~=nil or pendingDance~=nil
  local view=Core.textView(state,c,gameMinute,true)
  for k,v in pairs(view) do result[k]=v end
  if result.canInvite and view.secondsUntilText==0 then result.privateBlock=Core.privateBlock(state,c,gameMinute,view) end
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
  result.waitingAtVenue=false
  if c.meeting and c.plan and result.meeting and not result.meeting.expired then
   local j,b=arrivals.bound,companion.booking
   if not alarm and h and h==companion.arriving and j and j.waitingHere==true
    and j.c==c and j.m==c.meeting and j.me==me and j.at==c.meeting.at
    and b and b.world==state and b.c==c and b.m==c.meeting
    and companion.represents(c,h) and companion.approved(c,me,h) then
    result.waitingAtVenue=true
   end
   if alarm then result.arrivalHint=alarm
   elseif companion.wants(c) then
    if not companion.booking or companion.booking.c~=c then result.arrivalHint="Finish your other meetup first."
    elseif result.waitingAtVenue then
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
 if activity and activity.date and activity.date.work and table.find({"connection.dance","connection.invite","connection.special","connection.selfie","connection.regroup"},fn) then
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
  status=if pendingInvite.handJob then "Let go first." else "A private invitation is in progress.";return snapshot()
 end
 if (pendingDance or dance.job) and table.find({"connection.dance","connection.invite","connection.selfie","connection.activity"},fn) then
  status="Finish the dance invitation first.";return snapshot()
 end
 if fn=="connection.companion" and (args[3]=="hold" or args[3]=="release") then
  companion.handCommand(args);return snapshot()
 end
 if pendingInvite and pendingInvite.owner and (fn=="connection.date" or fn=="connection.companion" or fn=="connection.regroup") then
  status="Finish the private invitation first.";return snapshot()
 end
 if pendingInvite and pendingInvite.handJob and (fn=="connection.date" or fn=="connection.companion" or fn=="connection.regroup") then
  status="Let go first.";return snapshot()
 end
 if (fn=="connection.date" or fn=="connection.companion" or fn=="connection.regroup")
  and activity and companion.partner.checking(activity) then
  status="Checking companion. Stay nearby.";return snapshot()
 end
 if fn=="connection.date" then
  local c=Core.get(state,args[1])
  status=dateEnv.dates.select(activity,c,args[1],args[2],args[3],dateEnv)
  return snapshot()
 end
 if fn=="connection.swipe" then local c=Core.get(state,args[1]);if c and c.source=="app" and not c.attempted then if args[2]==true then local _,msg=companion.trial.offer(state,c,style,math.random,look(player()),false,companion.introduction(c,player()));status=msg else c.attempted=true;status="Profile skipped." end;dirty=true end end
 if fn=="connection.route" then
  local c=Core.get(state,args[1])
  local m=c and c.meeting
  if args[2]~=nil and (type(args[2])~="number" or not m or m.at~=args[2] or c.plan~=m.kind) then
   status="Plans changed. Check the latest message.";return snapshot()
  end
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
  if inPerson then ok,msg=Core.ask(state,args[1],companion.trial.dateRoll(),true)
  else ok,msg=Core.phoneAsk(state,Core.get(state,args[1]),companion.trial.dateRoll(),gameMinute) end
  status=msg;if ok or inPerson then dirty=true end
 end
 if fn=="connection.cancelPlan" then
  local c=Core.get(state,args[1])
  local token,session=args[2],args[3]
  local running=c and activity and activity.id==c.id;local isDate=running and activity.date~=nil
  if session~=nil then
   -- A delayed End click cannot cancel a newer plan or another outing with the same contact.
   if token~=false or type(session)~="string" or session=="" or not running or activity.token~=session then
    status="Outing changed. Reopen Plans.";return snapshot()
   end
  elseif token~=nil and (running or not ((token=="pending" and c and not c.plan and Core.planPending(c)) or
    (type(token)=="number" and c and c.meeting and token==c.meeting.at))) then
   status="Plans changed. Check the latest message.";return snapshot()
  end
  local datePlan=c and c.dateAccepted and c.plan
  local ok,msg
  if not running or (c.plan==activity.kind and not c.meeting) then ok,msg=Core.cancelPlan(c) end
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
   if ok then
    if args[3]=="wait" then companion.moment(activity,"wait") end
    activity.token=token()
    if activity.spaceGuard then activity.spaceGuard.token=activity.token end
   end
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
      if activity.date or kind=="hangout" then
       dateEnv.social={};dateEnv.nextCheck=diagnosticsClock+15;pcall(vise.events.emit,"connection.ostim.status",{})
      end
      c.meeting=nil;meetJob=nil
      companion.moment(activity,"meetup")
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
 if fn=="connection.invite" then companion.askPrivate(args,special) end
 if fn=="connection.backend" then vise.events.emit("connection.ostim.status",{});status="Checking OStimGTA..." end
 return snapshot()
end
local function dispatch(fn,args,inPerson)
 local c=Core.get(state,args[1]);local last=c and c.messages[#c.messages]
 local result=handle(fn,args,inPerson)
 if not inPerson and c and fn~="connection.invite" and fn~="connection.special" and fn~="connection.profile" then forward(c,last) end
 return result
end
do
 local ok,data,err=pcall(vise.storage.get,"connection_v1")
 local prior
 if vise.hot then
  local taken,hot=pcall(vise.hot.take)
  if taken and type(hot)=="table" and hot.schema=="street2" then prior=hot.packet end
  pcall(vise.hot.keep,function()
   if storeBlocked then return nil end
   if not state then
    if prior then return {schema="street2",packet=prior} end
    return nil
   end
   local packet=Store.pack(stateByPlayer)
   if packet then return {schema="street2",packet=packet} end
   return nil
  end)
 end
 -- Read the storage and reload handles during initialization, then decode
 -- on a running tick. Never expose a partial world to the phone or save it.
 if not ok or (data==nil and err~=nil and err~="not_found") then
  storeBlocked=true;vise.log("[Connection] save protected, storage unavailable "..tostring(err or data))
 elseif data~=nil or prior then
  function Store.restore()
   local function pause() if vise.wait then vise.wait(0) end end
   local world,changed={},false
   if data~=nil then
    local loaded,why=Store.unpack(data,pause)
    if not loaded then
     storeBlocked=true;vise.log("[Connection] save protected, read failed "..tostring(why))
     Store.report("Save unavailable. Progress is protected. Check the log before playing.")
     return
    end
    world=loaded
    if data.format and data.bytes>=58500 then
     Store.report("Save nearly full. New discovery paused. Review your contacts.")
    end
    changed=not Store.supports(data.format) or (data.format=="Connection/2" and data.bytes>=55000)
   end
   if prior then
    pause()
    local old=Store.unpack(prior,pause)
    if old then world=old;changed=true end
   end
   pause()
   local resumed=Rendezvous.resume(world)
   stateByPlayer=world;dirty=changed or resumed==true
   data=nil;prior=nil
   vise.log("[Connection] relationships restored. Phone requests enabled.")
  end
 end
end
if storeBlocked then Store.report("Save unavailable. Progress is protected. Check the log before playing.") end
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
 if not q or not q.sent or q.packet.key~=e.key then return end
 if q.handJob then companion.handResult(q,e);return end
 q.providerReplied=true
 backend=e.message;status=e.message
 if not q.dateTask and q.lastState~=e.state then
  q.lastState=e.state
  vise.log("[Connection] private provider / "..tostring(e.state)..(if e.state=="failed" then " / "..e.message:sub(1,120) else ""))
 end
 if e.state=="active" then
  if e.ok~=false and not q.active and q.owner and q.world==state and q.owner==currentPlayer and q.me==player() then
   q.minute=gameMinute or state.gameMinute
   q.place=Rendezvous.memoryPlace(state,currentPlayer,q.me,pos)
  end
  q.active=true;q.startedAt=q.startedAt or diagnosticsClock
 elseif e.state=="failed" or e.state=="ended" or e.state=="cancelled" then
  pendingInvite=nil
  if q.dateTask then
   local ended=q.active and e.state=="ended" and activity and q.h==activity.h and q.me==activity.me
   dateEnv.finish(q.dateTask,ended,e.message)
  else
   local ok,committed=pcall(companion.rememberPrivate,q,e)
   if not ok or committed==false then
    notify("Scene ended. Memory could not be saved. No points applied.")
   else
    if committed then vise.log("[Connection] encounter memory committed") end
    notify(e.message)
   end
  end
 end
end)
function gestures.check(key) return vise.events.emit("connection.ostim.posecheck",{key=key}) end
vise.events.on("connection.ostim.posecheck.result",function(e)
 Gestures.onCheck(gestures,e)
 if type(e)=="table" and selfie.id and poseKey and e.key==poseKey then Selfie.onCheck(selfie,e.allowed==true) end
end)
local function stepInvite(me,blocked,phone)
 local q=pendingInvite;if not q then return false end
 if q.handJob then return companion.stepHand(q,me,blocked,phone) end
 local function stopPrivate(why)
  cancelInvite()
  vise.log("[Connection] private cancelled / "..why)
  notify(why)
  return false
 end
 local trialJob=q.trialJob
 if trialJob then
  local j=trialJob
  if state._trial~=q.trial or currentPlayer~=q.owner or state~=q.world or activity~=j or j.ended or j.controlLost or j.date~=q.dateContext or j.token~=q.session
    or j.proxy~=q.proxy or j.me~=me or j.me~=q.me or j.h~=q.h or j.id~=q.id
    or Core.get(state,q.id)~=q.person or handles[q.h]~=q.id or (j.date and j.date.work) then
   return stopPrivate("Your outing changed.")
  end
  if not q.active and not q.sent and not phone and
    (not companion.handSafe(j) or not dateEnv.ready(j) or not dateEnv.pair(j)) then
   return stopPrivate("Stop close together on level ground.")
  end
 end
 if q.special and not q.active and (not phone or q.sent) then
  local c=Core.get(state,q.id)
  if blocked or (activity and not trialJob) or not c or q.packet.animation~=companion.bonds.unlocked(c)
    or (c.dates or 0)<1 or not dateEnv.pairReady(q.special) or not dateEnv.pair(q.special) then
   return stopPrivate("The requested pairing is unavailable.")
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
  if q.dateTask then cancelInvite();dateEnv.finish(q.dateTask,false,"Animation cancelled.");return false end
  if diagnosticsClock>=q.by then
   if q.sent and not q.providerReplied then return stopPrivate("No reply from the OStim bridge.") end
   return stopPrivate(if q.sent then "OStim did not start in time." else "Close the phone within 20 seconds.")
  end
  return stopPrivate("The invitation was interrupted.")
 end
 local event
 if not q.sent then
  if phone then return true end
  q.sent=true;q.next=diagnosticsClock+0.25;q.by=diagnosticsClock+15
  status="Checking with OStimGTA..."
  event="connection.ostim.request"
 elseif diagnosticsClock>=q.next then
  q.next=diagnosticsClock+0.25
  event="connection.ostim.pump"
 end
 if event then
  local ok,n=pcall(vise.events.emit,event,q.packet)
  -- Native ASI delivery can be asynchronous even when the Lua listener
  -- count is zero. Keep pumping the same key until a result or the fixed
  -- start deadline. Never reissue the request or extend that deadline.
  local pump=event=="connection.ostim.pump"
  if not q.dateTask and (not pump or not q.loggedPump) then
   if pump then q.loggedPump=true end
   local outcome=if not ok then "error" elseif n==false then "false" elseif n==0 then "0"
    elseif n==true then "true" elseif type(n)=="number" and n>0 then "positive" else "unknown"
   vise.log("[Connection] private "..(if pump then "pump" else "request").." emit / "..outcome)
  end
  if pendingInvite==q and (not ok or n==false) then
   if q.dateTask then cancelInvite();dateEnv.finish(q.dateTask,false,"OStim bridge unavailable.");return false end
   return stopPrivate("OStim bridge unavailable.")
  end
 end
 return true
end
-- No transcripts or unavailable topics. The live pair must support each named option.
local function reviewed(c,h,me,topic)
 if not h or not Core.canStreetTalk(c,topic,state.clock) then return nil end
 return Voice.pick(voiceCatalog,topic,Core.dialogueMood(c,topic),model(h),model(me))
end
local Actions=require("connection_actions")
-- Bind the offer to the precise pair and session shown when the list opened.
function companion.streetHand(c,me,h)
 local j=activity
 if not j or not c or not me or not h or j.ended or j.meetingOnly or j.id~=c.id
  or j.me~=me or j.h~=h or (j.kind~="hangout" and not j.date)
  or type(j.token)~="string" or j.token=="" or Core.get(state,c.id)~=c then return end
 local v=companion.handView(j)
 if not v then return end
 local label,op
 if v.handState=="holding" then label="Let go";op="release"
 elseif v.handState=="invited" then label="Cancel request";op="release"
 elseif v.handState=="off" and v.canHold==true then label="Hold hands";op="hold"
 else return end
 return {label=label,action="hand",op=op,stage=v.handState,job=j,token=j.token,id=c.id,h=h,me=me}
end
function companion.streetSelect(row,c,me,h)
 if not row or row.job~=activity or row.id~=c.id or row.h~=h or row.me~=me then return end
 local current=companion.streetHand(c,me,h)
 if not current or current.token~=row.token or current.stage~=row.stage or current.op~=row.op then return end
 dispatch("connection.companion",{row.id,row.token,row.op},true)
end
function companion.streetActions(c,page,returning,ctx,me,h)
 local items,title,first=Actions.build(c,page,returning,ctx)
 if page~="activities" and page~="extras" then return items,title,first end
 local offer=companion.streetHand(c,me,h)
 if not offer then return items,title,first end
 -- Keep Dance on the first page and End on the root. Move one movement
 -- option to More activities in place of the redundant End action there.
 local main=items
 if page=="extras" then main=Actions.build(c,"activities",nil,ctx) end
 if main[3] and main[3].action=="extras" and page=="activities" then
  items[2]=offer
 else
  for i,r in ipairs(items) do
   if r.action=="cancelPlan" then
    table.remove(items,i)
    if page=="activities" then table.insert(items,2,offer)
    elseif main[3] and main[3].action=="extras" then table.insert(items,1,main[2]) end
    break
   end
  end
 end
 if returning then
  first=1
  for i,r in ipairs(items) do if r.action==returning then first=i;break end end
 end
 return items,title,first
end
local function talkMenu(c,page,returning)
 local me=player();local h=liveFor(c.id,me)
 if not h or not unarmed(me) then closeGroup();return end
 local photo=portraitModels[c.model]
 local items,title,first=companion.streetActions(c,page,returning,{
  canWait=companion.canWait(activity),waiting=activity and activity.waiting==true,
  core=Core,activity=activity,date=if activity and activity.id==c.id then companion.handDate(activity) else nil,relaxed=if activity and activity.date and activity.date.work then nil else Outing.canToggle(activity,c.id),
  leisure=if activity and activity.id==c.id then activity.leisure else nil,clock=state.clock,playerModel=currentPlayer,canJoin=canJoin(c,me),
  canTalk=Voice.available(voice,c.id,diagnosticsClock),
  canPhoto=photo and string.lower(photo)==photo,
  reviewed=function(k)return reviewed(c,h,me,k)end
 },me,h)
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
    if (j.ms or 0)>=4000 then companion.recordInteraction(c,"dance") end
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
   if ok and res==true and activity and activity.h==h and activity.id==selfie.id then companion.moment(activity,"photo") end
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
 elseif k=="hands" then
  if not companion.handSafe(j) then return false,"Stop together first." end
  companion.queueHand(j,t,true)
  return true,"Offering a hand"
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
  if delta~=0 and Core.fresh(c) then Core.introduce(c,companion.introduction(c,me)) end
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
   local c=groupData;local selected=groupActions[answer];local action=selected.action
   local returning=if groupActions[answer].label=="Back" then panel.page else nil
   closeGroup(true)
   diagnostic("group selected",action)
   if Actions.isPage(action) then talkMenu(c,action,returning)
    elseif action:sub(1,5)=="date|" then
     local op,ticket=action:match("^date|(%a+)|(%x+)$")
     dispatch("connection.date",{c.id,ticket,op},true)
   elseif action=="hand" then companion.streetSelect(selected,c,me,h)
   elseif action=="dance" then askDance(c,me,h)
   elseif action=="portrait" then
    if queuePortrait(c,h,me,true) then notify("Keep their face in view.") end
   elseif action=="close" then return
   elseif Voice.isAmbient(action) then topicResponse(c,action,me)
   elseif string.sub(action,1,6)=="topic:" then topicResponse(c,string.sub(action,7),me)
   elseif action=="contact" then
    local reconnect=c.archived
    local matched,msg=companion.trial.offer(state,c,style,math.random,look(me),true,companion.introduction(c,me))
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
     Core.introduce(c,companion.introduction(c,me))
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
  companion.partner.pauseCheck(j)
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
  if j.phase=="riding" and j.aboard then companion.moment(j,"ride")
  elseif j.phase=="separated" then companion.moment(j,"separated")
  elseif j.phase=="space" and (j.distress or j.ridePanic) then companion.moment(j,"scared") end
  j.lastPhase=j.phase
  vise.log("[Connection] hangout "..j.id.." "..tostring(j.phase).." "..companion.partner.label(j))
 end
 if not j.markerAt or diagnosticsClock>=j.markerAt then
  local c=Core.get(state,j.id)
  if c and companion.bound(j.id,j.h) then Beacon.set(companion.marker,j.h,c.name) end
  j.markerAt=diagnosticsClock+2
 end
 if j.waiting or j.distress or not companion.partner.authorized(j,companion) then return end
 if j.rejoining and companion.partner.reunited(j,companion) then
  j.rejoining=nil;companion.moment(j,"resume")
 end
 if j.date and not j.motion then
  local ok,why=pcall(dateEnv.dates.tick,j,Core.get(state,j.id),dateEnv)
  if ok and next(j.date.declined) then companion.moment(j,"declined") end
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
-- The game calendar schedules plans and influences NPC pace. Short reply
-- timers run on active play time and never spend an hourly allowance.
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
 nextMessages=diagnosticsClock+.25
 gameMinute=readTime()
 if not gameMinute then diagnostic("game clock","unavailable, messages held");return end
 local quiet=allowStarter==true
 for _,id in ipairs(state.contacts) do
  local c=Core.get(state,id)
  if c and c.texting and c.texting.queue and #c.texting.queue>0 then
   local head=c.texting.queue[1]
   local point={}
   if head and (head.topic=="plan_drive" or head.topic=="plan_hangout" or head.topic=="ask_yes") then
    if state._trial then head.due=state.clock end
    if head.due<=state.clock then
     point=(state._trial and companion.trial.point(me)) or Rendezvous.destination(c,currentPlayer,state,gameMinute,me,pos,safe)
    end
   end
   local title=Core.pendingTitle(state,c,gameMinute)
   local text,mood,topic,weight=Core.advanceReply(state,c,gameMinute,point)
   if text then
    if c.meeting and (topic=="plan_hangout" or topic=="plan_drive" or topic=="ask_yes") then
     if state._trial then text=companion.trial.now(c,text) end
     companion.reserve(c)
     vise.log("[Connection] meetup "..c.id.." booked "..tostring(c.meeting.category or "local").." / "..tostring(c.meeting.place).." at "..tostring(c.meeting.at))
    end
    quiet=false
    Branches.delivered(c,topic,mood)
    local k,value=Progress.delivered(c,topic,mood,gameMinute,state.clock,title)
    if not k then k,value=Feedback.reply(topic,mood,weight) end
    grade(c,k,value)
    dirty=true
    local ok,result=companion.trial.incoming(c.id,text)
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
   local ok,result=companion.trial.incoming(c.id,text)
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
 if state._trial then return end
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
  return j and j.id==c.id and (j.h==h or (j.formation and j.formation.h==h) or (j.rideGuard and j.rideGuard.h==h) or (j.ridePending and j.ridePending.h==h) or (j.spaceGuard and j.spaceGuard.h==h))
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
  if j.waitingHere and not b.m.notified then
   local msg="I'm at "..b.m.place..". I'll wait here for you."
   b.m.notified=true;dirty=true
   -- A logistics alert must never replace a conversation's expected last line.
   -- Use the native inbox and Plans even when the active branch owns the log.
   Core.pinNotice(selected,msg)
   local sent,ok=companion.trial.incoming(selected.id,msg)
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
 if Store.restore then
  Store.restore()
  Store.restore=nil
  pendingNames=not storeBlocked
  return
 end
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
  styleKey=look(me);nextStyle=diagnosticsClock+1
  for id,a in pairs(live) do
   if not a.proxy and (not valid(a.h) or model(a.h)~=a.model or outfit(a.h)~=a.outfit) then Characters.unbind(handles,live,id) end
  end
 end
 -- Optional clothing integrations must never disable the phone tick.
 companion.tryWardrobe(me)
 local flags=safe("MISC::_GET_PAUSE_STATE_FLAGS","->i32")
 local paused=flags~=0 or safe("GRAPHICS::_IS_ANIMPOSTFX_STACKHASH_PLAYING","u32->b",0xF4089660)==true
 local mission=false;local mo,mv=pcall(vise.gameui.mission_flag);if mo then mission=mv==true end
 local phoneOpen=false;local pOK,p=pcall(vise.gameui.phone.is_open);if pOK then phoneOpen=p==true end
 dt=math.max(0,math.min(dt or 0,0.2));saveTimer+=dt
 if not paused then Core.advance(state,dt) end
 if not paused and not mission then refreshName(me) end
 if not state._trial and diagnosticsClock>=nextSync then syncPhone() end
 if not state._trial and diagnosticsClock>=nextPoll then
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
  if activity and (activity.date or activity.kind=="hangout") and not paused and not mission and not pendingInvite and diagnosticsClock>=dateEnv.nextCheck then
   dateEnv.nextCheck=diagnosticsClock+20;pcall(vise.events.emit,"connection.ostim.status",{})
  end
 if #requestQueue>0 then
  -- Replies may enqueue another call. Defer it to the following tick.
  local queue,world=requestQueue,state;requestQueue={}
  for _,e in ipairs(queue) do
   local ok,val=false,nil
   if world==state then ok,val=pcall(dispatch,e.fn,type(e.args)=="table" and e.args or {}) end
   if not ok then diagnostic("phone request failed",e.fn) end
   local sent,n=pcall(vise.events.emit,"phone_kit.reply",{id=e.id,ok=ok,v=ok and val or "Request failed"})
   if not sent or n==0 then diagnostic("phone reply unavailable",e.fn)
   elseif ok and e.fn=="connection.state" and not companion.phoneReady then
    companion.phoneReady=true;vise.log("[Connection] phone state reply sent.")
   end
  end
 end
 if paused or mission then Selfie.cancel(selfie) elseif selfie.id then selfieTick(me,dt) end
 local privateBusy=stepInvite(me,paused or mission or not mo or not pOK,phoneOpen)
 local dancing=updateDance(me,paused,mission,phoneOpen)
 local busy=paused or phoneOpen or mission or selfie.opened or dancing or privateBusy
 -- A close interaction suppresses street selection only. The outing's normal safety checks still run.
 local pairOK,pairBusy=pcall(companion.touch.tick,me,dt,busy or not mo or not pOK or group~=nil or
  voice.job~=nil or gestures.job~=nil or pendingDance~=nil or dance.job~=nil or selfie.id~=nil or street.pin~=nil)
 if not pairOK then
  companion.touch.reset();diagnostic("paired controls",tostring(pairBusy))
 elseif pairBusy then busy=true end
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
  -- A skipped sample breaks the consecutive foot checks. Preserve
  -- the hold until fresh readings confirm the participant and party.
  -- Greeting, menu and speech suspend movement. Keep personal space covered.
  if activity and not mission and not paused and mo and pOK and diagnosticsClock>=(activity.spaceNext or 0) then
   activity.spaceNext=diagnosticsClock+.20
   companion.partner.space(activity,companion)
  end
  if activity and (mission or paused or companion.suspended) then companion.partner.pauseCheck(activity) end
  if (mission or paused or companion.suspended) and activity and (activity.exchange or activity.scene) then Outing.suspend(activity,companion) end
  if activity and activity.formation and (mission or (not activity.formation.recheck and (paused or companion.suspended)
    and not activity.ride and not activity.enter and not activity.rideTarget)) then
   if companion.permit(activity) then companion.partner.detach(activity,companion,"interruption") end
  end
  if releaseRide and (paused or companion.suspended) then
   releaseRide.stoppedFor=0;releaseRide.parkedRelease=0
  end
  if mission then endActivity("mission")
  elseif not paused and not companion.suspended then
   activityTimer+=dt
   if activityTimer>=0.25 then
    if releaseRide then
     local ok,done=true,false
     if not companion.permit(releaseRide) then
      releaseRide.busyTime=(releaseRide.busyTime or 0)+activityTimer
      releaseRide.stoppedFor=0;releaseRide.parkedRelease=0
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
vise.log("[Connection] v2.9.20 ready. Await native bridge reply. Single passenger exit and developer invitations. Paired walk, handover and companion recovery. Cooperative NPC ownership and passenger safety. 255 character SMS. Personality SMS with seven tiers and six reply styles. Native list="..tostring(panel.native).." fallback HUD="..tostring(panel.enabled).."  Audio only. Focus + D-pad Right / G.")

-- Connection 2.5. Records belong to the profile in the active protagonist's save.
-- PE resolves existing people only. Its own script pulls verified commits on its tick.
local M={}
local LOOKUP="perpetuityextended.connection_person_v1"
local OUTBOX="connection.memory_take_v1"
local PULSE="connection:memory_ready_v1"
local MAX=2147483647
local function int(n,lo,hi) return type(n)=="number" and n%1==0 and n>=lo and n<=hi end
local function validKind(s)
 return type(s)=="string" and #s>0 and #s<=40 and s:find("%w") and not s:find("[^%w _./'%-]")
end
local function uid(key)
 if type(key)~="string" or #key>40 then return nil end
 local _,id=key:match("^pe:(CAMP%d%d%d%d+):([1-9]%d*)$")
 local n=tonumber(id)
 if int(n,1,8589934590) then return n end
 return nil
end
local function model(s)
 return type(s)=="string" and #s==18 and s:match("^0X%x+$")~=nil and s~="0X0000000000000000"
end
local function contact(s)
 return type(s)=="string" and #s<=24 and s:match("^contact%-[1-9]%d*$")~=nil
end
-- Encode all 16 bytes. A handle is an encounter check, never a persistent key.
local function hex(h)
 if type(h)~="string" or #h~=16 or h==string.rep("\0",16) then return nil end
 return (h:gsub(".",function(c)return string.format("%02x",string.byte(c))end))
end
-- Bridge messages use strings and scalars only. The public signal is a
-- wake-up, never an instruction to bind a handle supplied by another mod.
local RESIDENT="perpetuityextended.connection_resident_v1"
local TAKE="connection.resident_take_v1"
local SIGNAL="connection:resident_ready_v1"
local function unhex(s)
 if type(s)~="string" or #s~=32 or not s:match("^%x+$") then return nil end
 local h=s:gsub("%x%x",function(x)return string.char(tonumber(x,16))end)
 if hex(h) then return h end
 return nil
end
local function spec(c)
 if type(c)~="table" or not contact(c.id) or c.matched~=true or c.person or c.story or c.persistent
  or c.mission or c.missionEntity or type(c.model)~="string" or not model(c.model:upper())
  or type(c.memory)~="table" or not uid(c.memory.key) or not model(c.memory.player)
  or type(c.outfit)~="string" or not c.outfit:match("^[1-9]%d*$")
  or not int(tonumber(c.outfit),1,4294967294) then return nil end
 return {key=c.memory.key,profile=c.id,player=c.memory.player,model=c.model:upper(),outfit=c.outfit}
end
local function meeting(c)
 local p=c.meeting
 return type(p)=="table" and (c.plan=="hangout" or c.plan=="drive")
  and p.kind==c.plan and int(p.at,0,9007199254740991) and not p.arrived
end
function M.clearClaim(m)
 if m then m.claim=nil end
end
local function now(m)
 if not m or not m.timer then return nil end
 local ok,t=pcall(m.timer)
 if ok and type(t)=="number" and t>=0 and t<math.huge then return t end
 return nil
end
local function issue(m)
 local p=m.claim
 if not p or p.sent then return nil end
 p.sent=true
 local q,n,t=spec(p.c),p.request,now(m)
 if not q or not t or t<p.start or t-p.start>5000 or not meeting(p.c)
  or p.c.meeting~=p.plan or p.plan.at~=p.at or p.c.plan~=p.kind then return nil end
 for k,v in pairs(q) do if n[k]~=v then return nil end end
 return n
end
function M.resident(m,c)
 local q=spec(c)
 if not q or not m or not m.api then return nil end
 local ok,v=pcall(function()
  if m.api.has(RESIDENT) then return m.api.call(RESIDENT,q) end
 end)
 if not ok or type(v)~="table" or not int(v.generation,1,9007199254740991)
  or v.key~=q.key or v.player~=q.player or v.profile~=q.profile
  or v.model~=q.model or v.outfit~=q.outfit then return nil end
 local h=unhex(v.h)
 if v.h~=nil and not h then return nil end
 -- Only an original, already-live resident can supply a different outfit.
 -- The original query (including the saved outfit) must still match exactly.
 local actual=v.liveOutfit
 if actual~=nil and (not h or type(actual)~="string" or #actual>10
  or not actual:match("^[1-9]%d*$") or not int(tonumber(actual),1,4294967294)) then return nil end
 return {h=h,generation=v.generation,outfit=actual,paired=v.paired==true}
end
function M.claim(m,c,h,generation)
 local encoded=hex(h)
 if not encoded or not m or not m.claimActive then return false end
 local v=M.resident(m,c)
 if not v or v.generation~=generation or not meeting(c) then M.clearClaim(m);return false end
 if v.h then
  M.clearClaim(m)
  return v.h==h and (not v.outfit or v.outfit==c.outfit)
 end
 local p=m.claim
 local t=now(m)
 if not t then M.clearClaim(m);return false end
 if p then
  if p.sent or p.c~=c or p.plan~=c.meeting or p.at~=c.meeting.at or p.kind~=c.plan
   or p.request.h~=encoded or p.request.generation~=generation or t<p.start or t-p.start>5000 then
   M.clearClaim(m);return false
  end
  return false,"pending"
 end
 local q=spec(c)
 q.h=encoded;q.generation=generation
 m.claim={c=c,plan=c.meeting,at=c.meeting.at,kind=c.plan,request=q,start=t}
 local ok,count=pcall(m.events.emit,SIGNAL)
 if not ok or not int(count,1,MAX) then M.clearClaim(m);return false end
 return false,"pending"
end

function M.new(vise)
 local api=vise and vise.exports
 local m={api=api,events=vise and vise.events,queue={}}
 if api and api.provide and m.events and m.events.emit then
  m.timer=vise.perf and vise.perf.now_ms
  m.claimActive=pcall(api.provide,TAKE,function()return issue(m)end)
  m.active=pcall(api.provide,OUTBOX,function()
   local batch=m.queue
    m.queue={}
    for i=#batch,1,-1 do
     local q=batch[i]
     if q.create then
      local ok,valid=pcall(q.valid)
      q.valid=nil
      if not ok or valid~=true then table.remove(batch,i) end
     end
    end
    return batch
  end)
 end
 return m
end
local function validRef(ref,handle)
 return handle and type(ref)=="table" and ref.h==handle and ref.stable==true
  and ref.uid~=nil and uid(ref.key)==ref.uid and model(ref.player)
  and int(ref.score,-100,100) and int(ref.seq,0,MAX) and int(ref.generation,1,9007199254740991)
end
function M.resolve(m,h)
 local handle=hex(h)
 if not handle or not m or not m.api then return nil end
 local ok,v=pcall(function()
  if m.api.has(LOOKUP) then return m.api.call(LOOKUP,handle) end
  return nil
 end)
 if not ok or not validRef(v,handle) then return nil end
 if type(v.name)~="string" or #v.name>96 or v.name:find("[%c<>~|]") then v.name=nil end
 return v
end
-- Existing people are authoritative. App avatars only take a resident key
-- after PE has returned the reverse binding for the same profile and player.
local SYNC="perpetuityextended.connection_pair_v1"
local function avatar(c)
 return type(c)=="table" and c.source=="app" and c.arrivalEligible==true and not c.person
  and not c.nameSource and not c.story and not c.mission and not c.missionEntity and not c.persistent
end
local function pairRequest(q)
 return type(q)=="table" and contact(q.profile) and model(q.player) and model(q.model)
  and type(q.name)=="string" and #q.name<=60 and #q.name>=2 and not q.name:find("[%c<>~|@]")
  and type(q.outfit)=="string" and q.outfit:match("^[1-9]%d*$") and int(tonumber(q.outfit),1,4294967294)
  and int(q.seq,1,MAX) and int(q.score,-100,100)
end
function M.sync(m,c,owner,h)
 if not m or not m.api or not avatar(c) or not c.matched or type(owner)~="string"
  or type(c.model)~="string" or type(c.memory)~="table" then return false end
 local t=c.memory
 local q={player=owner:upper(),profile=c.id,model=c.model:upper(),outfit=c.outfit,
  name=c.name,seq=t.count,score=t.score,key=t.key}
 if not pairRequest(q) or (t.player and t.player~=q.player) or (t.key and not uid(t.key)) then return false end
 local ok,v=pcall(function()
  if m.api.has(SYNC) then return m.api.call(SYNC,q) end
 end)
 if not ok or type(v)~="table" or v.profile~=c.id or v.player~=q.player or v.model~=q.model
  or v.outfit~=q.outfit or v.name~=q.name or not int(v.generation,1,9007199254740991) then return false end
 if v.result=="paired" and uid(v.key) and (not t.key or t.key==v.key) then
  if h then
   local ref=M.resolve(m,h)
   if not ref or ref.key~=v.key or ref.player~=q.player or ref.profile~=c.id or ref.generation~=v.generation then return false end
  end
  if t.key==v.key and t.player==v.player then return false,"paired" end
  t.key=v.key;t.player=v.player
  return true,"paired"
 end
 -- Never interpret silence, a missing resident or an unavailable mod as a
 -- reason to replace a person. Only PE can attest to this specific mismatch.
 if v.result=="conflict" and not h and t.key and v.key==t.key and v.player==t.player then
  t.quarantined=t.key;t.key=nil;t.player=nil
  return true,"quarantined conflicting resident"
 end
 if v.result~="new" or not h or not hex(h) or t.key or t.player or not m.active
  or not meeting(c) or #m.queue>=16 or not m.pairValid or not m.pairValid(c,h) then return false end
 local at=now(m)
 if not at then return false end
 for _,row in ipairs(m.queue) do if row.create and row.profile==q.profile then return false end end
 q.generation=v.generation;q.create=true;q.h=hex(h)
 local plan=c.meeting
 q.valid=function()
  local ts=now(m)
  q.seq=t.count;q.score=t.score
  return pairRequest(q) and ts and ts>=at and ts-at<2500 and plan==c.meeting and c.memory==t and not t.key and
   c.name==q.name and c.outfit==q.outfit and c.model:upper()==q.model and c.matched and
   c.plan==plan.kind and m.pairValid(c,h)
 end
 table.insert(m.queue,q)
 local sent,n=pcall(m.events.emit,PULSE)
 if not sent or not int(n,1,MAX) then
  local i=table.find(m.queue,q)
  if i then table.remove(m.queue,i) end
  return false
 end
 return false,"pending"
end
local function compatible(t,v)
 return not t or ((not t.key or t.key==v.key) and (not t.player or t.player==v.player))
end
function M.bind(m,c,h,ref)
 if not c then return false end
 local v=ref or M.resolve(m,h)
 if not validRef(v,hex(h)) or not compatible(c.memory,v) or (v.profile and v.profile~=c.id) then return false end
 local t=c.memory or {}
 if avatar(c) and v.profile~=c.id then return false end
 if t.key==v.key and t.player==v.player then return false end
 t.key=v.key
 t.player=v.player
 t.score=t.score or v.score
 t.count=t.count or v.seq
 c.memory=t
 return true
end

local function queue(m,c,h,v,kind,delta,grade)
 local t=c.memory
 if not m or not m.active or not uid(t.key) or not model(t.player) or not contact(c.id)
  or #m.queue>=16 or (h~=nil and not v) then return "local" end
 local ok,available=pcall(m.api.has,LOOKUP)
 if not ok or not available then return "local" end
 local q={h=v and v.h,generation=v and v.generation,key=t.key,player=t.player,profile=c.id,
  seq=t.count,kind=kind,delta=delta,grade=grade}
 table.insert(m.queue,q)
 local sent,n=pcall(m.events.emit,PULSE)
 if not sent or not int(n,1,MAX) then
  local i=table.find(m.queue,q)
  if i then table.remove(m.queue,i) end
  return "local"
 end
 return "queued"
end

-- Monotonic per-profile sequence is the automatic event ID. Explicit retry IDs are
-- also remembered exactly in a short rolling window, including across save/reload.
function M.record(m:any,c:any,h,kind,delta,eventId:any,grade)
 if not c or not validKind(kind) or not int(delta,-100,100) then return false,"invalid" end
 if grade==nil then grade=math.clamp(delta,-4,4) end
 if not int(grade,-4,4) then return false,"invalid grade" end
 local t=c.memory
 if t and (type(t)~="table" or not int(t.count or 0,0,MAX-1) or not int(t.score or 0,-100,100)) then return false,"invalid memory" end
 if eventId~=nil then
  if int(eventId,0,9007199254740991) then eventId=string.format("%.0f",eventId) end
  if type(eventId)~="string" or #eventId<1 or #eventId>96 or eventId:find("%c") then return false,"invalid id" end
  if t and t.recent and table.find(t.recent,eventId) then return false,"duplicate" end
 end
 local v=if h~=nil then M.resolve(m,h) else nil
 if v and avatar(c) and v.profile~=c.id then v=nil end
 if v and not compatible(t,v) then return false,"identity changed" end
 if v and v.profile and v.profile~=c.id then v=nil end
 if v then M.bind(m,c,h,v) end
 t=c.memory or {}
 if (t.count or 0)>=MAX then return false,"limit" end
 t.count=(t.count or 0)+1
 t.score=math.clamp((t.score or 0)+delta,-100,100)
 t.lastGrade=grade
 t.lastInteraction=kind
 if eventId~=nil then
  t.recent=t.recent or {}
  if #t.recent>=4 then table.remove(t.recent,1) end
  table.insert(t.recent,eventId)
 end
 c.memory=t
 return true,queue(m,c,h,v,kind,delta,grade)
end

-- RC28 side. This runs inside Perpetuity, using only its current world's
-- roster and memory.note implementation. Reading a handle never creates a person.
local function actor(ctx:any,handle)
 if type(handle)~="string" or #handle~=32 or not handle:match("^%x+$") then return nil end
 local h=handle:gsub("%x%x",function(x)return string.char(tonumber(x,16))end)
 local rt,people=ctx.rt,ctx.people
 local a=if rt.guard and rt.guard.h==h then rt.guard else nil
 if not a then
  for _,p in ipairs(rt.actors or {}) do if p.h==h then a=p;break end end
 end
 if not a and rt.visit then
  for _,p in ipairs(rt.visit.actors or {}) do if p.h==h then a=p;break end end
 end
 if not a and rt.enc then
  if rt.enc.h==h then a=rt.enc elseif rt.enc.peer==h then a=rt.enc.contact end
 end
 if not a then
  if ctx.w.features and not ctx.S.enabled(ctx.w,"ambient") then return nil end
  a=people.transient[h]
 end
 if not a or not a.identity or a.owner=="Animal" or a.down or a.lastState=="Dead"
  or a.identity.fallen or (a.h and a.h~=h) then return nil end
 if not people.subject(h) or ctx.dead(h)~=false then return nil end
 local current=ctx.model(h)
 if not model(current) or type(a.model)~="string" or a.model:upper()~=current then return nil end
 return a.identity
end
local function key(ctx,id)
 if not int(id,1,8589934590) then return nil end
 return "pe:"..ctx.slot..":"..string.format("%.0f",id)
end
-- Keep the two protagonists' totals and delivery sequences independent.
-- All extra fields are scalars, as required by Mail.storage / Mail.restore.
local function state(row,player)
 for _,field in ipairs({"connectionA","connectionB"}) do
  local value=row and row[field]
  if not value then return field,nil,0,0 end
  if type(value)~="string" then return nil end
  local owner,profile,n,score=value:match("^(0X%x+):(contact%-%d+):(%d+):(%-?%d+)$")
  if not model(owner) or not contact(profile) or not int(tonumber(n),1,MAX)
    or not int(tonumber(score),-100,100) then return nil end
  if owner==player then return field,profile,tonumber(n),tonumber(score) end
 end
 return nil
end
local function inspect(ctx:any,handle)
 local p=actor(ctx,handle)
 if not p then return nil end
 local k=key(ctx,p.uid)
 if not k then return nil end
 local entry=ctx.journal:lookup(p.uid)
 if (entry and entry.status=="Dead") or (not entry and p.uid<=4294967296) then return nil end
 local row=ctx.people.memory.connectionLink(p)
 if row and row.dead then return nil end
 local field,profile,seq,score=state(row,ctx.player)
 if not field then return nil end
 return {h=handle,uid=p.uid,name=p.name,stable=true,key=k,player=ctx.player,
  generation=ctx.generation,score=score,seq=seq,profile=profile},p
end
-- PE side. Only an explicitly linked, living Civilian / Local in this
-- campaign can be returned. No nearest-model search or name-based adoption.
local function matches(a,id,h)
 return type(a)=="table" and (a.uid==id or (a.identity and a.identity.uid==id)
  or (h~=nil and (a.h==h or a.peer==h)))
end
local function managed(ctx,id,h)
 local rt,w=ctx.rt,ctx.w
 if ctx.S.crew.find(w,id) or matches(rt.guard,id,h) or matches(rt.enc,id,h)
  or matches(rt.enc and rt.enc.contact,id,h) or matches(rt.scene,id,h)
  or matches(rt.visit,id,h) then return true end
 local function any(list)
  if not list then return false end
  if h and list[h]~=nil then return true end
  for _,a in pairs(list) do if matches(a,id,h) then return true end end
  return false
 end
 local scene=rt.scene
 if any(rt.actors) or any(rt.outside) or any(rt.visit and rt.visit.actors)
  or any(scene and scene.hold) or any(scene and scene.roster) or any(scene and scene.hands) or any(scene and scene.line)
  or any(w.locals) then return true end
 for _,b in ipairs(w.bases or {}) do
  if matches(b.head,id,h) or any(b.vets) then return true end
 end
 return false
end
local function healthy(ctx,vise,h,q,active)
 if not hex(h) or h==ctx.rt.me or not ctx.people.subject(h)
  or ctx.dead(h)~=false or ctx.model(h)~=q.model then return false end
 local n=vise.native.call
 local partner=n("PLAYER::_GET_PARTNER_PED","->h")
 return type(partner)=="string" and partner~=h
  and n("PED::_GET_EQUIPPED_OUTFIT_FOR_PED","h->u32",h)==tonumber(q.outfit)
  and n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)==false
  and n("PED::_HAS_BUDDY_GROUP","h->b",h)==false
  and n("PED::IS_PED_INCAPACITATED","h->b",h)==false
  and n("PED::IS_PED_FLEEING","h->b",h)==false
  and n("PED::IS_PED_IN_COMBAT","h,h->b",h,string.rep("\0",16))==false
  and (active==h or (n("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",h,true,false,false)==false
  and n("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)==false
  and n("PED::IS_PED_ON_FOOT","h->b",h)==true))
end
-- Read-only handshake. Model and outfit verify the tracked request. They
-- are never used to search for a person, and a display name cannot claim a UID.
local function pairState(ctx,q)
 if not ctx or not pairRequest(q) or ctx.player~=q.player or not ctx.rt.ready or ctx.rt.blocked
  or ctx.rt.noSave or ctx.rt.hidden or ctx.journal.loading or ctx.journal.locked
  or (ctx.w.features and not ctx.S.enabled(ctx.w,"ambient")) then return nil end
 local match=nil
 for _,r in ipairs(ctx.w.links or {}) do
  local _,profile=state(r,q.player)
  if profile==q.profile then
   if match or r.dead or r.leaveSite then return nil end
   match=r
  end
 end
 local v={name=q.name,model=q.model,outfit=q.outfit,profile=q.profile,player=q.player,generation=ctx.generation}
 if match then
  local p=ctx.journal:lookup(match.uid)
  if not p or p.status=="Dead" or p.owner~="Civilian" or p.role~="Local" or p.name~=q.name
   or match.connectionModel~=q.model or match.connectionOutfit~=q.outfit then return nil end
  v.key=key(ctx,match.uid)
  if q.key and v.key~=q.key then return nil end
  v.result="paired"
 elseif q.key then
  local id=uid(q.key)
  if not id or key(ctx,id)~=q.key then return nil end
  local p=ctx.journal:lookup(id)
  if not p or p.uid~=id or p.owner~="Civilian" or p.role~="Local" or p.status~="Seen"
    or type(p.name)~="string" or p.name==q.name or p.fallen then return nil end
  local r=ctx.people.memory.connectionLink(p)
  if not r or r.uid~=id or r.name~=p.name or not r.fought or r.dead or r.connectionA or r.connectionB then return nil end
  v.key=q.key;v.result="conflict"
 else v.result="new" end
 return v
end
-- Only called by PE on its own update after draining the exclusive outbox.
local function register(ctx,vise,q)
 local status=pairState(ctx,q)
 if not status or status.result~="new" or status.generation~=q.generation or q.key then return end
 local h=unhex(q.h)
 local w,people,journal=ctx.w,ctx.people,ctx.journal
 if not h or not int(w.serial,0,4294967294) or (journal.limit and journal.total and journal.total>=journal.limit) or #(w.links or {})>=96 or not healthy(ctx,vise,h,q)
  or people.transient[h] or (people.identified and people.identified[h])
  or managed(ctx,w.serial+1,h) or journal:lookup(w.serial+1) or people.namedResident(h,q.model)
  or ctx.S.stillHere(w.serial+1)~=false then return end
 local n=vise.native.call
 if n("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX","h->h",h)~=string.rep("\0",16)
  or n("PED::_IS_PED_A_COP","h->b",h)~=false or n("PED::IS_PED_RESPONDING_TO_THREAT","h->b",h)~=false
  or n("PED::IS_PED_IN_COMBAT","h,h->b",h,ctx.rt.me)~=false
  or n("PED::GET_RELATIONSHIP_BETWEEN_PEDS","h,h->u32",h,ctx.rt.me)==5 then return end
 local male=n("PED::IS_PED_MALE","h->b",h)
 if type(male)~="boolean" then return end
 local id=w.serial+1
 if people.memory.connectionLink({uid=id}) then return end
 local p=ctx.S.identity(w,"Civilian",nil,male,nil,nil,q.name)
 if not p or p.uid~=id or p.name~=q.name then return end
 if not journal:record({uid=id,name=p.name,owner="Civilian",role="Local",site=0,status="Met",t=math.floor(w.t)}) then return end
 local row=people.memory.connectionLink(p,"Met through Connection")
 if not row or row.uid~=id or row.connectionA or row.connectionB then return end
 row.connectionA=string.format("%s:%s:%d:%d",q.player,q.profile,q.seq,q.score)
 -- PE's normal rotating look list only holds 36 models. These two scalar
 -- fields are part of its own packed contact row and stay with this UID.
 row.connectionModel=q.model;row.connectionOutfit=q.outfit
 ctx.rt.connectionDirty=true
 ctx.rt.dirtyAt=math.min(ctx.rt.dirtyAt or math.huge,w.t+1)
 people.detach({h=h,identity=p,owner="Civilian",model=q.model,lastState="Met",t=w.t})
 if vise.log then vise.log("[Connection] PE registered "..q.profile.." uid="..id) end
end
local function resolveResident(ctx,vise,q,active)
 if not ctx or type(q)~="table" or not model(q.model) or not model(q.player) or q.player~=ctx.player
  or not contact(q.profile) or not int(ctx.generation,1,9007199254740991)
  or type(q.outfit)~="string" or not q.outfit:match("^[1-9]%d*$") or not int(tonumber(q.outfit),1,4294967294)
  or not ctx.rt.ready or ctx.rt.blocked or ctx.rt.noSave or ctx.rt.hidden or ctx.journal.loading
  or (ctx.w.features and not ctx.S.enabled(ctx.w,"ambient")) then return nil end
 local id=uid(q.key)
 if not id or id>4294967295 or key(ctx,id)~=q.key then return nil end
 local p=ctx.journal:lookup(id)
 if not p or p.uid~=id or p.status~="Met" or p.owner~="Civilian" or p.role~="Local"
  or p.site~=0 or p.fallen or type(p.name)~="string" or #p.name==0 then return nil end
 local link=ctx.people.memory.connectionLink(p)
 if not link or link.dead or link.leaveSite or (ctx.S.hostile and ctx.S.hostile(id)) then return nil end
 local _,profile=state(link,ctx.player)
 if profile~=q.profile then return nil end
 local look=false
 local paired=link.connectionModel==q.model and link.connectionOutfit==q.outfit
 if link.connectionModel and not paired then return nil end
 if type(ctx.w.metLooks)~="string" and not paired then return nil end
 for token in (ctx.w.metLooks or ""):gmatch("[^,]+") do
  local x,y=token:match("^(%d+):(%x+)$")
  if tonumber(x)==id then
   if look or "0X"..y:upper()~=q.model then return nil end
   look=true
  end
 end
 if not look and not paired then return nil end
 local people=ctx.people
 local existing,liveOutfit
 for h,a in pairs(people.transient) do
  if matches(a,id,nil) then
   if existing or a.owner~="Civilian" or not a.identity or a.identity.uid~=id
    or a.identity.fallen or a.identity.recruited or a.model~=q.model or a.h~=h
    or a.down or a.out or a.injured or a.street or a.nativeName or a.crewSite or a.post
    or (a.lastState and a.lastState~="Met" and a.lastState~="Seen")
    then return nil end
   -- A new outfit does not change PE's UID. Re-read it only from this
   -- exact original, with a current ID lock plus the reverse profile link.
   -- Keep the saved outfit mandatory for creating or claiming a new actor.
   local check=q
   local actual=vise.native.call("PED::_GET_EQUIPPED_OUTFIT_FOR_PED","h->u32",h)
   if not int(actual,1,4294967294) then return nil end
   if actual~=tonumber(q.outfit) then
    if not people.identified or people.identified[h]~=id then return nil end
    local proof,identity=inspect(ctx,hex(h))
    if not proof or identity~=a.identity or proof.key~=q.key or proof.profile~=q.profile
     or proof.player~=q.player or proof.generation~=ctx.generation
     or vise.native.call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX","h->h",h)~=string.rep("\0",16)
     or vise.native.call("PED::_IS_PED_A_COP","h->b",h)~=false then return nil end
    liveOutfit=string.format("%.0f",actual)
    check={model=q.model,outfit=liveOutfit}
   end
   if not healthy(ctx,vise,h,check,active) then return nil end
   existing=h
  end
 end
 for h,person in pairs(people.identified or {}) do
  if (person==id and h~=existing) or (h==existing and person~=id) then return nil end
 end
 if managed(ctx,id,existing) then return nil end
 return {key=q.key,player=q.player,profile=q.profile,model=q.model,outfit=q.outfit,
  generation=ctx.generation,h=hex(existing),liveOutfit=liveOutfit,paired=paired},p
end
-- Query only. A saved relationship alone never grants control of an actor.
local CONTROL="perpetuityextended.connection_control_v1"
local function checkControl(ctx,vise,q)
 if type(q)~="table" or not ctx or not ctx.rt or not ctx.people or not ctx.rt.ready
   or ctx.rt.blocked or ctx.rt.noSave or ctx.journal.loading then return false end
 local h=unhex(q.h)
 if not h or h==ctx.rt.me then return false end
 if q.key then
  if not q.generation or q.generation~=ctx.generation then return false end
  local ref=resolveResident(ctx,vise,q,h)
  return ref~=nil and ref.h==q.h and ref.generation==q.generation
 end
 local row=ctx.people.transient[h]
 local id=ctx.people.identified and ctx.people.identified[h]
 if row then
  if row.owner~="Civilian" or row.crewSite or row.post or row.street or row.down or row.out then return false end
  local p=row.identity
  if p and (p.recruited or p.fallen or (id and id~=p.uid)) then return false end
  id=id or (p and p.uid)
 end
 return not managed(ctx,id or -1,h)
end
function M.control(m,c,h,gen)
 local api=m and m.api
 local linked=c and c.memory and c.memory.key
 if not api then return not linked end
 local ok,v=pcall(function()
  local present=api.has(CONTROL)
  if present==false then return not linked and api.has(RESIDENT)==false end
  if present~=true then return false end
  local q={}
  if linked then
   q=spec(c)
   if not q or not gen then return false end
   q.generation=gen
  end
  q.h=hex(h)
  return q.h~=nil and api.call(CONTROL,q)==true
 end)
 return ok and v==true
end
local function restoreResident(ctx,vise,q)
 local ref,p=resolveResident(ctx,vise,q)
 if not ref or ref.h or q.generation~=ref.generation then return end
 local h=unhex(q.h)
 local people=ctx.people
 if not h or people.transient[h] or (people.identified and people.identified[h])
  or managed(ctx,p.uid,h) or not healthy(ctx,vise,h,q) then return end
 -- stillHere also checks PE's private pending roster. It can prune dead
 -- records, so it is only called here, on PE's own update.
 if ctx.S.stillHere(p.uid)~=false or people.namedResident(h,q.model)
  or vise.native.call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX","h->h",h)~=string.rep("\0",16)
  or vise.native.call("PED::_IS_PED_A_COP","h->b",h)~=false then return end
 local male=vise.native.call("PED::IS_PED_MALE","h->b",h)
 if type(male)~="boolean" then return end
 -- The explicit journal UID and name bypass PE's serial/name generator.
 local person=ctx.S.identity(ctx.w,"Civilian",p.uid,male,nil,nil,p.name)
 if not person or person.uid~=p.uid or person.name~=p.name then return end
 people.detach({h=h,identity=person,owner="Civilian",model=q.model,lastState="Met",t=ctx.w.t})
end
local labels={greet="Greeting",speech="Conversation",talk="Conversation",text="Text",
 reply="Reply",dance="Dance",hangout="Time together",selfie="Selfie",plan="Plans",invite="Invitation"}
local function apply(ctx:any,q:any)
 if type(q)~="table" or not int(q.seq,1,MAX) or not int(q.delta,-100,100)
  or not int(q.grade,-4,4) or not validKind(q.kind) or not contact(q.profile)
  or q.player~=ctx.player then return end
 local id=uid(q.key)
 if not id or q.key~=key(ctx,id) then return end
 local p
 if q.h~=nil then
  local v,person=inspect(ctx,q.h)
  if not v or v.key~=q.key or q.generation~=ctx.generation then return end
  p=person
 else
  -- A phone message can only extend a previously verified journal entry.
  p=ctx.journal:lookup(id)
  if not p or p.uid~=id or p.status=="Dead" or p.owner=="Animal" then return end
 end
 local memory=ctx.people.memory
 local row=memory.connectionLink(p)
 if row and row.dead then return end
 local field,profile,seq,score=state(row,ctx.player)
 if not field or (profile and profile~=q.profile) or (not q.h and not profile) or q.seq<=seq then return end
 local label=labels[q.kind:lower()] or q.kind:gsub("[_%-]"," ")
 local total=math.clamp(score+q.delta,-100,100)
 local text=string.format("%s   /   Grade %+d   /   Memory %+d (%+d)",label,q.grade,total,q.delta)
 row=memory.connectionLink(p,text)
 if not row then return end
 row[field]=string.format("%s:%s:%d:%d",ctx.player,q.profile,q.seq,total)
 ctx.rt.dirtyAt=math.min(ctx.rt.dirtyAt or math.huge,ctx.w.t+1)
 ctx.rt.connectionDirty=true
end

-- The public event carries no data or write authority. Only read commits from
-- the script owning the exclusive outbox export, then recheck the current world.
function M.provide(vise,context)
 local pending=false
 local claimReady=false
 local api=vise.exports
 vise.events.on(PULSE,function() pending=true end)
 api.provide(LOOKUP,function(handle)
  local ctx=context()
  if not ctx then return nil end
  local v=inspect(ctx,handle)
  return v
 end)
 pcall(function()
  api.provide(CONTROL,function(q)
   local ok,v=pcall(function() return checkControl(context(),vise,q) end)
   return ok and v==true
  end)
 end)
 -- Malformed read requests cannot select an actor to write.
 pcall(function()
  api.provide(RESIDENT,function(q)
   local ok,ref=pcall(function()
    if type(q)~="table" or q.h~=nil then return nil end
    return resolveResident(context(),vise,q)
   end)
   if ok then return ref end
   return nil
  end)
  vise.events.on(SIGNAL,function() claimReady=true end)
 end)
 pcall(function()
  api.provide(SYNC,function(q)
   local ok,v=pcall(pairState,context(),q)
   if ok then return v end
   return nil
  end)
 end)
 return function()
  if claimReady then
   claimReady=false
   pcall(function()
    if not api.has(TAKE) then return end
    local q=api.call(TAKE)
    if type(q)=="table" then restoreResident(context(),vise,q) end
   end)
  end
  if not pending then return end
  pending=false
  if not api.has(OUTBOX) then return end
  local batch=api.call(OUTBOX)
  if type(batch)~="table" or #batch>16 then return end
  local ctx=context()
  if not ctx then return end
  for _,q in ipairs(batch) do
   local ok
   if type(q)=="table" and q.create then ok=pcall(register,ctx,vise,q)
   else ok=pcall(apply,ctx,q) end
   if not ok and vise.log then vise.log("[Connection] Perpetuity skipped an invalid memory entry") end
  end
 end
end
return M

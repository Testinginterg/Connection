-- Exact native requests require a reviewed pair of observed IDs and take numbers.
local M={}
function M.new() return {job=nil} end
local function int(x,limit) return type(x)=="number" and x>0 and x<=limit and x%1==0 end
local function checked(r)
 if type(r)~="table" or r.reviewed~=true or r.playbackVerified~=true then return false end
 for _,s in ipairs({"npc","player"}) do
  if not int(r[s.."Hash"],4294967295) or not int(r[s.."Request"],4294967295) or not int(r[s.."Variation"],2147483647) then return false end
 end
 return true
end
function M.pick(catalog,topic,mood,npcModel,playerModel)
 if type(catalog)~="table" or type(npcModel)~="string" or type(playerModel)~="string" then return nil end
 for _,r in ipairs(catalog) do
  if checked(r) and r.topic==topic and r.mood==mood and npcModel~="" and playerModel~="" and r.npcModel==npcModel and r.playerModel==playerModel then return r end
 end
 return nil
end
function M.start(s,row,id,topic,now,npc,player)
 if s.job or not checked(row) or row.topic~=topic or not npc or not player or npc==player then return false end
 s.job={row=row,id=id,topic=topic,npc=npc,player=player,phase="npc_start",deadline=now+4}
 return true
end
function M.cancel(s) s.job=nil end
-- Ambient turns use the speaker's own bank, the default take and normal priority.
-- These are context-level requests observed in game, never exact dialogue or evidence of affinity.
local friendly={request=0x9123729A,context=0x3A81408A}
local greet={request=0x9C023ECA,context=0x57E9B79C}
local follow={request=0x2D3D6519,context=0xCBB268F0}
local respond={request=0x970E4E47,context=0xE7BCB067}
local thanks={request=0x697B520F,context=0x5960C83B}
local goodbye={request=0x10C5479D,context=0x43B7D975}
local farewell={request=0x9AE2B3FC,context=0xA8616CD6}
-- Seen as a conversational response, never used to decide an invitation.
local acknowledge={request=0x0D9B88D6,context=0xBB38017F}
-- Additional player contexts are the Dance With Me YOUR_HELLO and YOUR_MORE
-- entries also seen on this player model in the local speech traces. They are
-- alternate greetings / follow-ups only. Never infer a line, score or consent.
local jason="0xFBF1DAE41545B75D"
local helloAlt={request=0xE3F16587,context=0x82937E2D}
local followAlt={request=0xDC174C83,context=0xD21CAAAD}
local ambient={small=true,thanks=true,goodbye=true,greet=true,followup=true}
function M.isAmbient(action) return ambient[action]==true end
-- These two NPC banks accepted GENERIC_GREET in the 447473168 play session.
local genericFirst={
 ["0x4150F805EB010711"]=true,["0x1004A37EAECC10A3"]=true,
 ["0x365BC2CCB8FAF1F3"]=true,["0x939E9A80FE0701D5"]=true,["0xB91AE03110098C9E"]=true,
}
-- 440508154/27->29 and 444152480/7->9 have both actors focused with
-- GREET_GENERAL_FOLLOWUP followed by AGREE_FRIENDLY from that same target.
local replies={
 ["0x56B067BC55B53E42"]={acknowledge,respond},
 ["0xF409F72CEE49EDE6"]={acknowledge,respond},
 ["0x4150F805EB010711"]={respond},
 ["0xB6912A80ED6C91A8"]={respond},
}
local function response(j)
 local model=j.row.npcModel
 if j.kind=="goodbye" then return {farewell} end
 if j.kind=="thanks" then return {} end
 local options=replies[model]
 if j.kind=="small" and genericFirst[model] then return {greet,friendly} end
 if j.cue==follow and options then return options end
 if j.kind=="followup" then
  -- No unrelated greeting and no forced agreement for an unknown bank.
  -- Always leave the game a chance to supply its own natural answer.
  if j.cue==followAlt and options then return {respond} end
  return {}
 end
 if genericFirst[model] then return {greet,friendly} end
 if j.kind=="greet" or j.cue==friendly then return {friendly,greet} end
 return {greet,friendly}
end
function M.available(s,id,now)
 return not s.job and (not s.cool or (s.cool[id] or 0)<=now)
end
function M.exchange(s,id,now,npc,player,npcModel,playerModel,kind)
 if not M.isAmbient(kind) or not id or not M.available(s,id,now) or not npc or not player or npc==player or
    type(npcModel)~="string" or type(playerModel)~="string" or npcModel=="" or playerModel=="" then return false end
 if kind=="followup" and playerModel~=jason then return false end
 s.cool=s.cool or {};s.turn=s.turn or {};s.repeats=s.repeats or {}
 local turn=s.turn[id] or 0
 local a
 if kind=="thanks" then a={thanks}
 elseif kind=="goodbye" then a={goodbye}
 elseif kind=="greet" then a=if playerModel==jason then {friendly,helloAlt} else {friendly,greet}
 elseif kind=="followup" then
  a=if (s.repeats[id] or 0)%2==0 then {follow,followAlt} else {followAlt,follow}
 elseif playerModel==jason then
  a=if turn%2==0 then {follow,friendly} else {friendly,follow}
 else a=if turn%2==0 then {friendly,greet} else {greet,friendly} end
 s.job={id=id,npc=npc,player=player,ambient=true,kind=kind,phase="quiet",deadline=now+3,
     row={npcModel=npcModel,playerModel=playerModel},cues={player=a,npc={}},tries=0,side="player"}
 s.cool[id]=now+3
 return true
end
function M.tickAmbient(s,now,d)
 local j=s.job
 local function finish(ok,why)
  s.job=nil
  s.cool[j.id]=now+(if ok then 6 else 2)
  d.finish(j,ok,why)
 end
 if now>j.deadline then return finish(false,"timeout "..j.phase) end
 if not d.valid(j) then return finish(false,"target changed or speech blocked") end
 local p,n=d.speaking(j,"player"),d.speaking(j,"npc")
 if p==nil or n==nil then return finish(false,"speech status unavailable") end
 if j.phase=="quiet" then
  if p or n then j.idle=nil;return end
  j.idle=j.idle or now
  if now-j.idle<0.18 then return end
  j.phase="request"
 end
 if j.phase=="gap" then
  -- A natural answer wins even if the game chose a different context.
  if n then return finish(true,"native reply already playing") end
  if p then return finish(false,"new player speech") end
  if now<j.due then return end
  if #j.cues.npc==0 then return finish(true,"observed player follow-up only") end
  j.phase="request";j.side="npc";j.tries=0
 end
 local playing,other=p,n
 if j.side=="npc" then playing,other=n,p end
 if other then return finish(false,"other actor speaking") end
 if j.phase=="request" then
  if playing then return finish(false,"speaker busy") end
  if j.due and now<j.due then return end
  j.tries+=1
  j.cue=j.cues[j.side][j.tries]
  if not j.cue then return finish(false,"no supported "..j.side.." cue") end
  local accepted=d.play(j,j.side,j.cue)
  if accepted==true then
   j.phase="start";j.deadline=now+1.8
  elseif accepted~=false then return finish(false,"speech request unavailable")
  else
   -- Only a refused request may try a different cue. Never retry a delayed sound.
   j.due=now+0.2
  end
  return
 end
 if playing then
  local hash=d.hash(j,j.side)
  if j.phase=="start" and (hash==nil or hash==0) then return end
  if hash~=j.cue.context then return finish(false,"unmatched "..j.side.." context") end
  if j.phase=="start" then
   j.phase="end";j.deadline=now+12
   if j.side=="player" then
    j.cues.npc=response(j)
    if j.kind=="small" then s.turn[j.id]=(s.turn[j.id] or 0)+1
    elseif j.kind=="followup" then s.repeats[j.id]=(s.repeats[j.id] or 0)+1 end
   end
   if d.heard then d.heard(j,j.side,hash) end
  end
 elseif j.phase=="end" then
  if j.side=="npc" or j.kind=="thanks" then return finish(true,"observed "..j.kind) end
  j.phase="gap";j.due=now+1.1;j.deadline=now+3
 end
end
function M.tick(s,now,d)
 if s.job and s.job.ambient then return M.tickAmbient(s,now,d) end
 local j=s.job;if not j then return end
 local function finish(ok,why) s.job=nil;d.finish(j,ok,why) end
 if now>j.deadline then return finish(false,"timeout") end
 if not d.valid(j) then return finish(false,"target changed") end
 local side=if string.sub(j.phase,1,3)=="npc" then "npc" else "player"
 local other=if side=="npc" then "player" else "npc"
 local speaking=d.speaking(j,side)
 local overlap=d.speaking(j,other)
 if j.phase==side.."_start" then
  if speaking~=false or overlap~=false then return end
  if not d.play(j,side) then return finish(false,"request refused") end
  j.phase=side.."_begin";j.deadline=now+3
  return
 end
 if overlap~=false or speaking==nil then return finish(false,"speaker overlap or unavailable") end
 if speaking then
  local h=d.hash(j,side)
  if h~=j.row[side.."Hash"] then return finish(false,"context mismatch") end
  if j.phase==side.."_begin" then j.phase=side.."_end";j.deadline=now+12 end
 elseif j.phase=="npc_end" then
  j.phase="player_start";j.deadline=now+5
 elseif j.phase=="player_end" then
  finish(true,"both contexts observed")
 end
end
return M

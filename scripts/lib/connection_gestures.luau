-- Player-only, additive gestures. The game owns the rest of the body and the
-- target throughout. No tasks, scene starts, asset loads or animation IDs.
local M={}
local duration={wave=1.72,thumbsup=1.44,nod=0.94,shake=1.12}
local function smooth(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
local function envelope(t,length,rise,fall)
 return smooth(t/rise)*smooth((length-t)/fall)
end
local function axis(k,a)
 local q={x=0,y=0,z=0,w=math.cos(a/2)}
 q[k]=math.sin(a/2)
 return q
end
local function mul(a,b)
 return {x=a.w*b.x+a.x*b.w+a.y*b.z-a.z*b.y,
  y=a.w*b.y+a.y*b.w+a.z*b.x-a.x*b.z,
  z=a.w*b.z+a.z*b.w+a.x*b.y-a.y*b.x,
  w=a.w*b.w-a.x*b.x-a.y*b.y-a.z*b.z}
end
-- Local axes checked against the installed OStim skeleton dump. Local head X
-- points up, Z points across the face. The right elbow flexes about local Z.
-- In the right hand chain 0 is the thumb, 1..4 are the long fingers.
local function frame(action,t)
 local len=duration[action]
 local bones={}
 local function set(key,q) bones["skel_"..key]={rot=q} end
 if action=="nod" or action=="shake" then
  local u=t/len
  local arc=if action=="nod" then 0.26*math.sin(math.pi*u*2.5) else 0.39*math.sin(math.pi*u*3.5)
  arc*=envelope(t,len,0.19,0.36)
  local k=if action=="nod" then "z" else "x"
  set("neck2",axis(k,arc*0.32))
  set("head",axis(k,arc*0.68))
  return bones
 end
 local wave=action=="wave"
 local arm=envelope(t,len,0.41,0.46)
 local hand=envelope(t-0.08,len-0.12,0.35,0.36)
 if wave then
  local u=math.clamp((t-0.39)/0.88,0,1)
  local swing=math.sin(4*math.pi*u)*smooth(u*8)*smooth((1-u)*8)
  set("r_upperarm",mul(mul(axis("y",-0.65*arm),axis("z",1.03*arm)),axis("x",0.92*arm+0.055*swing)))
  set("r_forearm",mul(axis("z",1.75*arm),axis("x",-1.16*hand)))
  set("r_hand",axis("z",0.27*swing))
 else
  set("r_upperarm",mul(axis("z",0.46*arm),axis("x",-0.08*arm)))
  set("r_forearm",mul(axis("z",1.12*arm),axis("x",0.10*hand)))
  set("r_finger00",mul(axis("z",0.54*hand),axis("y",-0.12*hand)))
  set("r_finger01",axis("z",0.16*hand))
 end
 for i=1,4 do
  local name="r_finger"..tostring(i)
  set(name.."1",axis("z",(if wave then 0.10 else -0.60)*hand))
  set(name.."2",axis("z",(if wave then 0.19 else -0.63)*hand))
  if not wave then set(name.."3",axis("z",-0.46*hand)) end
 end
 return bones
end
local function service()
 local pose=vise and vise.anim and vise.anim.pose
 if not pose or type(pose.set_many)~="function" then return nil end
 if pose.is_available then
  local ok,available=pcall(pose.is_available)
  if not ok or available~=true then return nil end
 end
 return pose
end
local function time(x) return type(x)=="number" and x>=0 and x<math.huge end
function M.new() return {seq=0,after=0} end
function M.isAction(action) return duration[action]~=nil end
function M.available(s,now)
 return not s.job and time(now) and now>=s.after and service()~=nil
end
function M.start(s,action,id,h,me,now,npcModel,playerModel)
 if not M.isAction(action) or not M.available(s,now) or not id or not h or not me or h==me
  or h==0 or me==0 or type(npcModel)~="string" or type(playerModel)~="string"
  or npcModel=="" or playerModel=="" then return false end
 s.job={action=action,id=id,npc=h,player=me,row={npcModel=npcModel,playerModel=playerModel},
  last=now,queued=now}
 return true
end
-- The small talk adapter requires approval per gesture. Ignore stale replies.
function M.onCheck(s,e)
 local j=s.job
 if not j or not j.pending or type(e)~="table" or j.pending~=e.key then return end
 j.pending=nil
 if e.allowed==true then j.approved=j.sent else j.denied=true end
end
function M.cancel(s)
 local j=s.job
 if not j then return end
 s.job=nil
 s.after=j.last+0.25
 -- Clear only named player bones we successfully wrote. Each batch also
 -- expires after 110ms if the player unloaded or the backend disappeared.
 if j.bones and j.pose and type(j.pose.clear)=="function" then
  for name in pairs(j.bones) do pcall(j.pose.clear,j.player,name) end
 end
end
function M.tick(s,now,d)
 local j=s.job
 if not j then return end
 local function stop(why)
  M.cancel(s)
  return if why then "cancelled" else "ended",why
 end
 if not time(now) or now<j.last then return stop("clock changed") end
 j.last=now
 if not d or d.blocked or type(d.valid)~="function" then return stop("blocked") end
 local ok,valid=pcall(d.valid,j)
 if not ok or valid~=true then return stop("target changed") end
 if j.begin and now-j.begin>=duration[j.action] then return stop(nil) end
 local pose=service()
 if not pose then return stop("pose service unavailable") end
 if d.check or j.sent then
  if not d.check or j.denied then return stop("pose unavailable") end
  if not j.pending and (not j.approved or now-j.approved>=0.50) then
   s.seq=(s.seq+1)%4294967296
   j.pending=string.format("636f6e6e%08x%08x%08x",s.seq,math.floor(now*1000)%4294967296,math.random(1,99999999))
   j.sent=now
   local sent,result=pcall(d.check,j.pending)
   if not sent or result==false or j.denied then return stop("pose unavailable") end
  end
  if now-(j.approved or j.queued)>0.85 then return stop("pose check timed out") end
  if not j.approved then return end
 end
 j.begin=j.begin or now
 local bones=frame(j.action,now-j.begin)
 local success,applied,reason=pcall(pose.set_many,j.player,bones,{additive=true,weight=1,ttl_ms=110})
 if not success or applied~=true then return stop(reason or "pose refused") end
 j.pose=pose
 j.bones=bones
end

-- Voice.tickAmbient validates both live actors, focus, speech and the exact
-- playing context on each frame in phase "end". A request alone never poses.
local motion={
 player={[0xCBB268F0]="nod",[0x3A81408A]="wave",[0x57E9B79C]="wave"},
 npc={[0xBB38017F]="thumbsup",[0xE7BCB067]="nod",[0x3A81408A]="nod",[0x57E9B79C]="nod"}
}
local nobody=string.rep("\0",16)
local function onFoot(safe,h)
 return safe("PED::IS_PED_ON_FOOT","h->b",h)==true and
  safe("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)==false and
  safe("PED::IS_PED_IN_COMBAT","h,h->b",h,nobody)==false and
  safe("PED::IS_PED_RAGDOLL","h->b",h)==false and safe("PED::IS_PED_FALLING","h->b",h)==false and
  safe("PED::IS_PED_SWIMMING","h->b",h)==false and safe("PED::IS_PED_DEAD_OR_DYING","h,b->b",h,true)==false
end
-- Extra gestures only on the player's own ambient request. Voice.tickAmbient
-- already checks the playing context each tick. Require the last context too.
-- A context confirms neither the take nor a listener's response.
local social={
 greet={[0x3A81408A]={request=0x9123729A,action="wave"},[0x82937E2D]={request=0xE3F16587,action="wave"}},
 followup={[0xCBB268F0]={request=0x2D3D6519,action="nod"},[0xD21CAAAD]={request=0xDC174C83,action="nod"}}
}
function M.supports(turn)
 return turn~=nil and turn.ambient==true and (turn.kind=="small" or
  (turn.side=="player" and turn.row and turn.row.playerModel=="0xFBF1DAE41545B75D" and social[turn.kind]~=nil))
end
function M.sync(s,turn,now,safe,blocked)
 local active=M.supports(turn) and turn.phase=="end" and turn.cue
 local action=nil
 if active and turn.kind=="small" then
  action=motion[turn.side] and motion[turn.side][turn.cue.context]
 elseif active and not blocked then
  local cue=social[turn.kind][turn.cue.context]
  if cue and cue.request==turn.cue.request and safe("AUDIO::IS_AMBIENT_SPEECH_PLAYING","h->b",turn.player)==true
   and safe("AUDIO::_GET_LAST_PLAYED_SPEECH_FOR_PED","h->u32",turn.player)==turn.cue.context then
   action=cue.action
  end
 end
 local g=s.job
 if g and (blocked or not action or g.turn~=turn or g.side~=turn.side or g.action~=action
  or g.player~=turn.player or g.npc~=turn.npc or g.id~=turn.id or g.row.playerModel~=turn.row.playerModel
  or g.row.npcModel~=turn.row.npcModel) then M.cancel(s);return end
 if not action then return end
 if not g then
  if turn.gestureSide==turn.side then return end
  turn.gestureSide=turn.side -- never replay, including after an interruption or denial
  if blocked or type(s.check)~="function" or
   not M.start(s,action,turn.id,turn.npc,turn.player,now,turn.row.npcModel,turn.row.playerModel) then return end
  g=s.job
  g.turn=turn;g.side=turn.side
  g.guard={check=s.check,valid=function(job)
   return onFoot(safe,job.player) and onFoot(safe,job.npc)
  end}
 end
 return M.tick(s,now,g.guard)
end
return M

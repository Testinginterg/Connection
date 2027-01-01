-- Append after touch_fixture, give, prompts, reach, record and touch.
-- Simulate two independent walkers. The CLI does not move either actor
-- just because the mod requested an offset or an IK target.
do
 local rawSafe,rawTask,rawPos,rawDistance,random=safe,companion.task,pos,distance,dateEnv.random
 local LS,RS=0x3363E579,0x0295D8F8
 local LH,RH=0xA49BBD43-0x100000000,0xB35ABA83-0x100000000
 local function fresh(side)
  local j=fixture(side==-1)
  w.side=side or 1
  w.lateral=.84*w.side
  w.guest=0
  w.rolls=0
  return j
 end
 dateEnv.random=function()
  w.rolls+=1
  return random()
 end
 pos=function(h)
  if h==M then return 100,40+w.travel,5 end
  if h==H then return 100+w.lateral,40+w.guest,5 end
  w.bad="position of wrong actor"
  return nil
 end
 distance=function(a,b)
  if not ((a==M and b==H) or (a==H and b==M)) then w.bad="wrong pair" end
  return math.sqrt(w.lateral^2+(w.guest-w.travel)^2)
 end
 safe=function(name,sig,h,tag,...)
  if name=="PED::GET_PED_BONE_COORDS" then
   local x,y,z=pos(h)
   local direction=if h==M then w.side else -w.side
   if tag==(direction==1 and RS or LS) then return x+.19*direction,y,z+.5 end
   if tag==(direction==1 and RH or LH) then
    return 100+w.lateral*.5-direction*w.gap,40+.5*(w.travel+w.guest)+.08,z+.03
   end
   w.bad="outside arm requested"
   return nil
  end
  if name=="ENTITY::GET_ENTITY_SPEED" and h==H and w.guestSpeed~=nil then return w.guestSpeed end
  return rawSafe(name,sig,h,tag,...)
 end
 -- A failed assertion inside reach.frame can be caught by its pcall.
 -- Keep a separate fault flag that is always checked outside the mod.
 companion.task=function(name,sig,h,part,...)
  if not w.authorized or not w.bound or not w.permit or w.stale or not w.visible then
   w.bad="write without a live, visible pair"
  elseif name=="PED::SET_IK_TARGET" then
   local entity,index,x,y,z,flags=...
   local guest=w.ik%2==0
   local right=(w.side==1)~=guest
   if sig~="h,i32,h,i32,v3,i32,i32,i32->" or h~=(guest and H or M)
    or part~=(right and 4 or 3) or entity~=ZERO or index~=-1 or flags~=0
    or not (math.abs(x-100-w.lateral*.5)<.4 and math.abs(y-40-w.travel)<.8 and math.abs(z-5)<.75) then
    w.bad="unexpected IK actor, arm or world target"
   end
   w.ik+=1
  elseif name=="TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY" then
   local x,y,z,speed,ms=...
   if sig~="h,h,v3,f32,i32,f32,b,b,b,b,b->" or h~=H or part~=M
    or not (x*w.side>=.50 and x*w.side<=1.15 and math.abs(y)<.5 and z==0
     and speed>0 and speed<=3 and ms>0 and ms<=5000) then
    w.bad="invalid companion movement task"
   end
   w.follow+=1
  else
   w.bad="unapproved write "..tostring(name)
  end
  return not w.bad
 end
 local function tick(dt,blocked)
  step(dt or .05,blocked)
  assert(not w.bad,tostring(w.bad))
 end
 local function hold()
  tick(.02)
  w.r2=true
  for _=1,5 do tick() end
 end
 local function empty()
  assert(#w.events==0 and not state.contact.outingMemories,"unexpected shared memory")
 end
 local function recorded()
  local book=state.contact.outingMemories
  assert(#w.events==1 and w.events[1]=="walkHands" and book and #book.events==1
   and book.profile==activity.id and book.events[1].kind=="walkHands","expected a single shared walk")
 end
 local function advance(frames)
  for _=1,frames do
   w.travel+=.035
   w.guest+=.035
   tick()
  end
 end

 -- A pre-threshold press belongs to one exact outing. No automatic retry
 -- even if the replacement is only a new proxy for the same contact.
 for _,change in ipairs({"token","proxy","activity"}) do
  local j=fresh()
  tick();w.r2=true;tick(.13)
  if change=="token" then j.token="next"
  elseif change=="proxy" then j.proxy={}
  else activity=table.clone(j) end
  for _=1,9 do tick() end
  assert(not activity.motion and w.rolls==0 and w.ik==0 and w.follow==0,change.." inherited R2")
  w.r2=false;hold()
  assert(activity.motion=="walk" and w.ik>0,"new press ignored after "..change)
 end
 for _,mode in ipairs({"sprint","unknownSpeed","far","foreign","unseen"}) do
  local j=fresh()
  local formation={}
  j.formation=formation
  if mode=="sprint" then w.speed=4
  elseif mode=="unknownSpeed" then w.speed=nil
  elseif mode=="far" then w.lateral=6
  elseif mode=="foreign" then w.authorized=false
  else w.visible=false end
  hold()
  assert(j.formation==formation and w.detach==0 and w.rolls==0 and not j.walkAgreed
   and not j.motion and w.ik==0 and w.follow==0,"unsafe start / "..mode)
  empty()
 end

 -- Close the distance on the same side. No reaching across empty space,
 -- crossing arms, or ordering the player to follow the NPC.
 for _,side in ipairs({1,-1}) do
  local j=fresh(side)
  w.lateral=2.9*side
  j.phase="following"
  hold()
  assert(j.motion=="walk" and w.follow==1 and w.ik==0,"missing approach")
  w.lateral=.84*side
  w.speed=0
  for _=1,22 do tick() end
  assert(j.motion=="walk" and w.ik>0,"could not hold hands at rest")
  empty()
  w.speed=.7
  advance(40)
  recorded()
  local n=w.ik
  w.r2=false;tick(.01)
  assert(not j.motion and w.ik==n and j.nextWalk==0,"release did not restore normal walking")
 end
 do
  local j=fresh()
  hold()
  advance(39) -- including the first linked frame, two seconds at 20 Hz
  assert(j.motion=="walk" and w.follow>=1 and w.follow<=2,"steady gait continually retasked")
  recorded()
  w.speed=0
  local n=w.follow
  for _=1,40 do tick() end
  assert(j.motion=="walk" and w.follow==n,"retasked a stationary pair")
  w.speed=.7;advance(20)
  assert(j.motion=="walk" and w.follow>n,"no movement on restart")
  recorded()
 end
 for _,mode in ipairs({"guestStill","playerStill","teleport","apart"}) do
  local j=fresh()
  hold()
  if mode=="guestStill" then w.guestSpeed=0
  elseif mode=="playerStill" then w.speed=0;w.guestSpeed=.7
  elseif mode=="apart" then w.gap=.19 end
  for i=1,18 do
   if mode=="teleport" then
    if i==14 then w.travel=30;w.guest=30 end
   else
    if mode~="playerStill" then w.travel+=.024 end
    if mode~="guestStill" then w.guest+=.024 end
   end
   tick()
  end
  assert(#w.events==0 and not j.walkRemembered,"false walking credit / "..mode)
  empty()
 end
 for _,mode in ipairs({"blocked","lostSight","stale","revoked","entering","wrongActor","token","proxy"}) do
  local j=fresh()
  hold()
  local n,m=w.ik,w.follow
  assert(n>0 and j.motion=="walk","expected active walk")
  if mode=="lostSight" then w.visible=false
  elseif mode=="stale" then w.stale=true
  elseif mode=="revoked" then w.authorized=false
  elseif mode=="entering" then w.entering=true
  elseif mode=="wrongActor" then j.h=ALT
  elseif mode=="token" then j.token="new"
  elseif mode=="proxy" then j.proxy={} end
  tick(.01,mode=="blocked")
  assert(not j.motion and w.ik==n and w.follow==m,"late write / "..mode)
  w.visible=true;w.stale=false;w.authorized=true;w.entering=false;j.h=H
  for _=1,8 do tick() end
  assert(not j.motion and w.ik==n and w.follow==m,"held trigger reactivated / "..mode)
  empty()
 end
 do
  local j=fresh()
  w.lateral=2.4
  hold()
  assert(j.motion=="walk" and w.follow==1 and w.ik==0)
  w.items[H]=13
  tick(.01)
  assert(not j.motion and w.follow==1 and w.ik==0)
 end
 companion.touch.reset()
 safe,companion.task,pos,distance,dateEnv.random=rawSafe,rawTask,rawPos,rawDistance,random
 print("PASS side approach, gait, stops, joint travel, trigger ownership and interrupted walking")
end

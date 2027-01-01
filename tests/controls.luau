-- State, time, target selection, social options and bone observations are independent.
local companion={partner={}}
local activity,state,dirty,gameMinute,diagnosticsClock
local w
local M,H,ALT,ZERO=string.rep("M",16),string.rep("H",16),string.rep("A",16),string.rep("\0",16)
local promptAPI={}
local function require(name)
 assert(name=="prompt_helpers")
 return promptAPI
end
function promptAPI.on(h,title,a,b,c)
 if w.prompt or h~=H or a~=0 or b~=0 or c~=0 then w.bad=true end
 w.created=w.created+1
 w.prompt={id=w.created,h=h,title=title}
 return w.created
end
function promptAPI.exists(id)return w.prompt~=nil and w.prompt.id==id end
function promptAPI.pressed(id)return promptAPI.exists(id) and w.hit end
function promptAPI.remove(id)
 if w.noRemove then return false end
 if not promptAPI.exists(id) then return false end
 w.prompt=nil
 return true
end
local vise={
 log=function(s)table.insert(w.logs,s)end,
 joaat=function(name)return name end,
 gameui={notice=function(_,_,message)table.insert(w.tips,message)end},
 time={clock=function()return diagnosticsClock end},
 input={pad_axis=function(key)return key=="RT" and w.rt or 0 end},
}
local N={resolve=function(name)
 if name=="TASK::_HANDOVER_ITEM_TO_PED" and not w.noHandover then return "0x0123456789ABCDEF" end
 return nil
end}
local function pad(key)return key=="R2" and w.r2 end
local function focusHeld()return w.l2 end
local function nativeFocus(me)return w.focus,w.invalid end
local function unarmed(me)return me==M and not w.armed end
local function distance(me,h)return w.distance end
local function pos(h)return 100+(h==M and 0 or .84),40+w.travel,5 end
local function safe(name,sig,h,b,c,...)
 if name=="PAD::DISABLE_CONTROL_ACTION" then
  assert(sig=="i32,u32,b->" and h==0 and c==false)
  w.disabled[b]=(w.disabled[b] or 0)+1
  return
 end
 if name=="TASK::GET_ITEM_INTERACTION_ITEM_ID" then return w.items[h] end
 if name=="TASK::_HAS_SOCIAL_INTERACTION_OPTION" then
  return h==M and b==H and c==1 and w.social
 end
 if name=="PED::IS_PED_ON_FOOT" then return not w.inVehicle end
 if name=="PED::GET_VEHICLE_PED_IS_ENTERING" or name=="PED::GET_VEHICLE_PED_IS_USING" then return ZERO end
 if name=="PED::IS_PED_GETTING_INTO_A_VEHICLE" then return w.entering end
 if name=="PED::IS_PED_IN_COMBAT" then return w.combat end
 if name=="PED::IS_PED_DEAD_OR_DYING" or name=="PED::IS_PED_RAGDOLL" or name=="PED::IS_PED_FALLING" or name=="PED::IS_PED_SWIMMING" then return false end
 if name=="ENTITY::GET_ENTITY_SPEED" then return w.speed end
 if name=="ENTITY::GET_ENTITY_FORWARD_VECTOR" then return 0,1,0 end
 if name=="PED::GET_PED_BONE_COORDS" then
  local x,y,z=pos(h)
  if (h==M and b==0x0295D8F8) or (h==H and b==0x3363E579) then
   return x+(h==M and .19 or -.19),y,z+.5
  end
  if (h==M and b==0xB35ABA83-0x100000000) or (h==H and b==0xA49BBD43-0x100000000) then
   return 100.42+(h==M and -w.gap or w.gap),y+.08,z+.03
  end
 end
 w.bad=name
 return nil
end
local Arrival={danger=function()return w.danger end}
local dateEnv={
 same=function(j)return j==activity and j.me==M and j.h==H and not w.stale end,
 random=function()return w.roll end,
}
local Core={
 get=function(s,id)if s.contact.id==id then return s.contact end end,
 score=function(c)return c.points end,
}
local Progress={record=function(c,k,grade,time)
 assert(c==state.contact and time==gameMinute and grade==0)
 table.insert(w.events,k)
end}
function companion.bound(id,h)return id==state.contact.id and h==H and w.bound end
function companion.permit(j)return j==activity and w.permit end
function companion.inSight(me,h)return me==M and h==H and w.visible end
function companion.partner.checking(j)return w.checking end
function companion.partner.authorized(j,d)return j==activity and w.authorized end
function companion.partner.detach(j,d,why)
 w.detach=w.detach+1
 if w.refuse then return false end
 j.formation=nil
 return true
end
function companion.task(name,sig,h,b,c,...)
 if not w.permit or not w.bound or not w.authorized then w.bad="stale write";return false end
 if name=="PED::SET_IK_TARGET" then
  assert((h==M and b==4) or (h==H and b==3))
  w.ik=w.ik+1
  if w.revoke then w.permit=false end
  return not w.failIK
 elseif name=="TASK::TASK_FOLLOW_TO_OFFSET_OF_ENTITY" then
  assert(h==H and b==M and c==.84)
  w.follow=w.follow+1
  return true
 elseif name=="TASK::_HANDOVER_ITEM_TO_PED" then
  if h~=M or b~=H or c~=1 or sig~="h,h,i32->" then w.bad=true end
  w.given=w.given+1
  return not w.reject
 end
 w.bad=name
 return false
end
local function fixture(date)
 if w then
  companion.touch.reset()
  assert(not w.bad,tostring(w.bad))
 end
 w={items={[M]=0,[H]=0},disabled={},tips={},logs={},events={},created=0,detach=0,follow=0,given=0,ik=0,
  social=true,focus=H,hit=false,rt=0,r2=false,l2=false,visible=true,distance=.84,roll=0,speed=.65,travel=0,gap=.03,
  combat=false,entering=false,bound=true,permit=true,authorized=true,checking=false}
 diagnosticsClock=20;gameMinute=1500;dirty=false
 state={contact={id="one",points=85,personality="outgoing",matched=true}}
 activity={id="one",me=M,h=H,token="session1",proxy={},kind="hangout",phase="together",t=22}
 if date then activity.date={declined={}} end
 companion.me=M
 return activity,state.contact
end
local function step(dt,blocked)
 diagnosticsClock=diagnosticsClock+dt
 return companion.touch.tick(M,dt,blocked==true)
end

-- MODULES
do
 local drink=0x560BCF31
 local function masks(expected)
  for _,key in ipairs({"INPUT_ATTACK","INPUT_MELEE_ATTACK_LIGHT","INPUT_MELEE_ATTACK_HEAVY"}) do
   assert((w.disabled[key] or 0)==expected,"unexpected mask count for "..key)
  end
 end
 local function noCredit()
  assert(#w.events==0 and not state.contact.outingMemories and not dirty and not w.bad)
 end
 local function beginOffer()
  w.l2=true;w.items[M]=drink
  step(.01)
  assert(w.prompt and activity.motion=="offer")
 end
 local function beginWalk()
  step(.01);w.r2=true;step(.1);step(.1);step(.04)
  assert(w.ik==2 and activity.motion=="walk")
 end

 -- L2 has a valid offer before R2 goes down. The transfer owns this edge
 -- and the native receives no opportunity for a second, unmasked action.
 do
  local j=fixture()
  beginOffer()
  local original=companion.task
  local masked=false
  -- The offer already captured task. Renew the offer with an observed wrapper.
  w.l2=false;step(.03)
  companion.task=function(name,...)
   if name=="TASK::_HANDOVER_ITEM_TO_PED" then masked=w.disabled.INPUT_ATTACK==1 end
   return original(name,...)
  end
  w.l2=true;step(.2)
  w.r2=true;w.hit=true;step(.01)
  assert(masked and w.given==1 and j.motion=="gift" and w.ik==0 and w.follow==0)
  masks(1)
  w.l2=false;w.hit=false;step(.02);masks(2)
  w.items[M]=0;w.items[H]=drink;step(.02);masks(3)
  assert(#w.events==1 and w.events[1]=="giveDrink")
  step(.02);masks(4)
  assert(w.ik==0 and w.given==1 and not j.motion)
  w.r2=false;step(.02);masks(4)
  companion.task=original
 end
 do
  local j=fixture()
  step(.01)
  w.rt=.85;beginOffer();masks(1)
  w.l2=false;step(.02);masks(2)
  assert(not j.motion and w.given==0)
  step(.02,true);masks(3)
  step(.10);step(.10);step(.10);masks(6)
  assert(w.ik==0 and not j.motion)
  w.rt=0;step(.01);masks(6)
  noCredit()
 end
 for _,mode in ipairs({"outside","drive","vehicle","armed","otherFocus","noItem","blocked"}) do
  local j=fixture()
  step(.01)
  if mode=="outside" then activity=nil
  elseif mode=="drive" then j.ride="car";j.phase="riding"
  elseif mode=="vehicle" then w.inVehicle=true
  elseif mode=="armed" then w.armed=true
  elseif mode=="otherFocus" then w.l2=true;w.items[M]=drink;w.focus=ALT
  elseif mode=="noItem" then w.l2=true end
  w.r2=true
  for _=1,4 do step(.1,mode=="blocked") end
  masks(0)
  assert(w.ik==0 and w.given==0 and not j.motion and not w.prompt,mode)
  noCredit()
 end
 for _,mode in ipairs({"weapon","vehicle","ended"}) do
  local j=fixture()
  beginWalk()
  masks(3)
  if mode=="weapon" then w.armed=true
  elseif mode=="vehicle" then w.inVehicle=true
  else activity=nil end
  step(.01);masks(3)
  assert(not j.motion and w.ik==2)
  noCredit()
 end

 -- Change posture only 10 ms after a valid sample. No next-frame IK write.
 for _,mode in ipairs({"combat","danger","vehicle","item","otherItem","unreadable"}) do
  local j=fixture()
  beginWalk()
  if mode=="combat" then w.combat=true
  elseif mode=="danger" then w.danger="threat"
  elseif mode=="vehicle" then w.inVehicle=true
  elseif mode=="item" then w.items[M]=drink
  elseif mode=="otherItem" then w.items[H]=drink
  else w.items[H]=nil end
  step(.01)
  assert(w.ik==2 and w.follow==1 and not j.motion,mode)
  noCredit()
 end
 -- The two IK writes and the memory award are independent safety boundaries.
 for _,mode in ipairs({"otherArm","award","follow"}) do
  local j=fixture()
  local original=companion.task
  local revoke=false
  companion.task=function(name,sig,h,...)
   local ok=original(name,sig,h,...)
   if revoke and name=="PED::SET_IK_TARGET" and h==(mode=="otherArm" and H or M) then
    w.items[H]=drink
   end
   return ok
  end
  if mode=="follow" then
   revoke=true
   step(.01);w.r2=true;step(.1);step(.1);step(.04)
   assert(w.ik==2 and w.follow==0 and not j.motion)
  else
   beginWalk()
   for _=1,6 do step(.1) end
   local before=w.ik
   w.travel=.6;revoke=true;step(.02)
   assert(w.ik==before+(mode=="otherArm" and 1 or 2) and not j.motion)
  end
  companion.task=original
  noCredit()
 end

 -- A stale item or a rescinded option cannot detach an active formation.
 for _,mode in ipairs({"item","refused","receiver","object","unavailable"}) do
  local j=fixture()
  local group={}
  j.formation=group
  local raw,resolve=safe,N.resolve
  local ref=string.rep("I",16)
  if mode=="object" then
   N.resolve=function(name)
    if name=="TASK::_GET_ITEM_INTERACTION_ENTITY_FROM_PED" then return "0x0000000000000001" end
    return resolve(name)
   end
   safe=function(name,...)
    if name=="TASK::_GET_ITEM_INTERACTION_ENTITY_FROM_PED" then return ref end
    return raw(name,...)
   end
  end
  beginOffer()
  if mode=="item" then w.items[M]=234
  elseif mode=="refused" then w.social=false
  elseif mode=="receiver" then w.items[H]=234
  elseif mode=="object" then ref=string.rep("J",16)
  else w.noHandover=true end
  w.hit=true;step(.01)
  safe,N.resolve=raw,resolve
  assert(w.detach==0 and j.formation==group and w.given==0 and not j.motion and not w.prompt,mode)
  noCredit()
 end
 do
  local j=fixture()
  j.formation={}
  local original=companion.partner.detach
  companion.partner.detach=function(...)
   local ok=original(...)
   w.items[M]=123
   return ok
  end
  beginOffer();w.hit=true;step(.01)
  companion.partner.detach=original
  assert(w.detach==1 and not j.motion and j.nextWalk==0 and w.given==0)
  noCredit()
 end
 do
  local j=fixture()
  beginOffer();w.noRemove=true;w.hit=true;step(.01)
  assert(w.prompt and j.motion=="gift" and w.given==1)
  w.l2=false;w.noRemove=false;step(.01)
  assert(not w.prompt and w.given==1 and j.motion=="gift")
  step(.01,true)
  noCredit()
 end
 do
  local j=fixture()
  j.formation={}
  beginOffer()
  w.noRemove=true;w.l2=false;step(.01)
  w.l2=true;step(.2)
  assert(w.prompt and not j.motion and w.detach==0 and j.formation and j.nextWalk==0)
  w.noRemove=false;step(.01)
  assert(not w.prompt and not j.motion and w.given==0)
  noCredit()
 end
 print("PASS 2.9.11 input arbitration, physical safety, offer revalidation and cleanup")
end

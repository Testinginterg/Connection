-- Native path, with observed task state independent from the command result.
do
 local NONE=ZERO
 local function number(x)return type(x)=="number" and x>=0 end
 -- CAN_DIRECT
 local raw,dispatch=safe,companion.task
 local calls=0
 local function make(date)
  local j=fixture(date)
  w.cfg={[M]={[836]=true,[927]=false},[H]={[745]=false}}
  w.task=7;w.started=0;w.stop=0;w.writes=0;w.join=0;w.keep=false;w.final=1
  w.story=ZERO;w.noNative=false;w.switch=false;w.owned=true;w.player=M
  return j
 end
 local function press()
  step(.01);w.r2=true;step(.1);step(.1);step(.05)
 end
 local function release()
  w.r2=false;step(.02)
 end
 function N.resolve(name)
  if name==w.missing then return nil end
  return "0x1234567890123456"
 end
 companion.valid=function(p)return p==M or p==H or p==ALT end
 companion.owns=function(h)return h==H and w.owned end
 companion.formationAvailable=true
 companion.partner.walk=function(j,d,r,boarding,hand)
  assert(hand and not boarding and j==activity and d==companion and not j.formation)
  w.join+=1
  if w.pending then j.formation={pending=0} elseif not w.noGroup then j.formation={confirmed=true} end
 end
 safe=function(name,sig,h,b,...)
  if name=="PLAYER::PLAYER_PED_ID" then return w.player end
  if name=="PLAYER::_IS_SWITCH_PARTNER_ACTIVE" then return w.switch end
  if name=="PLAYER::_GET_PARTNER_PED" then return w.story end
  if name=="PED::GET_PED_GROUP_INDEX" then return ZERO end
  if name=="PED::IS_PED_A_PLAYER" or name=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" or name=="PED::_HAS_BUDDY_GROUP"
   or name=="PED::IS_PED_FLEEING" or name=="PED::_IS_PED_INTIMIDATED" or name=="PED::IS_PED_RESPONDING_TO_THREAT" then return false end
  if name=="TASK::GET_SCRIPT_TASK_STATUS" then
   assert(sig=="h,u32,b->i32" and h==H and b==0x3C and (...)==false)
   return w.task
  end
  if name=="PED::GET_PED_CONFIG_FLAG" then
   assert(sig=="h,i32->b")
   if w.glitch then return nil end
   return w.cfg[h][b]
  end
  return raw(name,sig,h,b,...)
 end
 companion.safe=safe
 companion.task=function(name,sig,h,b,...)
  if name=="PED::SET_PED_CONFIG_FLAG" then
   assert(sig=="h,i32,b->" and w.cfg[h][b]~=nil and type((...))=="boolean")
   if w.fail==b then return false end
   w.cfg[h][b]=(...)
   w.writes+=1
   return true
  end
  if name=="PED::_SET_PED_KEEP_PARTNER_MOTION" then
   assert(sig=="h,b->" and w.owned and h==H)
   w.keep=b
   return true
  end
  if name=="TASK::TASK_FOLLOW_AND_CONVERSE_WITH_PED" then
   assert(sig=="h,h,b,b,f32,f32,u64,f32,f32,f32,f32,i32,h->" and h==H and b==M)
   local a,c,d,e,f,g,i,k,l,m,n=...
   assert(not a and not c and d==-1 and e==.25 and f==0x680 and g==0 and i==0 and k==1.5 and l==2 and m==4 and n==ZERO)
   assert(w.cfg[M][927] and not w.cfg[M][836] and w.cfg[H][745] and not w.switch and w.task==7)
   w.started+=1;calls+=1
   if w.failed then return false end
   w.task=w.final
   return true
  end
  if name=="TASK::TASK_STAND_STILL" then
   assert(h==H and b<=250 and (w.task==1 or w.task==0 or w.queued))
   w.stop+=1
   if not w.delay then w.task=7 end
   return true
  end
  return dispatch(name,sig,h,b,...)
 end
 local function restored()
  assert(w.cfg[M][927]==false and w.cfg[M][836] and not w.cfg[H][745] and not w.keep and not w.bad)
 end
 for _,kind in ipairs({"date","hangout","existing","ungrouped","ambient"}) do
  local j=make(kind=="date")
  if kind=="existing" then j.formation={confirmed=true}
  elseif kind=="ungrouped" then w.noGroup=true
  elseif kind=="ambient" then w.owned=false end
  press()
  assert(w.started==1 and j.motion=="walk" and w.detach==0 and w.keep==w.owned)
  assert(w.join==(kind=="existing" and 0 or 1))
  assert(companion.touch.ownsFollow(j) and canDirect(j,companion)==true)
  assert(canDirect(table.clone(j),companion)==false,"unrelated task exemption")
  for i=1,20 do w.travel+=.055;step(.05) end
  assert(w.started==1 and w.ik==0 and w.follow==0 and j.walkRemembered and #w.events==1)
  for i=1,25 do w.speed=0;step(.05) end
  release()
  restored()
  assert(not j.motion and w.stop==1 and #w.events==1 and not companion.touch.ownsFollow(j))
 end
 for _,mode in ipairs({"failed","unreadable","write","missing","idle","slip","delay","pending"}) do
  local j=make()
  if mode=="failed" then w.failed=true
  elseif mode=="unreadable" then w.cfg[H][745]=nil
  elseif mode=="write" then w.fail=927
  elseif mode=="missing" then w.missing="TASK::TASK_FOLLOW_AND_CONVERSE_WITH_PED"
  elseif mode=="idle" then w.final=7
  elseif mode=="pending" then w.final=7
  else w.gap=.21;w.delay=mode=="delay" end
  press()
  if mode=="pending" then
   step(.2);assert(not j.walkRemembered and w.ik==0)
   w.task=0;step(.1);w.task=1;step(.1)
   assert(companion.touch.ownsFollow(j) and w.ik==0)
  else
   for i=1,38 do
    if w.delay and w.stop==1 then
     assert(canDirect(j,companion)==nil,"should wait while releasing")
     w.task=7;w.delay=false
    end
    step(.1)
   end
   assert(w.ik>0 and w.follow>0 and w.started<=1 and not j.walkRemembered,mode)
  end
  release()
  if mode~="unreadable" then restored() end
 end
 for _,mode in ipairs({"phone","release","stolen","swapped","flag","foreign","otherTask","missingStatus","group","combat","unload","handsBusy"}) do
  local j=make()
  if mode=="foreign" then w.task=1
  elseif mode=="missingStatus" then w.task=nil end
  press()
  if mode=="foreign" or mode=="missingStatus" then
   assert(w.started==0 and w.ik==0 and w.join==0 and w.writes==0)
   assert(canDirect(j,companion)~=true)
  else
   assert(w.started==1,mode..' / '..table.concat(w.logs,' | '))
   if mode=="stolen" then w.authorized=false
   elseif mode=="swapped" then j.token="replacement"
   elseif mode=="group" then w.authorized=false;j.formation={}
   elseif mode=="flag" then w.cfg[M][927]=false
   elseif mode=="release" then w.r2=false
   elseif mode=="combat" then w.combat=true
   elseif mode=="handsBusy" then w.items[M]=123
   elseif mode=="otherTask" then w.task=7;w.r2=false end
   if mode=="unload" then companion.touch.reset() else step(.05,mode=="phone") end
   assert(not j.motion and not j.walkRemembered and w.ik==0 and w.follow==0 and not w.cfg[M][927] and w.cfg[M][836],mode)
   if mode=="stolen" or mode=="swapped" or mode=="group" or mode=="otherTask" or mode=="combat" then
    assert(w.stop==0,mode)
   else restored() end
  end
 end
 do
  local j=make()
  press()
  w.glitch=true;release()
  assert(w.cfg[M][927] and not w.cfg[M][836] and w.cfg[H][745])
  step(.05);w.glitch=false
  for i=1,4 do step(.05) end
  restored()
  assert(not j.motion and not j.walkRemembered)
 end
 do
  local j=make()
  w.final=7;w.queued=true
  press();release()
  assert(w.stop==1 and not j.motion)
  restored()
 end
 do
  local j=make()
  w.delay=true;w.gap=.22
  press()
  for i=1,14 do step(.1) end
  assert(w.stop==1 and w.detach==0 and w.ik==0 and j.motion=="walk")
  local ok,why=canDirect(j,companion)
  assert(ok==nil and why=="releasing walk")
  w.task=7;step(.1)
  assert(w.detach==1 and w.ik==2 and j.motion=="walk")
  release();restored()
 end
 for _,mode in ipairs({"lostMatch","declined","lowScore","archived"}) do
  local j=make(true)
  press()
  if mode=="lostMatch" then state.contact.matched=false
  elseif mode=="declined" then j.date.declined.hands=true
  elseif mode=="lowScore" then state.contact.points=54
  else state.contact.archived=true end
  step(.01)
  assert(w.stop==1 and not j.motion and w.ik==0 and not j.walkRemembered,mode)
  restored()
 end
 do
  local j=make()
  w.cfg[H][745]=true;w.cfg[M][836]=false
  press();release()
  assert(w.started==1 and w.writes==2 and not w.cfg[M][927] and not w.cfg[M][836] and w.cfg[H][745])
 end
 for _,mode in ipairs({"accepted","released","replaced","timeout"}) do
  local j=make()
  w.pending=true
  press();j.phase="waiting"
  assert(w.join==1 and w.started==0 and w.writes==0)
  for _=1,3 do step(.1) end
  if mode=="released" then release()
  elseif mode=="timeout" then for _=1,20 do step(.1) end
  elseif mode=="replaced" then j.proxy={} end
  j.formation.confirmed=true;j.formation.pending=nil;j.phase="together"
  step(.1)
  if mode=="accepted" then
   assert(w.started==1 and w.join==1 and companion.touch.ownsFollow(j))
  else assert(w.started==0 and w.writes==0 and not j.motion,mode) end
  release()
  restored()
 end
 do
  local j=make()
  w.distance=3.6
  press()
  assert(w.started==0 and w.join==0 and w.follow==1 and j.motion=="walk","trailing partner never approached")
  release()
  assert(not j.motion and not j.walkRemembered)
 end
 assert(calls>=12 and not w.bad)
 print("PASS native gait, task ownership, contact, handback, rollback, missed starts and fallback")
end

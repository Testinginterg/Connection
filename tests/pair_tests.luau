-- Isolated with the controls fixture and the actual touch modules.
do
 local DRINK=0x560BCF31
 local make,exists,pressed,remove=promptAPI.on,promptAPI.exists,promptAPI.pressed,promptAPI.remove
 local basePos=pos
 function promptAPI.on(...)
  if w.promptID==0 then return 0 end
  local id=make(...)
  if w.promptID then w.prompt.id=w.promptID;return w.promptID end
  return id
 end
 function promptAPI.exists(id)
  if id==0 then w.bad="zero is not a live prompt" end
  return exists(id)
 end
 function promptAPI.pressed(id)
  if id==0 then w.bad="polled invalid prompt" end
  if id==w.promptID then w.polled=true end
  return pressed(id)
 end
 function promptAPI.remove(id)
  if id==0 then w.bad="removed invalid prompt" end
  return remove(id)
 end
 vise.input.pad_is_down=function(k)return k=="DPAD_RIGHT" and w.dpad==true end
 vise.input.is_down=function(k)return k==71 and w.key==true end
 vise.input.pad_just_pressed=function(k)return k=="DPAD_RIGHT" and w.dpadEdge==true end
 vise.input.just_pressed=function(k)return k==71 and w.keyEdge==true end
 pos=function(h)
  if w.dy and h==H then return 100,40+w.dy,5 end
  return basePos(h)
 end
 local function tick(n)
  for _=1,n or 1 do
   step(.05)
   w.dpadEdge=nil;w.keyEdge=nil
   assert(not w.bad,tostring(w.bad))
  end
 end
 local function offer(id)
  local j=fixture()
  w.promptID=id;w.l2=true;w.items[M]=DRINK
  return j
 end
 local function confirm()
  assert(w.given==1 and activity.motion=="gift" and not w.prompt,"expected a single transfer")
  assert(#w.events==0 and not dirty,"task submission alone gave credit")
  w.items[M]=0;w.items[H]=DRINK
  tick(20)
  assert(w.given==1 and #w.events==1 and w.events[1]=="giveDrink","duplicate or missing gift")
 end
 -- A prompt can exist without being visible. The fallback is available
 -- even then, and the helper and manual action share one neutral latch.
 for _,id in ipairs({37,-173,0}) do
  for _,button in ipairs({"key","dpad"}) do
   local j=offer(id)
   w[button]=true;w[button.."Edge"]=true
   tick(18)
   assert(j.motion=="offer" and w.given==0,"held action leaked into a new prompt")
   if id~=0 then
    assert(w.prompt and w.prompt.id==id and w.polled,"signed native ID was ignored")
   else
    assert(not w.prompt and #w.tips>0,"zero ID needs fallback")
   end
   w[button]=false;tick(2)
   w[button]=true;w[button.."Edge"]=true
   tick();confirm()
  end
 end
 do
  offer(-35);tick(18)
  w.key=true;w.dpad=true;w.keyEdge=true;w.dpadEdge=true;w.hit=true
  tick();confirm()
 end
 -- A close, visible companion directly ahead can be recognized even
 -- when the game supplies no lock. Never replace an explicit other lock.
 do
  local j=offer(18)
  w.focus=nil;w.dy=1.25;w.distance=1.25
  tick(18)
  assert(j.motion=="offer" and w.prompt and w.prompt.h==H,"missing close partner offer")
  w.dpad=true;w.dpadEdge=true
  tick();confirm()
 end
 for _,reason in ipairs({"behind","far","other","invalid","occluded","foreign","stale","missingPlayer","missingGuest","noOption"}) do
  local j=offer(28)
  w.focus=nil;w.dy=1.2;w.distance=1.2
  if reason=="behind" then w.dy=-1.2
  elseif reason=="far" then w.dy=3.2;w.distance=3.2
  elseif reason=="other" then w.focus=ALT
  elseif reason=="invalid" then w.invalid=true
  elseif reason=="occluded" then w.visible=false
  elseif reason=="foreign" then w.authorized=false
  elseif reason=="stale" then w.stale=true
  elseif reason=="missingPlayer" then w.items[M]=nil
  elseif reason=="missingGuest" then w.items[H]=nil
  else w.social=false end
  tick(18)
  w.hit=true;w.key=true;w.keyEdge=true;tick()
  assert(not j.motion and not w.prompt and w.given==0 and #w.events==0,"unsafe offer / "..reason)
 end
 -- A visible offer does not permit a write if the world changes
 -- immediately before selection, even inside the item polling interval.
 for _,change in ipairs({"other","occluded","revoked","playerItem","guestItem","newProxy"}) do
  local j=offer(-25)
  j.formation={}
  tick(18)
  assert(j.motion=="offer" and w.prompt,"offer not acquired / "..change)
  if change=="other" then w.focus=ALT
  elseif change=="occluded" then w.visible=false
  elseif change=="revoked" then w.permit=false
  elseif change=="playerItem" then w.items[M]=nil
  elseif change=="guestItem" then w.items[H]=nil
  else j.proxy={} end
  w.key=true;w.keyEdge=true;w.hit=true;tick()
  assert(not j.motion and not w.prompt and w.given==0 and w.detach==0 and #w.events==0,
   "stale offer consumed / "..change)
 end
 -- Use adverse odds in both worlds. Only the temporary test contact
 -- should agree automatically, and the normal safety checks still apply.
 for _,mode in ipairs({"real","trial","foreign","incomplete"}) do
  local j=fixture(true)
  if mode~="real" then state._trial="temporary" end
  if mode=="foreign" then w.authorized=false end
  if mode=="incomplete" then w.items[H]=nil end
  w.roll=.999;tick();w.rt=.91;tick(8)
  if mode=="trial" then
   assert(j.walkAgreed and j.motion=="walk" and w.ik>0 and not j.handDeclined,"test contact declined")
   w.rt=0;tick();assert(not j.motion,"R2 release missed")
  elseif mode=="real" then
   assert(j.handDeclined and j.date.declined.hands and w.ik==0 and not j.motion,"normal choice bypassed")
  else
   assert(w.ik==0 and not j.motion and w.follow==0 and #w.events==0,"test bypassed safety / "..mode)
  end
 end
 print("PASS signed, missing and hidden prompts, manual input, focus safety and trial R2")
end

do
 local axis=vise.input.pad_axis
 vise.input.pad_axis=function(k)return if k=="RIGHT_TRIGGER" then w.axis else 0 end
 local j=fixture()
 w.axis=0;step(.05)
 w.axis=.65;for _=1,6 do step(.05) end
 assert(j.motion=="walk" and w.ik>0,"axis alias ignored")
 w.axis=.24;step(.05)
 assert(j.motion=="walk","analog flutter cancelled the walk")
 w.axis=0;step(.05)
 assert(not j.motion and not j.walkRemembered)
 vise.input.pad_axis=axis
 local raw=safe
 safe=function(name,sig,h,b,...)
  if name=="TASK::GET_ITEM_INTERACTION_ITEM_ID" and b==false then return w.second[h] end
  return raw(name,sig,h,b,...)
 end
 for _,mode in ipairs({"secondary","conflict","unreadable","guest","changed"}) do
  local pair=fixture()
  w.l2=true
  w.second={[M]=123,[H]=0}
  if mode=="conflict" then w.items[M]=45
  elseif mode=="unreadable" then w.items[M]=nil
  elseif mode=="guest" then w.second[H]=321 end
  step(.05)
  if mode=="changed" then w.second[M]=456 end
  w.hit=true;step(.05)
  if mode=="secondary" then
   assert(w.given==1 and pair.motion=="gift")
   w.second[M]=0;w.second[H]=123;step(.05)
   assert(#w.events==1 and w.events[1]=="gift")
  else
   assert(w.given==0 and #w.events==0,mode)
  end
  assert(not w.bad)
 end
 safe=raw
 print("PASS analog hold, alternate item view, stale and conflicting reads")
end

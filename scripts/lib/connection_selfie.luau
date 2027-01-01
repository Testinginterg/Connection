-- Native selfie companion pose controller. Uses finite, additive partner-only
-- poses rather than taking camera ownership or starting another scene.
local M={}
local function quat(axis,a)
 local q={x=0,y=0,z=0,w=math.cos(a/2)};q[axis]=math.sin(a/2);return q
end
local poses={
 {skel_head={rot=quat("z",0.10)}},
 {skel_head={rot=quat("z",-0.16)},skel_r_forearm={rot=quat("z",-0.55)},skel_r_hand={rot=quat("x",0.12)}},
 {skel_head={rot=quat("z",0.12)},skel_l_forearm={rot=quat("z",0.45)},skel_l_hand={rot=quat("x",-0.10)}}
}
function M.new() return {id=nil,index=0,opened=false,active=false,age=0,checkAge=99,allowed=false} end
function M.arm(s,id) s.id=id;s.index=0;s.opened=false;s.active=false;s.age=0;s.checkAge=99;s.allowed=false end
function M.cancel(s) s.id=nil;s.active=false;s.opened=false;s.index=0;s.allowed=false end
function M.onCheck(s,allowed) s.allowed=allowed==true;s.checkAge=0 end
function M.tick(s,dt,driver)
 if not s.id then return end
 s.age+=dt;s.checkAge+=dt
 local h=driver.partner(s.id)
 if not h or s.age>120 then M.cancel(s);return end
 if not driver.selfie() then
  if s.opened then M.cancel(s) end
  return
 end
 if not s.opened then s.opened=true;driver.hint();driver.check();s.checkAge=99 end
 if s.checkAge>0.6 then driver.check() end
 if driver.pressed() then
  if s.allowed and s.checkAge<1.0 then s.index=s.index%#poses+1;s.active=true;driver.face(h)
  else driver.unavailable() end
 end
 if s.active and s.allowed and s.checkAge<1.0 then
  if not driver.apply(h,poses[s.index]) then M.cancel(s);driver.unavailable() end
 end
end
return M

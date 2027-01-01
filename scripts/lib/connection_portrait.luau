-- A pending job keeps only live session references. Never persist it.
local P = {}
local HEAD, HIPS = 0x34C53E77, 0x8133DE19 - 4294967296
local bx, by = buffer.create(8), buffer.create(8)
local serial, lastCapture = 0, -1e9
local function number(x)
    return type(x) == "number" and x > -1e8 and x < 1e8
end
local function xyz(x,y,z)
    return number(x) and number(y) and number(z)
end
-- Report one reason at a time. The diagnostic keys are fixed strings, never
-- actor handles, paths or contact data. Actual capture attempts are already
-- throttled separately, so rejection chatter must not swallow their errors.
local nextReport, reported = -1e9, {}
local function report(now, why, capture)
    if not vise or type(vise.log)~="function" or not number(now) then return end
    if not capture then
        if now<nextReport or now<(reported[why] or -1e9) then return end
        nextReport,reported[why]=now+3,now+20
    end
    pcall(vise.log,"[ConnectionPhoto] "..why)
end
local function captureReason(reason)
    if type(reason)~="string" then return "unknown error" end
    -- Keep only short, printable API diagnostics. Suppress paths and payloads.
    if #reason==0 or #reason>120 or reason:find("[^ -~]") or reason:find("[/\\]") then
        return "detail suppressed"
    end
    return reason
end
local function call(name,sig,...)
    if not vise.native or type(vise.native.call)~="function" then return nil end
    local ok,x,y,z = pcall(vise.native.call,name,sig,...)
    if ok then return x,y,z end
    return nil
end
local function project(x,y,z,w,h)
    if not xyz(x,y,z) then return nil end
    buffer.writef32(bx,0,-1)
    buffer.writef32(by,0,-1)
    if call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD","v3,buf,buf->b",x,y,z,bx,by) ~= true then return nil end
    local a,b = buffer.readf32(bx,0), buffer.readf32(by,0)
    if not number(a) or not number(b) or a<=0 or a>=1 or b<=0 or b>=1 then return nil end
    return a*w,b*h
end
local function bone(h,id)
    local x,y,z=call("PED::GET_PED_BONE_COORDS","h,i32,v3->v3",h,id,0,0,0)
    if xyz(x,y,z) and (x~=0 or y~=0 or z~=0) then return x,y,z end
    return nil
end
local function sample(h,me)
    if not vise or not vise.screen or type(vise.screen.capture_png)~="function" then return nil,"capture API unavailable" end
    if not vise.ui or type(vise.ui.viewport_size)~="function" then return nil,"viewport unavailable" end
    local ok,w,v=pcall(vise.ui.viewport_size)
    if not ok or not number(w) or not number(v) or w<640 or v<360 or w>16384 or v>16384 then return nil,"viewport invalid" end
    local flags=call("MISC::_GET_PAUSE_STATE_FLAGS","->i32")
    if not number(flags) then return nil,"pause flags unavailable" end
    if flags~=0 then return nil,"pause flags active" end
    if call("CAMERA::IS_SCREEN_FADED_IN","->b")~=true then return nil,"screen not faded in" end
    if call("ENTITY::IS_ENTITY_ON_SCREEN","h->b",h)~=true then return nil,"actor not on screen" end
    if call("ENTITY::IS_ENTITY_VISIBLE","h->b",h)~=true then return nil,"actor not visible" end
    if call("ENTITY::IS_ENTITY_OCCLUDED","h->b",h)~=false then return nil,"occlusion check failed" end
    if call("PED::IS_PED_ON_FOOT","h->b",h)~=true then return nil,"actor not on foot" end
    if call("PED::IS_PED_RAGDOLL","h->b",h)~=false then return nil,"ragdoll check failed" end
    if call("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",h,me,true,true)~=true then return nil,"no line of sight" end
    local x,y,z=bone(h,HEAD)
    local a,b,c=bone(h,HIPS)
    if not x then return nil,"head bone unavailable" end
    if not a then return nil,"pelvis bone unavailable" end
    if z-c<0.43 or z-c>1.14 or (x-a)^2+(y-b)^2>0.12 then return nil,"posture not upright" end
    local cx,cy,cz=call("CAMERA::GET_FINAL_RENDERED_CAM_COORD","->v3")
    local fx,fy=call("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",h)
    if not xyz(cx,cy,cz) then return nil,"camera unavailable" end
    if not number(fx) or not number(fy) then return nil,"actor direction unavailable" end
    local dx,dy=cx-x,cy-y
    local r=math.sqrt(dx*dx+dy*dy)
    if r<0.65 or r>7 then return nil,"outside camera range" end
    if math.abs(cz-z)>r*0.7 then return nil,"camera angle too steep" end
    if dx*fx+dy*fy < r*0.78 then return nil,"not facing camera" end
    local hx,hy=project(x,y,z,w,v)
    local px,py=project(a,b,c,w,v)
    if not hx or not px then return nil,"actor projection failed" end
    local span=py-hy
    local size=math.floor(span*0.46)
    if size<48 then return nil,"face too small" end
    if size>math.min(v*0.24,w*0.21,512) then return nil,"face too large" end
    if math.abs(hx-px)>span*0.35 then return nil,"projection tilted" end
    local left,top=math.floor(hx-size*0.5),math.floor(hy-size*0.46)
    if left<w*0.12 or left+size>w*0.84 or top<v*0.09 or top+size>v*0.71 then return nil,"crop near HUD or edge" end
    -- Require a valid player head projection too. Skip uncertain/first-person views.
    local mx,my,mz=bone(me,HEAD)
    local ux,uy=project(mx,my,mz,w,v)
    if not ux then return nil,"player head projection failed" end
    local pad=math.max(size*0.65,v*0.095)
    if ux>left-pad and ux<left+size+pad and uy>top-pad and uy<top+size+pad then return nil,"player head overlap" end
    return {hx=hx,hy=hy,px=px,py=py,w=w,h=v,
        crop={x=left,y=top,w=size,h=size,max_width=256,max_height=256}}
end
local function stable(a,b)
    if not a or a.w~=b.w or a.h~=b.h then return false end
    local d=math.max(3,b.crop.w*0.06)
    return math.abs(a.hx-b.hx)<=d and math.abs(a.hy-b.hy)<=d
        and math.abs(a.px-b.px)<=d and math.abs(a.py-b.py)<=d
end
function P.new() return {} end
function P.cancel(s) s.job=nil end
function P.queue(s,c,h,me,now)
    if not number(now) or not h or not me or h==me or type(c)~="table"
        or type(c.id)~="string" or c.id=="" then return false end
    if s.job and s.job.id==c.id and s.job.h==h and s.job.me==me and s.job.untilTime>now then return true end
    s.job={id=c.id,h=h,me=me,next=now,untilTime=now+15,attempts=0}
    return true
end
function P.tick(s,now,blocked,me,liveFor)
    local j=s.job
    if not j then return nil end
    if not number(now) or now>=j.untilTime or j.me~=me then
        report(now,if j.me~=me then "player changed" else "request expired")
        P.cancel(s);return nil
    end
    if blocked~=false then j.anchor=nil;report(now,"gameplay blocked");return nil end
    if now<j.next or now<lastCapture+10 then return nil end
    j.next=now+0.12
    if liveFor(j.id,me)~=j.h then P.cancel(s);report(now,"lost exact actor");return nil end
    local f,why=sample(j.h,me)
    if not f then j.anchor=nil;report(now,why);return nil end
    if not stable(j.anchor,f) or now-j.last>0.40 then
        if j.anchor then report(now,"unstable framing") end
        j.anchor=f;j.last=now;j.samples=1;return nil
    end
    j.last=now;j.samples+=1
    if j.samples<3 then return nil end
    if liveFor(j.id,me)~=j.h then P.cancel(s);report(now,"lost exact actor");return nil end
    if not vise.time then P.cancel(s);report(now,"clock unavailable");return nil end
    local ok,t=pcall(vise.time.clock)
    if not ok or not number(t) or t<0 then P.cancel(s);report(now,"invalid clock");return nil end
    serial+=1
    local name=string.format("p%.0f_%d.png",math.floor(t*1000),serial)
    lastCapture=now
    local success,written,w,h=pcall(vise.screen.capture_png,"connection/photos/"..name,f.crop)
    if success and written==true and number(w) and number(h) and w==h and w>=48 and w<=math.min(256,f.crop.w) then
        P.cancel(s)
        if liveFor(j.id,me)==j.h then
            report(now,"portrait saved",true)
            return j.id,name
        end
        report(now,"ignored capture after target changed",true)
        return nil
    end
    if not success then report(now,"capture error: "..captureReason(written),true)
    elseif written~=true then report(now,"capture failed: "..captureReason(w),true)
    else report(now,"capture returned unexpected dimensions",true) end
    j.anchor=nil;j.attempts+=1
    if j.attempts>=3 then P.cancel(s) else j.untilTime=now+13 end
    return nil
end
return P

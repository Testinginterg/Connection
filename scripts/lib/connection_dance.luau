-- VISE event client. No invitation is sent until the original actor is focused.
local Dance={}
local reasons={
 [0]="Dance link unavailable. Use L2 + Triangle or LT + Y in a dance area.",
 [3]="They declined. Give them a few minutes.",
 [4]="Dance cancelled. Your target changed.",
 [5]="Dancing is unavailable here.",
 [6]="They already declined. Try again later.",
 [7]="A dance is already in progress.",
 [8]="Dance ended.",
 [10]="No dance prompt for this person. Check the location and target.",
 [11]="Dance invitation cancelled."
}
function Dance.new()return {seq=0}end
local function send(j,action)
 pcall(vise.events.emit,"connection.dance.request",{key=j.key,actor=j.actor,player=j.player,action=action})
end
function Dance.arm(s,id,h,me,now,encode)
 if s.job or not h or not me or h==me then return false end
 s.seq+=1
 local key=string.format("%08x%08x%08x%08x",math.floor(now*1000)%4294967296,s.seq%4294967296,math.floor(vise.time.clock()*1000)%4294967296,math.random(1,99999999))
 s.job={id=id,h=h,me=me,actor=encode(h),player=encode(me),key=key,state=-1,untilTime=now+8,next=now}
 return true
end
function Dance.reply(s,e)
 local j=s.job
 if not j or not j.sent or type(e)~="table" or j.key~=e.key or type(e.state)~="number" or e.state%1~=0 or e.state<0 or e.state>11 then return end
 if j.accepted and e.state==1 then return end
 j.reply=e
end
function Dance.cancel(s)
 if s.job and s.job.sent and not s.job.accepted then send(s.job,"cancel") end
 s.job=nil
end
function Dance.tick(s,now,me,focused,live,blocked,notice)
 local j=s.job;if not j then return false end
 local function endJob(reason)Dance.cancel(s);if reason and not blocked then notice(reason) end;return false end
 if me~=j.me or (not j.accepted and (blocked or live~=j.h or focused and focused~=j.h)) then return endJob(reasons[4]) end
 if not j.sent then
  if now>=j.untilTime then return endJob("Dance invitation expired.") end
  if focused==j.h then
   j.sent=true;j.next=now+0.2;j.untilTime=now+3
   send(j,"ask")
  end
  return true
 end
 if j.reply then
  local e=j.reply;j.reply=nil
  if reasons[e.state] then return endJob(reasons[e.state]) end
  if e.state==2 or e.state==9 then
   if not j.accepted then vise.log("[ConnectionDance] accepted "..j.id) end
   j.accepted=true;j.untilTime=now+4
   if e.state==9 and j.state~=9 then vise.log("[ConnectionDance] dancing "..j.id) end
   j.ms=type(e.ms)=="number" and e.ms or 0
  end
  j.state=e.state
 end
 if now>j.untilTime then return endJob(reasons[0]) end
 if now>=j.next then send(j,"poll");j.next=now+(if j.accepted then 0.5 else 0.2) end
 return true
end
return Dance

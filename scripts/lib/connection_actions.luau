-- Street actions are pure data. Never present a pending pickup as an immediate start.
local M={}
local pages={date=true,idea=true,together=true,root=true,talk=true,lines=true,conversation=true,topics=true,more=true,last=true,
 activities=true,extras=true,plans=true}
function M.isPage(action) return pages[action]==true end
function M.build(c,page,returning,ctx)
 local items={}
 local activity,Core=ctx.activity,ctx.core
 local function add(label,action) table.insert(items,{label=label,action=action}) end
 local mine=activity and activity.id==c.id
 local canHang=not activity and Core.can(c,"hangout") and not Core.planPending(c)
 local scheduled=c.meeting~=nil and c.meeting~=false
 local canJoin=canHang and (not scheduled or ctx.canJoin==true)
 local canPlan=canHang and not scheduled and not c.plan and ctx.canPlan~=false
  and ctx.clock-(c.lastPlan or -1000)>=30
 local planLabel=if mine then (if ctx.date then "End date" elseif activity.kind=="drive" then "End drive" else "End hangout")
  elseif not activity and (c.plan or scheduled) then "Manage plan"
  elseif canPlan then "Make plans" else nil
 local selfie=Core.can(c,"selfie")
 local photoLabel=if selfie then "Take selfie together" elseif ctx.canPhoto then
  (if c.portrait then "Update profile photo" else "Take profile photo") else nil
 -- Only the active contact owns movement controls. End also stays on the root.
 local onFoot=mine and (activity.kind=="hangout" or activity.kind=="drive")
  and activity.phase~="riding" and activity.phase~="boarding" and activity.phase~="leaving"
  and activity.phase~="driving" and activity.phase~="ended"
 local regroup=onFoot and type(ctx.relaxed)=="boolean"
 local canWait=onFoot and ctx.canWait==true and type(ctx.waiting)=="boolean"
 local extras=(regroup and photoLabel~=nil) or (canWait and (regroup or photoLabel~=nil))
 local title=c.name
 if page=="date" then
  title="Date"
  if ctx.date then
   if ctx.date.event then add(ctx.date.event.title,"idea") end
   if ctx.date.scenes and #ctx.date.scenes>0 then add("Together","together") end
  end
  add("Activities","activities")
  add("Back","root")
 elseif page=="idea" then
  local e=ctx.date and ctx.date.event
  title=e and e.title or "Date"
  if e then
   add(e.label,"date|do|"..e.id)
   if e.altLabel then add(e.altLabel,"date|alt|"..e.id) end
   add("Skip this idea","date|skip|"..e.id)
  end
  add("Back","date")
 elseif page=="together" then
  title="Together"
  for _,r in ipairs(ctx.date and ctx.date.scenes or {})do
   add(r.label,"date|scene|"..r.id)
  end
  add("Back","date")
 elseif page=="plans" then
  title="Plans"
  if canPlan or (canJoin and c.plan=="hangout") then add("Hang out","hangout") end
  if canPlan or (canJoin and c.plan=="drive") then add("Go for a drive","drive") end
  if not activity and (c.plan or scheduled) then add("Cancel plan","cancelPlan") end
  add("Back",if extras then "extras" else "activities")
 elseif page=="talk" or page=="lines" or page=="conversation" or page=="topics" or page=="more" or page=="last" then
  title="Talk"
  local topics={}
  for _,k in ipairs({"music","food","sports","cars","travel","movies"}) do
   if ctx.reviewed and ctx.reviewed(k) then table.insert(topics,k) end
  end
  local follow=ctx.playerModel=="0xFBF1DAE41545B75D"
  if page=="talk" then
   add("Small talk","small")
   add("More lines","lines")
   add("Say goodbye","goodbye")
   add("Back","root")
  elseif page=="lines" then
   title="More lines"
   add("Say hello","greet")
   add("Say thanks","thanks")
   if follow and #topics>0 then add("Keep talking","conversation")
   elseif follow then add("Follow up","followup")
   elseif #topics>0 then add("Topics","topics") end
   add("Back","talk")
  elseif page=="conversation" then
   title="Keep talking"
   if follow then add("Follow up","followup") end
   if #topics>0 then add("Topics","topics") end
   add("Back","lines")
  else
   title="Topics"
   local start=if page=="topics" then 1 elseif page=="more" then 3 else 5
   for i=start,math.min(start+1,#topics) do
    local k=topics[i];add(string.upper(string.sub(k,1,1))..string.sub(k,2),"topic:"..k)
   end
   if #topics>start+1 then add("More",if start==1 then "more" else "last") end
   add("Back",if start==1 then (if follow then "conversation" else "lines") elseif start==3 then "topics" else "more")
  end
 elseif page=="activities" or page=="extras" then
  title="Activities"
  if page=="activities" then
   add("Dance together","dance")
   if regroup and type(ctx.leisure)=="string" and ctx.leisure~="" then title=ctx.leisure end
   if canWait then add(if ctx.waiting then "Come along" else "Wait here",if ctx.waiting then "comeAlong" else "waitHere") end
  end
  if regroup and page==(if canWait then "extras" else "activities") then
   add(if ctx.relaxed then "Stay together" else "Let them mingle","regroup")
  end
  if extras and page=="activities" then add("More activities","extras")
  else
   if planLabel then add(planLabel,if mine then "cancelPlan" else "plans") end
   if photoLabel then add(photoLabel,if selfie then "selfie" else "portrait") end
  end
  add("Back",if page=="extras" then "activities" elseif ctx.date then "date" else "root")
 else
  if ctx.canTalk then add("Talk","talk") end
  if ctx.date then add(if ctx.date.event then "Date ideas" else "Date","date") else add("Activities","activities") end
  if mine then add(planLabel,"cancelPlan")
  elseif not activity and (c.plan or scheduled) then
   if canJoin and (c.plan=="drive" or c.plan=="hangout") then
    add(if c.dateAccepted then "Start date" elseif c.plan=="drive" then "Start drive" else "Start hangout",c.plan)
   end
  elseif canPlan and c.dateAccepted then add("Start date","hangout")
  elseif not c.matched and (not c.attempted or c.archived) then add(if c.archived then "Reconnect" else "Exchange numbers","contact")
  elseif Core.can(c,"ask") and not c.dateAccepted and not Core.planPending(c) and ctx.clock-(c.lastInvite or -1000)>=300 then add("Ask out","ask") end
  add("Close","close")
 end
 local first=1
 if returning then
  for i,row in ipairs(items) do if row.action==returning then first=i;break end end
 end
 return items,title,first
end
return M

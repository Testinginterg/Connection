-- Date opportunities are ephemeral. The profile stores only verified outcomes.
local Events=require("connection_date_events")
local Dates={}
local scenes={
 {id="hands",label="Offer your hand",level=55},
 {id="hug",label="Ask for a hug",level=60},
 {id="kiss",label="Ask for a kiss",level=75},
}
local names={hands="Held hands",hug="Shared a hug",kiss="Shared a kiss",selfie="Posed together",
 dance="Danced together",talk="Had a conversation",drink="Stopped for a drink",sit="Found a seat",lean="Enjoyed the view",relax="Took a break"}
local function sceneByName(id)
 for _,row in ipairs(scenes)do if row.id==id then return row end end
end
local function refresh(j,d)
 d.options={};d.recommended=nil
end
function Dates.begin(j,c)
 if not j or not c or not c.matched or c.dateAccepted~=true then return end
 j.name=c.name
 j.date={ready=5,used={},cool={},history={},options={},probe=0,scan=0,invite=0,
  declined={},done={},status="Stop together on foot for date ideas."}
end
local function retire(j,d,delay)
 d.ready=j.t+delay;d.offer=nil;d.ticket=nil;d.expires=nil
end
local function release(j,d)
 j.dateWorld=nil
 d.work=nil;d.probe=0;refresh(j,d)
end
function Dates.view(j)
 local d=j and j.date
 if not d then return end
 local res={title="Date with "..j.name,status=d.status,history=table.clone(d.history),completed=j.awarded==true}
 if not d.work then
  if d.offer then
   local a=d.offer
   res.event={id=d.ticket,title=a.title,label=a.label,altLabel=a.altLabel,detail=a.hint}
  end
  local o=d.recommended
  if o then res.scenes=Dates.options(j);res.scene={id=o.id,label=o.label,detail="Only plays if they agree."}end
 end
 return res
end
function Dates.options(j)
 local out={}
 if j and j.date and not j.date.work then
  for _,r in ipairs(scenes) do
   local o=j.date.options[r.id]
   if o then table.insert(out,{label=o.label,id=o.id})end
  end
 end
 return out
end
local function menu(j,d,c,env)
 local choices=d.options
 d.recommended=nil
 local ok=j.t>=d.invite and env.pair(j) and (not c.lastSocial or env.clock()-c.lastSocial>=25)
 for _,r in ipairs(scenes)do
  local k=r.id
  if ok and not d.declined[k] and env.social[k]==true and env.score(c)>=r.level
   and (k~="kiss" or (j.awarded or (c.dates or 0)>0)) then
   local o=choices[k] or {id=env.token(),kind=k,label=r.label}
   choices[k]=o
   if not d.recommended or (d.done[d.recommended.kind] and not d.done[k]) then d.recommended=o end
  else choices[k]=nil end
 end
end
local function context(j,d,c,env,deep)
 local a=env.actions(j,c,deep)
 local scene=d.recommended
 a.scene=scene~=nil
 return {date=true,now=j.t,minute=env.minute(),score=env.score(c),personality=c.personality,
  favorite=c.favorite,dates=c.dates or 0,actions=a,bar=a.drink==true,club=a.dance==true,
  used=d.used,cool=d.cool,readyAt=d.ready,kind=j.kind,roadTrip=j.roadTrip,sceneLabel=scene and scene.label}
end
local function expire(j,d,now)
 if d.expires and now>=d.expires then
  retire(j,d,14);d.status="More ideas when you stop together."
 end
end
function Dates.tick(j,c,env)
 local d=j.date
 if not d or not c then return end
 if d.work then
  local t=d.work
  if not t.started then
   if not env.ready(j) or not env.valid(j,t.kind) then
    Dates.finish(j,t,false,env,"Move closer and stop together.")
    return
   end
   t.started=true
   if sceneByName(t.kind) then
    local r=sceneByName(t.kind)
    if not env.pair(j) or env.social[t.kind]~=true or env.score(c)<r.level or
     (c.lastSocial and env.clock()-c.lastSocial<25) then
     Dates.finish(j,t,false,env,"This move is unavailable.");return
    end
    c.lastSocial=env.clock();env.changed()
    local odds=math.clamp(.72+(env.score(c)-r.level)*.008+(c.personality=="outgoing" and .06 or 0),.55,.96)
    if env.random()>=odds then
     d.declined[t.kind]=true;d.invite=j.t+75
     Dates.finish(j,t,false,env,"Invitation declined. Give them space.");return
    end
   end
   local ok,message=env.start(j,t,c)
   if not ok then Dates.finish(j,t,false,env,message);return end
   d.status=message or "Activity in progress."
  elseif not env.running(j,t) then
   Dates.finish(j,t,false,env,"Activity ended early.")
  end
  return
 end
 if j.t<d.probe then return end
 d.probe=j.t+1
 expire(j,d,j.t)
 if not env.ready(j) or env.busy() then
  if d.offer then retire(j,d,5)end
  refresh(j,d)
  d.status=if j.ride then "Stop and get out together for date ideas." else "Stop together on foot for date ideas."
  return
 end
 menu(j,d,c,env)
 if d.offer then
  if d.offer.action=="scene" and (not d.recommended or d.scene~=d.recommended.kind)
    or not env.valid(j,d.offer.action) or not env.valid(j,d.offer.alternative) then
   retire(j,d,6);d.status="Looking for a new spot."
  end
  return
 end
 if j.t<d.ready then return end
 d.ready=j.t
 local ctx=context(j,d,c,env,true)
 local r=Events.choose(ctx)
 if not r then d.ready=j.t+5;d.status="Enjoy some time together.";return end
 d.offer=r;d.ticket=env.token();d.expires=j.t+25;d.used[r.id]=true
 d.scene=if r.action=="scene" then d.recommended.kind else nil
 d.status="Choose an activity or skip this idea."
 env.hint(j,r.title)
end
function Dates.select(j,c,id,ticket,choice,env)
 local d=j and j.date
 if not d or j.id~=id or not c or c.id~=id or d.work or type(ticket)~="string" or j.ended then return "Date option unavailable." end
 expire(j,d,j.t)
 local k
 if choice=="scene" then
  for name,o in pairs(d.options)do if o.id==ticket then k=name end end
 elseif d.offer and d.ticket==ticket then
  if choice=="skip" then retire(j,d,22);d.status="Skipped. Enjoy your time together.";return d.status end
  if choice=="do" then k=d.offer.action elseif choice=="alt" then k=d.offer.alternative end
  if k=="scene" then k=d.scene end
 end
 if not k then return "This option has changed." end
 if not env.ready(j) or not env.valid(j,k) or env.busy() then return "Stop nearby and finish your current action first." end
 if sceneByName(k) then
  if not d.options[k] or not env.pair(j) or env.social[k]~=true then return "This animation is unavailable." end
 elseif not Events.available(d.offer,context(j,d,c,env,true)) then
  retire(j,d,5);return "The location or timing changed."
 end
 d.work={kind=k,key=ticket,actor=j.h,me=j.me}
 retire(j,d,25)
 refresh(j,d)
 d.status=if k=="selfie" then "Close Connection, then open the selfie camera and press L3." else "Close the phone to continue."
 return d.status
end
function Dates.finish(j,t,ok,env,message)
 local d=j and j.date
 if not d or not t or t~=d.work then return false end
 local k=t.kind
 release(j,d)
 retire(j,d,if ok then 32 else 12)
 if not ok or t.actor~=j.h or t.me~=j.me or j.ended or not env.same(j) then
  d.status=message or "Activity interrupted."
  return false
 end
 d.done[k]=true;d.cool[k]=j.t+75
 if sceneByName(k) then d.invite=j.t+30;d.cool.scene=j.t+50 end
 d.status=names[k] or "Time together"
 table.insert(d.history,1,d.status)
 if #d.history>6 then table.remove(d.history)end
 env.remember(j,k)
 return true
end
function Dates.isScene(k)return sceneByName(k)~=nil end
return Dates

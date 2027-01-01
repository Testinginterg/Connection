-- The caller owns the accepted date, the live pair, venue probes and dispatch.
-- Each card is a choice, never an instruction to start or award an activity.
-- now, readyAt and cool use the same active-seconds clock (j.t). minute is
-- the unwrapped game minute. Actions must be explicitly enabled by the caller.
local DateEvents={}
local rows,byId={},{}
local verbs={
 dance="Dance together",selfie="Take a selfie",drink="Get a drink",
 sit="Take a seat",lean="Lean nearby",relax="Take a break",talk="Chat a little",
}
local function add(id,title,hint,action,alternative,priority,options)
 local r=options or {}
 r.id=id
 r.title=title
 r.hint=hint
 r.action=action
 r.alternative=alternative
 r.priority=priority
 byId[id]=r
 table.insert(rows,r)
end

-- Most specific first. The same combinations still have options away from
-- a club or bar, but never claim the presence of a prop or a free seat.
add("last_song","One more song","Stay on the floor or grab a drink.","dance","drink",85,{from=21,to=4})
add("dance_photo","On the dance floor","Try a dance or take a selfie.","dance","selfie",76)
add("music_break","Between songs","Dance or catch up for a minute.","dance","talk",68)
add("evening_bar","Evening at the bar","Order a drink or take a selfie.","drink","selfie",76,{from=17,to=2})
add("bar_break","At the counter","Order a drink or chat here.","drink","talk",68)
add("bar_seat","A spot at the bar","Take a seat or get a drink.","sit","drink",78)
add("social","Something different","Try an activity or take a break.","scene","relax",71)
add("roadside","Roadside stop","Take a selfie or stretch your legs.","selfie","relax",66,{trip=true})
add("pit_stop","Off the road","Catch up before getting back in.","talk","relax",58,{trip=true})
add("sunset","Evening light","Take a selfie or linger here.","selfie","lean",55,{from=17,to=20})
add("early_start","Early start","Get a morning photo or chat.","selfie","talk",50,{from=5,to=10})
add("late_chat","After midnight","Stay up a little longer together.","talk","sit",53,{from=0,to=5})
add("quiet_seat","A quiet seat","Sit for a while or talk here.","sit","talk",43)
add("pause","Side by side","Lean nearby or chat for a bit.","lean","talk",41)
add("keepsake","Another memory","Keep a photo from this date.","selfie","relax",39,{score=70,dates=1})
add("photo","A photo together","Take a selfie or chat instead.","selfie","talk",28)
add("breather","A moment together","Pause here or have a quick chat.","relax","talk",20)

local function finite(n)
 return type(n)=="number" and n>=0 and n<math.huge
end
local function sceneLabel(s)
 if type(s)~="string" or #s>96 or s:find("[%c~<>|]") then return nil end
 local label=s:match("^%s*(.-)%s*$")
 if label=="" or #label>24 or label:lower()=="back" or label:lower()=="close" then return nil end
 return label
end
local function make(r,ctx)
 return {id=r.id,title=r.title,hint=r.hint,action=r.action,alternative=r.alternative,
  label=if r.action=="scene" then sceneLabel(ctx and ctx.sceneLabel) or "Shared activity" else verbs[r.action],
  altLabel=verbs[r.alternative]}
end
function DateEvents.get(id,ctx)
 local r=type(id)=="string" and byId[id]
 if not r then return nil end
 return make(r,ctx)
end
local function ready(stamp,now)
 return stamp==nil or (finite(stamp) and now>=stamp)
end
local function allowed(ctx,strict)
 if type(ctx)~="table" or ctx.date~=true or type(ctx.actions)~="table" then return false end
 if not finite(ctx.score) or ctx.score<55 or ctx.score>100 then return false end
 if ctx.kind~=nil and ctx.kind~="hangout" and ctx.kind~="drive" then return false end
 if ctx.kind=="drive" and ctx.roadTrip~=true then return false end
 if strict then
  if not finite(ctx.now) or not ready(ctx.readyAt,ctx.now) then return false end
  if ctx.used~=nil and type(ctx.used)~="table" then return false end
  if ctx.cool~=nil and type(ctx.cool)~="table" then return false end
 end
 return true
end
local function option(k,ctx,strict)
 if ctx.actions[k]~=true then return false end
 if strict and ctx.cool and not ready(ctx.cool[k],ctx.now) then return false end
 if k=="drink" then return ctx.bar==true end
 if k=="dance" then return ctx.club==true end
 if k=="scene" then return sceneLabel(ctx.sceneLabel)~=nil end
 return true
end
local function fits(r,ctx,strict)
 if strict then
  if ctx.used and ctx.used[r.id] then return false end
  if ctx.cool and not ready(ctx.cool[r.id],ctx.now) then return false end
 end
 if r.score and ctx.score<r.score then return false end
 if r.dates and (not finite(ctx.dates) or ctx.dates<r.dates) then return false end
 if r.trip and ctx.roadTrip~=true then return false end
 if r.from then
  if not finite(ctx.minute) then return false end
  local hour=math.floor(ctx.minute%1440/60)
  if r.from<r.to then
   if hour<r.from or hour>=r.to then return false end
  elseif hour<r.from and hour>=r.to then return false end
 end
 return option(r.action,ctx,strict) and option(r.alternative,ctx,strict)
end

-- Recheck a pending card against the live context. Reserving it may already
-- have marked it used or advanced the cooldown. Those gates apply to new offers.
function DateEvents.available(event,ctx)
 local id=if type(event)=="table" then event.id else event
 local r=type(id)=="string" and byId[id]
 if not r or type(ctx)~="table" then return false end
 local strict=ctx.respectCooldown==true
 if not allowed(ctx,strict) or not fits(r,ctx,strict) then return false end
 if type(event)=="table" then
  if event.action~=r.action or event.alternative~=r.alternative then return false end
  if r.action=="scene" and event.label~=sceneLabel(ctx.sceneLabel) then return false end
 end
 return true
end
local function priority(r,ctx)
 local n=r.priority
 local a=r.action
 if a=="dance" and (ctx.personality=="outgoing" or ctx.favorite=="music") then n+=15 end
 if a=="drink" and ctx.favorite=="food" then n+=14 end
 if a=="selfie" and (ctx.personality=="creative" or ctx.favorite=="travel") then n+=12 end
 if a=="sit" and ctx.personality=="reserved" then n+=12 end
 if a=="lean" and ctx.personality=="relaxed" then n+=9 end
 if r.trip and ctx.favorite=="cars" then n+=15 end
 return n
end
-- Stable for a given snapshot. No random rolls on HUD refresh.
function DateEvents.choose(ctx)
 if not allowed(ctx,true) then return nil end
 local best,score=nil,-1
 for _,r in ipairs(rows) do
  if fits(r,ctx,true) then
   local n=priority(r,ctx)
   if n>score then best,score=r,n end
  end
 end
 if best then return make(best,ctx) end
 return nil
end
return DateEvents

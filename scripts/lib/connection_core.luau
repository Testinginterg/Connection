-- Original standalone social simulation. No game handles are persisted.
local M={}
local Texts=require("connection_texts")
M.packScope=Texts.packScope
local Appearance=require("connection_appearance")
local names={"Alex","Riley","Cameron","Jordan","Taylor","Morgan","Casey","Jamie","Avery","Parker","Quinn","Reese","Drew","Skyler"}
local topics={"music","food","sports","cars","travel","movies"}
local activities={"hangout","drive","pool","basketball","race"}
local styles={"casual","sporty","smart","street"}
local personality={"outgoing","reserved","competitive","creative","relaxed"}
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function pick(t,r) return t[math.min(#t,math.floor(r()*#t)+1)] end
local function score(c) return clamp(math.floor((c.friendship+c.trust+c.attraction)/3),0,100) end
M.thresholds={hangout=15,selfie=30,ask=55}
function M.can(c,kind) return c~=nil and c.matched==true and M.thresholds[kind]~=nil and score(c)>=M.thresholds[kind] end
local function hist(c,who,s) table.insert(c.messages,{who=who,text=s});while #c.messages>24 do table.remove(c.messages,1) end end
-- The host supplies the current player's match. Isolated simulations and
-- unavailable providers keep the original award amounts.
function M.rewardPercent(c)
 if type(M.resolveReward)=="function" then
  local ok,pct=pcall(M.resolveReward,c)
  if ok and type(pct)=="number" and pct>=75 and pct<=125 then return math.floor(pct+.5) end
 end
 return 100
end
local function component(current,delta,pct,carry)
 if delta>0 then
  local units=delta*pct+carry
  local value=math.min(100,current+math.floor(units/100))
  return value,if value==100 then 0 else units%100
 end
 if delta<0 then
  local value=math.max(0,current+delta)
  return value,if value==0 then 0 else carry
 end
 return current,carry
end
-- Store three independent hundredths in one integer on the contact. This
-- preserves small bonuses across reloads without changing integer unlocks.
local function change(c,f,t,a)
 local pct=if f>0 or t>0 or a>0 then M.rewardPercent(c) else 100
 local units=c.rewardCarry
 if type(units)~="number" or units%1~=0 or units<0 or units>=1000000 then units=0 end
 local fc,tc,ac
 c.friendship,fc=component(c.friendship or 0,f,pct,units%100)
 c.trust,tc=component(c.trust or 0,t,pct,math.floor(units/100)%100)
 c.attraction,ac=component(c.attraction or 0,a,pct,math.floor(units/10000))
 units=fc+tc*100+ac*10000
 c.rewardCarry=if units>0 then units else nil
end
M.award=change
function M.new() return {schema=1,next=1,profiles={},deck={},contacts={},clock=0} end
function M.generatedName(v)
 if type(v)~="string" then return false end
 local first=string.match(v,"^([A-Za-z]+) [A-Z]%.$")
 return first~=nil and table.find(names,first)~=nil
end
function M.profile(s,r,source,active,release,knownName,nameSource)
 if #s.deck>=40 then
  -- Contacts live in profiles and contacts. They no longer need a discovery card.
  for i=#s.deck,1,-1 do
   local id=s.deck[i];local c=s.profiles[id]
   if not c or c.matched or table.find(s.contacts,id) then table.remove(s.deck,i) end
  end
  if #s.deck>=40 then
   local remove=nil;local rank=99
   for i,id in ipairs(s.deck) do
    local c=s.profiles[id]
    if not c.greeted and not c.streetTurns and not c.memory and not c.person and #c.messages==0 and c.trust==0 and c.attraction==0 and c.friendship==0 then
     local rnk=if c.attempted then 1 elseif c.source=="street" then 2 elseif source=="street" then 3 else 99
     if rnk<rank and (not active or not active(id)) then remove=i;rank=rnk;if rank==1 then break end end
    end
   end
   if remove then
    local id=table.remove(s.deck,remove);s.profiles[id]=nil
    if release then release(id) end
   end
  end
  -- A full card list must never prevent a new street encounter. Keep
  -- inactive, previously met people in profiles for recognition and history.
  if #s.deck>=40 then
   local retire
   for i,id in ipairs(s.deck) do
    local prior=s.profiles[id]
    if prior and (prior.greeted or prior.attempted or prior.source~="app")
     and (not active or not active(id)) then retire=i;break end
   end
   if retire then table.remove(s.deck,retire)
   elseif source=="app" then return nil end
  end
 end
 local n=s.next;s.next+=1
 local c={id="contact-"..n,name=knownName or (pick(names,r).." "..string.char(65+math.floor(r()*26)).."."),nameSource=nameSource,personality=pick(personality,r),style=pick(styles,r),favorite=pick(topics,r),activity=pick(activities,r),friendship=0,trust=0,attraction=0,source=source,matched=false,attempted=false,messages={},lastText=-1000,lastInvite=-1000,dates=0}
 s.profiles[c.id]=c
 if #s.deck<40 then table.insert(s.deck,c.id) end
 return c
end
function M.resumeThreads(s)
 local changed=false
 for _,id in ipairs(s.contacts) do
  local c=s.profiles[id]
  local a=c and c.texting
  if a then
   local last=c.lastText or -1000
   if a.nextAt>last+1 then a.nextAt=math.max(0,last+1);changed=true end
   if #a.sends>4 then
    local n=#a.sends
    a.sends={a.sends[n-3],a.sends[n-2],a.sends[n-1],a.sends[n]}
    changed=true
   end
   if not a.pulse then
    for i,item in ipairs(a.queue) do
     local by=s.clock+8+i*2
     if item.due>by then item.due=by;changed=true end
    end
   end
  end
 end
 return changed
end
function M.get(s,id) if type(id)~="string" then return nil end;return s.profiles[id] end
function M.list(s)
 local a={};for _,id in ipairs(s.contacts) do local c=s.profiles[id];if c then table.insert(a,{id=c.id,name=c.name,personality=c.personality,points=score(c),tierName=Texts.tier(c),favorite=c.favorite,activity=c.activity,plan=c.plan,lastMessage=c.messages[#c.messages] and c.messages[#c.messages].text or "",dates=c.dates,dateAccepted=c.dateAccepted==true,canAsk=score(c)>=55}) end end
 return a
end
function M.public(c) return {id=c.id,name=c.name,personality=c.personality,style=c.style,favorite=c.favorite,activity=c.activity,points=score(c),tierName=Texts.tier(c),friendship=c.friendship,trust=c.trust,attraction=c.attraction,messages=c.messages,plan=c.plan,dates=c.dates,dateAccepted=c.dateAccepted==true,canHangout=M.can(c,"hangout"),canSelfie=M.can(c,"selfie"),canAsk=M.can(c,"ask"),canInvite=c.matched and c.dates>0 and score(c)>=70,matched=c.matched,source=c.source} end
function M.affinity(c,style) return Appearance.affinity(c,style) end
function M.received(c,text) hist(c,"them",text) end
function M.chatBusy(c)
 local a=c.texting
 return c.branchStep or c.contextStep or (not c.topicSerial and c.lastBranch and c.replyAnchor)
   or (a and (a.pack or a.story or a.waiting or (a.queue and #a.queue>0)))
end
function M.pinNotice(c,text)
 if M.chatBusy(c) then return false end
 M.received(c,text);return true
end
function M.sent(c,text) hist(c,"you",text) end
local intros={
 outgoing="Hey, it's me. I was gonna wait ten minutes to look cool. Made it about forty seconds.",
 relaxed="Hey. I'm on the porch killing time if you feel like keeping me company.",
 competitive="I bet myself you'd text first. There goes five bucks.",
 reserved="Hey. I almost talked myself out of sending this. Glad I didn't.",
 creative="Hi. I've written you three perfectly terrible opening lines. You're getting the fourth.",
}
local function memoryBias(c)
 return clamp((c.memory and c.memory.score or 0)*.004,-.12,.12)
end
-- Sustained, verified activities count more than a stream of messages.
function M.sharedDance(c,now)
 if not c or not c.matched or (c.danceCredit and now-c.danceCredit<300) then return false end
 c.danceCredit=now;change(c,3,2,2);return true
end
-- Preserve real progress on old saves and never reroll on reconnect.
function M.fresh(c)
 return c and c.opening==nil and not c.greeted and not c.matched and not c.archived
  and not c.streetTurns and not c.lastStreet and not c.texting and not c.smsSince
  and c.friendship==0 and c.trust==0 and c.attraction==0 and #c.messages==0
end
function M.introduce(c,value)
 if not M.fresh(c) then return false end
 if type(value)~="number" or value%1~=0 or value<0 or value>3 then value=1 end
 c.opening=value
 c.friendship=value;c.trust=value;c.attraction=value
 return true
end
function M.offer(s,c,style,r,look,inPerson,opening)
 if c.matched then return true,"Already in your contacts." end
 if c.archived and inPerson==true and s.profiles[c.id]==c and not table.find(s.contacts,c.id) then
  c.archived=nil;c.matched=true;table.insert(s.contacts,c.id)
  return true,"Back in your contacts."
 end
 if c.attempted then return false,"They have already made their decision." end
 c.attempted=true
 local chance=0.36+(M.affinity(c,style)-50)*0.004+c.trust*0.003+c.friendship*0.002+memoryBias(c)
 if c.personality=="reserved" then chance-=0.10 elseif c.personality=="outgoing" then chance+=0.10 end
 if r()>=clamp(chance,0.10,0.90) then return false,"They aren't interested right now." end
 M.introduce(c,opening)
 c.matched=true
 table.insert(s.contacts,c.id)
 if inPerson or (Texts.replaces(s) and c.source=="app") then c.smsSince=s.clock end
 if not inPerson then hist(c,"them",intros[c.personality] or "Hey, how was your day?") end
 return true,"Contact added."
end
-- One row is the player's question and the interested, casual and reluctant answers.
-- Keep both sides short so the two lines also work as street HUD captions.
local street={
 music={
  {"You hear any good bands lately?", "A three-piece by the pier. The drummer was unreal.", "Just a guy with a guitar outside the market.", "I usually walk right past the bands."},
  {"You ever play an instrument?", "Bass. My neighbors know the hard parts by now.", "I know two chords. That's almost a song, right?", "Tried piano once. Hated every lesson."},
  {"What gets you out on the dance floor?", "A good beat. You coming with me?", "Depends who's asking.", "Nothing. I'm happy right here."},
  {"You got a favorite spot for live music?", "That patio out back of the bar. Best sound in town.", "The beach is nice when somebody brings a guitar.", "I like places where I can hear myself think."},
 },
 food={
  {"Where can I get a decent sandwich?", "The little bakery. Ask for extra pickles.", "There's a deli near the beach I like.", "Honestly? I eat whatever's in the fridge."},
  {"What's your idea of a good breakfast?", "Hot coffee, eggs, and a mountain of fried potatoes.", "Toast and a few quiet minutes.", "I skip it. Can we talk about something else?"},
  {"You trust the food trucks around here?", "The one with the long line? Worth every minute.", "Sure, if I can see them cooking.", "After last time? No chance."},
  {"If I brought dessert, what would you want?", "Coconut cake. I'll even share the last slice.", "A couple cookies would do it.", "Nothing for me, thanks."},
 },
 sports={
  {"You ever play ball around here?", "Most weekends. Think you can keep up?", "Sometimes. Mostly I just shoot around.", "Nah, I quit after one too many twisted ankles."},
  {"You play pool?", "I do. Careful, though. I look worse than I am.", "I can sink a few if nobody's watching.", "I get bored waiting for my turn."},
  {"Where do you watch the big games?", "At my place. Everybody brings something to eat.", "Anywhere with a seat and a cold drink.", "I usually change the channel."},
  {"How do you handle losing?", "I demand a rematch. How do you handle losing?", "Pretty well, unless somebody rubs it in.", "That's why I don't play."},
 },
 cars={
  {"What's your dream car?", "An old muscle car with a nasty idle.", "A convertible would be nice out here.", "One I don't have to pay for."},
  {"You know your way around an engine?", "Sure do. What's it doing when you start it?", "I can change the oil. After that I call somebody.", "No. I don't even like driving."},
  {"You got a favorite road around here?", "The coast road at dawn. Hardly anyone out.", "Anything that takes me past the water.", "Whichever gets me out of the car fastest."},
  {"You like a quiet ride or a loud one?", "I want to hear the engine when I get on it.", "Quiet enough to have a conversation.", "I've heard enough loud cars for one day."},
 },
 travel={
  {"You could leave town today. Where to?", "Somewhere up in the mountains. I miss cool air.", "A quiet beach a few hours from here.", "I'd rather stay home, honestly."},
  {"What's the best trip you ever took?", "We got lost and found this tiny waterfall.", "A long weekend with friends. Nothing fancy.", "I'd rather forget the last one."},
  {"You ever travel on your own?", "All the time. I meet people I'd never meet at home.", "Once or twice. I like having company.", "No. That sounds miserable."},
  {"What's worth seeing outside the city?", "Find the old fishing docks just before sunset.", "There are some nice trails if you like walking.", "No idea. I'm good right here."},
 },
 movies={
  {"Seen anything good lately?", "A heist movie. I was rooting for the wrong guy.", "I caught half a comedy the other night.", "I can't sit still through a whole movie."},
  {"What movie would you watch twice?", "A good mystery. I love catching clues I missed.", "Probably something funny.", "Twice? Once is plenty."},
  {"You like scary movies?", "Love them. I'll warn you before the bad parts.", "Sure, if somebody leaves a light on.", "No thanks. I like sleeping at night."},
  {"Big screen or the couch?", "Big screen. I want to feel the seats shake.", "Couch. Better snacks and I can hit pause.", "Neither. I'd rather be outside."},
 },
}
local memories={
 dance={music={"Where'd you learn to move like that?", "My kitchen. I dance when I cook.", "Mostly making it up as I go.", "I was just trying to keep up."}},
 drive={cars={"How'd you like our drive?", "I could've stayed out there all night.", "It was good to get out for a bit.", "Next time let's walk."}},
 hangout={food={"Next time we hang out, grab a bite?", "I already know the perfect place.", "Sure, something quick sounds good.", "I'd rather do something else."}},
 pool={sports={"Still thinking about that pool game?", "I've got a new break shot to show you.", "It was fun. I'm a little rusty.", "I think I'm done with pool for a while."}},
 basketball={sports={"How are your legs after that game?", "Ready for another one. Yours?", "I'll feel it tomorrow.", "Sore enough to sit the next one out."}},
 race={cars={"How'd that race feel?", "I'm still buzzing. Let's do that again.", "A little faster than I'm used to.", "Once was enough for me."}},
}
local function streetPair(c,topic,mood)
 local rows=street[topic]
 c.streetVisits=c.streetVisits or {}
 local visit=c.streetVisits[topic] or 0
 -- The first question varies by personality. Revisit a topic to get the next one.
 local offset=(table.find(personality,c.personality) or 1)-1
 local row=rows[(visit+offset)%#rows+1]
 if topic=="music" and c.lastDance and c.lastDance~=c.lastDanceMemory then
  c.lastDanceMemory=c.lastDance
  local pair=memories.dance.music
  return pair[1],pair[if mood=="positive" then 2 elseif mood=="negative" then 4 else 3]
 end
 local activity=c.lastActivityKind and memories[c.lastActivityKind]
 local recall=activity and activity[topic]
 if recall and c.lastActivity and c.lastStreetMemory~=c.lastActivity then
  row=recall
  c.lastStreetMemory=c.lastActivity
 else
  c.streetVisits[topic]=visit+1
 end
 local response=if mood=="positive" then row[2] elseif mood=="negative" then row[4] else row[3]
 return row[1],response
end

function M.text(s,id,topic,r,minute,branches)
 return Texts.send(s,M.get(s,id),topic,r,minute,branches)
end
function M.textReaction(c,mood)
 if not c or not c.matched then return false end
 if mood=="positive" then change(c,6,5,4)
 elseif mood=="neutral" then change(c,2,2,1)
 elseif mood=="negative" then change(c,-3,-2,-1)
 else return false end
 return true
end
function M.initiate(s,minute,r,modern)
 return Texts.initiate(s,minute,r,modern)
end
function M.textView(s,c,minute,modern)
 return Texts.view(s,c,minute,modern)
end
function M.planPending(c) return Texts.planPending(c) end
function M.meeting(c,minute) return Texts.meeting(c,minute) end
function M.pendingTitle(s,c,minute)
 local a=c and c.texting
 local head=a and a.queue and a.queue[1]
 if not head or not head.pc or not a.pack or head.due>s.clock then return nil end
 local d=Texts.view(s,c,minute,true).dialogue
 return d and d.active and d.active.label
end
function M.advanceReply(s,c,minute,point)
 local text,mood,t,event=Texts.advance(s,c,minute,point)
 if not text then return nil end
 if event then
  -- Grades are earned on receipt. An opener or a wrap-up never earns credit.
  if mood=="negative" then change(c,-1,-2,0);return text,mood,t,-1 end
  if event~="success" and event~="pack_success" then return text,mood,t,0 end
  local recent={}
  for _,at in ipairs(c.replyCredits or {}) do if minute-at<60 then table.insert(recent,at) end end
  c.replyCredits=recent
  if #recent>=3 or (#recent>0 and t==c.lastScoredText) then return text,mood,t,0 end
  table.insert(recent,minute);c.lastScoredText=t
  if event=="pack_success" then change(c,1,1,1);return text,mood,t,1 end
  local i=c.texting.done
  local slot="trophy"..math.ceil(i/24)
  local bit=2^((i-1)%24)
  local flags=c[slot] or 0
  if math.floor(flags/bit)%2==0 then
   c[slot]=flags+bit;c.texting.won=true
   change(c,3,if i<31 then 4 else 3,if i<31 then 2 else 3)
   return text,mood,"tale_bonus",3
  end
  change(c,1,1,1)
  return text,mood,t,1
 end
 if t=="plan_drive" then c.plan="drive"
 elseif t=="plan_hangout" then c.plan="hangout"
 elseif t=="ask_yes" then c.dateAccepted=true
   if not c.plan and c.meeting then c.plan="hangout";c.lastPlan=s.clock end
 elseif t~="ask_no" and mood then
  -- Keep delivered replies conversational after the reward budget is exhausted.
  if (mood=="positive" or mood=="neutral") and type(minute)=="number" then
   local recent={}
   for _,at in ipairs(c.replyCredits or {}) do if minute-at<60 then table.insert(recent,at) end end
   c.replyCredits=recent
   if #recent>=3 or (#recent>0 and t==c.lastScoredText) then return text,mood,t,0 end
   table.insert(recent,minute);c.lastScoredText=t
   if #recent==3 or score(c)>=55 then
    if mood=="neutral" then change(c,1,0,0);return text,mood,t,0 end
    change(c,2,1,0);return text,mood,t,1
   end
  end
  M.textReaction(c,mood)
 end
 return text,mood,t,nil
end
function M.applySpeech(c,delta)
 if type(delta)~="number" or delta==0 or delta%1~=0 or delta < -4 or delta > 3 then return false end
 change(c,delta,delta,delta);return true
end
function M.dialogueMood(c,topic)
 if topic==c.favorite then return "positive" end
 if not c.disliked or c.disliked==c.favorite then
  local i=table.find(topics,c.favorite) or 1
  c.disliked=topics[(i+2)%#topics+1]
 end
 if topic==c.disliked then return "negative" end
 return "neutral"
end
function M.canStreetTalk(c,topic,now)
 if not street[topic] then return false,"Let's talk about something else." end
 if type(now)=="number" then
  if c.streetTimes and c.streetTimes[topic] and now-c.streetTimes[topic]<90 then return false,"We already talked about that recently." end
  if c.lastStreet and now-c.lastStreet<8 then return false,"Give them a moment to reply." end
 else
  if c.streetTopic==topic then return false,"We already talked about that." end
  if c.streetTurns and c.streetTurns>=2 then return false,"It was nice talking with you." end
 end
 return true
end
function M.streetTalk(c,topic,now,verifiedMood,audioOnly)
 local allowed,why=M.canStreetTalk(c,topic,now);if not allowed then return why end
 if type(now)=="number" then c.streetTimes=c.streetTimes or {};c.streetTimes[topic]=now;c.lastStreet=now end
 c.streetTurns=(c.streetTurns or 0)+1;c.streetTopic=topic
 local mood=verifiedMood or M.dialogueMood(c,topic)
 if mood=="positive" then change(c,6,5,3)
 elseif mood=="negative" then change(c,-3,-2,-1)
 else change(c,2,1,0) end
 if audioOnly then return nil,mood end
 local playerLine,msg=streetPair(c,topic,mood)
 hist(c,"you",playerLine);hist(c,"them",msg)
 return msg,mood,playerLine
end
local function planCheck(s,c,kind,phone)
 if not M.can(c,"hangout") or (kind~="drive" and kind~="hangout") then return false,"Reach 15 points before making plans." end
 if Texts.planPending(c) then return false,"Wait for their answer first." end
 if c.plan then return false,"You already have plans together." end
 if not phone and c.lastPlan and s.clock-c.lastPlan<30 then return false,"Give them time before making another plan." end
 return true
end
local function planLines(c,kind)
 if kind=="drive" then
  return "I could use a little road time. Want to pick the music and tell me where to turn?",if c.activity==kind then "Yes! I've got a route in mind." else "Sounds good. Let's meet up first."
 end
 return "Got a little time to kill. Want to get out of here for a bit? You pick the spot.",if c.activity==kind then "I'd love to. I could use some company." else "Yeah, let's catch up."
end
function M.phonePlan(s,c,kind,r,minute)
 local ok,why=planCheck(s,c,kind,true)
 if not ok then return false,why end
 local outgoing,reply=planLines(c,kind)
 local sent,msg=Texts.queuePlan(s,c,"plan_"..kind,outgoing,reply,r,minute)
 if sent then c.lastPlan=s.clock end
 return sent,msg
end
function M.plan(s,c,kind,inPerson)
 if M.can(c,"hangout") and c.plan==kind and (kind=="drive" or kind=="hangout") and not Texts.planPending(c) then
  return true,"Plan saved. Meet in person to start."
 end
 local ok,why=planCheck(s,c,kind)
 if not ok then return false,why end
 c.lastPlan=s.clock;c.plan=kind
 if not inPerson then
  local outgoing,reply=planLines(c,kind)
  hist(c,"you",outgoing);hist(c,"them",reply)
 end
 return true,"Plan saved. Meet in person to start."
end
function M.cancelPlan(c)
 if c and c.matched and not c.plan and Texts.withdraw(c) then return true,"Invitation withdrawn." end
 if not c or not c.matched or not c.plan then return false,"No plan to cancel." end
 if c.meeting and c.meeting.date then c.dateAccepted=nil end
 c.plan=nil;c.meeting=nil
 -- Cancellation is a plan control and never sends an automatic text.
 return true,"Plan cancelled."
end
function M.activity(s,id,kind,verified)
 local c=M.get(s,id);if not M.can(c,"hangout") or verified~=true or (c.plan and c.plan~=kind) then return false end
 if c.lastActivity and s.clock-c.lastActivity<120 then return false end
 if not table.find(activities,kind) then return false end
 if c.plan==kind then c.plan=nil;c.meeting=nil end
 c.lastActivity=s.clock;c.lastActivityKind=kind;if c.dateAccepted then c.dates+=1;c.dateAccepted=false end;local like=c.activity==kind;change(c,like and 12 or 6,like and 10 or 5,like and 8 or 3);return true
end
local function askCheck(s,c,phone)
 if not M.can(c,"ask") then return false,"Get to know them better first." end
 if Texts.planPending(c) then return false,"Wait for their answer first." end
 if c.dateAccepted then return false,"A date is already planned." end
 if not phone and s.clock-(c.lastInvite or -1000)<300 then return false,"Wait before asking again." end
 return true
end
local function dateAnswer(c,r)
 local chance=clamp(0.25+score(c)*0.006+memoryBias(c)+(c.personality=="outgoing" and 0.08 or 0),0.15,0.95)
 if r()>=chance then return false,"I'm gonna pass tonight. I'd still like to hear from you tomorrow." end
 return true,"I'd like to go out with you."
end
function M.phoneAsk(s,c,r,minute)
 local ok,why=askCheck(s,c,true)
 if not ok then return false,why end
 local can,reason=Texts.canPlan(s,c,minute)
 if not can then return false,reason end
 local accepted,reply=dateAnswer(c,r or math.random)
 local sent,msg=Texts.queuePlan(s,c,if accepted then "ask_yes" else "ask_no","I'd like to take you out. Can I call it a date this time?",reply,r,minute)
 if sent then c.lastInvite=s.clock end
 return sent,msg
end
function M.ask(s,id,r,inPerson)
 local c=M.get(s,id)
 local ok,why=askCheck(s,c)
 if not ok then return false,why end
 c.lastInvite=s.clock
 local accepted,reply=dateAnswer(c,r)
 if not inPerson then hist(c,"you","I'd like to take you out. Can I call it a date this time?");hist(c,"them",reply) end
 if not accepted then return false,"They declined this time." end
 c.dateAccepted=true;return true,"Date accepted."
end
function M.privateBlock(s,c,minute,view)
 if M.chatBusy(c) or (view and view.dialogue and view.dialogue.active) then
  return "Finish your conversation before inviting them."
 end
 local ok,why=Texts.canPlan(s,c,minute)
 if not ok then return why end
end
function M.invite(s,id,r,preference,minute)
 local c=M.get(s,id);if not c or not c.matched or c.dates<1 or score(c)<70 then return false,"Complete a date and reach 70 points first." end
 if M.chatBusy(c) then return false,"Finish your conversation before inviting them." end
 local blocked=M.privateBlock(s,c,minute,Texts.view(s,c,minute,true))
 if blocked then return false,blocked end
 local ok,why,a,q=Texts.canPlan(s,c,minute)
 if not ok then return false,why end
 local accepted=r()<clamp(0.25+score(c)*0.006,0.15,0.9)
 Texts.noteSent(s,c,a,q,minute,true)
 c.lastPrivateInvite=s.clock
 hist(c,"you",if preference then "Feel like "..preference.." tonight?" else "Want to spend some time together, just us?")
 if not accepted then hist(c,"them","Maybe another time.");return false,"They declined the invitation." end
 hist(c,"them",if preference then "I'd like that. Just us." else "Yes, let's spend some time together.")
 return true,"Invitation accepted. Close the phone to continue."
end
function M.score(c) return score(c) end
function M.advance(s,dt) s.clock+=math.max(0,math.min(dt,1)) end
return M

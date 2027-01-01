-- Conversation milestones and the phone's last eight confirmed interactions.
-- Per-contact state is saved by Connection's ordinary profile codec.
local Progress={}
local MAX=8
-- The host binds Core.award once. Standalone timeline readers and older
-- integrations can still replay milestones at the original rate.
function Progress.award(c,f,t,a)
 c.friendship=math.clamp((c.friendship or 0)+f,0,100)
 c.trust=math.clamp((c.trust or 0)+t,0,100)
 c.attraction=math.clamp((c.attraction or 0)+a,0,100)
end
-- Append only. Position defines both the permanent bit and the history ID.
-- The name doubles as the short, readable kind passed to Feedback.commit.
local rewards={
 {"Remembered their coffee order",3,4,1},
 {"Family stories",3,4,1},
 {"Listening after a hard day",3,5,1},
 {"Making amends",3,4,1},
 {"Breakfast plans",3,2,3},
 {"Talking about home",3,4,2},
}
-- The keys are partial paths, never inferred from a contact's current mood or
-- the navigation node alone. A number closes a route. Alternatives share a bit.
local steps={
 day={order="ordered",story="family"}, ordered={cinnamon=1}, family={sibling=2},
 rough={listen="support",vent="venting"}, support={advice="listening"},
 listening={heard=3,goon="overwork"}, overwork={fair=3},
 venting={snap="amends",miss="amends"}, amends={call=4},
 fun={stack="breakfast",chef="breakfast"}, breakfast={sweet=5,flirt=5},
 secret={familiar="home",awake="home"}, home={sweet=6,flirt=6},
}
local start={day="day",rough="rough",fun="fun",secret="secret"}
-- Check the result of Branches.delivered, including partial paths. For example
-- b_sweet can receive a neutral response, which is not a successful ending.
local nodes={
 day="coffee",order="promise",cinnamon="warm",story="family",sibling="open",
 rough="rough",listen="support",advice="listening",heard="open",goon="overwork",fair="warm",
 vent="venting",snap="amends",miss="amends",call="home",fun="pancakes",stack="warm",
 chef="warm",secret="homesick",familiar="warm",awake="warm",sweet="close",flirt="close",
}
local neutral={day=true,rough=true,story=true,snap=true}
local function integer(n,lo,hi)
 return type(n)=="number" and n%1==0 and n>=lo and n<=hi
end
-- Only the immediate matching Feedback.commit may consume this display hint.
-- No text, handles or transient references enter the saved timeline.
local subjects={"music","food","sports","cars","travel","movies"}
local milestones={"Picked a song together","A meal to share","Friendly competition","A favorite road","A weekend away","A movie for two"}
local function context(c,t,mood,now,step,at)
 if type(now)~="number" or not (now>=0 and now<math.huge) or (mood~="neutral" and mood~="positive") then return end
 local index=table.find(subjects,t)
 if index and type(c.path)=="string" and c.path:match("^"..t.."[1-6]$") then
  c.contextStep=c.path;c.contextAt=now;return
 end
 if type(step)~="string" or type(at)~="number" or now<=at then return end
 local topic=step:match("^(%a+)[1-6]$") or step:match("^(%a+)_echo$")
 index=table.find(subjects,topic)
 if not index or t~="b_"..tostring(c.lastBranch) then return end
 if step==topic.."_echo" then
  if mood~="positive" or c.path~="home" or c.lastBranch~=topic.."_link" then return end
  local flags=c.contextWins or 0;local bit=bit32.lshift(1,index-1)
  if not integer(flags,0,63) or bit32.band(flags,bit)~=0 then return end
  c.contextWins=bit32.bor(flags,bit)
  local favorite=c.favorite==topic or c.learnedLike==topic
  Progress.award(c,if favorite then 4 else 3,3,2)
  return milestones[index],3
 end
 if c.path==topic.."_echo" and type(c.lastBranch)=="string" and c.lastBranch:match("^"..step.."[pni]$") then
  c.contextStep=c.path;c.contextAt=now
 end
end
local pending=setmetatable({},{__mode="k"})
function Progress.reset(c)
 if not c then return end
 c.contextStep=nil;c.contextAt=nil
 c.branchStep=nil
 c.branchAt=nil
 pending[c]=nil
end
function Progress.delivered(c,topic,mood,gameMinute,clock,packTitle)
 if not c then return nil end
 local step,at=c.branchStep,c.branchAt
 local ctx,stamp=c.contextStep,c.contextAt
 Progress.reset(c)
 if c.matched~=true or type(topic)~="string" then return nil end
 pending[c]={topic=topic,minute=gameMinute,packTitle=packTitle}
 local title,value=context(c,topic,mood,clock,ctx,stamp)
 if title then return title,value end
 if topic:sub(1,2)~="b_" then return nil end
 local id=topic:sub(3)
 if not nodes[id] or c.lastBranch~=id or c.path~=nodes[id]
  or mood~=(if neutral[id] then "neutral" else "positive") then return nil end
 if type(clock)~="number" or not (clock>=0 and clock<math.huge) then return nil end
 -- Delivered branch turns must advance the active simulation clock. Clock
 -- changes across midnight or a rolled-back game day do not grant new wins.
 local nextStep=start[id]
 if not nextStep and steps[step] and type(at)=="number" and clock>at then
  nextStep=steps[step][id]
 end
 if type(nextStep)=="string" then
  c.branchStep=nextStep
  c.branchAt=clock
  return nil
 end
 if not nextStep then return nil end
 c.path="home"
 local wins=c.branchWins or 0
 if not integer(wins,0,63) then return nil end
 local bit=bit32.lshift(1,nextStep-1)
 if bit32.band(wins,bit)~=0 then return nil end
 local reward=rewards[nextStep]
 c.branchWins=bit32.bor(wins,bit)
 Progress.award(c,reward[2],reward[3],reward[4])
 return reward[1],3
end

-- Stable numeric IDs keep the save small even with dozens of contacts.
-- Keep existing positions when adding labels. IDs 01-09 are reserved for wins.
local labels={}
for i,label in ipairs({
 "Met in person","Conversation","Spoken line","Text message","Shared dance",
 "Time together","Drive","Date invitation","Missed invitation","Made plans",
 "Exchanged numbers","Changed plans","Partner pose","Cleared the air","Shared a drink",
 "Danced nearby","Sat together","Leaned together","Relaxed together","Socialized",
 "Played pool","Played basketball","Raced together","Spent time together",
 "Talked about music","Talked about food","Talked about sports","Talked about cars",
 "Talked about travel","Talked about movies","Caught up about the day","Talked about coffee",
 "Talked about family","Talked about work","Offered support","Shared a joke",
 "Talked about breakfast","Talked about home","Opened up","Made a connection",
 "Talked about a date","Talked about a drive","Talked about dancing","Talked about meeting again",
 "Held hands","Shared a hug","Shared a kiss","Went on a date",
}) do labels[9+i]=label end
local kinds={
 greet=10,talk=11,speech=12,text=13,dance=14,hangout=15,drive=16,ask=17,missed=18,plan=19,
 contact=20,cancel=21,selfie=22,repair=23,drink=24,dancefloor=25,sit=26,lean=27,relax=28,
 socialize=29,pool=30,basketball=31,race=32,activity=33,hands=54,hug=55,kiss=56,date=57,
}
for i,r in ipairs(rewards) do labels[i]=r[1];kinds[r[1]]=i end
for i,label in ipairs(milestones) do labels[57+i]=label;kinds[label]=57+i end
labels[64]="Learned a favorite";labels[65]="Shared a preference"
kinds[labels[64]]=64;kinds[labels[65]]=65
labels[66]="Conversation bonus"
labels[67]="Shared a drink";labels[68]="Handed over an item";labels[69]="Walked hand in hand"
kinds.giveDrink=67;kinds.gift=68;kinds.walkHands=69
local topics={
 tale_bonus=66,
 music=34,food=35,sports=36,cars=37,travel=38,movies=39,
 b_day=40,b_rough=40,b_coffee=41,b_order=41,b_cinnamon=41,b_forget=41,
 b_story=42,b_caught=42,b_sibling=42,b_vent=43,b_listen=43,b_goon=43,b_cover=43,b_fair=43,
 b_advice=44,b_heard=44,b_unsure=44,b_distract=45,b_bird=45,
 b_fun=46,b_stack=46,b_salt=46,b_chef=46,b_secret=47,b_familiar=47,b_awake=47,
 b_snap=48,b_miss=48,b_lost=48,b_call=48,b_draft=48,b_sweet=49,b_flirt=49,
 b_tender=49,b_quiet=49,b_date=50,b_drive=51,b_dance=52,b_again=53,
}
-- Stable two-character timeline codes. Keep these assignments across releases.
local conversationTitles={
 A0="On the court",
 A1="Our dance",
 A2="Giving you space",
 A3="That drink",
 A4="Our drive",
 A5="A little something",
 A6="A drink for you",
 A7="When we said hi",
 A8="Holding hands",
 A9="That hug",
 B0="About that kiss",
 B1="Taking a breather",
 B2="When we met up",
 B3="Our picture",
 B4="At the pool table",
 B5="That race",
 B6="An easy minute",
 B7="Back together",
 B8="Riding together",
 B9="Checking in",
 C0="Losing sight of each other",
 C1="A place to sit",
 C2="Meeting people",
 C3="Talking in person",
 C4="Waiting for me",
 C5="Walking hand in hand",
 F0="Keep me company",
 F1="A spare plate",
 F2="A cheap day off",
 F3="A song under your breath",
 F4="The first bad review",
 F5="Room on the team",
 F6="A little short",
 F7="The picture that stayed",
 F8="Two minutes left",
 F9="Something good to report",
 G0="The pink box",
 G1="The long way round",
 G2="Two notes through the wall",
 G3="The seat behind me",
 G4="Chalk line",
 G5="The other red truck",
 G6="No room on the cone",
 G7="The chicken on the map",
 G8="One more song",
 G9="The little dog in goal",
 I0="First call",
 I1="Inside the cover",
 I2="The quiet side of a song",
 I3="The blurry one",
 I4="Lights out dinner",
 I5="Last across the line",
 I6="Two rooms over",
 I7="The sound of a short text",
 I8="The good plate",
 I9="Past security",
 K0="Somebody else's coffee",
 K1="The best seat in the kitchen",
 K2="First repair",
 K3="An ending you can live with",
 K4="The hand-painted mile",
 K5="One clean throw",
 K6="What lasts a week",
 K7="The passenger seat",
 K8="A voice you know",
 K9="A little late",
 L0="Four frames",
 L1="The extra cup",
 L2="One clean turn",
 L3="Chalk on your sleeve",
 L4="On the air",
 L5="Across the channel",
 L6="Last song nerves",
 L7="Sugar on the collar",
 L8="Rain check",
 L9="Loud shirt",
 R0="A proper introduction",
 R1="Spare tire hours",
 R2="The episode ahead",
 R3="From the bleachers",
 R4="A little off key",
 R5="Two checks",
 R6="One bar left",
 R7="First one up",
 R8="Before the next exit",
 R9="Two stems in a jar",
 S0="At the shallow end",
 S1="When the keys go down",
 S2="The other window",
 S3="Write down the names",
 S4="Burnt edges",
 S5="The far end of the map",
 S6="An empty passenger seat",
 S7="The second try",
 S8="A song for an empty room",
 S9="An ordinary ending",
}
local titleCodes={}
for code,title in pairs(conversationTitles) do titleCodes[title]=code end
labels[70]="Conversation"
labels[71]="Private time";kinds["Private time"]=71
-- One ASCII record: two label characters, one offset grade, optional unwrapped
-- minute in hex, comma. Eight entries take 32-96 bytes with no escaped data.
local function entries(c)
 local s=c and c.timeline
 if type(s)~="string" or #s>MAX*12 then return {} end
 local out={}
 for part in s:gmatch("([^,]+),") do
  local tag,_,stamp=part:match("^([%dA-Z]%d)([0-8])(%x*)$")
  local id=tonumber(tag)
  if (labels[id] or conversationTitles[tag]) and #stamp<=8 then
   table.insert(out,part)
   if #out==MAX then break end
  end
 end
 return out
end
function Progress.record(c,kind,grade,gameMinute)
 if not c then return false end
 local hint=pending[c]
 pending[c]=nil
 if type(kind)~="string" or kind=="" or not integer(grade,-4,4) then return false end
 local id=kinds[kind] or topics[kind] or 33
 local custom
 if kind=="text" and hint and hint.minute==gameMinute then
  if hint.topic:sub(1,5)=="pack:" then
   local a=c.texting
   -- Keep the transcript intact. Only the completed exchange takes a timeline slot.
   if not a or a.pack or not a.finishedPack or a.endedEarly or hint.topic~="pack:"..tostring(a.lastPack) then return false end
   local title=hint.packTitle
   if type(title)~="string" or #title==0 or #title>144 or title:find("%c") then title="Conversation" end
   id=titleCodes[title] or 70
   if id==70 then custom=title end
  else id=topics[hint.topic] or id end
 elseif kind=="talk" then
  id=topics[c.streetTopic] or id
 end
 local stamp=if integer(gameMinute,0,4294967295) then string.format("%X",gameMinute) else ""
 local code=if type(id)=="number" then string.format("%02d",id) else id
 local row=code..tostring(grade+4)..stamp
 local list=entries(c)
 -- Collapse identical generic speech observations within the same game minute.
 if id==12 and stamp~="" and list[1]==row then return false end
 if #list>=MAX then
  local prior=table.remove(list)
  if prior:sub(1,2)=="70" and type(c.customTitles)=="table" and #c.customTitles>0 then
   table.remove(c.customTitles)
   if #c.customTitles==0 then c.customTitles=nil end
  end
 end
 if custom then
  if type(c.customTitles)~="table" then c.customTitles={} end
  if #c.customTitles>=MAX then table.remove(c.customTitles) end
  table.insert(c.customTitles,1,custom)
 end
 table.insert(list,1,row)
 c.timeline=table.concat(list,",")..","
 return true
end
function Progress.view(c,includeWins)
 local rows,shown={},{}
 local custom=0
 for _,part in ipairs(entries(c)) do
  local tag=part:sub(1,2)
  local id=tonumber(tag) or 70
  local title=conversationTitles[tag]
  if tag=="70" then
   custom+=1
   if type(c.customTitles)=="table" then title=c.customTitles[custom] end
  end
  -- Old discovery records used milestone IDs with a zero grade. Decode them only
  -- when the contact actually knows the corresponding detail. Never rewrite saves.
  if part:sub(3,3)=="4" then
   if id==60 and c.learnedLike then id=64
   elseif id==61 and c.learnedPrivate then id=65 end
  end
  shown[id]=true
  local stamp=part:sub(4)
  local grade=tonumber(part:sub(3,3))-4
  table.insert(rows,{label=title or labels[id],grade=grade,
   minute=if stamp~="" then tonumber(stamp,16) else nil,
   bonus=id<=#rewards or id==66 or (id>=58 and id<=63) or (id==70 and grade>0)})
 end
 if includeWins and c and integer(c.branchWins,1,63) then
  for id=1,#rewards do
   if not shown[id] and bit32.band(c.branchWins,bit32.lshift(1,id-1))~=0 then
    table.insert(rows,{label=labels[id],bonus=true,grade=3,archived=true})
   end
  end
 end
 if includeWins and c and integer(c.contextWins,1,63) then
  for idx,label in ipairs(milestones) do
   if not shown[57+idx] and bit32.band(c.contextWins,bit32.lshift(1,idx-1))~=0 then
    table.insert(rows,{label=label,bonus=true,grade=3,archived=true})
   end
  end
 end
 return rows
end
return Progress

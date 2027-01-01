local Core,Store=modules.connection_core,modules.connection_store
local Branches,Progress,Feedback=modules.connection_branches,modules.connection_progress,modules.connection_feedback
local minute=720
local function low()return 0 end
local function high()return 1 end
local function scoped(s,c)
 Core.packScope(s,"0xFBF1DAE41545B75D","1345888a")
 return s,c
end
local function fixture()
 local s=Core.new()
 local c=Core.profile(s,low,"street")
 c.personality="creative"
 assert(Core.offer(s,c,c.style,low,nil,true))
 c.friendship=80;c.trust=80;c.attraction=80;c.dates=2
 c.texting={lastMinute=0,nextAt=0,queue={},sends={},vibe=3}
 c.memory={score=7,count=1,lastGrade=1}
 s.clock=700
 return scoped(s,c)
end
local function reboot(s,c)
 local x=assert(Store.unpack(assert(Store.pack({p=s})))).p
 return scoped(x,x.profiles[c.id])
end
local function pick(s,c) return Core.textView(s,c,minute,true).dialogue end
local function send(s,c,choice)
 local ok,msg=Core.text(s,c.id,choice.id,low,minute,Branches)
 assert(ok,msg)
 assert(#c.texting.queue==1 and not Core.advanceReply(s,c,minute,{}))
end
local function deliver(s,c)
 s.clock+=110
 local title=Core.pendingTitle(s,c,minute)
 assert(title)
 local text,mood,topic,grade=Core.advanceReply(s,c,minute,{})
 assert(text and not Core.advanceReply(s,c,minute,{}))
 Branches.delivered(c,topic,mood)
 local k,value=Progress.delivered(c,topic,mood,minute,s.clock,title)
 if not k then k,value=Feedback.reply(topic,mood,grade) end
 local recorded=Progress.record(c,k,value,minute)
 return grade,recorded
end
local function moment(s,c,n)
 c.outingMemories={profile=c.id,events={{kind="dance",serial=n}}}
 local row=pick(s,c).topics[1]
 assert(row.label=="Our dance")
 send(s,c,row)
end
local function checkBlock(s,c)
 local a=c.texting
 local last=c.messages[#c.messages]
 local count,n=#a.sends,#a.queue
 local rand=function()error("blocked invitation rolled for consent")end
 assert(not Core.pinNotice(c,"A new pin"))
 assert(not Core.invite(s,c.id,rand,nil,minute))
 assert(not Core.invite(s,c.id,rand,"a private scene",minute))
 assert(not c.lastPrivateInvite and #a.sends==count and #a.queue==n and c.messages[#c.messages]==last)
 assert(pick(s,c).active.label=="Our dance")
end
do
 local s,c=fixture()
 moment(s,c,1)
 -- Cooldown already elapsed but NPC has not answered yet.
 s.clock+=6
 checkBlock(s,c)
 s,c=reboot(s,c)
 assert(#c.texting.queue==1)
 local grade,recorded=deliver(s,c)
 assert(grade==0 and not recorded and #Progress.view(c,true)==0)
 checkBlock(s,c)
 s,c=reboot(s,c)
 assert(#pick(s,c).choices==3 and c.outingMemories.events[1].used)
 send(s,c,pick(s,c).choices[1])
 grade,recorded=deliver(s,c)
 assert(grade==0 and not recorded)
 send(s,c,pick(s,c).choices[1])
 grade,recorded=deliver(s,c)
 assert(grade==1 and recorded and Core.score(c)==81)
 s,c=reboot(s,c)
 local rows=Progress.view(c,true)
 assert(#rows==1 and rows[1].label=="Our dance" and rows[1].grade==1 and rows[1].bonus)
 assert(not c.customTitles and #c.timeline<=12)
 moment(s,c,2);deliver(s,c)
 send(s,c,pick(s,c).choices[2])
 grade,recorded=deliver(s,c)
 rows=Progress.view(c,true)
 assert(grade==0 and recorded and #rows==2 and not rows[1].bonus and rows[1].grade==0 and rows[2].bonus)
 assert(Core.score(c)==81)
 moment(s,c,3);deliver(s,c)
 send(s,c,pick(s,c).exit)
 grade,recorded=deliver(s,c)
 assert(grade==0 and not recorded and #Progress.view(c,true)==2)
 assert(Core.pinNotice(c,"New pin") and c.messages[#c.messages].text=="New pin")
 print("PASS pin repair and both private buttons keep pending and active turns through restart; completion, repeat and wrap grades")
end
do
 local s,c=fixture()
 c.friendship=1;c.trust=1;c.attraction=1
 local topic=modules.connection_packs.topics["tide.g01"]
 local option
 for _,o in ipairs(pick(s,c).topics) do if o.label==topic.title then option=o end end
 assert(option)
 c.replyCredits={710,711,712}
 send(s,c,option);deliver(s,c)
 send(s,c,pick(s,c).choices[2])
 local grade,recorded=deliver(s,c)
 local row=Progress.view(c,true)[1]
 assert(recorded and grade==0 and row.label==topic.title and not row.bonus and not c.customTitles)
 -- Simulate a pending record from an installed writer extension.
 c.texting.finishedPack="author_stamp";c.texting.lastPack="pier.ticket";c.texting.endedEarly=false
 Progress.delivered(c,"pack:pier.ticket","positive",minute,s.clock,"A custom postcard")
 assert(Progress.record(c,"text",1,minute))
 s,c=reboot(s,c)
 row=Progress.view(c,true)[1]
 assert(row.label=="A custom postcard" and row.grade==1 and row.bonus)
 for n=1,8 do assert(Progress.record(c,"talk",0,minute+n)) end
 assert(not c.customTitles and #Progress.view(c,true)==8)
 assert(Progress.view({timeline="6652B,5442A,"},true)[1].bonus)
 print("PASS stock and author titles, grade cap, custom title eviction and legacy memory")
end
do
 local state
 local native=0
 local function forward() native+=1 end
 local function handle(fn,args)
  if fn=="connection.text" then return true end
  return Core.invite(state,args[1],args[2],if fn=="connection.special" then "a private scene" else nil,minute)
 end
 -- DISPATCH
 local c
 for _,fn in ipairs({"connection.invite","connection.special"}) do
  for _,rand in ipairs({low,high}) do
   state,c=fixture()
   assert(dispatch(fn,{c.id,rand})==(rand==low))
   assert(c.texting.nextAt==state.clock+1)
   assert(c.lastPrivateInvite==state.clock and #c.texting.sends==1 and c.texting.sends[1]==minute)
   assert(#c.messages==2 and #c.texting.queue==0 and native==0)
   state,c=reboot(state,c)
   assert(not Core.text(state,c.id,pick(state,c).topics[1].id,low,minute,Branches))
   assert(not dispatch(fn,{c.id,rand}) and #c.messages==2)
   state.clock+=.99
   assert(not dispatch(fn,{c.id,rand}) and #c.texting.sends==1)
   -- Simulate last release's full counter and long cooldown.
   for i=2,50 do c.texting.sends[i]=minute end
   c.texting.nextAt=c.lastText+30
   state.clock=c.lastText+1
   assert(Core.invite(state,c.id,low,nil,minute))
   assert(#c.texting.sends<=4 and c.texting.sends[#c.texting.sends]==minute)
  end
 end
 dispatch("connection.text",{c.id})
 assert(native==1)
 print("PASS private accept and decline, both routes, short guard, unlimited sends and native SMS separation")
end
do
 local activity={id="same"}
 local captured={}
 local companion={moment=function(j,k)assert(j==activity);table.insert(captured,k)end}
 -- RECORD INTERACTION
 local c={id="same"}
 companion.recordInteraction(c,"dancefloor")
 companion.recordInteraction({id="other"},"dance")
 assert(#captured==0)
 assert(Progress.record(c,"dancefloor",0,720))
 assert(Progress.view(c,true)[1].label=="Danced nearby")
 companion.recordInteraction(c,"dance")
 assert(#captured==1 and captured[1]=="dance")
 print("PASS solo dance stays distinct from a paired dance")
end

-- Append to text_test.luau. Exercise the same Luau entry points used by the phone.
do
 local function middle() return .5 end
 local function propose(s,c,when,random)
  local ok,note=Core.phonePlan(s,c,"hangout",random or middle,when)
  assert(ok,note)
  local head=c.texting.queue[1]
  assert(head and #c.texting.queue==1)
  local delay=head.due-s.clock
  assert(delay>=1.4999 and delay<=10.0001)
  return delay
 end
 local function timed(personality,hot,when,random)
  local s,c=fixture()
  c.personality=personality
  if not hot then c.texting.vibe=0;c.memory.lastGrade=-1 end
  return propose(s,c,when,random)
 end
 local fresh=timed("creative",true,minute)
 assert(fresh<timed("creative",false,minute))
 assert(fresh<timed("creative",true,120))
 assert(timed("outgoing",true,minute)<timed("reserved",true,minute))
 assert(timed("creative",true,minute,low)<timed("creative",true,minute,high))
 timed("reserved",false,120,high)
 local s,c=fixture()
 local a=c.texting
 c.lastText=s.clock-.5;a.nextAt=c.lastText+30
 for i=1,50 do a.sends[i]=minute end
 local status=Core.textView(s,c,minute,true)
 assert(status.secondsUntilText==.5 and not status.hourLimited and status.remainingTexts==nil)
 assert(not Core.phonePlan(s,c,"hangout",middle,minute))
 s.clock+=.5
 local first=propose(s,c,minute)
 assert(math.abs(first-fresh)<.001)
 assert(#a.sends<=4 and a.pulse==1)
 s.clock=a.queue[1].due-.01
 assert(not Core.advanceReply(s,c,minute,{}))
 assert(not Core.phonePlan(s,c,"hangout",middle,minute))
 s.clock=a.queue[1].due
 assert(Core.advanceReply(s,c,minute,{}))
 assert(c.plan=="hangout" and a.pulse>1 and a.pulse<=2)
 assert(Core.cancelPlan(c))
 local second=propose(s,c,minute)
 assert(second<first)
 local due=c.texting.queue[1].due
 s,c=reboot(s,c)
 assert(math.abs(c.texting.queue[1].due-due)<.001)
 s.clock=c.texting.queue[1].due
 assert(Core.advanceReply(s,c,minute,{}) and Core.cancelPlan(c))
 local last=propose(s,c,minute)
 assert(last<second)
 for i=1,55 do
  s.clock=c.texting.queue[1].due
  assert(Core.advanceReply(s,c,minute,{}) and Core.cancelPlan(c))
  last=propose(s,c,minute)
 end
 assert(last<second and #c.messages==24 and #c.texting.sends<=4 and c.texting.pulse<=8)
 assert(Core.cancelPlan(c))
 s.clock+=31
 assert(math.abs(propose(s,c,minute)-first)<.001,"momentum did not cool after silence")
 -- One character's rhythm never affects another thread. Phone invitations
 -- use the same debounce even if an old 300-second invite timestamp exists.
 local other=Core.profile(s,low,"street")
 assert(Core.offer(s,other,other.style,low,nil,true))
 other.trust=80;other.friendship=80;other.attraction=80;other.dates=1
 other.personality="creative";other.texting={sends={},queue={},lastMinute=0,nextAt=0,vibe=3}
 other.memory={score=7,count=1,lastGrade=1}
 assert(math.abs(propose(s,other,minute)-first)<.001)
 assert(Core.cancelPlan(other))
 assert(not Core.phoneAsk(s,other,high,minute))
 s.clock+=1
 other.lastInvite=s.clock-.1
 assert(Core.phoneAsk(s,other,high,minute))
 assert(other.texting.queue[1].topic=="ask_no")
 -- After one second the debounce is over, but a second branch cannot be sent
 -- on top of a pending one. A rejected double tap never adds momentum.
 s,c=fixture()
 local row=pick(s,c).topics[1]
 send(s,c,row)
 local pulse=c.texting.pulse
 s.clock+=1
 assert(Core.textView(s,c,minute,true).secondsUntilText==0)
 assert(not Core.text(s,c.id,row.id,middle,minute,Branches))
 assert(c.texting.pulse==pulse and #c.texting.queue==1)
 print("PASS unlimited chat, 1s debounce, play-time traffic, warmth, clock, personality, isolation, save and pending guards")
end

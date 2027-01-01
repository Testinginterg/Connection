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
   assert(c.texting.nextAt==state.clock+(if rand==low then 5 else 30))
   assert(c.lastPrivateInvite==state.clock and #c.texting.sends==1 and c.texting.sends[1]==minute)
   assert(#c.messages==2 and #c.texting.queue==0 and native==0)
   state,c=reboot(state,c)
   assert(not Core.text(state,c.id,pick(state,c).topics[1].id,low,minute,Branches))
   assert(not dispatch(fn,{c.id,rand}) and #c.messages==2)
   state.clock+=31
   assert(not dispatch(fn,{c.id,rand}) and #c.texting.sends==1)
   state.clock+=300
   for i=2,50 do c.texting.sends[i]=minute end
   assert(not dispatch(fn,{c.id,rand}) and #c.messages==2)
   assert(Core.invite(state,c.id,low,nil,minute+60))
   assert(#c.texting.sends==1 and c.texting.sends[1]==minute+60)
  end
 end
 dispatch("connection.text",{c.id})
 assert(native==1)
 print("PASS private accept and decline, both routes, cooldown, cap, hourly reset and native SMS separation")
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

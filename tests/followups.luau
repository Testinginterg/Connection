-- Appended to the conversation fixture and released modules by tests/offline.py.
local Texts=modules.connection_texts
local actor="0xFBF1DAE41545B75D"
local function event(c,k,action,mood)
 return {key=string.rep(k,32),player=actor,partner=c.id,name=c.name,date=true,place="Paradise RV Park",
  minute=660,steps={{scene="cn_local",action=action,slot=0,surface="none"}},
  mood=mood or "positive",delta=1,appeal=1,discussed=false}
end
local function pair(action,mood)
 local s,c=fixture()
 c.tastes={};c.perception=1
 c.encounters={event(c,"a",action or "dance",mood)}
 return s,c
end
local function restored(s,c)
 local fresh=assert(Store.unpack(assert(Store.pack({[actor]=s}))))[actor]
 Core.resumeThreads(fresh)
 return scoped(fresh,fresh.profiles[c.id])
end
local function snapshot(s,c)
 return Core.textView(s,c,minute,true)
end
do
 local s,c=pair("dance","mixed")
 c.encounters[1].place="your place"
 c.encounters[1].steps[2]={scene="cn_2",slot=0,action="kiss",surface="none"}
 c.tastes={dance=false,kiss=true}
 local row=Texts.followups(c)[1]
 assert(row.title=="Dancing together" and row.detail:find("my place",1,true))
 c.tastes={dance=true,kiss=false}
 assert(Texts.followups(c)[1].title=="That kiss")
end
do
 local s,c=pair("dance")
 c.encounters[1].place="your place"
 s.helloAt=0
 local who,text=Core.initiate(s,minute,low,true)
 assert(who==c and text:find("your place",1,true))
end
do
 -- An older contact with no records keeps the normal picker, with no writes.
 local s,c=fixture()
 local v=snapshot(s,c)
 assert(#v.followups==0 and #v.dialogue.topics>=10 and not c.encounters)
 local typical=v.dialogue.topics[1]
 send(s,c,typical)
 c.tastes={};c.perception=0;c.encounters={event(c,"a","kiss")}
 s,c=restored(s,c)
 assert(snapshot(s,c).followups[1].topic=="" and pick(s,c).active.label==typical.label)
 assert(deliver(s,c)==0 and not c.encounters[1].discussed)
 assert(snapshot(s,c).followups[1].topic=="")
end
do
 local s,c=pair("kiss")
 local e=event(c,"b","dance")
 e.steps[2]={action="climax",scene="cn_last",slot=0,surface="none"}
 table.insert(c.encounters,e)
 c.outingMemories={profile=c.id,events={{kind="greet",serial=1}}}
 local first=Texts.followups(c)[1]
 assert(first.key==e.key and first.detail:find("Paradise RV Park",1,true) and first.detail:find("our dance",1,true))
 assert(first.title=="Dancing together" and not first.discussed and not e.discussed)
 local d=pick(s,c)
 assert(first.topic==d.topics[1].id and first.detail==d.topics[1].hint and #first.topic<=96)
 local old=d.topics[2].id
 local function reject(t) assert(not Core.text(s,c.id,t,low,minute,Branches)) end
 reject(first.topic.."x")
 c.lastText=s.clock;c.texting.nextAt=s.clock+1
 reject(first.topic)
 assert(not e.discussed and #c.messages==0)
 s.clock+=2
 send(s,c,{id=first.topic})
 assert(e.discussed and c.messages[#c.messages].text==first.detail)
 reject(first.topic)
 assert(not c.encounters[1].discussed and not c.outingMemories.events[1].used)
 s,c=restored(s,c)
 assert(#c.texting.queue==1 and snapshot(s,c).followups[1].topic=="")
 assert(deliver(s,c)==0 and #pick(s,c).choices==3)
 assert(c.messages[#c.messages].text:find("little step",1,true))
 s,c=restored(s,c)
 send(s,c,pick(s,c).choices[1])
 assert(deliver(s,c)==0 and #pick(s,c).choices==2)
 send(s,c,pick(s,c).choices[1])
 s,c=restored(s,c)
 local grade,recorded=deliver(s,c)
 assert(grade==1 and recorded and Core.score(c)==81 and #Progress.view(c,true)==1)
 assert(not pick(s,c).active and pick(s,c).finished:find("Dancing together",1,true))
 local list=Texts.followups(c)
 assert(list[1].key==c.encounters[1].key and list[1].topic~="" and list[2].discussed and list[2].topic=="")
 reject(first.topic);reject(old)
 assert(not c.encounters[1].discussed and #c.texting.queue==0)
end
do
 local s,c=pair("embrace","negative")
 send(s,c,pick(s,c).topics[1]);deliver(s,c)
 send(s,c,pick(s,c).choices[1]);deliver(s,c)
 send(s,c,pick(s,c).choices[1])
 assert(deliver(s,c)==0 and Core.score(c)==80 and not pick(s,c).active)
end
do
 local s,c=pair("hold_hands")
 send(s,c,pick(s,c).topics[1])
 c.encounters={event(c,"b","other"),event(c,"c","other"),event(c,"d","other"),event(c,"e","other")}
 -- Older action aged out while this answer was in flight. No stray line or award.
 s.clock+=30
 assert(not pick(s,c).active and #c.texting.queue==0 and not Core.advanceReply(s,c,minute,{}))
 assert(#c.messages==1 and Core.score(c)==80)
end
do
 local s,c=pair("cuddle")
 s.helloAt=0
 local who,text,t=Core.initiate(s,minute,low,true)
 assert(who==c and t=="pack:followup" and text:find("Paradise RV Park",1,true))
 assert(c.encounters[1].discussed and #c.messages==1 and #c.texting.sends==0)
 assert(not Core.initiate(s,minute,low,true))
 s,c=restored(s,c)
 send(s,c,pick(s,c).exit)
 local grade,recorded=deliver(s,c)
 assert(grade==0 and not recorded and #pick(s,c).choices==0)
end
for _,why in ipairs({"recent","expired","mixed","negative","discussed","other","duplicate","badslot","wrongactor"}) do
 local s,c=pair("massage")
 local e=c.encounters[1]
 if why=="recent" then e.minute=minute-14
 elseif why=="expired" then e.minute=0
 elseif why=="discussed" then e.discussed=true
 elseif why=="other" then e.partner="contact-999"
 elseif why=="duplicate" then c.encounters[2]=e
 elseif why=="badslot" then e.steps[1].slot=2
 elseif why=="wrongactor" then e.player="someone else"
 else e.mood=why end
 s.helloAt=0
 local _,_,t=Core.initiate(s,if why=="expired" then 2160 else minute,low,true)
 assert(t~="pack:followup" and (why=="discussed" or not e.discussed))
end
do
 local s,c=pair("kiss","neutral")
 local id=Texts.followups(c)[1].topic
 Core.packScope(s,actor,"bbbbbbbb")
 assert(not Core.text(s,c.id,id,low,minute,Branches))
 Core.packScope(s,"different","cccccccc")
 assert(#Texts.followups(c)==0 and not c.encounters[1].discussed)
end
print("PASS follow-up priority, previews, cooldown, resume, choices, scoring, stale records and NPC initiative")

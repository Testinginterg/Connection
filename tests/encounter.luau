-- Use the same module prefix as attraction.luau.
do
 local Core,Store=modules.connection_core,modules.connection_store
 local award,reward=B.award,Core.resolveReward
 B.award=Core.award
 Core.resolveReward=function(c) return B.multiplier(c,nil,50) end
 local player="0xFBF1DAE41545B75D"
 local function profile()
  local s=Core.new()
  local c=Core.profile(s,function()return 0 end,"street")
  c.matched=true;c.friendship=75;c.trust=75;c.attraction=75
  c.name="Renée";c.personality="outgoing";c.memory={player=player:upper(),score=4}
  table.insert(s.contacts,c.id)
  return c,s
 end
 local function event(c,n,actions)
  local steps={}
  for i,a in ipairs(actions) do
   steps[i]={action=a,scene="cn_"..string.format("%024x",i+n*10),slot=1,surface="none"}
  end
  return {key=string.format("%032x",n),player=player,partner=c.id,name=c.name,
   date=n%2==0,place="the pier",minute=1400+n,steps=steps}
 end
 local function latest(c) return c.encounters[#c.encounters] end
 local function roundtrip(c,s)
  local p=assert(Store.pack({[player]=s}))
  local saved=assert(Store.unpack(p))[player]
  return saved.profiles[c.id],saved,p.bytes
 end
 local c,s=profile()
 local out={}
 B.describe(c,out)
 assert(#out.tastes==0 and out.perception==0 and B.multiplier(c,nil,nil)==100)
 assert(not c.tastes and not c.encounters and not c.encounterHistory and not c.perception)
 c,s=roundtrip(c,s)
 assert(not c.encounters and not c.tastes)
 local bad=event(c,1,{"dance"})
 local function reject(e)
  local history,tastes,score,offset=c.encounters,c.tastes,Core.score(c),c.perception
  assert(B.encounter(c,e)==false)
  assert(history==c.encounters and tastes==c.tastes and score==Core.score(c) and offset==c.perception)
 end
 reject(nil);reject(false);reject({})
 for k,v in pairs({name="Other",partner="different",date=1,key=string.rep("A",32),
  player="different",minute=-1,place="bad\nline",completed=false}) do
  local e=table.clone(bad);e[k]=v;reject(e)
 end
 for _,v in ipairs({{},{"dance","hug"},{"dance","kiss","dance","kiss","other","dance"}}) do
  reject(event(c,1,v))
 end
 local wrong=event(c,1,{"dance","kiss"})
 wrong.steps[2].slot=0;reject(wrong)
 wrong.steps[2].slot=1;wrong.steps[2].surface="chair";reject(wrong)
 wrong.steps[2].surface="none";wrong.steps[2].scene=wrong.steps[1].scene;reject(wrong)
 wrong.steps[2]=nil;wrong.steps[7]=wrong.steps[1];reject(wrong)
 c.archived=true;reject(bad);c.archived=nil
 c.matched=false;reject(bad);c.matched=true

 local e=event(c,1,{"dance","dance","climax"})
 assert(B.encounter(c,e))
 local first=latest(c)
 assert(first.mood=="positive" and first.delta==2 and first.appeal==2 and not first.discussed)
 assert(not first.date and first.partner==c.id and first.player==player and first.minute==1401)
 assert(c.perception==2 and Core.score(c)==77 and c.memory.score==4 and B.multiplier(c,nil,50)==102)
 reject(e)
 e.steps[1].action="other";e.place="elsewhere"
 assert(first.place=="the pier" and first.steps[1].action=="dance" and #first.steps==3)
 B.describe(c,out)
 assert(out.perception==2 and #out.tastes==1 and out.tastes[1].like and out.tastes[1].actions=="dance")
 assert(B.encounter(c,event(c,2,{"dance"})) and latest(c).delta==0 and latest(c).appeal==0)
 assert(B.encounter(c,event(c,3,{"other","climax"})) and latest(c).mood=="neutral")
 assert(Core.score(c)==77 and latest(c).delta==0)
 local disliked
 for _,action in ipairs({"oral","manual","anal","vaginal","massage","kiss","feet","guide","cling","teasing","hold_hands"}) do
  local trial=table.clone(c)
  assert(B.encounter(trial,event(trial,4,{action})))
  if latest(trial).mood=="negative" then disliked=action;break end
 end
 assert(disliked and c.tastes[disliked]==nil and #c.encounters==3)
 assert(B.encounter(c,event(c,4,{"dance",disliked,disliked})))
 assert(latest(c).mood=="mixed" and latest(c).delta==0 and latest(c).appeal==0 and latest(c).date)
 assert(c.tastes[disliked]==false and c.tastes.dance==true)
 assert(B.encounter(c,event(c,5,{disliked})))
 assert(latest(c).mood=="negative" and latest(c).delta==-1 and latest(c).appeal==-1)
 assert(#c.encounters==4 and c.encounters[1].minute==1402 and c.encounterHistory.positive==1)
 first=event(c,1,{"dance"});first.minute=1800;reject(first)
 latest(c).discussed=true
 c.name="Renée R."
 c,s=roundtrip(c,s)
 assert(latest(c).discussed and latest(c).name=="Renée" and latest(c).steps[1].action==disliked)
 assert(c.perception==1 and c.tastes[disliked]==false and c.tastes.dance)
 B.describe(c,out);assert(#out.tastes==2 and out.perception==1)
 reject(event(c,4,{"dance"}));reject(event(c,0,{"dance"}))
 assert(not Store.pack({other=s}))
 local savedSlot=latest(c).steps[1].slot
 latest(c).steps[1].slot=2;assert(not Store.pack({[player]=s}));latest(c).steps[1].slot=savedSlot
 c.perception=9;assert(not Store.pack({[player]=s}));c.perception=1
 local retired=c.encounterHistory.keys
 c.encounterHistory.keys=latest(c).key;assert(not Store.pack({[player]=s}));c.encounterHistory.keys=retired
 local temp=table.clone(c)
 temp.id="contact-8000000000010";temp.preferenceId=c.id
 temp.encounters=nil;temp.tastes=nil;temp.encounterHistory=nil;temp.perception=nil
 assert(B.encounter(temp,event(temp,5,{disliked})) and latest(temp).mood=="negative")
 assert(c.perception==1 and latest(c).discussed)
 local world=Core.new();world.profiles[temp.id]=temp;world._trial="temporary"
 assert(not Store.pack({[player]=world}))
 for i=6,75 do assert(B.encounter(c,event(c,i,{disliked}))) end
 assert(#c.encounters==4 and #c.encounterHistory.keys==256 and c.encounterHistory.negative==67)
 assert(c.perception==-8 and latest(c).appeal==0 and B.multiplier(c,nil,50)==92)
 local bytes
 c,s,bytes=roundtrip(c,s)
 assert(bytes<5000 and c.encounters[1].minute==1472 and latest(c).minute==1475)
 local repeated=event(c,64,{"dance"});repeated.minute=1476;reject(repeated)
 c.friendship=100;c.trust=100;c.attraction=100
 B.reveal(c);B.reveal(c)
 local unlock=B.unlocked(c)
 assert(unlock=="pref:"..c.learnedPrivate)
 assert(B.encounter(c,event(c,76,{c.learnedPrivate})))
 assert(latest(c).mood=="positive" and latest(c).delta==0 and B.unlocked(c)==unlock)
 for i=77,95 do
  local action="dance"
  if i%2==0 then action=c.learnedPrivate end
  assert(B.encounter(c,event(c,i,{action})))
 end
 assert(c.perception==8 and latest(c).appeal==0 and B.multiplier(c,nil,50)==108)
 assert(Core.score(c)==100 and c.memory.score==4)
 assert(roundtrip(c,s))
 B.award=award;Core.resolveReward=reward
 print("PASS encounter grades, perception, isolated preferences, bounded history, duplicate and save guards")
end

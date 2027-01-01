-- Run after the ordinary modules and the bonds module (B).
do
 local Core,Store,Progress=modules.connection_core,modules.connection_store,modules.connection_progress
 local previous,original=Core.resolveReward,Progress.award
 Progress.award=Core.award
 local function low() return 0 end
 local function profile()
  local s=Core.new()
  local c=Core.profile(s,low,"street")
  return c,s
 end
 local function expect(c,f,t,a)
  assert(c.friendship==f and c.trust==t and c.attraction==a,"unexpected relationship components")
 end
 local p=profile()
 assert(B.multiplier(p,nil,nil)==100 and B.multiplier(p,{},50)==100)
 assert(B.multiplier(p,nil,0)==90 and B.multiplier(p,nil,100)==110)
 assert(B.multiplier(p,nil,0/0)==100 and B.multiplier(p,nil,75)==105)
 local stats={weight=.45,height=.67,health=.6,stamina=.77,focus=.8,fat=.25,muscle=.6,
  crime=.1,violence=.3,hardened=.75}
 local values,high,lowCount={},false,false
 for i=1,128 do
  p.id="contact-"..i
  local open=B.initial(p,stats)
  local pct=B.multiplier(p,stats,50)
  values[pct]=true
  assert(pct%1==0 and pct>=85 and pct<=115)
  assert(B.multiplier(p,stats,0)==pct-10 and B.multiplier(p,stats,100)==pct+10)
  if pct>100 then high=true elseif pct<100 then lowCount=true end
  if open==0 then assert(pct<100) elseif open==3 then assert(pct>100) end
  assert(B.initial(p,stats)==open and not p.learnedLike and not p.learnedPrivate)
  -- A temporary test actor has a separate routing ID. Its tastes and
  -- discoveries should agree with the original without touching the source.
  local source=table.clone(p)
  local temp=table.clone(p)
  temp.id="session-900";temp.preferenceId=p.id
  assert(B.initial(temp,stats)==open and B.multiplier(temp,stats,50)==pct)
  temp.matched=true;source.matched=true
  B.reveal(temp);B.reveal(temp)
  assert(not source.learnedLike and not source.learnedPrivate)
  B.reveal(source);B.reveal(source)
  assert(temp.learnedLike==source.learnedLike and temp.learnedPrivate==source.learnedPrivate)
  assert(B.multiplier(temp,stats,50)==pct and temp.id=="session-900")
 end
 local n=0
 for _ in pairs(values) do n+=1 end
 assert(high and lowCount and n>8,"the live result must use more than the four opening tiers")

 local c,s=profile()
 Core.resolveReward=nil
 assert(Core.rewardPercent(c)==100)
 Core.resolveReward=function() error("provider unavailable") end
 assert(Core.rewardPercent(c)==100)
 Core.resolveReward=function() return 0/0 end
 assert(Core.rewardPercent(c)==100)
 local factor,calls=120,0
 Core.resolveReward=function() calls+=1;return factor end
 assert(Core.introduce(c,3) and not Core.introduce(c,2))
 expect(c,3,3,3)
 assert(calls==0)
 for i=1,10 do
  assert(Core.applySpeech(c,1))
  if i==3 then
   s=assert(Store.unpack(assert(Store.pack({p=s})))).p
   c=s.profiles[c.id]
  end
 end
 expect(c,15,15,15)
 assert(calls==10 and c.opening==3 and Core.score(c)==15)
 factor=80
 for _=1,10 do Core.award(c,1,1,1) end
 expect(c,23,23,23)
 assert(Core.applySpeech(c,-3) and calls==20)
 expect(c,20,20,20)
 c.matched=true
 factor=125
 assert(Core.sharedDance(c,1) and not Core.sharedDance(c,2))
 expect(c,23,22,22)
 assert(calls==21)
 Core.award(c,0,1,1)
 expect(c,23,23,23)
 Core.award(c,1,1,1)
 expect(c,25,25,25)
 assert(Core.activity(s,c.id,c.activity,true) and not Core.activity(s,c.id,c.activity,true))
 expect(c,40,37,35)
 local other=profile()
 Core.award(other,1,1,1)
 expect(other,1,1,1)
 Core.award(c,100,100,100)
 expect(c,100,100,100)
 Core.award(c,-2,-2,-2)
 Core.award(c,1,1,1)
 expect(c,99,99,99)
 Core.award(c,-100,-100,-100)
 factor=75
 Core.award(c,1,1,1)
 expect(c,0,0,0)
 Core.award(c,1,1,1)
 expect(c,1,1,1)

 -- Both families of one-time milestones use exactly one award. Their
 -- permanent bits and the memory grades continue to use the original rules.
 local row=profile()
 row.matched=true
 factor=125
 calls=0
 local function context()
  row.contextStep="music_echo";row.contextAt=4
  row.favorite="music";row.lastBranch="music_link";row.path="home"
  return Progress.delivered(row,"b_music_link","positive",720,5)
 end
 local name,grade=context()
 assert(name and grade==3 and not context() and calls==1)
 expect(row,5,3,2)
 local function branch()
  row.branchStep="ordered";row.branchAt=6
  row.lastBranch="cinnamon";row.path="warm"
  return Progress.delivered(row,"b_cinnamon","positive",720,7)
 end
 name,grade=branch()
 assert(name and grade==3 and not branch() and calls==2)
 expect(row,8,8,3)
 Core.resolveReward=previous
 Progress.award=original
 print("PASS attraction, mixed preferences, live changes, milestone guards, integer carry and save roundtrip")
end

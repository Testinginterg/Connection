-- Append after local B=(function() ... connection_bonds ... end)().
do
 local function card(i,personality)
  return {id="contact-"..i,personality=personality or "relaxed",style="casual",activity="hangout",favorite="food"}
 end
 local sample={weight=.45,height=.67,health=.6,stamina=.77,focus=.8,fat=.25,muscle=.6,
  crime=.1,violence=.3,hardened=.75}
 local function score(c,values)
  local n=B.initial(c,values)
  assert(type(n)=="number" and n%1==0 and n>=0 and n<=3,"opening outside 0..3")
  return n
 end
 local c=card(1)
 assert(score(c,nil)==1 and score(c,{})==1)
 assert(score(c,{weight=-.2,height=2,fat="0.5",crime=0/0,muscle=math.huge,focus=false})==1)
 assert(score(c,{stamina=.3,fat=-1,height="?"})==score(c,{stamina=.3}))
 -- No discovery or live-state mutation. Learning details later must agree
 -- exactly with the original latent preferences for that same person.
 for _,p in ipairs({"outgoing","reserved","creative","competitive","relaxed"}) do
  local counts={0,0,0,0}
  local total=0
  for i=1,128 do
   local probe=card(i,p)
   local n=score(probe,sample)
   assert(not probe.learnedLike and not probe.learnedPrivate and not probe.matched and not probe.disliked)
   probe.matched=true
   B.reveal(probe);B.reveal(probe)
   assert(probe.learnedLike and probe.learnedPrivate and score(probe,sample)==n)
   local rebound=table.clone(probe)
   rebound.name="New name";rebound.h="different actor";rebound.model="different model"
   rebound.trust=100;rebound.friendship=0;rebound.attraction=45
   assert(score(rebound,sample)==n,"contact identity drifted")
   total=total+n;counts[n+1]=counts[n+1]+1
  end
  for _,n in ipairs(counts) do assert(n>=4 and n<80,"flat or concentrated ratings for "..p) end
  assert(total/128>1.05 and total/128<1.95,p)
 end
 -- Neither body type nor criminal reputation should be a universal bonus.
 for axis in pairs(sample) do
  local lower,higher=0,0
  for i=1,96 do
   local a=card(i)
   local lo=score(a,{[axis]=0})
   local hi=score(a,{[axis]=1})
   if hi>lo then higher=higher+1 elseif lo>hi then lower=lower+1 end
  end
  assert(higher>=20 and lower>=20,axis.." preferences are missing or one-sided")
 end
 for key,value in pairs({personality="creative",favorite="music",disliked="sports",
    learnedLike="travel",learnedPrivate="guide",style="sporty",activity="drive"}) do
  local different=false
  for i=1,96 do
   local probe=card(i)
   local n=score(probe,sample)
   probe[key]=value
   if score(probe,sample)~=n then different=true;break end
  end
  assert(different,"ignored profile detail "..key)
 end
 print("PASS 0..3 opening match, hidden interests, stable identity, missing data and individual tastes across all ten stats")
end

do
 local Core,Store=modules.connection_core,modules.connection_store
 local function zero() return 0 end
 local me=string.rep("X",16)
 local currentPlayer="0xFBF1DAE41545B75D"
 local key=0x257E5BAC
 local function player() return me end
 local function model() return currentPlayer end
 local Rendezvous={jason=function(k)return k=="0xFBF1DAE41545B75D" end}
 local hits=0
 local companion={bonds=B}
 local state=Core.new()
 local props={fatPercent=29,musclePercent=73}
 local vise={log=function()end,exports={has=function(name)return name=="connection.player_build_v1" end,
  call=function(_,model) assert(model==currentPlayer);return props end}}
 local levels={[14]=80,[29]=40,[33]=65}
 local level,condition,value=5,0,4
 local function safe(name,sig,h,arg)
  hits+=1
  if name:find("TEMPERAMENT",1,true) then
   assert(h==key)
   if name:find("LEVEL",1,true) then return level end
   if name:find("CONDITION",1,true) then return condition end
   if name:find("VALUE",1,true) then return value end
  end
  if h~=me then return nil end
  if name=="ATTRIBUTE::GET_ATTRIBUTE_RANK" and sig=="h,i32->i32" then return levels[arg] end
  if name=="PED::_GET_PED_HEIGHT" then return 1.869 end
  if name=="ENTITY::GET_ENTITY_HEALTH" then return 50 end
  if name=="ENTITY::GET_ENTITY_MAX_HEALTH" and arg==false then return 200 end
  if name=="PED::_GET_PED_STAMINA" then return 18 end
  if name=="PED::_GET_PED_MAX_STAMINA" then return 60 end
  if name=="PLAYER::_GET_PLAYER_SPECIAL_ABILITY_METER" and arg==0 then return 6.5 end
 end
 -- ADAPTER
 local data=B.sample(me,safe)
 assert(data.muscle==.4 and data.weight==.8 and math.abs(data.fat-2/3)<.001 and data.fatProxy)
 assert(math.abs(data.height-.6225)<.001 and data.stamina==.3 and data.health==.25 and data.focus==.5)
 assert(data.crime==.25 and data.hardened==1 and data.violence<.5)
 local adjusted=B.sample(me,safe,{fatPercent=0,musclePercent=100,focusCapacity=20})
 assert(adjusted.fat==0 and not adjusted.fatProxy and adjusted.muscle==1 and adjusted.focus==.325)
 local bad=B.sample(me,function()error("unknown native")end,{fatPercent=-1,musclePercent=109})
 assert(next(bad)==nil)
 for i,l in ipairs({7,5,4,2}) do
  level=l
  assert(B.sample(me,safe).crime==(i-1)/4)
 end
 condition=3;level=7
 assert(B.sample(me,safe).crime==1)
 condition=0;level=nil
 for i,v in ipairs({10,-11,-41,-71}) do
  value=v;assert(B.sample(me,safe).crime==(i-1)/4)
 end
 level=5
 local c=Core.profile(state,zero,"app")
 local opening=companion.introduction(c,me)
 assert(opening==B.initial(c,B.sample(me,safe,props)))
 assert(not c.learnedPrivate and not c.learnedLike)
 assert(Core.offer(state,c,c.style,zero,nil,false,opening))
 assert(Core.score(c)==opening and c.opening==opening and #c.messages==1)
 local before=hits
 assert(companion.introduction(c,me)==nil and before==hits)
 for v=0,3 do
  local s=Core.new()
  local a=Core.profile(s,zero,"street")
  assert(Core.introduce(a,v) and Core.score(a)==v)
  a.greeted=true
  assert(Core.offer(s,a,a.style,zero,nil,true,3-v))
  assert(Core.score(a)==v and a.opening==v)
  local info={};B.describe(a,info)
  assert(info.opening==v and #info.discoveries==0)
  local p=assert(Store.pack({j=s}))
  local saved=assert(Store.unpack(p))
  local other=saved.j.profiles[a.id]
  assert(other.opening==v and not Core.introduce(other,3-v))
  other.friendship=80;other.trust=70;other.attraction=60
  other.archived=true;other.matched=false;saved.j.contacts={}
  assert(Core.offer(saved.j,other,other.style,zero,nil,true,3-v))
  assert(Core.score(other)==70 and other.opening==v)
 end
 local s=Core.new()
 local z=Core.profile(s,zero,"app")
 z.friendship=23;z.trust=35;z.attraction=50
 assert(Core.offer(s,z,z.style,zero,nil,false,0) and Core.score(z)==36 and z.opening==nil)
 local a={queue={{due=92,text="hey",topic="food"}},sends={},lastMinute=700,nextAt=26}
 z.lastText=1;z.texting=a;s.clock=5
 for i=1,50 do a.sends[i]=721 end
 assert(Core.resumeThreads(s) and a.nextAt==2 and #a.sends==4 and a.queue[1].due==15)
 assert(not Core.resumeThreads(s) and a.queue[1].text=="hey" and Core.score(z)==36)
 print("PASS read-only player stats, five crime tiers, fresh matches, 0-3%, legacy saves and reconnection")
end

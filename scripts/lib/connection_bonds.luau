-- Persistent character detail and contact management. References to a profile
-- survive removal from the phone, including links to Perpetuity and live actors.
local B={}
local personas={
 outgoing={"I go out for one song and stay until they turn the lights on.","Live shows","music","travel","embrace","lead"},
 reserved={"I know the quiet end of the pier. Bring a coffee and I'll show you.","Quiet walks","movies","music","cling","guide"},
 creative={"My camera roll is half sunsets, half terrible signs. Send me a good one.","Photography","travel","movies","feet","embrace"},
 competitive={"I let you pick the game. That's the only head start you're getting.","Game nights","sports","cars","lead","guide"},
 relaxed={"No itinerary. A good snack and a place to sit is a whole afternoon.","Slow Sundays","food","music","cling","feet"},
}
local favorites={
 music={"Music","I make a playlist for every drive."},
 food={"Food","I'm still looking for the best late-night sandwich."},
 movies={"Movies","I always stay for the credits."},
 sports={"Sports","I'll take a pickup game over watching from the stands."},
 travel={"Travel","I keep a bag packed for weekend trips."},
 cars={"Cars","My ideal morning starts at a car meet."}
}
local activities={drive="Road trips",hangout="Catching up",pool="Pool",race="Racing",basketball="Basketball"}
local likes={music="Collects old records",food="Loves midnight breakfasts",movies="Loves bad horror movies",
 sports="Never misses an underdog game",cars="Loves vintage car meets",travel="Collects postcards"}
local private={
 cling={"Likes being held from behind","a close cuddle"},
 guide={"Likes a partner who takes the lead","a guided kiss"},
 feet={"Has a foot fetish","foot play"},
 lead={"Likes being on top","a change of pace"},
 embrace={"Likes long, intense kisses","a long kiss"},
}
-- Temporary test actors keep the source contact's tastes. Lookups and
-- ownership always continue to use the actor's own routing ID.
local function preferenceId(c)
 if type(c.preferenceId)=="string" and c.preferenceId~="" then return c.preferenceId end
 return c.id
end
local function pick(c)
 local n=tonumber((preferenceId(c) or ""):match("%d+$")) or 1
 return personas[c.personality] or personas.relaxed,n
end
function B.reveal(c)
 if not c or not c.matched then return end
 local p,n=pick(c)
 if not c.learnedLike then
  local topics={"music","food","sports","cars","travel","movies"}
  local disliked=c.disliked
  if not disliked or disliked==c.favorite then disliked=topics[((table.find(topics,c.favorite) or 1)+2)%#topics+1] end
  local k=p[3+n%2]
  if k==c.favorite or k==disliked then k=p[4-n%2] end
  if k==c.favorite or k==disliked then
   for _,alt in ipairs({"travel","food","sports","music","movies","cars"}) do
    if alt~=c.favorite and alt~=disliked then k=alt;break end
   end
  end
  c.learnedLike=k
  return "Learned a favorite"
 end
 if not c.learnedPrivate then
  c.learnedPrivate=p[5+math.floor(n/2)%2]
  return "Shared a preference"
 end
end
function B.unlocked(c)
 if not c or not c.matched or c.friendship~=100 or c.trust~=100 or c.attraction~=100 then return nil end
 local pref=private[c.learnedPrivate]
 if pref then return "pref:"..c.learnedPrivate,pref[2] end
 return nil
end
-- Labels describe the observed action only. A clip index identifies an
-- animation track, not who initiated an interaction or wanted it.
local actionNames={
 cuddle="Cuddling",kiss="Kissing",embrace="Embracing",hold_hands="Holding hands",
 dance="Dancing",massage="Massage",teasing="Teasing",oral="Oral",manual="Manual",
 feet="Foot play",anal="Anal",vaginal="Vaginal",climax="Climax",
 cling="Close cuddling",guide="Guided kisses",lead="Changing the pace",other="Other",
}
local tasteOrder={"cuddle","kiss","embrace","hold_hands","dance","massage","teasing",
 "oral","manual","feet","anal","vaginal","cling","guide","lead"}
local function perception(c)
 local x=c.perception
 if type(x)=="number" and x%1==0 and x>=-8 and x<=8 then return x end
 return 0
end
function B.describe(c,out)
 local p=pick(c)
 local f=favorites[c.favorite] or favorites.music
 out.opening=c.opening
 out.bio=p[1].." "..f[2]
 out.interests={f[1],activities[c.activity] or "Catching up",p[2]}
 out.discoveries={};out.discoveryCount=2
 if c.matched and likes[c.learnedLike] then table.insert(out.discoveries,likes[c.learnedLike]) end
 if c.matched and private[c.learnedPrivate] then table.insert(out.discoveries,private[c.learnedPrivate][1]) end
 local _,label=B.unlocked(c)
 out.unlock=label
 out.tastes={};out.perception=0
 if c.matched then
  out.perception=perception(c)
  if type(c.tastes)=="table" then
   for _,action in ipairs(tasteOrder) do
    local v=c.tastes[action]
    if type(v)=="boolean" then
     table.insert(out.tastes,{label=actionNames[action],like=v,actions=action})
    end
   end
  end
 end
end

-- The confirmation screen is tied to a roster and a player. A remove + re-add
-- invalidates an old confirmation even if the order is restored.
function B.version(s,player)
 return tostring(player).."/"..tostring(s.removalRevision or 0).."/"..table.concat(s.contacts,",")
end
local function archived(c)
 local copy=table.clone(c)
 copy.matched=false;copy.archived=true;copy.attempted=true
 copy.messages={};copy.plan=nil;copy.meeting=nil;copy.dateAccepted=nil
 copy.replyAnchor=nil;copy.path=nil;copy.lastBranch=nil;copy.branchStep=nil;copy.branchAt=nil
 copy.contextStep=nil;copy.contextAt=nil
 -- Keep the last-send guard and save format when reconnecting.
 if c.texting then
  copy.texting={nextAt=c.texting.nextAt,lastMinute=c.texting.lastMinute,sends=c.texting.sends,queue={}}
 end
 return copy
end
function B.remove(all,s,player,id,version,blocked,pack,write)
 if type(s)~="table" or all[player]~=s or type(version)~="string" or version~=B.version(s,player) then
  return nil,"Contacts changed. Review the list again."
 end
 local after=table.clone(s)
 after.contacts={};after.profiles=table.clone(s.profiles)
 local rows={};local n=0
 for _,key in ipairs(s.contacts) do
  if id==false or key==id then
   local c=s.profiles[key]
   if not c or not c.matched or rows[key] then return nil,"Contacts changed. Refresh first." end
   if blocked(key) then return nil,"Finish your activity or invitation first." end
   rows[key]=c;n+=1
   after.profiles[key]=archived(c)
  else table.insert(after.contacts,key) end
 end
 if n==0 then return nil,"No matching contacts." end
 after.removalRevision=(s.removalRevision or 0)+1
 local staged=table.clone(all);staged[player]=after
 local packet=pack(staged)
 if not packet then return nil,"Save unavailable. Contacts kept." end
 local ok,saved=pcall(write,"connection_v1",packet)
 if not ok or not saved then return nil,"Could not save. Contacts kept." end
 -- No native callbacks until the whole roster has been committed.
 for key,c in pairs(rows) do
  table.clear(c)
  for k,v in pairs(after.profiles[key]) do c[k]=v end
 end
 s.contacts=after.contacts;s.removalRevision=after.removalRevision
 return rows,if n==1 then "Contact removed." else tostring(n).." contacts removed.",n
end

-- Read the protagonist only at a new introduction. No body changes, stat
-- setters or save-file access. Missing observations are not zero values.
local function usable(v,lo,hi)
 return type(v)=="number" and v>=lo and v<=hi
end
local function gauge(level,max)
 if usable(max,.001,1000000) and usable(level,0,1000000) then return math.min(level/max,1) end
end
function B.sample(me,read,extra,peak)
 local info={}
 if type(extra)~="table" then extra={} end
 local function readStat(name,sig,...)
  local ok,v=pcall(read,name,sig,...)
  if ok then return v end
 end
 local function rank(i)
  local v=readStat("ATTRIBUTE::GET_ATTRIBUTE_RANK","h,i32->i32",me,i)
  if usable(v,0,100) then return v/100 end
 end
 local function percent(key)
  local v=extra[key]
  if usable(v,0,100) then return v/100 end
 end
 info.weight=rank(14)
 info.muscle=percent("musclePercent") or rank(29)
 info.fat=percent("fatPercent")
 if not info.fat and info.weight then
  -- Stock weight stages 40/60/80/100 control the softer body shapes.
  -- A relative build proxy, never presented as a measured body-fat %.
  info.fat=math.clamp((info.weight-.4)/.6,0,1)
  info.fatProxy=true
 end
 local height=readStat("PED::_GET_PED_HEIGHT","h->f32",me)
 if usable(height,1.2,2.5) then info.height=math.clamp((height-1.62)/.4,0,1) end
 info.health=gauge(readStat("ENTITY::GET_ENTITY_HEALTH","h->i32",me),
  readStat("ENTITY::GET_ENTITY_MAX_HEALTH","h,b->i32",me,false))
 info.stamina=gauge(readStat("PED::_GET_PED_STAMINA","h->f32",me),
  readStat("PED::_GET_PED_MAX_STAMINA","h->f32",me))
 local focus=readStat("PLAYER::_GET_PLAYER_SPECIAL_ABILITY_METER","h,i32->f32",me,0)
 if usable(focus,0,100) then
  peak=math.max(if usable(peak,13,100) then peak else 13,focus)
  local maxRank=rank(33)
  local capacity=if maxRank and maxRank>0 then maxRank*20 else peak
  info.focus=gauge(focus,if usable(extra.focusCapacity,1,100) then extra.focusCapacity else capacity)
 end
 -- The story temperament belongs to Jason, independently of the current
 -- wanted level. The special condition takes precedence over score bands.
 local actor=0x257E5BAC
 local condition=readStat("PLAYER::_GET_STORY_CHARACTER_TEMPERAMENT_CONDITION","u32->i32",actor)
 local tier=if condition==3 then 5 else nil
 if not tier then
  local level=readStat("PLAYER::_GET_STORY_CHARACTER_TEMPERAMENT_LEVEL","u32->i32",actor)
  tier=({[7]=1,[5]=2,[4]=3,[2]=4})[level]
  if not tier then
   local v=readStat("PLAYER::_GET_STORY_CHARACTER_TEMPERAMENT_VALUE","u32->f32",actor)
   if usable(v,-100,10) then tier=if v> -11 then 1 elseif v> -41 then 2 elseif v> -71 then 3 else 4 end
  end
 end
 if tier then
  info.crime=(tier-1)/4
  info.violence=({0,.1,.75,1,1})[tier]
  info.hardened=({0,1,.35,.15,.1})[tier]
 end
 return info,peak
end

-- First impressions use a snapshot taken at the first successful introduction.
-- Future awards compare current readings against those same personal tastes.
-- These weights describe what a person notices. The preferred value on each
-- axis is individual, including for contacts with the same personality.
do
 local axes={"weight","height","health","stamina","focus","fat","muscle","crime","violence","hardened"}
 local priorities={
  outgoing={"stamina","crime"},reserved={"focus","violence"},creative={"height","focus"},
  competitive={"muscle","stamina"},relaxed={"health","weight"},
  music={"stamina","focus"},food={"weight","fat"},sports={"muscle","stamina"},
  cars={"focus","crime"},travel={"health","hardened"},movies={"height","violence"},
  casual={"weight"},sporty={"muscle"},smart={"height"},street={"hardened"},
  drive={"focus"},hangout={"health"},pool={"focus"},race={"stamina"},basketball={"height"}
 }
 local topics={"music","food","sports","cars","travel","movies"}
 -- Local sequence only. Never use a transient ped, name, model, game clock
 -- or the dialogue random stream. Keep the axis order stable across saves.
 local function sequence(key)
  local n=83
  for i=1,#key do n=(n*131+string.byte(key,i))%2147483647 end
  if n==0 then n=1 end
  local function nextValue()
   n=(n*48271)%2147483647
   return n/2147483647
  end
  nextValue();nextValue();nextValue()
  return nextValue
 end
 local function preferenceFit(c,stats)
  if type(c)~="table" or type(c.id)~="string" or c.id=="" or type(stats)~="table" then return nil end
  local id=preferenceId(c)
  local disliked=c.disliked
  if not disliked or disliked==c.favorite then
   disliked=topics[((table.find(topics,c.favorite) or 1)+2)%#topics+1]
  end
  -- Ask the existing discovery rules on a scratch profile. This keeps
  -- private tastes consistent without revealing anything on the real card.
  local probe={id=id,matched=true,personality=c.personality,favorite=c.favorite,
   disliked=disliked,learnedLike=c.learnedLike,learnedPrivate=c.learnedPrivate}
  B.reveal(probe);B.reveal(probe)
  local importance={}
  local function notice(trait,delta)
   local row=priorities[trait]
   if row then
    for _,axis in ipairs(row) do importance[axis]=(importance[axis] or 0)+delta end
   end
  end
  notice(c.personality,.80);notice(c.favorite,.65);notice(probe.learnedLike,.40)
  notice(disliked,-.35);notice(c.activity,.35);notice(c.style,.30)
  local taste=sequence(id)
  -- Personal details adjust the ideal slightly in either direction. No
  -- particular private preference implies liking violence or a body type.
  local detail=sequence(table.concat({id,tostring(c.personality),tostring(c.favorite),
    tostring(disliked),tostring(probe.learnedLike),tostring(probe.learnedPrivate)},"/"))
  local total,mass=0,0
  for _,axis in ipairs(axes) do
   -- Draw even for missing readings so they never move the other ideals.
   local v=math.abs(taste()+.36*(detail()-.5))
   local target=math.min(v,2-v)
   local weight=.75+.5*detail()+(importance[axis] or 0)
   -- Keep the stock weight and its derived softness cue from counting twice.
   if stats.fatProxy and (axis=="weight" or axis=="fat") then weight*=.70 end
   local x=stats[axis]
   if type(x)=="number" and x>=0 and x<=1 then
    -- Fraction of possible ideals closer to x. This centers both common
    -- and extreme builds, and keeps missing readings out of the denominator.
    local gap=math.abs(target-x)
    local closer=math.min(1,x+gap)-math.max(0,x-gap)
    total=total+weight*(1-2*closer)
    mass=mass+weight*weight
   end
  end
  if mass==0 then return nil end
  return total/math.sqrt(mass)
 end
 function B.initial(c,stats)
  local fit=preferenceFit(c,stats)
  if not fit then return 1 end
  if fit<-.6 then return 0 elseif fit<=0 then return 1 elseif fit<.6 then return 2 end
  return 3
 end
 function B.multiplier(c,stats,styleFit)
  if type(c)~="table" or type(c.id)~="string" or c.id=="" then return 100 end
  -- Missing readings contribute zero adjustment. The opening and the
  -- relationship's attraction component never feed back into this rate.
  local fit=preferenceFit(c,stats) or 0
  local style=if usable(styleFit,0,100) then (styleFit-50)/5 else 0
  return math.clamp(math.floor(100.5+15*math.clamp(fit,-1,1)+style)+perception(c),75,125)
 end

 -- The stable card, not the current ped, determines undiscovered tastes.
 -- A known private unlock is always a like. The generic "other" and an
 -- ending by themselves provide no information about a preference.
 local favorite={outgoing="dance",reserved="cuddle",creative="kiss",competitive="lead",relaxed="massage"}
 local function taste(c,action)
  if action=="other" or action=="climax" then return nil end
  local p,n=pick(c)
  local known=c.learnedPrivate or p[5+math.floor(n/2)%2]
  if action==known or action==favorite[c.personality] then return true end
  if c.tastes and type(c.tastes[action])=="boolean" then return c.tastes[action] end
  local key=table.concat({preferenceId(c),tostring(c.personality),action},"/")
  return sequence(key)()<.62
 end
 local function text(v,n)
  return type(v)=="string" and #v>0 and #v<=n and not v:find("%c") and v:find("%S")~=nil
 end
 local function validKey(key)
  return type(key)=="string" and #key==32 and key:match("^[a-f0-9]+$")~=nil
 end
 local function dense(list,limit)
  if type(list)~="table" or #list>limit then return false end
  local n=0
  for k in pairs(list) do
   if type(k)~="number" or k%1~=0 or k<1 or k>#list then return false end
   n+=1
  end
  return n==#list
 end
 local function stepsFor(input)
  if not dense(input,5) or #input==0 then return nil end
  local steps,seen={},{}
  for i,s in ipairs(input) do
   if type(s)~="table" or not actionNames[s.action] or not text(s.scene,96) or seen[s.scene]
    or (s.slot~=0 and s.slot~=1) or not text(s.surface,32)
    or (i>1 and (s.slot~=steps[1].slot or s.surface~=steps[1].surface)) then return nil end
   seen[s.scene]=true
   steps[i]={action=s.action,scene=s.scene,slot=s.slot,surface=s.surface}
  end
  return steps
 end
 -- Keep four complete encounters for follow-up dialogue. Once retired,
 -- retain aggregate mood counts and eight more IDs for late callbacks.
 local function fresh(c,e)
  if type(c)~="table" or c.matched~=true or c.archived or type(e)~="table" or e.completed==false
   or not validKey(e.key) or not text(e.player,64) or not text(e.partner,64) or e.partner~=c.id
   or e.name~=c.name or not text(e.name,96) or not text(e.place,96) or type(e.date)~="boolean"
   or type(e.minute)~="number" or e.minute%1~=0 or e.minute<0 or e.minute>9007199254740991
   or (c.tastes~=nil and type(c.tastes)~="table")
   or (c.perception~=nil and c.perception~=perception(c)) then return false end
  for _,stat in ipairs({"friendship","trust","attraction"}) do
   local x=c[stat]
   if type(x)~="number" or x%1~=0 or x<0 or x>100 then return false end
  end
  if c.memory and c.memory.player and c.memory.player~=e.player:upper() then return false end
  if c.encounters~=nil then
   if not dense(c.encounters,4) then return false end
   for _,old in ipairs(c.encounters) do
    if type(old)~="table" or old.key==e.key or old.partner~=c.id or not text(old.player,64)
     or old.player:upper()~=e.player:upper() or type(old.minute)~="number" or old.minute>e.minute then
     return false
    end
   end
  end
  local h=c.encounterHistory
  if h~=nil then
   if type(h)~="table" or type(h.keys)~="string" or #h.keys>256 or #h.keys%32~=0 then return false end
   for i=1,#h.keys,32 do if h.keys:sub(i,i+31)==e.key then return false end end
  end
  return true
 end
 -- Bind to Core.award in the game. Standalone readers retain integer scores
 -- and the same relationship limits even without the live player sampler.
 function B.award(c,f,t,a)
  c.friendship=math.clamp(c.friendship+f,0,100)
  c.trust=math.clamp(c.trust+t,0,100)
  c.attraction=math.clamp(c.attraction+a,0,100)
 end
 local function score(c)
  return math.floor((c.friendship+c.trust+c.attraction)/3)
 end
 function B.encounter(c,e)
  -- The caller verifies completion and both live participants. Only retain
  -- the stable, whitelisted fields. No shared input tables enter the save.
  if not fresh(c,e) then return false end
  local steps=stepsFor(e.steps)
  if not steps then return false end
  local recent=table.clone(c.encounters or {})
  local known=table.clone(c.tastes or {})
  local seen,yes,no={},0,0
  local novel=false
  for _,s in ipairs(steps) do
   local action=s.action
   if not seen[action] then
    seen[action]=true
    local like=taste(c,action)
    if like~=nil then
     if known[action]==nil then novel=true end
     known[action]=like
     if like then yes+=1 else no+=1 end
    end
   end
  end
  -- One grade per encounter. Repeated clips and longer paths never stack
  -- bonuses. Familiar positives have diminishing returns, and a mixed
  -- reaction isn't a reward for ignoring a dislike.
  local mood,points,appeal="neutral",0,0
  if yes>0 and no>0 then
   mood="mixed"
   if no>yes then appeal=-1 end
  elseif yes>0 then
   mood="positive"
   points=1;appeal=1
   if novel then points=2;appeal=2
   elseif #recent>0 then
    local previous={}
    for _,s in ipairs(recent[#recent].steps) do previous[s.action]=true end
    local repeated=true
    for action in pairs(seen) do
     if known[action]~=nil and not previous[action] then repeated=false end
    end
    if repeated then points=0;appeal=0 end
   end
  elseif no>0 then
   mood="negative";points=-1;appeal=-1
  end
  local history=c.encounterHistory
  if #recent==4 then
   local old=table.remove(recent,1)
   history=table.clone(history or {keys=""})
   history[old.mood]=math.min(1000000,(history[old.mood] or 0)+1)
   history.keys=(history.keys..old.key):sub(-256)
  end
  local start,prior=score(c),perception(c)
  if points~=0 then B.award(c,points,points,points) end
  c.perception=math.clamp(prior+appeal,-8,8)
  table.insert(recent,{key=e.key,player=e.player,partner=e.partner,name=e.name,date=e.date,
   place=e.place,minute=e.minute,steps=steps,mood=mood,delta=score(c)-start,
   appeal=c.perception-prior,discussed=false})
  c.encounters=recent;c.tastes=known;c.encounterHistory=history
  return true,points
 end
end

return B

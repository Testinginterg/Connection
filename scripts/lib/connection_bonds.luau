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
local function pick(c)
 local n=tonumber((c.id or ""):match("%d+$")) or 1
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
function B.describe(c,out)
 local p=pick(c)
 local f=favorites[c.favorite] or favorites.music
 out.bio=p[1].." "..f[2]
 out.interests={f[1],activities[c.activity] or "Catching up",p[2]}
 out.discoveries={};out.discoveryCount=2
 if c.matched and likes[c.learnedLike] then table.insert(out.discoveries,likes[c.learnedLike]) end
 if c.matched and private[c.learnedPrivate] then table.insert(out.discoveries,private[c.learnedPrivate][1]) end
 local _,label=B.unlocked(c)
 out.unlock=label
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
 -- Keep the rolling send times and score limits when reconnecting.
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
return B

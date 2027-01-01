-- Core, Store and Legacy are the candidate modules and prior on-disk reader.
local function compare(a,b)
 if type(a)=="table" then
  assert(type(b)=="table")
  for k,v in pairs(a) do compare(v,b[k]) end
  for k in pairs(b) do assert(a[k]~=nil) end
 else assert(a==b,"round trip changed state") end
end
do
 local s=Core.new()
 for i=1,40 do
  local c=assert(Core.profile(s,low,"street"))
  c.greeted=true;c.person=100+i;c.friendship=i;c.memory={lastGrade=i%3}
 end
 local id=s.deck[1];local prior=s.profiles[id]
 assert(Core.profile(s,low,"street"))
 assert(#s.deck==40 and not table.find(s.deck,id) and s.profiles[id]==prior)
 assert(s.profiles[id].person==101 and s.profiles[id].friendship==1)
 local old=assert(Legacy.pack({p=s}))
 assert(old.format=="Connection/2");compare({p=s},assert(Store.unpack(old)))
 local saved=assert(Store.pack({p=s}));compare({p=s},assert(Legacy.unpack(saved)))
 local u=Core.new()
 for i=1,40 do local c=assert(Core.profile(u,low,"app"));c.greeted=true end
 local newcomer=assert(Core.profile(u,low,"street",function()return true end))
 assert(#u.deck==40 and u.profiles[newcomer.id]==newcomer)
 assert(Core.profile(u,low,"app",function()return true end)==nil)
 print("PASS #5 discovery rotation, all-live encounters, #1 legacy save roundtrip")
end
do
 local s=Core.new()
 Core.packScope(s,"0xFBF1DAE41545B75D","cba87654")
 s.clock=700;s.helloAt=100
 local names={"creative","reserved","relaxed","outgoing","competitive"}
 local world={p=s,other=Core.new()}
 local function add()
  local c=assert(Core.profile(s,low,"street"))
  local i=#s.contacts+1;c.personality=names[i%5+1]
  assert(Core.offer(s,c,c.style,low,nil,true))
  c.friendship=1+math.floor((i-1)/5)*8;c.attraction=c.friendship;c.trust=c.friendship
  c.memory={score=12,lastGrade=2,count=2};c.dates=2
  c.texting={lastMinute=0,nextAt=0,queue={},sends={},vibe=3}
  return c
 end
 for i=1,40 do
  local c=add()
  for k=1,12 do
   local v=pick(s,c);local options=if v.active then v.choices else v.topics
   local chosen=options[((i+k)%#options)+1]
   send(s,c,chosen)
   deliver(s,c)
  end
  assert(#c.messages==24)
 end
 local c=add()
 c.outingMemories={profile=c.id,events={{kind="dance",serial=1}}}
 send(s,c,pick(s,c).topics[1])
 s.profiles["contact-1"].name="Renée 🤝 тест!!  ~23 \"\\"
 s.profiles["contact-2"].archivedTest={identity="é",data=string.rep("à!À😀\\",300)}
 assert(not Legacy.pack(world),"old capacity failure no longer reproduced")
 local t=os.clock()
 local p=assert(Store.pack(world))
 local elapsed=os.clock()-t
 assert(p.format=="Connection/3" and p.bytes<58500 and not Legacy.unpack(p))
 local loaded=assert(Store.unpack(p));compare(world,loaded)
 local savedContact=loaded.p.profiles[c.id]
 Core.packScope(loaded.p,"0xFBF1DAE41545B75D","cba87654")
 deliver(loaded.p,savedContact)
 assert(#savedContact.texting.queue==0 and savedContact.outingMemories.events[1].used)
 local bad=table.clone(p);bad.chunks=table.clone(p.chunks);bad.chunks[1]="Z"..bad.chunks[1]:sub(2)
 assert(not Store.unpack(bad))
 print("PASS #1 stock 40 x 24 messages plus pending, two players, UTF8, bytes",p.bytes,"pack ms",elapsed*1000)
 local n=347;local noise={}
 for i=1,64000 do n=(48271*n)%2147483647;noise[i]=string.char(36+n%53) end
 s.noise=table.concat(noise)
 local fail,why=Store.pack(world)
 assert(not fail and why:find("storage full",1,true))
 s.noise=nil;compare(world,assert(Store.unpack(p)))
end

-- Run the exact startup adapter against sandboxed storage. No game files.
local function world(n)
 local profiles={}
 local contacts={}
 for i=1,n do
  local id="contact-"..i
  local c={id=id,messages={}}
  for k=1,12 do c.messages[k]={who="them",text=string.rep("é",12).." #"..i.." / "..k} end
  profiles[id]=c;contacts[i]=id
 end
 return {p={schema=1,profiles=profiles,contacts=contacts,deck={},next=n+1,clock=124}}
end
local function run(packet,reload,broken)
 local stateByPlayer,dirty,storeBlocked,state={},false,false,nil
 local original=stateByPlayer
 local inInit,waits,keep=true,0,nil
 local Rendezvous={resume=function(w)assert(w.p);return false end}
 local vise={log=function()end,wait=function(ms)
   assert(ms==0 and not inInit and stateByPlayer==original and not state and not dirty)
   waits+=1
  end,
  storage={get=function(k)assert(inInit and k=="connection_v1");return packet end,
   set=function()error("write while loading")end},
  hot={take=function()assert(inInit);return reload end,keep=function(f)keep=f end}}
 Store.report=function()end
 -- RESTORE
 assert(not storeBlocked and Store.restore and waits==0 and not state)
 inInit=false
 Store.restore();Store.restore=nil
 if broken then assert(storeBlocked and not dirty and stateByPlayer==original and keep()==nil);return end
 assert(not storeBlocked and not state and waits>1)
 local expected=(reload and reload.packet or packet)
 local decoded=assert(Store.unpack(expected))
 assert(stateByPlayer.p.next==decoded.p.next)
 for k,c in pairs(decoded.p.profiles) do
  for i,m in ipairs(c.messages) do assert(m.text==stateByPlayer.p.profiles[k].messages[i].text) end
 end
 assert(dirty==(reload~=nil))
end
local small=assert(Store.pack(world(8)))
local big=assert(Store.pack(world(64)))
assert(small.format=="Connection/2" and big.format=="Connection/3")
run(small)
run(big)
run(small,{schema="street2",packet=big})
local corrupt=table.clone(big);corrupt.checksum+=1
run(corrupt,nil,true)
for n=1,24 do
 local w=world(0);w.p.text=string.rep("a",6110+n).."~é🌴"
 local packet=assert(Store.pack(w))
 local payload=table.concat(packet.chunks)
 local a,b=1,0
 for i=1,#payload do a+=payload:byte(i);b+=a end
 assert(packet.checksum==(b%65521)*65536+(a%65521))
 assert(assert(Store.unpack(packet,function()end)).p.text==w.p.text)
end
print("PASS guarded startup, delayed decode, hot handoff, compressed saves, checksum, UTF-8 splits and failed loads")

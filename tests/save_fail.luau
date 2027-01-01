local state=Core.new()
local last=nil
local stateByPlayer={p=state}
local dirty,storeBlocked=true,false
local diagnosticTimes,diagnosticsClock={},1
local function diagnostic(...)end
local notices,tries={},0
local refuse=false
local vise={log=function()end,gameui={notice=function(_,_,v)table.insert(notices,v)end},storage={
 set=function(k,v)
  tries+=1
  assert(k=="connection_v1" and Store.unpack(v))
  if refuse then return false end
  last=v;return true
 end}}
-- SAVE
save()
local okPacket=last
assert(okPacket and not dirty and not Store.warning and tries==1)
dirty=true;state.test=string.rep("x",66000)
save();save()
assert(tries==1 and last==okPacket and dirty and Store.warning and #notices==1)
state.test=nil;refuse=true
save();save()
assert(tries==3 and last==okPacket and dirty and Store.warning and #notices==2)
refuse=false
save()
assert(tries==4 and last~=okPacket and not dirty and not Store.warning and #notices==3)
storeBlocked=true;dirty=true;save()
assert(tries==4)
print("PASS #1 last good packet, one warning per failure state, recovery and read protection")

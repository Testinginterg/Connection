-- One transient arrival marker. The caller validates the live, expected actor.
-- Crew.make_blip uses BLIP_STYLE_BUDDY; game_ui.blip and world_nav document
-- the entity ABI, text key lifetime and deferred cross-script removal.
local Beacon={}
local STYLE=0x811F9939
local ZERO=string.rep("\0",16)
local ADD="MAP::BLIP_ADD_FOR_ENTITY"
local REMOVE="MAP::REMOVE_BLIP"
local CURRENT="MAP::GET_BLIP_FROM_ENTITY"
local COORDS="MAP::GET_BLIP_COORDS"
local EXISTS="MAP::DOES_BLIP_EXIST"
local LABEL="MAP::_BLIP_SET_TEXT_BY_HASH"
function Beacon.new(host)
 local api=host or vise
 return {native=api and api.native,ui=api and api.gameui}
end
local function ready(n)
 if not n or type(n.call)~="function" then return false end
 local ok,v=pcall(n.available)
 return ok and v==true
end
local function supports(n,name)
 local ok,key=pcall(n.resolve,name)
 return ok and type(key)=="string" and key~="" and key~="0x0000000000000000"
end
local function idNumber(id)
 return type(id)=="number" and id%1==0 and id>=-2147483648 and id<=2147483647
end
-- A false DOES_BLIP_EXIST alone is inconclusive on a different script tick.
local function alive(n,id)
 local ok,x,y,z=pcall(n.call,COORDS,"i32->v3",id)
 local valid=ok and type(x)=="number" and type(y)=="number" and type(z)=="number"
 if valid and (x~=0 or y~=0 or z~=0) then return true end
 local read,exists=pcall(n.call,EXISTS,"i32->b",id)
 if read and exists==true then return true end
 if valid and read and exists==false then return false end
 return nil
end
local function release(b)
 if b.key then pcall(b.ui.text_key_release,b.key) end
 b.key,b.name=nil,nil
end
local function forget(b)
 release(b)
 b.h,b.id,b.retiring=nil,nil,nil
 return true
end
local function nameMarker(b,name)
 local ui=b.ui
 if not ui or type(ui.text_key)~="function" or type(ui.text_key_release)~="function"
  or type(name)~="string" or name==b.name or #name==0 or #name>96
  or name:find("[%c~<>]") or not supports(b.native,LABEL) then return end
 local ok,k=pcall(ui.text_key,name)
 if not ok or type(k)~="number" or k<1 or k>4294967295 or k%1~=0 then return end
 local set,result=pcall(b.native.call,LABEL,"i32,u32->",b.id,k)
 if not set or result==false then pcall(ui.text_key_release,k);return end
 release(b)
 b.key,b.name=k,name
end
local function remove(b)
 if not b.id then return true end
 b.retiring=true
 local n=b.native
 if not ready(n) then return false end
 -- An entity may have disappeared and the title already disposed of its icon.
 if alive(n,b.id)==false then return forget(b) end
 local ref=buffer.create(4)
 buffer.writei32(ref,0,b.id)
 local ok=pcall(n.call,REMOVE,"buf->",ref)
 if (ok and buffer.readi32(ref,0)==0) or alive(n,b.id)==false then return forget(b) end
 return false
end
function Beacon.clear(b)
 b.contact=nil
 return remove(b)
end
function Beacon.tick(b)
 if b.retiring then return remove(b) end
 return true
end
function Beacon.set(b,h,name)
 if type(h)~="string" or #h~=16 or h==ZERO then Beacon.clear(b);return false end
 if b.id and (b.retiring or b.h~=h) and not Beacon.clear(b) then return false end
 local n=b.native
 if not ready(n) then return false end
 if b.id then
  local state=alive(n,b.id)
  if state==nil then return false end
  if state then nameMarker(b,name);return true end
  forget(b)
 end
 -- No fallback coordinate, external ID, route or waypoint is ever owned here.
 for _,target in ipairs({ADD,REMOVE,CURRENT,COORDS,EXISTS}) do
  if not supports(n,target) then return false end
 end
 local read,prior=pcall(n.call,CURRENT,"h->i32",h)
 if not read or not idNumber(prior) then return false end
 if prior~=0 then return alive(n,prior)==true end
 local ok,id=pcall(n.call,ADD,"u32,h,u32,i32,v3,b->i32",STYLE,h,0,0,0,0,0,false)
 if not ok or not idNumber(id) or id==0 then return false end
 b.h,b.id=h,id
 nameMarker(b,name)
 return true
end
return Beacon

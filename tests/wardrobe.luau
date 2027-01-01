-- The runner binds A to the shipping connection_appearance module.
local key="jason:outfit"
local body,otherBody=0x28B9713F,0xF31883A7
local shirt,pants,shoes,hat,bag,chain=0xFEA0AA44,0x005CC7BA,0xFC380AAC,0x02FAF2AB,0x03FD6C1A,0xF454BFE1
local unknown=0xDEADBEEF
local function mix(view,a,b,c,d)
 local m=assert(view.mix)
 assert(view.mode=="auto" and m.casual==a and m.sporty==b and m.smart==c and m.street==d)
 assert(m.casual+m.sporty+m.smart+m.street==100)
end
do
 local s={}
 local worn={body,shirt,pants,shoes,hat,bag,chain,chain,otherBody,0,-2,0.5,4294967296,unknown}
 local view=A.score(s,key,worn)
 assert(view.known==6 and #view.items==7)
 assert(view.items[2].hash=="005CC7BA" and view.items[2].label=="cargo pants")
 assert(view.items[7].label=="Unclassified" and view.items[7].hash=="DEADBEEF")
 -- Weighted sums 325, 640, 150, 485 divided by visibility 16. The
 -- fractional remainder goes to smart, keeping the total exactly 100.
 mix(view,20,40,10,30)
 mix(A.score(s,key,{chain,bag,hat,shoes,pants,shirt}),20,40,10,30)
 for style,value in pairs({casual=74,sporty=75,smart=43,street=72}) do
  assert(A.affinity({style=style},view)==value,style)
 end
 assert(A.affinity({style="invalid"},view)==50)
 -- A collision between the catalogs uses the original game's category.
 mix(A.score(s,key,{0x08FE0FB2}),20,20,0,60)
 mix(A.score(s,key,{0xFEC167A3,0xF9DC2BCE,shoes,0xE7847A6B}),27,20,40,13)
 local empty=A.score(s,key,{unknown,0x000CD6B6})
 assert(empty.known==0 and not empty.mix and empty.mode=="unknown")
 assert(A.affinity({style="casual"},empty)==50)
 assert(A.set(s,key,"smart") and not A.set(s,key,"bad"))
 local old=A.score(s,key,{unknown})
 assert(old.mode=="fallback" and A.affinity({style="smart"},old)==100)
 mix(A.score(s,key,worn),20,40,10,30)
 assert(not A.tag(s,old,"DEADBEEF","bad") and not A.tag(s,old,"005CC7BA","smart"))
 assert(A.tag(s,old,"DEADBEEF","street"))
 mix(A.score(s,"new outfit",{unknown}),0,0,0,100)
 assert(A.tag(s,old,"DEADBEEF","auto") and A.set(s,key,"auto"))
 assert(A.score(s,key,{unknown}).mode=="unknown")
 assert(A.tag(s,view,"005CC7BA","smart"))
 mix(A.score(s,key,{pants}),0,0,100,0)
 -- Changing one garment must not mutate the shared classification row.
 mix(A.score({},key,{pants}),30,15,0,55)
 assert(A.tag(s,view,"005CC7BA","auto"))
 mix(A.score(s,key,worn),20,40,10,30)
 for i=1,128 do s.garments[string.format("%08X",i)]="casual" end
 assert(not A.tag(s,old,"DEADBEEF","smart"))
end

-- Each scan owns a fake inventory. Use opaque handles and a nonzero
-- fourth GUID word so the parent traversal must copy all 16 bytes.
local function fixture(bridge)
 local f={actor="one",key=key,now=1,calls=0,frames=0,reader={},bridge=bridge,
  inv=-1073741822,ids={shirt,shoes,pants},owned=72,fallback=0,checks=0}
 local root,character,closet=1,0x4F31C2D3,0x350BCC77
 local function fill(b,id,item,owner,count,on)
  assert(buffer.len(b)>=128)
  buffer.fill(b,0,0)
  buffer.writeu32(b,12,id)
  buffer.writeu32(b,16,item)
  buffer.writeu32(b,32,owner)
  buffer.writeu32(b,56,count)
  if on then buffer.writeu8(b,40,1) end
  return true
 end
 local function entry(id,out)
  if id==root then return fill(out,root,0,0,2) end
  if id==2 or id==3 then return fill(out,id,character,root,1) end
  if id==4 then return fill(out,id,closet,2,2) end
  assert(id==5)
  return fill(out,id,closet,3,f.owned)
 end
 local function native(name,sig,a,b,c,d,e)
  if name=="0x5C09919CEC2DCB5D" then
   assert(sig=="h->i32" and a==f.actor)
   if f.bridge then return -1 end
   return f.inv
  elseif name=="0xE7A37576779202C1" then
   assert(sig=="i32,buf,u32,u32,buf->b" and a==f.inv and c==closet and d==0x3DABBFA7)
   assert(buffer.len(b)>=16 and buffer.readu32(b,12)==0)
   buffer.writeu32(e,12,5)
   return true
  elseif name=="0x3B546F7668FF1710" then
   assert(sig=="i32,buf,buf,b->b" and a==f.inv and d==false)
   return entry(buffer.readu32(b,12),c)
  elseif name=="0xD4C7C4BB3265B7A0" then
   assert(sig=="i32,buf,i32,buf->b" and a==f.inv and c>=0)
   local parent=buffer.readu32(b,12)
   if parent==root then return entry(c+2,d) end
   if parent==2 or parent==3 then return entry(parent+2,d) end
   if parent==4 then
    if c==0 then return fill(d,10,0xFEC167A3,parent,0,true) end
    return fill(d,11,otherBody,parent,0,true)
   end
   assert(parent==5 and c<f.owned)
   if c==0 then return fill(d,12,body,parent,0,true) end
   if c==1 then f.checks=f.checks+1 end
   local on=f.ids[c]~=nil and not (f.unwear and c==1 and f.checks>1)
   return fill(d,12+c,f.ids[c] or 0xF9DC2BCE,parent,0,on)
  elseif name=="VISE::_WARDROBE_ITEM_COUNT" then
   f.fallback=f.fallback+1
   assert(a==0 and sig=="u32->u32")
   if f.bridge then return f.owned end
   return nil
  elseif name=="VISE::_WARDROBE_GET_ITEM" then
   assert(sig=="u32,u32->u32" and a==0 and b>=0 and b<f.owned)
   return f.ids[b+1] or 0xF9DC2BCE
  elseif name=="0xB9548C32BD16DC09" then
   assert(sig=="h,u32->b" and a==f.actor)
   if b==shirt then f.checks=f.checks+1 end
   if f.unwear and b==shirt and f.checks>1 then return false end
   return b~=0xF9DC2BCE
  end
  error("Unexpected native "..name)
 end
 local function checked(...)
  f.calls=f.calls+1
  local ok,result=pcall(native,...)
  if not ok then f.error=result end
  return result
 end
 function f.step()
  f.calls=0
  f.frames=f.frames+1
  local done=A.scan(f.reader,f.actor,f.key,f.now,checked)
  assert(not f.error,tostring(f.error))
  assert(f.calls<=24,"wardrobe scan exceeded the per-frame native budget")
  f.now=f.now+.02
  return done
 end
 function f.finish()
  for _=1,20 do if f.step() then return f.reader end end
  error("wardrobe scan did not finish")
 end
 return f
end

for _,bridge in ipairs({false,true}) do
 local f=fixture(bridge)
 assert(not f.step() and not f.reader.worn)
 local r=f.finish()
 assert(r.source==(bridge and "components" or "inventory"))
 assert(f.frames>=3 and f.checks>=2)
 assert(bridge or f.fallback==0)
 assert(#r.worn==3 and r.worn[1]==shirt and r.worn[2]==shoes and r.worn[3]==pants)
 assert(not f.step() and f.calls==0)
 -- An actor swap with the same outfit key clears prior results immediately.
 f.actor="two"
 assert(not f.step() and not r.worn)
 f.actor="three"
 f.ids={hat,chain}
 assert(not f.step() and not r.worn)
 f.key="replaced"
 f.ids={bag}
 assert(not f.step() and not r.worn)
 r=f.finish()
 assert(#r.worn==1 and r.worn[1]==bag)
 -- A change to an equipped item mid-scan must not publish a stale mix.
 local changed=fixture(bridge)
 changed.unwear=true
 r=changed.finish()
 assert(changed.checks>=2 and r.source=="unavailable" and not r.worn)
 local huge=fixture(bridge)
 huge.owned=8193
 r=huge.finish()
 assert(not r.worn and r.source=="unavailable" and huge.frames==1)
end
print("PASS mixed style, per-item overrides, signed inventory, equipped components, time slicing and interrupted scans")

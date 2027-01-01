-- Single-key, bounded storage for Connection. The VISE host limits object nodes
-- even when the JSON file still has room. Keep the outer object small and flat.
-- This codec reads only values. There is no executable deserialization.
local Store={}
local MARK="Connection/2"
local PART=12288
local LIMIT=65000 -- leaves space for the envelope and the connection_v1 key
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<math.huge end
local function integer(x) return finite(x) and x%1==0 and x>=0 end
local function list(t)
 assert(type(t)=="table","missing list")
 local count=0
 for k in pairs(t) do
  assert(integer(k) and k>0,"invalid list key")
  count+=1
 end
 assert(#t==count,"sparse list")
 return count
end
-- These optional fields use the existing /2 and /3 codec. Check the full
-- binding on both write and restore. A saved name is a historical snapshot.
local actions={cuddle=true,kiss=true,embrace=true,hold_hands=true,dance=true,massage=true,
 teasing=true,oral=true,manual=true,feet=true,anal=true,vaginal=true,climax=true,
 cling=true,guide=true,lead=true,other=true}
local moods={positive=true,negative=true,mixed=true,neutral=true}
local function text(s,n)
 return type(s)=="string" and #s>0 and #s<=n and not s:find("%c") and s:find("%S")~=nil
end
local function bounded(v,lo,hi)
 return finite(v) and v%1==0 and v>=lo and v<=hi
end
local function encounters(c,model)
 if c.encounters==nil and c.tastes==nil and c.perception==nil and c.encounterHistory==nil then return end
 assert(not c.preferenceId and bounded(c.perception, -8,8) and type(c.tastes)=="table","invalid encounter profile")
 for action,v in pairs(c.tastes) do
  assert(actions[action] and action~="other" and action~="climax" and type(v)=="boolean","invalid preference")
 end
 local count=list(c.encounters)
 assert(count>=1 and count<=4,"invalid encounter count")
 local keys={}
 local h=c.encounterHistory
 if h~=nil then
  assert(count==4 and type(h)=="table" and text(h.keys,256) and #h.keys%32==0
   and h.keys:match("^[0-9a-f]+$"),"invalid encounter history")
  local total=0
  for k,v in pairs(h) do
   if k~="keys" then
    assert(moods[k] and bounded(v,1,1000000),"invalid encounter total")
    total+=v
   end
  end
  assert(math.min(total,8)*32==#h.keys,"invalid encounter guard")
  for i=1,#h.keys,32 do
   local k=h.keys:sub(i,i+31)
   assert(not keys[k],"duplicate encounter guard")
   keys[k]=true
  end
 end
 local minute=0
 for _,e in ipairs(c.encounters) do
  assert(type(e)=="table" and type(e.key)=="string" and #e.key==32 and e.key:match("^[a-f0-9]+$")
   and not keys[e.key] and text(e.player,64) and e.player:upper()==model:upper()
   and text(e.partner,64) and e.partner==c.id and text(e.name,96) and text(e.place,96)
   and type(e.date)=="boolean" and type(e.discussed)=="boolean" and moods[e.mood]
   and bounded(e.minute,minute,9007199254740991) and bounded(e.delta,-1,3)
   and bounded(e.appeal,-1,2),"invalid encounter")
  keys[e.key]=true;minute=e.minute
  local n=list(e.steps)
  assert(n>=1 and n<=5,"invalid encounter length")
  local seen={}
  for _,s in ipairs(e.steps) do
   assert(type(s)=="table" and actions[s.action] and text(s.scene,96) and not seen[s.scene]
    and (s.slot==0 or s.slot==1) and text(s.surface,32)
    and s.slot==e.steps[1].slot and s.surface==e.steps[1].surface,"invalid encounter step")
   seen[s.scene]=true
  end
 end
end
local function validate(byPlayer,pause)
 local profiles=0
 assert(type(byPlayer)=="table","bad save root")
 for model,s in pairs(byPlayer) do
  assert(type(model)=="string" and model~="" and type(s)=="table" and s.schema==1,"unsupported player schema")
  assert(not s._trial and type(s.profiles)=="table" and integer(s.next) and s.next>0 and finite(s.clock) and s.clock>=0,"invalid player")
  for id,c in pairs(s.profiles) do
   profiles+=1
   if pause and profiles%48==0 then pause() end
   assert(type(id)=="string" and type(c)=="table" and c.id==id,"profile identity mismatch")
   encounters(c,model)
   list(c.messages)
   for _,m in ipairs(c.messages) do
    assert(type(m)=="table" and type(m.text)=="string" and type(m.who)=="string","invalid message")
   end
   if c.texting~=nil then
    local a=c.texting
    assert(type(a)=="table" and finite(a.lastMinute) and finite(a.nextAt),"invalid text clock")
    list(a.sends);list(a.queue)
    for _,at in ipairs(a.sends) do assert(finite(at),"invalid send time") end
    for _,q in ipairs(a.queue) do
     assert(type(q)=="table" and finite(q.due) and type(q.text)=="string" and type(q.topic)=="string","invalid pending reply")
    end
    if a.turns~=nil then
     assert(type(a.turns)=="table","bad thread counters")
     for k,n in pairs(a.turns) do assert(type(k)=="string" and integer(n),"invalid thread counter") end
    end
   end
  end
  for _,k in ipairs({"contacts","deck"}) do
   list(s[k])
   for _,id in ipairs(s[k]) do assert(type(id)=="string" and s.profiles[id],"missing profile") end
  end
 end
 return byPlayer
end

-- An order-sensitive checksum detects accidental truncation, reordering and edits.
local function check(str)
 local a,b=1,0
 -- Same checksum as the byte loop, with one VM call per eight bytes.
 local i=1
 while i+7<=#str do
  local x1,x2,x3,x4,x5,x6,x7,x8=string.byte(str,i,i+7)
  b+=8*a+8*x1+7*x2+6*x3+5*x4+4*x5+3*x6+2*x7+x8
  a+=x1+x2+x3+x4+x5+x6+x7+x8
  i+=8
 end
 for k=i,#str do a+=string.byte(str,k);b+=a end
 return (b%65521)*65536+(a%65521)
end
-- Preserve small /2 saves. Large saves use bounded back-references into the
-- escaped /2 stream, keeping all names, dialogue, queues and identity records.
local PACKED="Connection/3"
local MAX_STREAM=260000
local function digit(x)
 local b=35+(x%90)
 return if b>=92 then b+1 else b
end
local function ordinal(b)
 assert(b>=35 and b<=125 and b~=92,"bad reference")
 return if b>92 then b-36 else b-35
end
local function expand(payload,pause)
 local blocks=0
 local n=tonumber(payload:sub(1,6))
 assert(n and n>0 and n<=MAX_STREAM and n%1==0,"invalid expansion size")
 local out=buffer.create(n)
 local i,used=7,0
 while i<=#payload do
  blocks+=1
  if pause and blocks%384==0 then pause() end
  local mark=string.find(payload,"!",i,true) or #payload+1
  local count=mark-i
  assert(used+count<=n,"long literal")
  if count>0 then
   buffer.writestring(out,used,payload:sub(i,mark-1))
   used+=count
  end
  if mark>#payload then break end
  if payload:byte(mark+1)==33 then
   assert(used<n,"long escape")
   buffer.writeu8(out,used,33);used+=1;i=mark+2
  else
   assert(mark+3<=#payload,"short reference")
   local a,b,c=payload:byte(mark+1,mark+3)
   local code=(ordinal(a)*90+ordinal(b))*90+ordinal(c)
   local dist,len=code%8192+1,math.floor(code/8192)+5
   assert(dist<=used and len<=dist and len<=92 and used+len<=n,"bad save reference")
   buffer.copy(out,used,out,used-dist,len)
   used+=len;i=mark+4
  end
 end
 assert(used==n,"truncated stream")
 return buffer.tostring(out)
end
local function compress(s)
 local size=#s
 assert(size<=MAX_STREAM,"Connection storage full")
 local out={string.format("%06d",size)}
 local src=buffer.fromstring(s)
 local seen=table.create(16384,0)
 local i,from=1,1
 local function literal(last)
  if last>=from then
   local part=string.gsub(s:sub(from,last),"!","!!")
   out[#out+1]=part
  end
 end
 while i+4<=size do
  local v=buffer.readu32(src,i-1)
  local slot=bit32.bxor(v,bit32.rshift(v,15),bit32.rshift(v,24))%16384+1
  local at=seen[slot];seen[slot]=i
  local dist=i-at
  if at>0 and dist>=5 and dist<=8192 and buffer.readu32(src,at-1)==v then
   local cap=math.min(size-i+1,92,dist)
   local count=4
   while count<cap and buffer.readu8(src,i-1+count)==buffer.readu8(src,at-1+count) do count+=1 end
   if count>=5 then
    literal(i-1)
    local code=(count-5)*8192+dist-1
    out[#out+1]=string.char(33,digit(math.floor(code/8100)),digit(math.floor(code/90)),digit(code))
    i+=count;from=i
    continue
   end
  end
  i+=1
 end
 literal(size)
 return table.concat(out)
end
function Store.supports(mark)
 return mark==MARK or mark==PACKED
end

local function encode(state)
 validate(state)
 local out,dictionary,active={},{},{}
 local ids,size=0,0
 local function add(str)
  size+=#str
  assert(size<=MAX_STREAM,"Connection storage full")
  table.insert(out,str)
 end
 local function put(v,depth)
  assert(depth<=16,"too deeply nested")
  local kind=type(v)
  if kind=="string" then
   local id=dictionary[v]
   if id then add("r"..id..":");return end
   assert(#v<=LIMIT,"string too large")
   if #v>=4 then ids+=1;dictionary[v]=ids end
   add("s"..#v..":"..v)
  elseif kind=="number" then
   assert(finite(v),"invalid number")
   add("n"..string.format("%.17g",v)..":")
  elseif kind=="boolean" then
   add(if v then "t" else "f")
  elseif kind=="table" then
   assert(not active[v],"cyclic state")
   active[v]=true
   local count=0
   local isList=true
   local length=#v
   for k in pairs(v) do
    assert(type(k)=="string" or finite(k),"invalid map key")
    count+=1
    if not integer(k) or k<1 or k>length then isList=false end
   end
   if isList and length==count then
    add("a"..count..":")
    for i=1,count do put(v[i],depth+1) end
   else
    add("m"..count..":")
    for k,x in pairs(v) do put(k,depth+1);put(x,depth+1) end
   end
   active[v]=nil
  else error("unsupported value") end
 end
 put(state,0)
 -- Escape bytes outside safe printable ASCII, so even a chunk boundary inside a
 -- multibyte character cannot produce an invalid JSON string. Lengths use bytes.
 local payload=string.gsub(table.concat(out),'[~"\\%z\001-\031\127-\255]',function(b)
  return string.format("~%02X",string.byte(b))
 end)
 local format=MARK
 if #payload>=55000 then
  local smaller=compress(payload)
  if #smaller<#payload then
   assert(#smaller<=LIMIT,"Connection storage full")
   assert(expand(smaller)==payload,"Compression verification failed")
   payload=smaller;format=PACKED
  end
 end
 assert(#payload<=LIMIT,"Connection storage full after escaping")
 local chunks={}
 for start=1,#payload,PART do table.insert(chunks,string.sub(payload,start,start+PART-1)) end
 return {format=format,bytes=#payload,checksum=check(payload),chunks=chunks}
end
local function decode(stored,pause)
 assert(type(stored)=="table","missing storage value")
 if stored.format==nil then return validate(stored,pause) end
 assert(Store.supports(stored.format),"unsupported storage format")
 for key in pairs(stored) do
  assert(key=="format" or key=="bytes" or key=="checksum" or key=="chunks","unknown storage field")
 end
 assert(integer(stored.bytes) and stored.bytes>0 and stored.bytes<=LIMIT,"invalid save size")
 local count=list(stored.chunks)
 assert(count==math.ceil(stored.bytes/PART),"invalid chunk count")
 for i,part in ipairs(stored.chunks) do
  assert(type(part)=="string" and #part==math.min(PART,stored.bytes-(i-1)*PART),"invalid chunk length")
 end
 local payload=table.concat(stored.chunks)
 assert(check(payload)==stored.checksum,"save checksum mismatch")
 if pause then pause() end
 if stored.format==PACKED then payload=expand(payload,pause) end
 local function unescape(h) return string.char(tonumber(h,16)) end
 local raw
 if pause and #payload>6144 then
  local parts={}
  local i=1
  while i<=#payload do
   local last=math.min(i+6143,#payload)
   if last<#payload then
    if payload:byte(last)==126 then last-=1
    elseif payload:byte(last-1)==126 then last-=2 end
   end
   parts[#parts+1]=string.gsub(payload:sub(i,last),"~(%x%x)",unescape)
   i=last+1
   pause()
  end
  raw=table.concat(parts)
 else
  raw=string.gsub(payload,"~(%x%x)",unescape)
 end
 local fields=0
 local pos,words=1,{}
 local function field()
  local endAt=string.find(raw,":",pos,true)
  assert(endAt and endAt-pos<=32 and endAt>pos,"malformed field")
  local n=tonumber(string.sub(raw,pos,endAt-1))
  assert(finite(n),"invalid numeric value")
  pos=endAt+1
  return n
 end
 local function get(depth)
  fields+=1
  if pause and fields%384==0 then pause() end
  assert(depth<=16 and pos<=#raw,"invalid nesting or truncated save")
  local tag=string.sub(raw,pos,pos);pos+=1
  if tag=="t" then return true end
  if tag=="f" then return false end
  local n=field()
  if tag=="n" then return n end
  assert(integer(n) and n<=MAX_STREAM,"invalid count")
  if tag=="s" then
   assert(pos+n-1<=#raw,"truncated string")
   local word=string.sub(raw,pos,pos+n-1);pos+=n
   if n>=4 then table.insert(words,word) end
   return word
  elseif tag=="r" then
   assert(words[n],"invalid string index")
   return words[n]
  end
  assert(tag=="a" or tag=="m","unknown value tag")
  local t={}
  for i=1,n do
   local key=if tag=="a" then i else get(depth+1)
   assert((type(key)=="string" or finite(key)) and t[key]==nil,"bad or duplicate key")
   t[key]=get(depth+1)
  end
  return t
 end
 local state=get(0)
 assert(pos==#raw+1,"unexpected save data")
 if pause then pause() end
 return validate(state,pause)
end
local function safe(fn,input,pause)
 local ok,res=pcall(fn,input,pause)
 if not ok then return nil,tostring(res) end
 return res
end
function Store.pack(state) return safe(encode,state) end
function Store.unpack(data,pause) return safe(decode,data,pause) end
return Store

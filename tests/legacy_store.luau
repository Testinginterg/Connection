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
local function validate(byPlayer)
 assert(type(byPlayer)=="table","bad save root")
 for model,s in pairs(byPlayer) do
  assert(type(model)=="string" and model~="" and type(s)=="table" and s.schema==1,"unsupported player schema")
  assert(type(s.profiles)=="table" and integer(s.next) and s.next>0 and finite(s.clock) and s.clock>=0,"invalid player")
  for id,c in pairs(s.profiles) do
   assert(type(id)=="string" and type(c)=="table" and c.id==id,"profile identity mismatch")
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
 for i=1,#str do
  a+=string.byte(str,i)
  b+=a
 end
 return (b%65521)*65536+(a%65521)
end
local function encode(state)
 validate(state)
 local out,dictionary,active={},{},{}
 local ids,size=0,0
 local function add(str)
  size+=#str
  assert(size<=LIMIT,"Connection storage full")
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
 assert(#payload<=LIMIT,"Connection storage full after escaping")
 local chunks={}
 for start=1,#payload,PART do table.insert(chunks,string.sub(payload,start,start+PART-1)) end
 return {format=MARK,bytes=#payload,checksum=check(payload),chunks=chunks}
end
local function decode(stored)
 assert(type(stored)=="table","missing storage value")
 if stored.format==nil then return validate(stored) end
 assert(stored.format==MARK,"unsupported storage format")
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
 local raw=string.gsub(payload,"~(%x%x)",function(h) return string.char(tonumber(h,16)) end)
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
  assert(depth<=16 and pos<=#raw,"invalid nesting or truncated save")
  local tag=string.sub(raw,pos,pos);pos+=1
  if tag=="t" then return true end
  if tag=="f" then return false end
  local n=field()
  if tag=="n" then return n end
  assert(integer(n) and n<=LIMIT,"invalid count")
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
 return validate(state)
end
local function safe(fn,input)
 local ok,res=pcall(fn,input)
 if not ok then return nil,tostring(res) end
 return res
end
function Store.pack(state) return safe(encode,state) end
function Store.unpack(data) return safe(decode,data) end
return Store

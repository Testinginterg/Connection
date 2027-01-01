-- A display name never proves two contacts are the same person.
local Names={}
local fixed=require("connection_story_names")
local NONE=string.rep("\0",16)
local placeholders={}
for _,v in ipairs({
 "stranger","unknown","unknown person","unnamed","none","null","not found","n/a","missing",
 "man","woman","male","female","ped","pedestrian","person","civilian","local","citizen","tourist","customer",
 "cop","officer","police officer","sheriff","deputy","security guard","guard","taxi driver","cab driver","driver",
 "bartender","bouncer","waitress","waiter","shopkeeper","clerk","dancer","club dancer","stripper","worker",
 "gang member","gangster","s4s","player","npc","enemy","friend","witness","store clerk","passenger","vendor"
}) do placeholders[v]=true end

local function validEncoding(s)
 local i=1
 while i<=#s do
  local a=string.byte(s,i)
  if a<128 then i+=1
  else
   if a<194 or a>244 then return false end
   local n=if a<224 then 2 elseif a<240 then 3 else 4
   if i+n-1>#s then return false end
   local b=string.byte(s,i+1)
   if (a==224 and b<160) or (a==237 and b>=160) or (a==240 and b<144) or (a==244 and b>=144) then return false end
   for j=i+1,i+n-1 do local v=string.byte(s,j);if v<128 or v>191 then return false end end
   i+=n
  end
 end
 return true
end
function Names.clean(v)
 if type(v)~="string" or #v>96 or string.find(v,'[%c~|_<>\\"]') then return nil end
 local s=string.gsub(string.match(v,"^%s*(.-)%s*$")," +"," ")
 if #s<2 or not validEncoding(s) or placeholders[string.lower(s)] or string.find(s,"^0[xX]") or
   string.find(s,"^[%d%p%s]+$") or string.find(s,"\239\191\189",1,true) or string.find(s,"^%x%x%x%x%x%x%x%x%x*$") then return nil end
 return s
end
function Names.fixed(model)
 if type(model)=="string" then return fixed[string.upper(model)] end
 return nil
end
local function key(n)
 return type(n)=="number" and n>0 and n<4294967295 and n%1==0
end
local function label(call,k,out)
 if not key(k) then return nil end
 buffer.fill(out,0,0)
 local n=call("VISE::_GET_TEXT_LABEL","u32,buf,i32->i32",k,out,256)
 if type(n)~="number" or n<1 or n>97 or n%1~=0 then return nil end
 if buffer.readu8(out,n-1)==0 then n-=1 end
 return Names.clean(buffer.readstring(out,0,n))
end
-- Native reads happen on encounter and infrequent retries, never inside HUD rendering.
function Names.lookup(h,model,call)
 local out=buffer.create(256)
 local pers=call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX","h->h",h)
 local info=nil
 if type(pers)=="string" and #pers==16 and pers~=NONE then
  info=call("PERSCHAR::_GET_PERSCHAR_INFO_HASH","h->u32",pers)
  if key(info) then
   local name=label(call,call("PERSCHAR::_GET_PERSCHAR_NAME","u32->u32",info),out)
   if name then return name,"persistent" end
  end
 end
 local discover=call("PLAYER::GET_DISCOVERABLE_NAME_HASH_AND_TYPE_FOR_ENTITY","h,buf->u32",h,buffer.create(8))
 local name=nil
 -- Several bar labels can be redirected en masse by another script.
 local bar=discover==0x5E83DE48 or discover==0x85D5545C or discover==0xCE2E650D
 if key(discover) and not bar then
  name=label(call,discover,out) or label(call,call("PLAYER::_GET_DISCOVERABLE_LINKED_NAME_HASH","u32->u32",discover),out)
 end
 if not name and not bar then
  name=Names.clean(call("PLAYER::_GET_DISCOVERABLE_NAME_STRING_FOR_ENTITY","h,b->str",h,false))
 end
 if not name and not bar and (key(info) or key(discover)) then
  name=label(call,call("ENTITY::_GET_ENTITY_LABEL_HASH","h->u32",h),out)
 end
 if name then return name,"entity" end
 local story=Names.fixed(model)
 if story then return story,"story" end
 if key(info) or key(discover) and not bar then return "Stranger","pending" end
 return nil,nil
end
local rank={pending=1,story=2,entity=3,persistent=4}
function Names.update(c,name,source)
 if not name or not rank[source] or (rank[c.nameSource] or 0)>=rank[source] then return false end
 c.name=name;c.nameSource=source
 return true
end
function Names.migrate(players,generated)
 local count=0
 for _,s in pairs(players) do
  for _,c in pairs(s.profiles) do
   if not c.nameSource and generated(c.name) then
    local known=Names.fixed(c.model)
    if known and Names.update(c,known,"story") then count+=1 end
   end
  end
 end
 return count
end
function Names.schedule(live,now,source)
 live.nameChecks=(live.nameChecks or 0)+1
 live.nameAt=if source=="persistent" then nil elseif live.nameChecks==1 then now+1
  elseif live.nameChecks==2 then now+5 else now+30
end
return Names

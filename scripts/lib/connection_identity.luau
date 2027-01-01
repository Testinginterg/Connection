-- Resolve stable identities before allocating a new profile. Never use a ped handle across sessions.
local Identity={}
local function empty(c)
 return not c.greeted and not c.matched and not c.attempted and not c.plan and not c.texting and not c.memory
  and not c.dateAccepted and (c.dates or 0)==0 and not c.streetTurns and not c.lastDance and not c.lastActivity
  and #c.messages==0 and c.friendship==0 and c.trust==0 and c.attraction==0
end
local function serial(c)
 return tonumber(string.match(c.id,"^contact%-(%d+)$")) or math.huge
end
local function better(a,b)
 if not b then return true end
 if (not a.matched)~=(not b.matched) then return a.matched==true end
 if empty(a)~=empty(b) then return not empty(a) end
 if #a.messages~=#b.messages then return #a.messages>#b.messages end
 if (not a.portrait)~=(not b.portrait) then return a.portrait~=nil end
 return serial(a)<serial(b)
end
local function removeId(t,id)
 for i=#t,1,-1 do if t[i]==id then table.remove(t,i) end end
end
-- Only empty extra discovery cards are disposable. Never combine two earned histories.
function Identity.compact(s,fixed)
 local winners={}
 for _,c in pairs(s.profiles) do
  if fixed(c.model) and not c.person and not (c.memory and c.memory.key) then
   local m=string.upper(c.model)
   if better(c,winners[m]) then winners[m]=c end
  end
 end
 local n=0
 for id,c in pairs(s.profiles) do
  local winner=c.model and winners[string.upper(c.model)]
  if winner and c~=winner and not c.person and empty(c) and not table.find(s.contacts,id) then
   if c.portrait and not winner.portrait and c.outfit==winner.outfit then winner.portrait=c.portrait end
   if not c.portrait or c.portrait==winner.portrait then
    removeId(s.deck,id);s.profiles[id]=nil;n+=1
   end
  end
 end
 return n
end
function Identity.person(h,call)
 local p=call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX","h->h",h)
 if type(p)~="string" or #p~=16 or p==string.rep("\0",16) then return nil end
 local k=call("PERSCHAR::_GET_PERSCHAR_INFO_HASH","h->u32",p)
 if type(k)=="number" and k%1==0 and k>0 and k<4294967295 then return k end
 return nil
end
-- Confirmation may happen after the observation. A profile with a stable
-- identity cannot be reattached to somebody wearing the same outfit.
function Identity.compatible(c,ref,person)
 if type(c)~="table" or (c.person and c.person~=person) then return false end
 if ref~=nil and type(ref)~="table" then return false end
 local t=c.memory
 if t~=nil and type(t)~="table" then return false end
 if ref and ref.profile and ref.profile~=c.id then return false end
 if t and (t.key~=nil or t.player~=nil) then
  return type(ref)=="table" and ref.stable==true and type(t.key)=="string"
   and ref.key==t.key and type(t.player)=="string" and ref.player==t.player
 end
 return true
end
function Identity.find(s,h,m,o,person,ref,fixed,live,valid,name,source)
 local best,weight=nil,0
 local ties,possible={},{}
 local token=ref and ref.stable and ref.key
 local named=fixed(m)
 for id,c in pairs(s.profiles) do
  if not Identity.compatible(c,ref,person) then continue end
  local pe=c.memory and c.memory.key
  local sameModel=type(c.model)=="string" and string.upper(c.model)==string.upper(m)
  local actor=live[id]
  local used=actor and actor.h~=h and valid(actor.h)
  local clash=(person and c.person and person~=c.person) or (pe and token and pe~=token)
  local rank=0
  if person and c.person==person and not clash then rank=4
  elseif token and token==pe and not clash then rank=3
  elseif named and sameModel and not clash then rank=2
  elseif not clash and sameModel and not used and
    ((o~="" and o==c.outfit) or (name and name==c.name and (source=="entity" or source=="persistent"))) then
   table.insert(possible,c)
  end
  if rank>0 then
   if rank>weight then weight=rank;best=c;ties={c}
   elseif rank==weight then table.insert(ties,c);if better(c,best) then best=c end end
  end
 end
 if best then
  local a=live[best.id]
  if a and a.h~=h and valid(a.h) then return nil,nil,"already active" end
  if #ties==1 then return best,nil,"known" end
  possible={}
  for _,c in ipairs(ties) do
   local b=live[c.id]
   if not b or b.h==h or not valid(b.h) then table.insert(possible,c) end
  end
 end
 if #possible>0 then
  table.sort(possible,better)
  return nil,possible,"confirm"
 end
 -- A PE profile already assigned to a different/missing card cannot be
 -- used to allocate a second contact. The existing caller treats this as busy.
 if token and ref.profile then return nil,nil,"already active" end
 return nil,nil,"new"
end
function Identity.choices(rows,offset)
 local actions={}
 offset=offset or 1
 local limit=math.min(#rows,offset+1)
 if #rows>offset+1 then limit=offset end
 for i=offset,limit do
  local c=rows[i]
  local label=c.name
  if #rows>1 then
   for _,other in ipairs(rows) do
    if c~=other and other.name==c.name then label=label.." #"..tostring(serial(c));break end
   end
  end
  table.insert(actions,{label=label,action="remember",id=c.id})
 end
 if limit<#rows then table.insert(actions,{label="More contacts",action="next",offset=limit+1}) end
 table.insert(actions,{label="Someone new",action="new"})
 table.insert(actions,{label="Close",action="close"})
 return actions
end
return Identity

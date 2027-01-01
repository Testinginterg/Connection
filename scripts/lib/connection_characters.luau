-- A live character is bound once per session. Never reattach a contact
-- on the strength of a matching outfit, name, model or voice alone.
local M={}
function M.unbind(handles,live,id)
 local a=live[id]
 if a and handles[a.h]==id then handles[a.h]=nil end
 live[id]=nil
end
function M.bind(handles,live,c,h,m,o)
 if not c or not h or not m or m=="" then return false end
 if handles[h] and handles[h]~=c.id then M.unbind(handles,live,handles[h]) end
 M.unbind(handles,live,c.id)
 handles[h]=c.id;live[c.id]={h=h,model=m,outfit=o};c.model=m;c.outfit=o
 return true
end
function M.check(handles,live,id,h,m,o)
 local a=live[id]
 return a~=nil and a.h==h and handles[h]==id and a.model==m and a.outfit==o and m~=""
end
return M

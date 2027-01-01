-- Session-local native greeting gate; no raw ped handles saved to disk.
local M={}
function M.new() return {counts={},pending=nil} end
function M.press(s,id,now,alreadySpeaking)
 if not id or alreadySpeaking or s.pending then return false end
 local old=s.counts[id]
 if old and now-old.last<1.25 then return false end
 s.pending={id=id,at=now};return true
end
function M.tick(s,id,now,speaking)
 local p=s.pending
 if not p then return nil end
 if id~=p.id or now-p.at>2.5 then s.pending=nil;return "expired" end
 if speaking~=true then return nil end
 s.pending=nil
 local old=s.counts[id] or {n=0,last=-100}
 old.n=math.min(2,old.n+1);old.last=now
 s.counts[id]=old
 return old.n
end
function M.ready(s,id) return s.counts[id]~=nil and s.counts[id].n>=2 end
function M.cancel(s) s.pending=nil end
return M
local M={}
function M.new() return {actors={},recent={},nextPrune=0} end
function M.clear(s) s.actors={} end
function M.observe(s,role,targetId,model,hash,speaking,now,index,aliases)
 if type(targetId)~="string" or type(model)~="string" or type(hash)~="number" or type(speaking)~="boolean" then return 0 end
 hash=hash%4294967296
 local key=role
 local old=s.actors[key]
 local same=old and old.target==targetId and old.model==model
 -- First sample during a line is not evidence of a new utterance for this target.
 local newLine=same and speaking and (not old.speaking or old.hash~=hash)
 s.actors[key]={target=targetId,model=model,speaking=speaking,hash=hash}
 if not newLine or hash==0 then return 0 end
 local alias=aliases[role..":"..model..":"..string.format("%08X",hash)]
 if type(alias)~="table" or alias.reviewed~=true or type(alias.textHash)~="number" then return 0 end
 local textHash=alias.textHash
 local score=index[textHash] or 0
 if type(score)~="number" or score%1~=0 or score < -4 or score > 3 or score==0 then return 0 end
 if now>=s.nextPrune then
  for k,t in pairs(s.recent) do if now-t>30 then s.recent[k]=nil end end
  s.nextPrune=now+30
 end
 local dedup=targetId..":"..role..":"..tostring(hash)
 if s.recent[dedup] and now-s.recent[dedup]<10 then return 0 end
 s.recent[dedup]=now
 return score,textHash
end
return M
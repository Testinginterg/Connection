-- Native speech adapter. Reuse callbacks, validate the active pair before each turn.
local M={}
function M.new(api)
 local safe=api.safe
 local function actor(j,side)
  return if side=="npc" then j.npc else j.player
 end
 return {
  valid=api.valid,
  speaking=function(j,side)
   local h=actor(j,side)
   if not h then return nil end
   local ambient=safe("AUDIO::IS_AMBIENT_SPEECH_PLAYING","h->b",h)
   if ambient==true or safe("AUDIO::IS_ANY_SPEECH_PLAYING","h->b",h)==true then return true end
   return ambient
  end,
  hash=function(j,side)
   local h=actor(j,side)
   return h and safe("AUDIO::_GET_PLAYING_SPEECH_CONTEXT","h->u32",h)
  end,
  heard=function(j,side,hash)
   vise.log(string.format("[Connection] ambient %s %s %s request=%08X current=%08X",j.id,side,j.row[side.."Model"],j.cue.request,hash))
  end,
  play=function(j,side,cue)
   local h=actor(j,side)
   if cue and j.ambient and h then
    local req=buffer.create(128)
    buffer.writeu32(req,0x10,cue.request);buffer.writeu32(req,0x1C,0x3CA9FB81)
    local accepted=safe("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE","h,sbuf->b",h,req)==true
    vise.log(string.format("[Connection] ambient request %s %s %08X accepted=%s",j.id,side,cue.request,tostring(accepted)))
    if accepted then
     local tag=string.format("%08X_%08X_0",cue.request,cue.context)
     pcall(vise.events.emit,"connection.speech.request",{role=side,actor=api.hexHandle(h),tag=tag})
    end
    return accepted
   end
   local hash=j.row[side.."Request"]
   if not h or type(hash)~="number" or hash<1 or hash>4294967295 or hash%1~=0 then return false end
   local req=buffer.create(128)
   buffer.writeu32(req,0x10,hash);buffer.writei32(req,0x18,j.row[side.."Variation"])
   buffer.writeu32(req,0x1C,0xA7D938A5);buffer.writeu32(req,0x24,4);buffer.writeu32(req,0x28,2)
   buffer.writeu32(req,0x40,2);buffer.writeu32(req,0x44,0x00010101)
   local ok=safe("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE","h,buf->b",h,req)==true
   if ok then
    local tag=string.format("%08X_%08X_%d",hash,j.row[side.."Hash"],j.row[side.."Variation"])
    pcall(vise.events.emit,"connection.speech.request",{role=side,actor=api.hexHandle(h),tag=tag})
   end
   return ok
  end,
  finish=api.finish
 }
end
return M

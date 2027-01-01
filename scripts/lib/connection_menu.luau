-- One input owner at a time. Native game list, then HUD, then native fallback.
local M={}
function M.new(safe,diagnostic)
local listOK,List=pcall(require,"list_menu_helpers")
if not listOK or type(List)~="table" or type(List.open)~="function" then List=nil end
local group,groupActions,groupOpenedAt,groupCancelReady
-- Fallback for runtimes without native list labels.
local panel={active=false,enabled=false,painted=false,error=false,index=1}
local mask={}
for _,name in ipairs({"SPRINT","JUMP","INTERACT_LOCKON_POS","INTERACT_LOCKON_NEG","MELEE_ATTACK_LIGHT","MELEE_ATTACK_HEAVY","PHONE","CHARACTER_WHEEL"}) do
 table.insert(mask,vise.joaat("INPUT_"..name))
end
local function pad(name)
 local ok,on=pcall(vise.input.pad_is_down,name)
 return ok and on==true
end
local function edge(button,key)
 local ok,on=pcall(vise.input.pad_just_pressed,button)
 if ok and on then return true end
 if not key then return false end
 local good,hit=pcall(vise.input.just_pressed,key)
 return good and hit==true
end
local function drawPanel()
 local u=vise.ui
 local w,h=u.viewport_size()
 if w<320 or h<240 then return end
 local z=math.min(w/396,h/390,math.max(0.83,math.min(2.2,h/1000)))
 local x=w-math.floor(w*.046)-334*z
 local y=h-math.floor(h*.12)-(84+43*#panel.rows)*z
 local function rect(dx,dy,width,height,r,g,b,a,round)
  u.draw_rect(x+dx*z,y+dy*z,width*z,height*z,r,g,b,a,(round or 0)*z)
 end
 local function label(dx,dy,str,px,r,g,b,weight)
  if u.draw_text_px and u.draw_text_px(x+dx*z,y+dy*z,str,px*z,r,g,b,1,weight or 1,0) then return end
  u.draw_text(x+dx*z,y+dy*z,str,r,g,b,1)
 end
 local n=#panel.rows
 rect(0,0,334,43,.025,.025,.025,.8,2)
 label(14,10,panel.title,19,1,1,1,2)
 for i,row in ipairs(panel.rows) do
  local top=45+(i-1)*43
  if i==panel.index then
   rect(0,top,334,41,1,1,1,.97,2)
   label(14,top+9,row.label,18,.025,.025,.025,2)
  else
   rect(0,top,334,41,.02,.02,.02,.66,2)
   label(14,top+9,row.label,18,1,1,1)
  end
 end
 rect(0,46+43*n,334,32,.02,.02,.02,.74,2)
 label(14,53+43*n,panel.hint,14,1,1,1)
 panel.painted=true
end
local function drawReopen()
 local u=vise.ui
 local w,h=u.viewport_size()
 if w<320 or h<240 then return end
 local z=math.min(w/320,h/240,math.max(.8,math.min(2.2,h/1000)))
 local x,y=w*.954-192*z,h*.84
 u.draw_rect(x,y,192*z,32*z,.02,.02,.02,.65,2*z)
 if u.draw_text_px and u.draw_text_px(x+12*z,y+6*z,panel.prompt,16*z,1,1,1,1,2,0) then return end
 u.draw_text(x+12*z,y+6*z,panel.prompt,1,1,1,1)
end
if vise.ui and vise.ui.on_hud and vise.ui.viewport_size and vise.ui.draw_rect and vise.ui.draw_text then
 panel.enabled=pcall(vise.ui.on_hud,function()
  if panel.active and not panel.error and not panel.noticeOnly then
   local ok,why=pcall(drawPanel)
   if not ok then panel.error=tostring(why) end
  elseif panel.prompt and not group and not panel.error then
   local ok=pcall(drawReopen);if not ok then panel.prompt=nil end
  end
 end)
end
local function clearHint()
 if panel.notice then pcall(vise.gameui.cancel,panel.notice);panel.notice=nil end
end
local function nativeHint()
 if not panel.noticeOnly then return end
 clearHint()
 local item=panel.rows and panel.rows[panel.index]
 if not item then return end
 local ok,id=pcall(vise.gameui.notice,"card",panel.title,
   tostring(panel.index).."/"..tostring(#panel.rows).."   "..item.label.."    |    "..panel.hint,nil,20)
 if ok and type(id)=="number" then panel.notice=id end
end
local function panelStart(heading,items,first)
 panel.noticeOnly=not panel.enabled or panel.error~=false
 local ok,family=pcall(vise.input.pad_type)
 local ps=family=="dualsense" or family=="dualshock"
 panel.hint=if ps then "D-pad   Move      X   Select      O   Back" elseif ok and family=="none" then "Arrows   Move    Enter   Select    Esc   Close" else "D-pad   Move      A   Select      B   Back"
 panel.title=heading;panel.rows=items;panel.index=first;panel.painted=false;panel.ready=false;panel.active=true
 if panel.noticeOnly then nativeHint() end
 if panel.noticeOnly and not panel.notice then panel.active=false;return false end
 return true
end
local function nativeRows()
 clearHint();panel.active=false
 local labels={}
 for _,item in ipairs(groupActions) do table.insert(labels,item.label) end
 local ok,id,err=pcall(vise.gameui.group,panel.title,labels)
 if ok and type(id)=="number" then group=id;return true end
 diagnostic("group error",tostring(err or id));return false
end
local function panelPoll(diagnosticsClock)
 for _,action in ipairs(mask) do safe("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,action,false) end
 if not panel.noticeOnly and (panel.error or (not panel.painted and diagnosticsClock-groupOpenedAt>0.8)) then
  panel.noticeOnly=true;nativeHint()
  if panel.notice then
   panel.noticeOnly=true;diagnostic("native card",panel.error or "HUD unavailable")
   return false
  end
  diagnostic("using native choices",panel.error or "no HUD frame")
  if nativeRows() then return false end
  return false,"not_found"
 end
 if not panel.ready then
  if (panel.painted or panel.noticeOnly) and not pad("CROSS") and not pad("CIRCLE") then panel.ready=true end
  return false
 end
 if edge("CIRCLE",8) then
  for i,item in ipairs(panel.rows) do if item.label=="Back" or item.action=="close" then return i end end
  return false,"not_found"
 end
 if edge("DPAD_UP",38) then panel.index=(panel.index-2)%#panel.rows+1;nativeHint()
 elseif edge("DPAD_DOWN",40) then panel.index=panel.index%#panel.rows+1;nativeHint()
 elseif edge("CROSS",13) then return panel.index end
 return false
end


panel.pad=pad;panel.edge=edge;panel.native=List~=nil
function panel.open(page,title,items,first,now)
 panel.prompt=nil;clearHint();panel.active=false;panel.page=page;panel.title=title;panel.index=first
 groupActions=items;groupOpenedAt=now;groupCancelReady=false
 if List then
  local labels={}
  for _,row in ipairs(items) do table.insert(labels,row.label) end
  local ok,opened,why=pcall(List.open,labels,{highlight=first})
  if ok and opened then group="list"
  else diagnostic("list unavailable",tostring(why or opened));pcall(List.close) end
 end
 if not group then
  if panelStart(title,items,first) then group="screen"
  elseif not nativeRows() then diagnostic("menu unavailable",page);return end
 end
 return group
end
function panel.close(consumed)
 clearHint();panel.active=false;panel.prompt=nil
 if group then
  if group=="list" then pcall(List.close)
  elseif group~="screen" and not consumed then pcall(vise.gameui.group_close,group) end
 end
 group=nil;groupActions=nil;groupCancelReady=false
end
function panel.poll(now)
  local screen=group=="screen"
  local ok,answer,why
  if group=="list" then
   local event,row
   ok,event,row=pcall(List.update)
   if not ok then diagnostic("native input",tostring(event));return nil,"dismiss" end
   if event=="back" then
    for i,item in ipairs(groupActions) do if item.label=="Back" or item.action=="close" then answer=i;break end end
    if not answer then return nil,"dismiss" end
   elseif event=="picked" then answer=row
   else return group,nil end
  elseif screen then ok,answer,why=pcall(panelPoll,now)
  else
   local circle=pad("CIRCLE")
   if not circle then groupCancelReady=true end
   ok,answer,why=pcall(vise.gameui.group_poll,group)
   if not groupActions[answer] and groupCancelReady and circle then return nil,"dismiss" end
  end
  if not ok or why=="not_found" then return nil,"dismiss" end
 return group,answer
end
return panel
end
return M

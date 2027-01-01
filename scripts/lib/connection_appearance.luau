-- A style is a player choice for this equipped outfit. No rating from opaque IDs.
local M={}
local styles={"casual","sporty","smart","street"}
local affinities={
 casual={casual=100,sporty=70,smart=45,street=70},
 sporty={casual=70,sporty=100,smart=30,street=60},
 smart={casual=45,sporty=30,smart=100,street=40},
 street={casual=70,sporty=60,smart=40,street=100}
}
function M.get(state,key)
 local style=state.styles and state.styles[key]
 return if table.find(styles,style) then style else "casual"
end
function M.set(state,key,style)
 if not table.find(styles,style) or type(key)~="string" or key=="" then return false end
 state.styles=state.styles or {};state.styles[key]=style;return true
end
function M.affinity(c,style)
 local row=affinities[c.style]
 return row and row[style] or 50
end
return M

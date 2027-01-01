-- Meeting points are fixed at acceptance. Navigation never changes the player or the actor.
local R={}
local places=require("connection_places")
local function finite(n)return type(n)=="number" and math.abs(n)<1000000 end
local function point(h,pos,mode)
 local x,y,z=pos(h)
 if not finite(x) or not finite(y) or not finite(z) then return nil end
 local name,radius=nil,math.huge
 for _,p in ipairs(places) do
  local dist=(p[1]-x)^2+(p[2]-y)^2
  if dist<=p[3]^2 and dist<radius then radius=dist;name=p[4] end
 end
 return {x=x,y=y,z=z,mode=mode,place=name}
end
local Venue=(function()
local Venue={}
-- Fixed map references for meeting near a business. Pins are approximate,
-- never a spawn target, an interior-access claim, or a live opening-hours check.
-- XYZ sources under scripts/lib, with short labels and duplicate sites removed:
-- 1, 2, 3 = open_access_interiors, open_access_interiors2, open_access_interiors3
-- (rage.tools vi-data interiors xboxsx-930 and runtime places).
-- 4 = perpetuityextended_crew landmarks, including outdoor counters and bars.
-- GTA VI Landmarks Data by gtadb.org and contributors, https://map.gtadb.org
-- CC BY 4.0, https://creativecommons.org/licenses/by/4.0/. Adapted categories
-- and English place names. No external module or file is needed at runtime.
local sites={
 bar={
  -- Source 1
  {"The Thirsty Wolf",-2022.7,3899.5,26.2},
  {"Jacob's Tavern",-1106.6,6478.3,30.7},
  -- Source 3
  {"Anakala Sam's",-2453.5,4218.2,24},
  {"Nate's Bar",-4989,-3596.2,3.7},
  {"The Savannah",466.3,219.5,3.1},
  {"Home Bar (Ambrosia)",-3158.4,4047.6,27.2},
  -- Source 4
  {"Paradise Wines Vineyard Bar",-3351.4,5342,45},
  {"Thrillbilly Drinks Tent",-3776.5,4914.1,19},
  {"Y Hotel Outdoor Bar",2061.3,1608.3,4.7},
  {"Romeo Cole Beachside Bar",2015,-54.4,2.8},
  {"The Rusty Anchor",-2258.6,-5264.9,4.3},
  {"Wildland Zoo Beach Bar",105.7,583.3,3.1},
  {"Spicy Mermaid Outdoor Bar",-475.1,-208.8,3.4},
  {"Voodoo Tiki",-1267.2,-1631.6,8.7},
  {"The Cheeky Mutineer",-2530.2,-5715.5,3.1},
  {"Chicky's Tiki Bar",-6322.5,-6533.9,2.8},
  {"Riverbank Waterside Bar",-1220.4,-120.2,2.1},
 },
 restaurant={
  -- Source 1
  {"Marbles",-2006.8,-5333.8,8},
  {"Pollo Diablo",-616.7,4848.8,24.5},
  {"Pollo Diablo",-1388.4,6437.4,43},
  {"Pizza Pete",-596.5,654.1,3.3},
  {"Promenade Bistro",1737.8,547.7,4.3},
  {"Pollo Diablo",1640.6,286.6,3.2},
  {"Burger Shot",1714.7,178.3,3.2},
  {"Peewees",-1340.2,540.5,3},
  {"Chacey's",-2318.5,170.9,3.6},
  {"Pollo Diablo",-1619.8,-482.8,3.3},
  {"Peewees",-1662.6,-2362.4,5.1},
  {"Chacey's",-1768.4,-2494.6,5.1},
  {"Hank's Waffles",-6185.9,4518.2,14.9},
  {"Pollo Diablo",-2354.2,-3257,10.7},
  {"Marbles",-3096.8,4308,25},
  {"Peewees",-1388.6,2871.4,11.1},
  -- Source 2
  {"Lola's Cantina",-3198.4,4273.6,28.4},
  {"Asian Fusion",-6324.9,3294.2,5.4},
  {"Aleja's Cafe",-1228.2,218.2,2.6},
  {"Chang Thai & Sushi",-6702.5,-120.6,8.5},
  {"Mamma Cita's Cafe",-723.5,-206.1,3.2},
  {"Robusta Coffee",1787.6,476.5,3.7},
  {"Mamma Cita's Cafe",-531.1,-447.9,5.7},
  {"Perkins Deli",-386.1,1537.8,4.4},
  {"VIVI'S Vegan Deli",-6882.4,183.4,14.2},
  {"Mezzasega Espresso",-341.4,2085.9,4.1},
  {"Taco Bomb",-5248.2,3515.2,65.4},
  {"Volcano Coffee Co.",-6959.6,469.9,8.2},
  -- Source 3
  {"Blend Coffee",-1250.1,-1620.7,8.1},
  {"Brewtiful Coffee Co",-6807.6,197.2,13.9},
  {"Marzoli Italian Cafe",1673.5,1322.1,3.2},
  {"La Madre Cafeteria",-1211.1,692.9,4.7},
  {"Black Bear Cafe",-4101.8,2802.1,9.6},
  {"Down Time Cafe",-813.2,-245.4,3.7},
  {"Mamma Cita's Cafe",-937.3,-988.6,2.6},
  {"The Sweetie Pie Cafe",-2735.4,4389.1,23.5},
  {"Maximo Grill",-2565.2,-3367.7,9.4},
  {"Safia Restaurant",-1059.2,143.1,3.8},
  {"Taco Bomb",-4245.8,7170.8,65.9},
  {"Taco Bomb",-1305.3,2537.9,11.9},
  {"Taco Bomb",-17.8,4201.5,5},
  {"Taco Jonudo",1732,1054.2,4.9},
  {"Tasty Temaki",-911.3,-1073.9,2.7},
  {"Volcano Coffee Co.",-500.9,-207.3,3.8},
  {"Yuma Taco",1753.1,748.2,3.4},
  -- Source 4
  {"Lennie's Diner",-5173.8,6900.4,39},
  {"Mamma Cita's Cafe",1682.6,1343.9,3.1},
  {"Marbles",-4411.6,241.3,11.2},
  {"Brodies Snack Bar",43.5,-1659,7.1},
  {"Grassrivers Cafe & Deli",-2667.2,-4724.9,3},
  {"Jeb's Snack Bar",-2028,-5644.8,3.7},
  {"Galina Opera House Deli",-497.8,688.3,3.6},
  {"Caribbean Cuisine",-1376.3,439.4,2.4},
  {"Las Palomas Restaurant",-1015,164.4,1.5},
  {"The Good Dough Bagel Co.",-862,87.7,2.9},
  {"Frank's Waffles",-1210.3,-1216.9,3.9},
  {"Reggie's Soul Food",-1977.6,-2003.8,4.9},
  {"Thrillbilly BBQ Tent",-3769.7,4909.1,18.6},
  {"Gator Shack",-5558.1,-1453.5,40.3},
  {"Cash's Crawfish",-5195.1,-3237.7,4},
 },
 store={
  -- Source 1
  {"Quick Picks Mini Mart",-798.3,-277.8,5.3},
  {"Redshaw's Store",-3153.3,6972.5,139.9},
  {"24/7",-4042.2,7178.8,65.9},
  {"24/7",-2005.4,-5353.8,8},
  {"Billie's Gift Shop",-2388.5,-5858.5,4},
  {"Key Lento Mini-Mart",-2798,-6294.3,5},
  {"Moonstone Boutique",-2947.5,-6376.9,3.3},
  {"24/7 Gas Station",-3371.2,2815.2,12.8},
  {"Emerald Springs Store",-3993.4,2124.1,6.1},
  {"24/7",-1798.2,2701.8,18.9},
  {"24/7",-4484.3,231,10.5},
  {"Lost Mines Souvenirs",-6250.5,-690.5,8},
  {"Xero Gas + 24/7",936.4,2907.6,6},
  {"A&L Surf Mart",1942.3,1310.8,4.8},
  {"24/7",-305.4,4236.7,5.4},
  {"24/7 Gas Station",-1426.3,6359.4,41.4},
  {"Vice Vinyl",-400.6,1674.1,3.1},
  {"24/7",-431.3,1629.8,3.9},
  {"XYZ Market",-777,993.5,3},
  {"Gifts A GoGo",1688.6,1243.1,4.2},
  {"Coastal Souvenirs",1806.7,505.4,3.8},
  {"24/7",1807.2,313.5,4},
  {"Easy Electronics",1841.8,1200.9,4.8},
  {"Brock's Antiques",-375.8,2255.3,3.3},
  {"Ruth & Tamar's Market",-845.5,1730.8,6.9},
  {"Aline's Thrift Store",-1017.1,1430,4.7},
  {"Prince Minimarket",-1001.4,1358.9,5.3},
  {"Vetiver Minimarket",-1014.9,1537.2,4.7},
  {"Blessed Market",-1091.9,1203.9,5.5},
  {"Hugo's Quick-Mart",-883.7,890.5,3.6},
  {"Rico's Convenience Store",-1288.7,807.6,6.7},
  {"Edin 99 Dollar Store",-1189.2,683.1,4.3},
  {"Little Cuba Souvenirs",-1212,16.7,1.2},
  {"Dive Supplies",-1125.6,-671.7,4.1},
  {"Krystal Inc Electronics",-1719.2,-1824.6,6.2},
  {"Bargain World",-6355.9,2776.9,12.3},
  {"Dale's Shopwell",-6325.8,3304.9,5.4},
  {"24/7",-6357,3531.6,7.1},
  {"Sarena's Bargain Store",-6538.6,3602.3,5.1},
  {"We Have Shoes",-6362.7,3890.2,17.8},
  {"Gellhorn Outfitters",-6746.5,4040.6,3.8},
  {"Hamlet Traders",-2573.2,-3047.2,11.7},
  {"Ramon's Groceries",-2583.8,-3293.7,9.8},
  {"24/7",-2232.5,-3188.1,10.1},
  {"Hamlet Thrift",-2604.8,-3593.1,9.4},
  {"Cane Grocery",-2796.6,4371.7,23.2},
  {"Andrews Antiques",-6845.7,189.4,13.1},
  {"Belville Electronics",-1311.5,2896.2,11.4},
  {"Jim's Mini Mart",-5138.7,-3184.8,3.4},
  {"Poppers Convenience",-4925.5,-3425.4,3.1},
  -- Source 2
  {"Gas & General Store",-2939.1,-4127.2,2.7},
  -- Source 3
  {"We Have Shoes",-1184.3,57.5,1.4},
  {"We Have Shoes",-563.8,-63.8,4.3},
  {"We Have Shoes",1572.8,1224.9,3.7},
  -- Source 4
  {"Trotman's Supermarket",-1124.6,6470.7,31.7},
  {"Xero Food Mart",-5332.2,1097.7,57.5},
  {"Elena's Fruit Market",-2883.3,758.7,3.7},
  {"Randy's Big Gas Mart",-4849.5,-3373.8,4.1},
  {"Key Lento Candy",-2661.8,-6095.5,4.4},
  {"Shrimp & Save",-2812.4,-6320.6,4.7},
  {"Game Horde",-6360,3880.7,20.3},
  {"Timeless Peculiars",-4878.7,-3425,6.3},
 },
}

local public={"bar","restaurant","store"}
local personality={outgoing="bar",reserved="restaurant",creative="store",competitive="bar",relaxed="restaurant"}
local tastes={food="restaurant",music="bar",sports="bar",travel="store",movies="store"}
local function coordinate(v) return type(v)=="number" and math.abs(v)<1000000 end
local function located(p)
 return type(p)=="table" and coordinate(p.x) and coordinate(p.y) and coordinate(p.z)
end
local function point(k,name,x,y,z)
 return {category=k,place=name,mode="meet",x=x,y=y,z=z}
end
local function distance(p,x,y,z)
 return math.sqrt((x-p.x)^2+(y-p.y)^2+(z-p.z)^2)
end
local function allowed(accept,k,name,x,y,z)
 if not accept then return true end
 -- Keep the catalogue private even if a route probe mutates the input.
 local ok,result=pcall(accept,point(k,name,x,y,z))
 return ok and result==true
end
local function nearest(k,p,accept,skip)
 local row,best=nil,math.huge
 for _,r in ipairs(sites[k]) do
  local d=distance(p,r[2],r[3],r[4])
  if d<best and r[1]~=skip and allowed(accept,k,r[1],r[2],r[3],r[4]) then
   best=d;row=r
  end
 end
 if row then return point(k,row[1],row[2],row[3],row[4]),best end
 return nil,math.huge
end
-- Memory labels use the closest actual site across all categories. Venue
-- preferences, unvisited meeting pins and opening times are irrelevant.
function Venue.memoryName(p)
 local name,best=nil,math.huge
 for _,kind in ipairs(public) do
  for _,r in ipairs(sites[kind]) do
   if math.abs(p.z-r[4])<=3 then
    local d=distance(p,r[2],r[3],r[4])
    if d<=14 and d<best then name=r[1];best=d end
   end
  end
 end
 return name
end
local function homePoint(c,options)
 -- Only the player's independently confirmed entrance is meaningful. A
 -- static house landmark cannot tell which safehouse is currently theirs.
 local h=options.home
 if not located(h) or (h.x==0 and h.y==0 and h.z==0) then return nil,"Mark Jason's safehouse entrance first." end
 if not coordinate(c.trust) or not coordinate(c.friendship) or c.trust<55 or c.friendship<55 then
  return nil,"Home visits need 55 friendship and 55 trust."
 end
 local name="Jason's safehouse"
 if not allowed(options.accept,"home",name,h.x,h.y,h.z) then return nil,"That entrance is unavailable." end
 return point("home",name,h.x,h.y,h.z)
end

-- Explicit public categories always get their nearest accepted location.
-- Otherwise favor an easy trip, letting personality and the time of day tip
-- close choices. Only repeat a venue when there is no reasonable alternative.
function Venue.pick(c,position,category,options)
 if not located(position) then return nil,"Player position unavailable." end
 c=if type(c)=="table" then c else {}
 options=if type(options)=="table" then options else {}
 if category=="home" then return homePoint(c,options) end
 if category~=nil then
  if not sites[category] then return nil,"Unknown meeting category." end
  local p=nearest(category,position,options.accept)
  if p then return p end
  return nil,"No suitable venue in that category."
 end
 local minute=options.minute
 local hour=if type(minute)=="number" and minute>=0 and minute<math.huge then math.floor(minute/60)%24 else nil
 local picks={}
 local closest=math.huge
 for _,k in ipairs(public) do
  local p,d=nearest(k,position,options.accept)
  if p then
   closest=math.min(closest,d)
   table.insert(picks,{p,d})
   if p.place==options.last then
    local alt,walk=nearest(k,position,options.accept,options.last)
    if alt then table.insert(picks,{alt,walk}) end
   end
  end
 end
 if hour and hour>=8 and hour<23 then
  local h=homePoint(c,options)
  if h then
   local d=distance(position,h.x,h.y,h.z)
   if d<=math.min(1200,closest+200) then
    table.insert(picks,{h,d})
    closest=math.min(closest,d)
   end
  end
 end
 local result,best=nil,math.huge
 for _,entry in ipairs(picks) do
  local p,d=entry[1],entry[2]
  if d>closest+350 then continue end
  local k=p.category
  if personality[c.personality]==k then d-=150 end
  if tastes[c.favorite]==k then d-=75 end
  if k=="home" then
   if c.personality=="reserved" or c.personality=="relaxed" then d-=185 end
   if hour>=17 then d-=85 end
  elseif hour then
   if k=="bar" and (hour>=17 or hour<2) then d-=90 end
   if k=="store" and hour>=9 and hour<17 then d-=65 end
   if k=="restaurant" and ((hour>=11 and hour<14) or (hour>=18 and hour<21)) then d-=85 end
  end
  if p.place==options.last then d+=1000 end
  if d<best then result=p;best=d end
 end
 if result then return result end
 return nil,"No suitable meeting place available."
end
return Venue
end)()

-- Named destinations are chosen once, when the reply actually arrives.
-- Do not use the avatar's interior position as an entrance to an unknown home.
function R.jason(key)
 return type(key)=="string" and key:upper()=="0XFBF1DAE41545B75D"
end
local function validXYZ(p)
 return type(p)=="table" and finite(p.x) and finite(p.y) and finite(p.z)
end
-- Capture a label once at the start. Only the caller samples the player.
-- Never store coordinates or use a generic house landmark as a safehouse.
function R.memoryPlace(s,key,me,pos)
 local fallback="that quiet spot"
 if not me or type(pos)~="function" then return fallback end
 local ok,p=pcall(point,me,pos,"memory")
 if not ok or not p or (p.x==0 and p.y==0 and p.z==0) then return fallback end
 local h=type(s)=="table" and s.meetHome
 if R.jason(key) and validXYZ(h) and (h.x~=0 or h.y~=0 or h.z~=0)
  and math.abs(h.z-p.z)<=4.5 and (h.x-p.x)^2+(h.y-p.y)^2<=18^2 then
  return "your place"
 end
 -- The larger landmark areas have no elevation data. Use their names only
 -- when no nearby business on this level can be identified.
 local name=Venue.memoryName(p) or p.place
 if type(name)=="string" and #name<=64 and name:find("%S") and not name:find("%c") then return name end
 return fallback
end
function R.home(s,key,me,op,safe,pos)
 if not R.jason(key) then return false,"Switch to Jason to change the safehouse." end
 if op=="clear" then s.meetHome=nil;return true,"Safehouse entrance removed." end
 if op~="set" then return false,"Unknown location request." end
 local x,y,z=pos(me)
 if not finite(x) or not finite(y) or not finite(z) or (x==0 and y==0 and z==0)
    or safe("PED::IS_PED_ON_FOOT","h->b",me)~=true or safe("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",me)~=0
    or safe("PED::IS_PED_DEAD_OR_DYING","h,b->b",me,true)~=false
    or safe("PED::IS_PED_SWIMMING","h->b",me)~=false
    or safe("PED::IS_PED_FALLING","h->b",me)~=false then
  return false,"Stand outside the entrance on foot first."
 end
 local b=buffer.create(16)
 if safe("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",x,y,z,true,b,0)~=true then
  return false,"No walking path here. Try the sidewalk."
 end
 local sx,sy,sz=buffer.readf32(b,0),buffer.readf32(b,4),buffer.readf32(b,8)
 if not finite(sx) or not finite(sy) or not finite(sz) or (x-sx)^2+(y-sy)^2>6^2 or math.abs(sz-z)>1.5
   or safe("PATH::IS_POINT_ON_ROAD","v3->b",sx,sy,sz)~=false
   or safe("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",sx,sy,sz+.85)~=0 then
  return false,"Use a clear sidewalk outside the entrance."
 end
 s.meetHome={x=sx,y=sy,z=sz}
 return true,"Jason's safehouse entrance saved."
end
function R.destination(c,key,s,minute,me,pos,safe)
 local p=point(me,pos,"meet")
 if not p then return {} end
 local home=if R.jason(key) and validXYZ(s.meetHome) then s.meetHome else nil
 local picked=Venue.pick(c,p,nil,{home=home,minute=minute,last=c.lastVenue})
 if validXYZ(picked) and type(picked.place)=="string" and #picked.place>0 and #picked.place<=64 then
  picked.mode="meet"
  local meters=math.sqrt((picked.x-p.x)^2+(picked.y-p.y)^2)
  picked.lead=math.clamp(math.ceil(meters/200)*5,10,60)
  return picked
 end
 -- No mapped venue in range: prefer a walkable public place by the player.
 local b=buffer.create(16)
 if safe("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",p.x,p.y,p.z,true,b,0)==true then
  local x,y,z=buffer.readf32(b,0),buffer.readf32(b,4),buffer.readf32(b,8)
  if finite(x) and finite(y) and finite(z) and (x-p.x)^2+(y-p.y)^2<=45^2 and math.abs(z-p.z)<=10
    and safe("PATH::IS_POINT_ON_ROAD","v3->b",x,y,z)==false
    and safe("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",x,y,z+.85)==0 then
   return {x=x,y=y,z=z,mode="meet",place=p.place or "the sidewalk by you"}
  end
 end
 return p
end
-- On restart the notification is durable, sight of a specific ped is not.
function R.resume(players)
 local changed=false
 for _,w in pairs(players) do
  for _,id in ipairs(w.contacts or {}) do
   local c=w.profiles[id]
   local m=c and c.meeting
   if type(m)=="table" and m.arrived and c.plan and c.plan==m.kind then
    m.notified=true;m.arrived=nil;changed=true
   end
  end
 end
 return changed
end
function R.repairable(c,minute)
 if not c or not c.matched or c.archived or (c.plan~="hangout" and c.plan~="drive") or type(minute)~="number" then return false end
 local m=c.meeting
 if not m then return true end
 if type(m)~="table" or m.kind~=c.plan or validXYZ(m) or m.arrived then return false end
 return type(m.at)=="number" and m.at>=0 and m.at%1==0 and minute<m.at+90
end
function R.repin(c,key,s,minute,me,pos,safe,kind,token)
 if not R.repairable(c,minute) or c.plan~=kind or (if c.meeting then c.meeting.at else 0)~=token then
  return nil,"Plans changed. Check the latest details."
 end
 local p=R.destination(c,key,s,minute,me,pos,safe)
 if not validXYZ(p) then return nil,"Can't find a meeting point right now." end
 local m=c.meeting or {kind=kind,at=math.ceil((minute+(p.lead or 10))/5)*5}
 m.x,m.y,m.z=p.x,p.y,p.z;m.mode="meet";m.place=p.place or "the meeting pin";m.category=p.category
 if c.dateAccepted and kind=="hangout" then m.date=true end
 c.meeting=m
 if m.category then c.lastVenue=m.place end
 return m
end

function R.point(me,actor,pos)
 if actor then
  local p=point(actor,pos,"pickup")
  if p then return p end
 end
 return point(me,pos,"meet") or {}
end
function R.distance(c,me,pos)
 local m=c and c.meeting
 if not m or not finite(m.x) or not finite(m.y) or not finite(m.z) then return nil end
 local x,y,z=pos(me)
 if not finite(x) or not finite(y) or not finite(z) then return nil end
 return math.sqrt((m.x-x)^2+(m.y-y)^2+(m.z-z)^2)
end
local function atSite(c,view,d)
 if not c.meeting then return true end
 if not view or not view.open then return false end
 return not view.hasPoint or (d or math.huge)<=18
end
function R.atSite(c,view,me,pos)
 return atSite(c,view,view and view.open and view.hasPoint and R.distance(c,me,pos))
end
function R.route(c,view,call)
 if not c or not c.matched or not view or view.expired or not view.hasPoint then return "No meeting pin available." end
 local p=c.meeting
 local ok,result=pcall(call,"HUD::_SET_NEW_WAYPOINT_AT_COORD","f32,f32,f32,i32->",p.x,p.y,p.z,0)
 if ok and result~=false then return "Waypoint set for "..view.time.."." end
 return "The waypoint was unavailable."
end
function R.details(result,c,me,pos,view,near)
 result.meeting=view
 -- Round for display only. The join boundary always uses the original distance.
 local d=view and view.hasPoint and R.distance(c,me,pos)
 if d then result.meetingDistance=math.floor(d+.5);result.atMeetingPin=d<=18 end
 local here=atSite(c,view,d)
 result.canJoin=near and here
 return here
end
return R

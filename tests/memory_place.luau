-- Bind R to the game module with the real connection_places list.
do
 local key="0xFBF1DAE41545B75D"
 local me={}
 local fallback="that quiet spot"
 local home={x=100,y=101,z=20}
 local state={meetHome=home,lastVenue="Jacob's Tavern"}
 local function at(x,y,z,expected,s,player)
  local count=0
  local function sample(h)
   assert(h==me)
   count+=1
   return x,y,z
  end
  local result={R.memoryPlace(s or state,player or key,me,sample)}
  assert(count==1 and #result==1 and result[1]==expected and #result[1]<=64,
   "Unexpected encounter location "..tostring(result[1]))
 end
 at(100,101,20,"your place")
 at(118,101,24.5,"your place")
 at(118.1,101,20,fallback)
 at(100,101,24.6,fallback)
 at(100,101,20,fallback,state,"other")
 at(100,101,20,fallback,{meetHome={x=100,y=101}})
 at(1,1,0,fallback,{meetHome={x=0,y=0,z=0}})
 at(0,0,0,fallback,{meetHome={x=1,y=1,z=1}})
 -- A nearby saved entrance takes precedence for Jason only.
 local near={meetHome={x=466,y=219,z=3}}
 at(466.3,219.5,3.1,"your place",near)
 at(466.3,219.5,3.1,"The Savannah",near,"other")
 at(466.3,219.5,3.1,"The Savannah")
 at(466.3,219.5,7,fallback)
 at(481,219.5,3.1,fallback)
 -- Two tents and two shops sit inside one search radius. Choose the
 -- nearest by position, even if an earlier category also matches.
 at(-3769.7,4909.1,18.6,"Thrillbilly BBQ Tent")
 at(-3776.5,4914.1,19,"Thrillbilly Drinks Tent")
 at(-6325.8,3304.9,5.4,"Dale's Shopwell")
 at(-6324.9,3294.2,5.4,"Asian Fusion")
 at(-4043.7,-3123.8,5,"Paradise RV Park")
 at(-3715,7040,18,"Kalaga-Hütten")
 at(9000,9000,2,fallback)
 at(0/0,101,20,fallback)
 at(100,math.huge,20,fallback)
 at(100,101,nil,fallback)
 assert(R.memoryPlace(nil,nil,nil,nil)==fallback)
 assert(R.memoryPlace(state,key,me,function()error("invalidated")end)==fallback)
 assert(state.meetHome==home and home.x==100 and home.y==101 and home.z==20
  and state.lastVenue=="Jacob's Tavern")
 print("PASS memory locations, elevation, nearest venue, landmark, safehouse and unavailable positions")
end

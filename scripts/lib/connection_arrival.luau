-- Scheduled ambient contacts only. The director's ordinary spawn_async scans the
-- surrounding crowd. Use only a request-scoped VISE result, then track for release.
local Arrival={}
if vise and vise.log then pcall(vise.log,"[Connection] meetup patch 2.9.6-p1 ready") end
local ok,Director=pcall(require,"npc_director")
local ZERO=string.rep("\0",16)
-- Non-conflicting civilian leisure/general population entries in the local ROME VI
-- ped catalog (voice-reference/ped-ids.json). Unsupported models stay in-person only.
local models={}
for hash in string.gmatch([[
00541A3823676E19 0323EA959DAF6D5C 041159A5E65ED72E 09F52475B7518AE5 0CEB8A08CC4A588D
0E4114F83AB8AB04 0FEEE7C7C8773CBA 1004A37EAECC10A3 11CE72690BB236BC 13BB5F7616899F6D
171BBB1E365E64B6 184CA4D03E5B4CEC 1855814DDC316D73 18D8BBD5CD2EBEB3 18D9C65D3A007740
1B71C0464B576133 1DAA0FB76A94FC2C 1F93A5F275DCAD4F 201823EAD37CAABA 2150BE95D2792715
21B70666A2511C22 26FC822C3A026846 27BC7450A8632E33 28E6911AA3EBBD5F 2B0598EE711CD280
2BCA866CE8670F3E 2C78F1C4056EE13E 3433B26537A1CD30 34AC974D6DDD663E 3586DA97ECCB1157
359C45C3DC9C9E9C 37FC1F5F3B522E62 390CD50055AC909D 40022E97995816F1 4059BDCFE769DB69
4150F805EB010711 42B4931CBE72B2E3 435EA93D343CEADF 4554DD7544D4916D 465ED9703A1AE839
47D9A5DFD9A84B30 483635CCC1296F3E 4ACFECFA3CF153A2 4C079BC4A2674BAF 4E3AFE31326EF34F
4E46D678EEEE7C6B 4F33141A79CA42D0 501AD647ECB69ED3 506F93720E2547A7 508FB07AF4A65DF1
50A55E5898CE0814 5398651FC7A6673A 54F0EEC696D2072B 571CB5EC54825BA3 57703B892E19BFB7
57E4F75D5A2B348A 58130CFE9073CD8A 58F87C69C353258B 5937DFEB3631FAB4 5A0497EC33AB8534
5A95686321A9CFF1 5BC796E8B41141BF 5CAAD4E2E9561012 5EB0C3D67A516C3F 638A89A1F420648D
645A3B4D3E92A13A 65A0119E29FDFD3D 66EC502F0BDDFF4B 6711F5ABD530E273 6C7F0ABD02029174
6F4A92E77592F563 70831D2253DB2CA9 713815A915DB4A0A 71458D0B04B43BE6 71AC77A32783D779
727E1C14C82878A3 72EAD4A78A790245 72EDCE019BF2582F 7570878593529A5E 769A205C4C5BB6D8
7834B50D7FF3A5D5 7A6604249727B63F 7B8A22FFC29A1CE8 7CA631FEDD1F9B70 7DD2769E0DD4BB28
80D3186FC1F96441 81E6E48724090CAA 827FF68130417CB7 838AC83CAF02AAB8 83FF5A8681AE02E4
84A9F662ACAE3344 85F69C3C3D65AC85 8663B8E201A1154E 86F6FD1D6950BF3D 872A674D5464C840
88CAB7C4D35409AE 88D6FA86FC219BDF 89E2DCBE8C0DADB4 8B01C97D337A33A0 8C57769D1D726E6B
8CFEEB080B4BD49E 8F1DD017599745F8 905BF737B7E5595C 917DED854616C69E 91D8F38C82134E06
91E16AFB10DB2C21 94AF382998D663C9 96826311FB061B98 97B7F23250C42101 9824348C99DA94E6
993BEC8441505093 99EA21C3B0BE2844 9A3A5AAAEE35D3E4 9DB220E22D48BF05 9EFD162BA8F1B7BD
A2BA3CCB97F41210 A408011B02B9EB48 A47DE0E40EE068B9 A4A95D087FC214C7 A5899E852304550D
A6FFE863FF226DFF A8C8F280C3E37979 AA79F347A9714369 AB10E1B5A2C138C2 AB8DF6C27B09EB9B
AC4BAF73C30F4990 AC9A0A25B567AAB7 ACBC61BD43E88850 AD10AAE9DA5F8EBE B1468C275B3AA945
B18C7DFA250214B5 B50ECC15B661FDE5 B5B217768F8F56F3 B6171446A59A68CF BA0D6ADB776DB4E3
BBF66301592A7E7B BC385C3D47EC9E43 BF0D36F6D7DFAC0E BF16595F51750238 C0052BC7EC88C1B7
C6ED32E34FA2199E CB89FE8D3EFFF135 CD310BA7B5C219B3 CDE2077F65E4A194 D4CB29AF7A2C9401
D80E285D1861B2DA D8AB84D6E479A62A D9A837F1D496EC8B DD02DB0F61E4BB6F E04153C9461BA415
E1CDD04DE0213000 E4E40736E366D491 E5D48559DA4B2D16 E81F045CEE8719B0 E913EF7DC1E531BA
E91FB772340E3BF0 EB88A59C0549B401 EF9BB1AE64C02BEA F219DFE10CD04895 F40449ACF1E3BEE4
F42F8E7F9018E224 F4791E219BEC7B3F F591D57CA7291F83 F5C24662824E1265 F65CF1AC7DC16C98
F6D07DE836D2458B F6E82ABD22D81EF5 F7B3837E7A3C51AE F8BC61E07CA8A431 F99E6B8A815B692F
FB806F134509460B FBC6586561543E14 FD8BE3600D59CC8B
]],"%x+") do models["0x"..hash]=true end

local function handle(h) return type(h)=="string" and #h==16 and h~=ZERO end
local function num(x) return type(x)=="number" and math.abs(x)<1000000 end
local function numberId(n) return type(n)=="number" and n>0 and n<4294967295 and n%1==0 end
local function call(name,sig,...)
 if not vise or not vise.native then return nil end
 local good,x,y,z=pcall(vise.native.call,name,sig,...)
 if good then return x,y,z end
 return nil
end
local function yes(fn,...)
 local good,v=pcall(fn,...)
 return good and v==true
end
local function host()
 if not ok or type(Director)~="table" or type(Director.Director)~="table"
  or not vise or not vise.native or not yes(vise.native.available) then return false end
 for _,n in ipairs({"VISE::_CREATE_PED_TRACKED","VISE::_CREATE_RESULT","VISE::_CREATE_RELEASE"}) do
  local found,id=pcall(vise.native.resolve,n)
  if not found or not id then return false end
 end
 return true
end
local function generic(c)
 return type(c)=="table" and (c.source=="app" or c.source=="street") and c.nameSource==nil
    and c.person==nil and not c.story and not c.mission and not c.missionEntity and not c.persistent
    and (c.memory==nil or (type(c.memory)=="table" and c.memory.key==nil and c.memory.player==nil))
    and models[c.model]==true and type(c.outfit)=="string" and #c.outfit<=10
    and c.outfit:match("^[1-9]%d*$")~=nil and numberId(tonumber(c.outfit))
end
-- Freeze the old generator's vocabulary. This only admits a new tracked avatar
-- for an agreed meeting. A name, model or outfit never identifies a nearby ped.
local oldNames={"Alex","Riley","Cameron","Jordan","Taylor","Morgan","Casey","Jamie",
 "Avery","Parker","Quinn","Reese","Drew","Skyler"}
function Arrival.canArrive(c)
 if not generic(c) or c.matched~=true then return false end
 if c.arrivalEligible~=nil then return c.arrivalEligible==true end
 if c.attempted~=true or type(c.name)~="string" or type(c.id)~="string"
   or not c.id:match("^contact%-[1-9]%d*$") then return false end
 local first=c.name:match("^([A-Za-z]+) [A-Z]%.$")
 return first~=nil and table.find(oldNames,first)~=nil
end
local function unowned(h,model)
 if not (handle(h)) then return false,"handle" end
 if not (call("ENTITY::DOES_ENTITY_EXIST","h->b",h)==true) then return false,"streaming" end
 if not (call("ENTITY::GET_ENTITY_MODEL","h->u64",h)==model) then return false,"model" end
 if not (call("PED::IS_PED_HUMAN","h->b",h)==true) then return false,"human" end
 if not (call("PED::IS_PED_A_PLAYER","h->b",h)==false) then return false,"player" end
 if not (call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)==false) then return false,"mission" end
 if not (call("PED::_HAS_BUDDY_GROUP","h->b",h)==false) then return false,"buddy" end
 if not (call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX","h->h",h)==ZERO) then return false,"persistent" end
 local partner=call("PLAYER::_GET_PARTNER_PED","->h")
 if type(partner)~="string" or #partner~=16 or partner==h then return false,"story partner" end
 return true
end
local function sameLook(c,h)
 return call("PED::_GET_EQUIPPED_OUTFIT_FOR_PED","h->u32",h)==tonumber(c.outfit)
end
-- Called only while bound to the original actor. Never infer provenance from a save.
function Arrival.eligible(c,h)
 if not generic(c) or not unowned(h,c.model) or not sameLook(c,h) then return false end
 local pop=call("ENTITY::GET_ENTITY_POPULATION_TYPE","h->i32",h)
 return num(pop) and pop>=1 and pop<=5 and pop%1==0
end
function Arrival.new()
 return {wait=0,seen=setmetatable({},{__mode="k"})}
end
function Arrival.reserved(a,h)
 return a and a.job and (a.job.h==h or a.job.candidate==h) or false
end
local function releaseRequests(j)
 if j.req then call("VISE::_CREATE_RELEASE","u32->",j.req);j.req=nil end
 if j.dress then call("MISC::_RELEASE_OUTFIT_REQUEST","h->",j.dress);j.dress=nil end
end
-- Ask Agii's Euphoria to skip just this tracked actor. The owner/id expires
-- independently even if the game or event service stops before cancellation.
local function agiiEmit(p)
 local e=vise and vise.events
 if e and type(e.emit)=="function" then
  local ok,sent=pcall(e.emit,"agiis_euphoria.compat.v1",p)
  -- Delivery count is diagnostic only. Never grant exclusive control on an event.
  return ok and sent~=false
 end
 return false
end
local function agiiRelease(j)
 local lease=j and j.agii
 if not lease then return end
 j.agii=nil
 if lease.sent then
  agiiEmit({owner="Connection",id=lease.id,kind="release"})
 end
end
-- A meeting proxy is a fresh local portrayal. Never claim a PE civilian,
-- transplant an identity, or use an existing world pedestrian as its source.
local civilianRoles={}
for key in ("00541A3823676E19 005EECF9D1881384 02B0B23DA28F4F6B 0323EA959DAF6D5C 033F17DF59F39F96 03A4CC467E25A67B 041159A5E65ED72E 042B52BF761BDE7F 053929FAB9425EB9 05FE32FB3876D61D 063E0E008CDC82EE 083CF77D618D74F4 09AE5D2AFA7EF221 09BA59DF13C72376 09F52475B7518AE5 0A920DF5068CE13E 0ABF9989288B26DF 0B2A5CF2B5C3D28E 0BA6FE494DC3D7F6 0C336006DF2628F4 0C4BD02F8EC006F2 0C612B03BF8BDE40 0CEB8A08CC4A588D 0D4889A68A1D79FB 0D68D46CA7D2123C 0E4114F83AB8AB04 0EB3DC935D8F5D51 0EDDAC5BDE4EDD1E 0EE8568717E7E3A5 0FEEE7C7C8773CBA 0FFFDD3E009C810B 1004A37EAECC10A3 10300286A890FA8A 1048F469DBFDC103 11CB183567318E60 11CE72690BB236BC 121F5C184679ADE1 1251BB8027E693A0 12DCF71CCF066620 136CD622E0354348 13BB5F7616899F6D 13CCF5FA3EF5168C 14025792E77E3CF0 1535286548F31F9B 157C70FC0C086DBD 171BBB1E365E64B6 184CA4D03E5B4CEC 1855814DDC316D73 18D8649A7495B197 18D8BBD5CD2EBEB3 18D9C65D3A007740 1A3F9B3A2C2F3A52 1A9CD06F70F4C96F 1B54C97181C1BDD8 1B71C0464B576133 1C257BBFD9239960 1D63DA0DCFA98A51 1DAA0FB76A94FC2C 1E9CBBACCB64351F 1EC70C8625D4561B 1F2F552E88990536 1F93A5F275DCAD4F 201823EAD37CAABA 2150BE95D2792715 21B70666A2511C22 2297EEBB05B27D98 229B0612A2692328 22EAC394B6342FA6 241522BF3D5AF566 2511F824A75AF21E 253F301DEA35B4AC 268D3D24EDE9306E 26C09D3DBE732A9C 26FC822C3A026846 27BC7450A8632E33 27EE3EDAA23ECD4D 28E6911AA3EBBD5F 28FC1DEF4A2111AD 2A183FEB65E84A8C 2A46C0F1601B77E7 2AE01AB3BD591774 2B0598EE711CD280 2BCA866CE8670F3E 2BFD80936B3ED544 2C5973B6E4BB3BC7 2C78F1C4056EE13E 2D0764B63AE0CB7E 2EBA96A1A9CA9C32 2EDCE3B2640C2E2D 2F494440329FBCE4 301AE4367F491EE3 307FDBB5E2D7B09B 31872DA4CDCD6C0C 318FBB8FDCF6FAD3 3276F5C8FE1C1571 32EDCFD0174003E8 32F1634AE46FB05C 33289F18DE16A6CA 33306C8F7A86F8F4 3425175EA74EFAE5 3433B26537A1CD30 344946032DCC4E1F 34AC974D6DDD663E 34F5B06DCD0200DC 3586DA97ECCB1157 359C45C3DC9C9E9C 367C9DDC7CF05BF8 3750017F716982A9 37913E3B16DD87AF 37D9CA1E29B9EA0A 37E46824DE0001A9 37FC1F5F3B522E62 385281377A844A28 390CD50055AC909D 3AADD74D44FC12C0 3B629271B16A085E 3BB7CAE8B80323BC 3C706CFC47F8C451 3CBFCE2AD8D44D7A 3CC27AD79A486C74 3D4B2FC9141785F8 3D8116729B9EC11D 3DA9A030E6330EDB 3DEF2922A3D1AF6B 3E2B31C15C7BD04D 3E75EEB143493024 3E8CA6D9AD8195CB 3FAEFA8BBDF70FF1 40022E97995816F1 404B3317DA36DB87 4059BDCFE769DB69 4150F805EB010711 41888B07BD8B3031 41D248D4AC22CCBA 41E316B4BA5C867B 42982BAE400EB1F3 42B4931CBE72B2E3 42F8BE656D5B90EA 4335FD49DDA5620F 435EA93D343CEADF 44D092D60FE987B5 450CFB5DF954EF93 4554DD7544D4916D 45670CEA19FC6EFF 462CA4008CE9CB29 465ED9703A1AE839 46F6AEB31BF1C3B7 47B9C46A2EA16FAD 47D9A5DFD9A84B30 483635CCC1296F3E 4ACFECFA3CF153A2 4AD5BCB51F5CB232 4BBF1503F06488FC 4C079BC4A2674BAF 4D91CF52503075E0 4E3AFE31326EF34F 4E46D678EEEE7C6B 4E5718C6C3FD5F0A 4E947D8F37C72613 4F33141A79CA42D0 4F6661C9824083B6 501AD647ECB69ED3 506F93720E2547A7 508FB07AF4A65DF1 50A55E5898CE0814 51670CEC4D9F01BE 51CFBDC89C6EE592 51EBB88A92DCC30F 522BD429401B50A5 535377DE8A249DB3 5398651FC7A6673A 546CBE12770F487B 54F0EEC696D2072B 567A4C8DC191462D 571CB5EC54825BA3 57703B892E19BFB7 57E4F75D5A2B348A 5811C7659F82FBAB 58130CFE9073CD8A 58F87C69C353258B 5937DFEB3631FAB4 5A0497EC33AB8534 5A95686321A9CFF1 5ACA211F33D16BFC 5B74B48A9E1ADC1A 5BB467FE36740E23 5BC5334BE8395BD4 5BC796E8B41141BF 5CAAD4E2E9561012 5D08E91919EAB9F2 5DC67E7F9021223B 5E5E9B0D7F28EAC6 5E71AA00C46D8770 5EB0C3D67A516C3F 5EF62E4B7D333744 5FD43364630B2B40 62C86979AE80E1BA 630E88BC4361AEE4 638A89A1F420648D 63919A1B79AC5094 63A2CEF9521D27BA 645A3B4D3E92A13A 64D4AF34F3195CB3 64F175AFDB0E25AD 652BA72A355CF8FF 65A0119E29FDFD3D 661A40406D56AD27 667AC671EED6C152 66EC502F0BDDFF4B 6711F5ABD530E273 685A7BC525C8B5A6 68C7E4E2F56CE1FC 6955E94595097D7C 69BE63292F881387 6A70D138131CB953 6A80C4AF98380786 6B4658BEB7B0C58E 6BAFD28370729341 6BF4635CB7E301F1 6C28AF9B8FFF9529 6C7F0ABD02029174 6DB272CD165157FA 6DE15B100C56BF74 6DE599868D741FCD 6DE7657E99FE7B11 6DF1310D743EF2AA 6E0FA7570CE41CF6 6EF4793C748A91FE 6F3265BA09A9FF12 6F4A92E77592F563 702D0B73C40FB133 7059B405E39238C3 70831D2253DB2CA9 7085FB0DE41CA88A 71076DFB34AE0BA6 710955AFAA454943 713815A915DB4A0A 71458D0B04B43BE6 71AC77A32783D779 727E1C14C82878A3 72E5748E3C59FCC6 72EAD4A78A790245 72EDCE019BF2582F 730BC1ACDBE180FD 734F1CA9F10EB25C 73B662166763B2B3 73F438FD2ABF94B5 7570878593529A5E 769A205C4C5BB6D8 7745FE6AA9B161A9 7834B50D7FF3A5D5 787F728A096F4223 78C11A9CED47D7E7 7A3ED3A074933635 7A6604249727B63F 7A9F50487FF0AF05 7B6474B7364132A1 7B8A22FFC29A1CE8 7C0F1FA24BC1B66A 7C560DE7DD8B77C6 7CA631FEDD1F9B70 7D88EFD1D9BAE4C3 7DD2769E0DD4BB28 7EB8DC9C85E14433 7FF7023D7D4526D2 8050969BEB47098F 80D3186FC1F96441 81E6E48724090CAA 81FD0F0481942361 827FF68130417CB7 83860F12266B03B3 838AC83CAF02AAB8 83A3FD67BAE4C21F 83FF5A8681AE02E4 843F168C33E0997E 84A9F662ACAE3344 84ABAC117236888E 85021880E875827C 85F69C3C3D65AC85 8663B8E201A1154E 86F6FD1D6950BF3D 8722B2CE665EBC7D 872A674D5464C840 87E77BD9C80374F1 8818463C6FCC6F56 8844F05E3A7164C4 885AFD55813398D7 88CAB7C4D35409AE 88D6FA86FC219BDF 89A3BC354DEDF6D7 89E2DCBE8C0DADB4 8B01C97D337A33A0 8B7E5342261BC610 8BC9CD70406E92B4 8BD726DC6B5E37DC 8C3E134C5C6799EE 8C517E980E770E62 8C57769D1D726E6B 8C6841A3A768B1A7 8CFEEB080B4BD49E 8D7F2218D2178BB4 8F1DD017599745F8 905BF737B7E5595C 90A55E1121323549 90DF87A8D94DE4BF 91334E6CFC9140CF 914AF8E9B6FECCE3 917DED854616C69E 91D8F38C82134E06 91E16AFB10DB2C21 939E9A80FE0701D5 9422FB1D88E2A39A 94AF382998D663C9 964E50D3F75B1144 96826311FB061B98 97B7F23250C42101 97E7DFC2839B9C16 9824348C99DA94E6 993BEC8441505093 99639DB7E96597F0 99EA21C3B0BE2844 9A134EF7EC23C73D 9A3A5AAAEE35D3E4 9D14D5F2920E1645 9DB220E22D48BF05 9E64B8BEF9416991 9EFD162BA8F1B7BD A0BCABA2EC5AA9CD A143D8FB75A69473 A2257C8107F48400 A254064956BBA3AB A2BA3CCB97F41210 A2E1AAE3FA783892 A2EFDCFD54060A34 A3548FCF514AF533 A408011B02B9EB48 A47DE0E40EE068B9 A4A95D087FC214C7 A5899E852304550D A5EFAA07BC89F857 A6FFE863FF226DFF A70452C925BAA5D9 A734059CD72503F9 A7B3C88937C4FF93 A7B8976C35D998B8 A8822AE97CDF6E88 A88970ABD6230A33 A8C8F280C3E37979 A93C2854E630F77B A99F4B3784DEBDE5 A9CD27A78698DC42 AA79F347A9714369 AAB687C6C46CBB55 AAC258CB8A287ADF AAD43D8DF26B46E4 AB10E1B5A2C138C2 AB178E8E45CC99CA AB56D0EF8532666B AB8DF6C27B09EB9B AC3482C95BD9C551 AC4BAF73C30F4990 AC97ADEDD3E53F90 AC9A0A25B567AAB7 ACBC61BD43E88850 AD10AAE9DA5F8EBE B058CBC7A383AB3D B0C91B609AD453A2 B12CAA4501208AF0 B1468C275B3AA945 B18C7DFA250214B5 B197486AB760EB5D B25C46F675327090 B26401E5D74A3EAF B2E0D4CE7C575834 B46A7A512AEC747B B50ECC15B661FDE5 B51FDE13738C9B82 B54CFC21ABEA6939 B5B217768F8F56F3 B608BB4091FED0AE B6171446A59A68CF B775D107FA76801F B7994351C2B24C88 B8765C7261FD163C B90BBE4B62D85B92 B91AE03110098C9E B99F2F424E89496B BA0D6ADB776DB4E3 BBF66301592A7E7B BC297A62B8001BAC BC385C3D47EC9E43 BD08A3FB1A6619E2 BD1DF3B1DC9F99DF BDA922EA28C10A17 BE1A87B5EF38F084 BE57B6A7B8E40B8C BE87B459DB325423 BF04FBBF79EBCA44 BF0D36F6D7DFAC0E BF16595F51750238 BF7AE364541B5534 C0052BC7EC88C1B7 C0234446BB032630 C344FDF0550B8B3F C36725CDEF16DC51 C4C9A0A2D621AD8F C4FD3A3FE2340528 C5774F460C397141 C6ED32E34FA2199E C6F4138A27DB49C0 C798011F1E71C908 C7B77BD15CC17384 C86C061F5C639A0E C8A72FCB66182B48 C92F3BF3E3366B87 CB47B2D85B65C0B5 CB497456903293DE CB89FE8D3EFFF135 CC485E52964117DD CD310BA7B5C219B3 CD5B239E95B81ACA CDDD32EE706D9886 CDE2077F65E4A194 CEE5DA994D271F5E CF4C4762DD48829D CFEB96B30B150631 D02DDECB51E0265D D13B84FEA300D58A D18310E50A2F4D74 D224E0DA84676162 D226CB5808926DA9 D29FC74C66D40506 D39C1D240797ACB9 D4CB29AF7A2C9401 D5B7E2A0AB5597FC D610B36A27C02818 D7BAD4E7696DAD03 D7BEF0BF9AEDC957 D80E285D1861B2DA D8AB84D6E479A62A D8FDA990E6DBF97A D9A837F1D496EC8B D9DB513DDD8D9FAB D9EC690EFA21F902 DA16233995D60885 DA1D25C1A272FAFA DA38B803052ADE88 DA82F898AF0D7473 DBEAF8E2CEF17144 DC7B96063B7DE949 DCF993D2B91EE19D DD02DB0F61E4BB6F DD40EF96D60BEDA7 DE1D6597D063F900 DFDE93EEE8CD92BF E020EF3A1A48776F E04153C9461BA415 E13881F55E3F51BC E1CDD04DE0213000 E2BD8703AE591682 E3430BDA152789C3 E3A0F6A3A5986648 E40EF6E5BC0E873A E431F192B66BE61B E4E40736E366D491 E5C46BAB542BB8BD E5D48559DA4B2D16 E5E145B818AED074 E6BDBD6D14D00076 E71F9664820D1C17 E734301596AEB655 E81F045CEE8719B0 E8F40118498AED8F E913EF7DC1E531BA E91FB772340E3BF0 EA66F824B4344F3C EA9D25B328B704A2 EB88A59C0549B401 ED75B3EE5342637F EF9BB1AE64C02BEA EFF0471ECD97C00E F019A3A9EAB9C7A6 F09EB89E2DC62AAC F17A9B5A610B5CB7 F1A4A15A3C5F920C F1B508C8730603AF F1F759215C74173A F219DFE10CD04895 F23145D9A1391B2F F2CA0EC097A58133 F3084B25783C39DD F383E91505DB5484 F39D3B1F29BBFC0D F3A25086EBB63A46 F3FE56B5CBC3E30F F404154F7CFDECAE F40449ACF1E3BEE4 F42F8E7F9018E224 F445696978A971D6 F469F100A0C99134 F4791E219BEC7B3F F4F1A9B893D39366 F591D57CA7291F83 F5C24662824E1265 F5CED99F3700900D F65CF1AC7DC16C98 F6D07DE836D2458B F6E82ABD22D81EF5 F727F88F268C2C81 F77E3D519688C722 F7B3837E7A3C51AE F8BC61E07CA8A431 F8DF3FCDB50FEDCF F99E6B8A815B692F FA1513528A6ABE0F FB806F134509460B FBC6586561543E14 FC717F8D60EFF427 FD64655B804D799A FD8BE3600D59CC8B FDD9ED0FBD176350 FE5EB14EDBCFAE0B"):gmatch("%x+") do civilianRoles["0x"..key]=true end
function Arrival.canProxy(c)
 return type(c)=="table" and c.matched==true and (c.source=="app" or c.source=="street")
  and (not c.person or (numberId(c.person) and civilianRoles[c.model]==true))
  and not c.story and not c.mission and not c.missionEntity and not c.persistent
  and type(c.model)=="string" and #c.model==18 and c.model:match("^0[xX]%x+$")~=nil and not c.model:match("^0[xX]0+$")
end
local function actual(h)
 local n=call("PED::_GET_EQUIPPED_OUTFIT_FOR_PED","h->u32",h)
 return if numberId(n) then string.format("%.0f",n) else nil
end
-- The tracked result is immutable. A matching outfit or model in the
-- population does not grant authority. Check mission ownership afresh.
local function proxyCheck(j,h)
 if not j or not j.proxy or h~=j.result or h==j.me or not handle(h) then return false,"handle" end
 if call("ENTITY::DOES_ENTITY_EXIST","h->b",h)~=true then return false,"entity not streamed" end
 if call("ENTITY::GET_ENTITY_MODEL","h->u64",h)~=j.model then return false,"model mismatch" end
 if call("PED::IS_PED_HUMAN","h->b",h)~=true or call("PED::IS_PED_A_PLAYER","h->b",h)~=false
  or call("PED::_IS_PED_A_COP","h->b",h)~=false or call("PED::_HAS_BUDDY_GROUP","h->b",h)~=false
  or call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX","h->h",h)~=ZERO then return false,"protected actor" end
 local partner=call("PLAYER::_GET_PARTNER_PED","->h")
 if type(partner)~="string" or #partner~=16 or h==partner then return false,"partner" end
 local mission=call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)
 if type(mission)~="boolean" then return false,"mission status unavailable" end
 if mission and call("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",h)~=true then
  return false,"script ownership not confirmed"
 end
 if j.owned~=nil and j.owned~=mission then return false,"ownership changed" end
 return true,nil,mission
end
function Arrival.owns(a,h)
 local j=a and (a.bound or a.job)
 return j~=nil and j.owned==true and j.h==h and proxyCheck(j,h)==true
end
local function dropProxy(a,j)
 local h=j.result
 if not h then return end
 if j.tracked and a.cast then pcall(a.cast.untrack,a.cast,h) end
 -- Never delete. Only surrender a mission handle that still belongs to
 -- this script and this request. An already ambient result is left alone.
 local ok,_,owned=proxyCheck(j,h)
 -- Even a result delivered after cancellation can linger in the street.
 -- Retire it here, not in the binding callback, which may never have run.
 if ok or j.actualOutfit then
  a.retired=a.retired or {}
  if #a.retired>=32 then table.remove(a.retired,1) end
  table.insert(a.retired,{h=h,model=j.model})
 end
 if not ok or not owned or j.released then return end
 j.released=true
 local sent,v=pcall(vise.native.call,"ENTITY::SET_PED_AS_NO_LONGER_NEEDED","buf->",buffer.fromstring(h))
 if (not sent or v==false) and vise.log then vise.log("[Connection] proxy release unavailable") end
end
local function agiiTick(j,dt)
 local lease=j.agii
 if not lease then return end
 -- keep() already checks the live handle and contact each tick.
 if j.h~=lease.h or j.c~=lease.c or j.me~=lease.me or j.h==j.me
   or j.c.model~=j.model or j.c.outfit~=j.outfit then agiiRelease(j);return end
 lease.wait-=if num(dt) then math.max(dt,0) else 0
 if lease.wait>0 then return end
 lease.wait=2
 local safe=if j.proxy then proxyCheck(j,j.h) and actual(j.h)==j.actualOutfit else unowned(j.h,j.model) and sameLook(j.c,j.h)
 if not safe
   or call("PED::IS_PED_DEAD_OR_DYING","h,b->b",j.h,true)~=false then
  agiiRelease(j);return
 end
 if agiiEmit({owner="Connection",id=lease.id,kind="npc",seconds=5,handle=lease.hex}) then
  lease.sent=true
 end
end
local function agiiStart(j,d)
 local e=vise and vise.events
 if not e or type(e.emit)~="function" or not handle(j.h) or j.me~=d.me
   or not yes(d.keep,j.c,j.h) then return end
 local hex=string.gsub(j.h,".",function(b)return string.format("%02x",string.byte(b)) end)
 j.agii={h=j.h,c=j.c,me=j.me,id="meetup."..hex,hex=hex,wait=0}
 agiiTick(j,0)
end
local function finish(a)
 agiiRelease(a.bound)
 local j=a.job or a.bound
 a.job=nil;a.bound=nil
 if not j then return end
 if j.clearClaim then pcall(j.clearClaim) end
 if j.proxy then
  dropProxy(a,j)
  releaseRequests(j)
  return
 end
 releaseRequests(j)
 if j.h and a.cast then
  -- An actor adopted by a mission or another script must be left alone.
  if not j.handoff and unowned(j.h,j.model) then pcall(a.cast.release,a.cast,j.h)
  else pcall(a.cast.untrack,a.cast,j.h) end
 end
end
function Arrival.cancel(a)
 if not a then return end
 finish(a)
 a.wait=0
end
-- Never treat a memory key as authority to spawn. A resident requires the
-- current world's live PE roster/export, plus a separate identity claim.
function Arrival.residentCandidate(c)
 return c and c.matched==true and (c.source=="app" or c.source=="street")
  and not c.person and not c.story and not c.mission and not c.missionEntity and not c.persistent
  and (c.nameSource==nil or c.nameSource=="resident") and type(c.memory)=="table"
  and type(c.memory.key)=="string" and type(c.memory.player)=="string"
  and type(c.model)=="string" and #c.model==18 and c.model:match("^0x%x+$")~=nil
  and type(c.outfit)=="string" and #c.outfit<=10 and c.outfit:match("^[1-9]%d*$")~=nil
  and numberId(tonumber(c.outfit))
end
function Arrival.authorized(c,ref,h)
 if Arrival.canArrive(c) then return true end
 return Arrival.residentCandidate(c) and type(ref)=="table" and ref.h==h and
  type(ref.generation)=="number" and ref.generation>0
end
local function matchRequest(d,j)
 if Arrival.canArrive(d.c) then return not j or not j.generation end
 local ref=d.resident
 return Arrival.residentCandidate(d.c) and type(ref)=="table" and ref.generation~=nil
   and ((not j and ref.h==nil) or (j and ref.generation==j.generation and j.key==d.c.memory.key
     and (ref.h==nil or (j.h and ref.h==j.h))))
end
local function active(d,j)
 local c=d.c
 local m=c and c.meeting
 local p=d.point
 return d.blocked~=true and handle(d.me) and matchRequest(d,j)
   and type(m)=="table" and type(m.at)=="number" and m.at>=0 and m.at%1==0 and (c.plan=="drive" or c.plan=="hangout") and c.plan==m.kind
   and num(m.x) and num(m.y) and num(m.z) and type(p)=="table" and p.x==m.x and p.y==m.y and p.z==m.z
   and (not j or (j.c==c and j.me==d.me and j.m==m and j.model==c.model and j.outfit==c.outfit and j.at==m.at))
   and yes(d.canSpawn,c)
end
local function spot(me,p,round,near,final)
 local mx,my,mz=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",me,true)
 local rot=call("ENTITY::GET_ENTITY_HEADING","h->f32",me)
 if not num(mx) or not num(my) or not num(mz) or not num(rot)
   or (mx-p.x)^2+(my-p.y)^2+(mz-p.z)^2>20^2 then return nil end
 -- Aim 100 m from the agreed pin. Bound the path queries per scan, rotate
 -- each retry, and measure the snapped path point rather than the input.
 local room=nil
 if near then
  room=call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",me)
  if not num(room) or (room>0 and call("INTERIOR::IS_INTERIOR_READY","i32->b",room)~=true) then return nil end
 end
 local b=buffer.create(16)
 for i=0,2 do
  local a=rot+(round*3+i)*2.399963
  local span=if final then 4+((i+round)%3)*.1 elseif near then 7+((i+round)%3)*1.4 else 100
  local x,y=(if near then mx else p.x)+span*math.sin(a),(if near then my else p.y)-span*math.cos(a)
  if call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",x,y,if near then mz else p.z,true,b,0)~=true then continue end
  x,y=buffer.readf32(b,0),buffer.readf32(b,4)
  local z=buffer.readf32(b,8)
  if not num(x) or not num(y) or not num(z) or math.abs(z-p.z)>10 then continue end
  local dist=(x-mx)^2+(y-my)^2
  local radius=(x-p.x)^2+(y-p.y)^2
  if near then
   if math.abs(z-mz)>1.4 then continue end
   if final then
    if dist<3.2^2 or dist>4.45^2 then continue end
   elseif dist<5.5^2 or dist>11^2 then continue end
   if call("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",x,y,z+.85)~=room then continue end
   local xx,yy,zz=call("PATH::_FIND_CLOSEST_NAVMESH_POINT","v3,f32,i32->v3",x,y,z,1,0)
   if not num(xx) or not num(yy) or not num(zz) or (xx==0 and yy==0 and zz==0)
    or (xx-x)^2+(yy-y)^2>.65^2 or math.abs(zz-z)>.4 or math.abs(zz-mz)>1.4
    or call("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",xx,yy,zz+.85)~=room then continue end
   local actual=(xx-mx)^2+(yy-my)^2
   if final then
    if actual<3.2^2 or actual+(zz+.2-mz)^2>=4.75^2 then continue end
   elseif actual<5.5^2 or actual>11^2 then continue end
   x,y,z=xx,yy,zz
   radius=(x-p.x)^2+(y-p.y)^2
  elseif dist<75^2 or radius<95^2 or radius>105^2 then continue end
  if call("PATH::IS_POINT_ON_ROAD","v3->b",x,y,z)~=false then continue end
  local bx,by=buffer.create(4),buffer.create(4)
  if call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD","v3,buf,buf->b",x,y,z+1,bx,by)~=false then continue end
  if call("MISC::IS_POSITION_OCCUPIED","v3,f32,b,b,b,b,b,h,b->b",x,y,z+1,1.7,false,true,true,false,false,me,false)~=false then continue end
  local wet=call("WATER::GET_WATER_HEIGHT_NO_WAVES","v3,buf->b",x,y,z+.5,bx)
  if wet==false or (wet==true and buffer.readf32(bx,0)<z-.1) then return x,y,z+.2,math.atan2(x-p.x,p.y-y),math.sqrt(radius) end
 end
 return nil
end
-- Transient only. The table key is the actual scheduled meeting, not a
-- clock label that could be shared by a second contact or a new plan.
local function route(a,c,me)
 if not a.routes then a.routes=setmetatable({},{__mode="k"}) end
 local m=c.meeting
 local q=a.routes[m]
 if not q or q.me~=me or q.at~=m.at then
  q={me=me,at=m.at,scan=0,wait=0,missing=0,idle=0,nextWalk=0}
  a.routes[m]=q
 end
 return q
end
local function log(c,msg)
 if vise and vise.log then vise.log("[Connection] meetup "..c.id.." "..msg) end
end
local function status(q,c,stage,note)
 if q.stage~=stage then q.stage=stage;log(c,note or stage) end
end
function Arrival.defer(a,c,me,h,dt)
 local q=route(a,c,me)
 -- Preserve the elapsed stall only for this exact actor. Never act while blocked.
 if q.h==h then q.idle=math.min(q.idle+dt,12) end
 status(q,c,"busy","Waiting for contact availability")
end
function Arrival.stage(a,c)
 local q=a.routes and a.routes[c.meeting]
 return q and q.at==c.meeting.at and q.stage or nil
end
local function place(q,c)
 local x,y,z,heading,radius=spot(q.me,c.meeting,q.scan)
 q.scan+=1
 if not x then status(q,c,"looking","no safe point at 100 m, retrying");return nil end
 return x,y,z,heading,math.floor(radius+.5)
end
-- When a contact has streamed out, allow several normal rendezvous ticks
-- for them to reappear before asking VISE for a single tracked actor.
function Arrival.missing(a,c,me,dt,pin)
 local q=route(a,c,me)
 if pin then return true end
 if q.h then
  -- A handle changing while our own request is unresolved is never a
  -- reason to dispatch another one.
  q.h=nil;q.missing=0
 end
 q.missing+=math.clamp(dt,0,.6)
 if q.missing<6 then status(q,c,"waiting","waiting for original actor");return false end
 return true
end
local function calm(h,me)
 if not (call("PED::IS_PED_ON_FOOT","h->b",h)==true) then return false,"on foot" end
 if not (call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",h)==false) then return false,"boarding" end
 if not (call("PED::IS_PED_DEAD_OR_DYING","h,b->b",h,true)==false) then return false,"contact health" end
 if not (call("PED::IS_PED_DEAD_OR_DYING","h,b->b",me,true)==false) then return false,"player health" end
 if not (call("PED::IS_PED_IN_COMBAT","h,h->b",me,ZERO)==false) then return false,"player combat" end
 if not (call("PED::IS_PED_IN_COMBAT","h,h->b",h,ZERO)==false) then return false,"contact combat" end
 if not (call("PED::IS_PED_FLEEING","h->b",h)==false) then return false,"fleeing" end
 if not (call("PED::_IS_PED_INTIMIDATED","h->b",h)==false) then return false,"intimidated" end
 if not (call("PED::IS_PED_RESPONDING_TO_THREAT","h->b",h)==false) then return false,"threat" end
 if not (call("PED::IS_PED_RAGDOLL","h->b",h)==false) then return false,"ragdoll" end
 if not (call("PED::IS_PED_FALLING","h->b",h)==false) then return false,"falling" end
 if not (call("PED::IS_PED_SWIMMING","h->b",h)==false) then return false,"swimming" end
 if not (call("PED::GET_PED_GROUP_INDEX","h->h",h)==ZERO) then return false,"group" end
 return true
end
local function ready(a,c,me,h,ref)
 if not handle(me) or h==me then return false,"player" end
 if not Arrival.authorized(c,ref,h) then return false,if ref and ref.h~=h then "resident handle" else "identity" end
 if a.bound and a.bound.c==c and a.bound.generation and (not ref or a.bound.generation~=ref.generation) then return false,"resident generation" end
 local ok,why=unowned(h,c.model)
 if not ok then return false,why end
 if not sameLook(c,h) then return false,"outfit" end
 ok,why=calm(h,me)
 if not ok then return false,why end
 if a.bound and a.bound.c==c and a.bound.h==h then return true end
 local pop=call("ENTITY::GET_ENTITY_POPULATION_TYPE","h->i32",h)
 return num(pop) and pop>=1 and pop<=5,"population"
end
-- Native disposition is directional. Read the exact actor toward the
-- player. Unknown natives, neutral and merely unfriendly reactions do
-- not establish combat. Do not modify affiliation, tasks or PE memory.
function Arrival.danger(me,h,active)
 if not handle(me) or not handle(h) or me==h then return nil end
 if call("PED::IS_PED_IN_COMBAT","h,h->b",h,me)==true then return "attacking player" end
 if call("PED::IS_PED_IN_COMBAT","h,h->b",me,h)==true then return "player attacking contact" end
 if call("PED::GET_RELATIONSHIP_BETWEEN_PEDS","h,h->u32",h,me)==5 then return "hostile disposition" end
 -- During an outing, Hangout.tick already manages distress, separation
 -- and combat with third parties. Preserve its existing grace periods.
 if active then return nil end
 if call("PED::IS_PED_IN_COMBAT","h,h->b",h,ZERO)==true then return "contact combat" end
 if call("PED::IS_PED_IN_COMBAT","h,h->b",me,ZERO)==true then return "player combat" end
 if call("PED::IS_PED_RESPONDING_TO_THREAT","h->b",h)==true then return "threat" end
 if call("PED::_IS_PED_INTIMIDATED","h->b",h)==true then return "intimidated" end
 if call("PED::IS_PED_FLEEING","h->b",h)==true then return "fleeing" end
 return nil
end
function Arrival.confirm(a,c,me,h)
 local q=route(a,c,me)
 q.h=h;q.stage="arrived";q.blocker=nil;q.idle=0;q.wait=0;q.probe=nil;q.best=math.huge
end
function Arrival.hint(a,c)
 local q=a.routes and a.routes[c.meeting]
 local b=q and q.blocker
 if not b then return nil end
 if b=="identity" or b=="resident handle" or b=="resident generation" or b=="outfit" then return "Checking "..c.name.."'s identity. Stay near the pin." end
 if b=="fleeing" or b=="threat" or b=="intimidated" or b=="player combat" or b=="contact combat" then return "Give them space. Waiting for the area to calm down." end
 if b=="on foot" or b=="boarding" then return "Waiting for "..c.name.." to be on foot." end
 return nil
end
-- Venue pins are map references, not actor coordinates. Request collision
-- first, then require an actual safe pedestrian point on a compatible floor.
local function coords(h)
 local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
 if num(x) and num(y) and num(z) then return x,y,z end
end
local function hidden(x,y,z)
 return call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD","v3,buf,buf->b",x,y,z+1,buffer.create(4),buffer.create(4))==false
end
-- VISE can return the same point well inside a building for every sidewalk
-- sample. An exterior entrance can also overlap the building's volume.
local function outdoor(room)
 return room==0 or room==-1
end
local function roomMatches(x,y,z,room)
 local volume=call("INTERIOR::GET_INTERIOR_AT_COORDS","v3->i32",x,y,z+.85)
 if not outdoor(room) then return volume==room end
 if outdoor(volume) then return true end
 return num(volume) and volume>0
   and call("INTERIOR::IS_COLLISION_MARKED_OUTSIDE","v3->b",x,y,z+.85)==true
   and outdoor(call("INTERIOR::GET_INTERIOR_FROM_COLLISION","v3->i32",x,y,z+.85))
end
local function surface(x,y,z,g,n)
 if call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",x,y,z,g,n)~=true then return nil end
 local h,nz=buffer.readf32(g,0),buffer.readf32(n,8)
 if num(h) and num(nz) and nz>=.90 and nz<=1.01 then return h end
end
local function sidewalk(x,y,z,reference)
 -- The zero vector means no nearby mesh. Do not use it as a position.
 -- Require a real safe coordinate, supported by a level patch of ground.
 local g,n=buffer.create(4),buffer.create(32)
 local h=surface(x,y,z+1.5,g,n)
 if not h or math.abs(h-reference)>1.6 or math.abs(z-h)>1.45 then return nil end
 for i=0,3 do
  local side=surface(x+.65*math.cos(i*math.pi/2),y+.65*math.sin(i*math.pi/2),h+1.7,g,n)
  if not side or math.abs(side-h)>.33 then return nil end
 end
 return h
end
local function probe(p,me,mx,my,mz,room,localPoint,cx,cy,cz,x,y,strict,limit,slot)
 local safe=call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",x,y,cz,strict,slot,0)
 if safe~=true then return nil,if safe==false then "noPoint" else "pathUnavailable" end
 local u,v,w=buffer.readf32(slot,0),buffer.readf32(slot,4),buffer.readf32(slot,8)
 if not num(u) or not num(v) or not num(w) or math.abs(w-cz)>1.6 then return nil,"floor" end
 if (u-p.x)^2+(v-p.y)^2>(limit+.65)^2 or (u-cx)^2+(v-cy)^2>(if localPoint then 5.4^2 else (limit+.65)^2) then return nil,"farSnap" end
 local a,b,z=call("PATH::_FIND_CLOSEST_NAVMESH_POINT","v3,f32,i32->v3",u,v,w,1,0)
 local mode=if strict then "path" else "entrance"
 if (a==0 and b==0 and z==0) or (a==nil and b==nil and z==nil) then
  if not outdoor(room) or (u-x)^2+(v-y)^2>4^2 then return nil,"noMesh" end
  a,b,z=u,v,sidewalk(u,v,w,cz)
  if not z then return nil,"noFooting" end
  mode="sidewalk"
 elseif not num(a) or not num(b) or not num(z) or (a-u)^2+(b-v)^2>.65^2 or math.abs(z-w)>.4 or math.abs(z-cz)>1.6 then
  return nil,"meshMismatch"
 end
 local radius=(a-p.x)^2+(b-p.y)^2
 local away=(a-mx)^2+(b-my)^2
 if away<3.2^2 or radius>limit^2 or (localPoint and away+(z+.2-mz)^2>=4.75^2) then return nil,"range" end
 if not roomMatches(a,b,z,room) then return nil,"room" end
 if call("PATH::IS_POINT_ON_ROAD","v3->b",a,b,z)~=false then return nil,"road" end
 if call("MISC::IS_POSITION_OCCUPIED","v3,f32,b,b,b,b,b,h,b->b",a,b,z+1,1.7,false,true,true,false,false,me,false)~=false then return nil,"occupied" end
 if not hidden(a,b,z) then return nil,"visible" end
 local water=buffer.create(4)
 local wet=call("WATER::GET_WATER_HEIGHT_NO_WAVES","v3,buf->b",a,b,z+.5,water)
 if wet~=false and not (wet==true and buffer.readf32(water,0)<z-.1) then return nil,"water" end
 return a,b,z+.2,math.atan2(a-p.x,p.y-b),math.floor(math.sqrt(radius)+.5),mode
end
local function landing(q,c,localOnly)
 local p=c.meeting
 local mx,my,mz=coords(q.me)
 if not mx then return end
 call("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",p.x,p.y,p.z)
 local distance=(mx-p.x)^2+(my-p.y)^2+(mz-p.z)^2
 local nearby=distance<=18^2
 local aroundPlayer=nearby and (localOnly or q.scan%2==1)
 local base=q.scan*2.399963
 q.scan+=1
 local cx,cy,cz=p.x,p.y,p.z
 local room=0
 if aroundPlayer then
  cx,cy,cz=mx,my,mz
  room=call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",q.me)
  if not num(room) or room< -1 or (room>0 and call("INTERIOR::IS_INTERIOR_READY","i32->b",room)~=true) then
   if q.scan<=2 or q.scan%14==0 then log(c,"pin search / player room unavailable") end
   return
  end
 end
 local slot=buffer.create(32)
 local rejected={}
 -- Bound each scan. Try the ordinary path first, then alternate safe points.
 -- A clear entrance can be a little farther from an approximate shop pin.
 for i=0,4 do
  local wide=not aroundPlayer and q.scan>3 and i>=3
  local angle=base+1.256637*i
  local r=if aroundPlayer then 3.95 elseif wide then 9+((q.scan+i)%3)*2 else 2.6+((q.scan+i)%4)*1.1
  local limit=if aroundPlayer then 18 elseif wide then 14 else 7
  local x,y=cx+r*math.sin(angle),cy+r*math.cos(angle)
  local a,b,z,heading,radius,mode=probe(p,q.me,mx,my,mz,room,aroundPlayer,cx,cy,cz,x,y,i==0 or (i==3 and q.scan%2==0),limit,slot)
  if a then
   q.target={x=a,y=b,z=z}
   log(c,"pin verified / "..mode.." / "..radius.." m from pin / scan "..q.scan)
   return a,b,z,heading,radius
  end
  rejected[b]=(rejected[b] or 0)+1
 end
 if q.scan<=2 or q.scan==4 or q.scan%15==0 then
  local rows={}
  for reason,hits in pairs(rejected) do table.insert(rows,reason.."="..hits) end
  table.sort(rows)
  log(c,"pin search / "..(if aroundPlayer then "local" else "venue").." / "..math.ceil(math.sqrt(distance)).." m / scan "..q.scan.." / "..table.concat(rows,", "))
 end
end
local function permitted(a,c,me,h)
 local j=a.bound
 if not j or not j.proxy or j.h~=h or j.c~=c or j.m~=c.meeting or j.me~=me
  or j.model~=c.model or c.plan~=j.m.kind or j.at~=j.m.at or not Arrival.canProxy(c)
  or not proxyCheck(j,h) or j.actualOutfit~=actual(h) or Arrival.danger(me,h) or not calm(h,me) then return false end
 return true
end
local function move(q,c,h,localOnly)
 local ox,oy,oz=coords(h)
 if not ox or not hidden(ox,oy,oz) then status(q,c,"visible","waiting for contact to be out of view");return end
 local x,y,z=landing(q,c,localOnly)
 if not x or (x-ox)^2+(y-oy)^2+(z-oz)^2<2.5^2 then status(q,c,"looking","checking a clear approach");return end
 local ok,sent=pcall(vise.native.call,"ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",h,x,y,z,false,false,false,0)
 if ok and sent~=false then
  q.landings=(q.landings or 0)+1
  status(q,c,"relocating","proxy reposition requested, pending readback")
 end
end
function Arrival.waitAtPin(a,c,me,h,dt,ref)
 if not permitted(a,c,me,h) then return false end
 local q=route(a,c,me)
 local p=c.meeting
 local x,y,z=coords(h)
 if not x then return false end
 q.wait-=math.clamp(dt,0,.6)
 local target=q.target
 local near=((x-p.x)^2+(y-p.y)^2<=7.5^2 and math.abs(z-p.z)<=2)
  or (target~=nil and (x-target.x)^2+(y-target.y)^2<2^2 and math.abs(z-target.z)<=1.5 and (x-p.x)^2+(y-p.y)^2<=18^2)
 if q.wait>0 then return near end
 q.wait=3
 if not near then
  if (q.landings or 0)<2 then move(q,c,h,false) end
  return false
 end
 local ok,v=pcall(vise.native.call,"TASK::TASK_STAND_STILL","h,i32->",h,3700)
 if ok and v~=false then status(q,c,"at_pin","waiting at meeting point") end
 return true
end
-- Only a verified local portrayal may be redirected. A live original remains
-- under its existing owner's control even if it happens to be nearby.
function Arrival.guide(a,c,me,h,r,dt,ref,pin)
 if not permitted(a,c,me,h) or not num(r) then return true end
 local q=route(a,c,me)
 if q.h~=h then q.h=h;q.idle=0;q.best=r;q.wait=0 end
 if r<q.best-1 then q.idle=0;q.best=r else q.idle+=math.clamp(dt,0,.6) end
 q.wait-=math.clamp(dt,0,.6)
 if (r>25 or q.idle>=9) and q.wait<=0 and (q.landings or 0)<2 then
  q.wait=3;q.idle=0
  move(q,c,h,true)
  return true
 end
 return r>25
end
local function available(d,j,h)
 return h~=j.me and unowned(h,j.model) and (not d.free or yes(d.free,h))
   and call("PED::IS_PED_DEAD_OR_DYING","h,b->b",h,true)==false
end
-- VISE may report completion before native entity reads have settled.
-- Retry reads only on the exact returned handle. Never issue a second create.
local function problem(d,j,h)
 if not handle(h) then return "invalid result handle" end
 if h==j.me then return "player" end
 if d.free and not yes(d.free,h) then return "already bound" end
 if call("ENTITY::DOES_ENTITY_EXIST","h->b",h)~=true then return "not streamed" end
 if call("ENTITY::GET_ENTITY_MODEL","h->u64",h)~=j.model then return "model mismatch" end
 if call("PED::IS_PED_HUMAN","h->b",h)~=true then return "not human" end
 if call("PED::IS_PED_A_PLAYER","h->b",h)~=false then return "player status" end
 local mission=call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)
 if type(mission)~="boolean" then return "mission status unavailable" end
 if call("PED::_HAS_BUDDY_GROUP","h->b",h)~=false then return "buddy group" end
 if call("PERSCHAR::_GET_PERSCHAR_INDEX_FROM_PED_INDEX","h->h",h)~=ZERO then return "persistent character" end
 if call("PLAYER::_GET_PARTNER_PED","->h")==h then return "story partner" end
 if call("PED::IS_PED_DEAD_OR_DYING","h,b->b",h,true)~=false then return "health status" end
 if mission then return "mission flag true" end
 return "native reads not settled"
end
-- A release is allowed once, only for the exact result of this still-open
-- request. It cannot run on an existing resident or a nearby ambient actor.
-- Neither ownership alone nor a successful native call authorizes attachment.
local function handoff(d,j,h)
 if j.handoff or j.aborted or not j.req or (j.candidate and j.candidate~=h)
   or not d.allowHandoff or d.blocked or d.phoneOpen or not active(d,j) or not yes(d.free,h)
   or j.age>=10 then return "request changed" end
 if not calm(h,j.me) then
  if call("PED::IS_PED_ON_FOOT","h->b",h)~=true then return "waiting for feet on ground" end
  if call("PED::GET_PED_GROUP_INDEX","h->h",h)~=ZERO then return "group not empty" end
  return "unsafe or actor not settled"
 end
 local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
 if not num(x) or not num(y) or not num(z) or (x-j.sx)^2+(y-j.sy)^2+(z-j.sz)^2>6^2 then
  return "away from spawn point"
 end
 local partner=call("PLAYER::_GET_PARTNER_PED","->h")
 if type(partner)~="string" or #partner~=16 or partner==h then return "partner check" end
 if call("PED::_IS_PED_A_COP","h->b",h)~=false then return "protected role" end
 local owner=call("ENTITY::DOES_ENTITY_BELONG_TO_THIS_SCRIPT","h->b",h)
 if owner~=true then return if owner==false then "foreign ownership" else "ownership unavailable" end
 -- Use only a copy. NO_LONGER_NEEDED may zero the by-reference handle.
 -- Don't claim a mission entity, clear tasks, or strip a story flag.
 local ref=buffer.fromstring(h)
 j.handoff=true;j.age=0;j.reads=0
 local ok,v=pcall(vise.native.call,"ENTITY::SET_PED_AS_NO_LONGER_NEEDED","buf->",ref)
 if not ok or v==false then return "release failed" end
 return "released to ambient, awaiting confirmation"
end
local function pending(j,why)
 if j.lastNote~=why then
  j.lastNote=why
  log(j.c,"pin proxy / "..why)
 end
end
local function abandon(a,j,why)
 pending(j,why)
 if j.result and j.c.meeting==j.m then
  -- Only affirmative, repeated nonexistence can rearm an accepted create.
  -- A missed read, unknown outcome, busy actor or changed outfit never can.
  local q=route(a,j.c,j.me)
  q.lastResult=j.result;q.gone=0
 end
 finish(a)
end
local function pinned(c,me,m)
 return handle(me) and Arrival.canProxy(c) and c.meeting==m and type(m)=="table" and
  num(m.at) and m.at>=0 and m.at%1==0 and (c.plan=="drive" or c.plan=="hangout") and
  c.plan==m.kind and num(m.x) and num(m.y) and num(m.z)
end
local function proxyStart(a,dt,d)
 local c=d.c
 if not c or d.blocked or not pinned(c,d.me,d.point) then return end
 local m=c.meeting
 local q=route(a,c,d.me)
 q.retry=math.max(0,(q.retry or 0)-dt)
 if q.retry>0 then return end
 q.retry=2
 if not yes(d.canSpawn,c) then return end
 if a.seen[c]==m.at then
  if not q.lastResult then return end
  if call("ENTITY::DOES_ENTITY_EXIST","h->b",q.lastResult)~=false then q.gone=0;return end
  q.gone+=1
  if q.gone<3 then return end
  log(c,"previous exact proxy gone, rechecking pin")
  q.lastResult=nil;a.seen[c]=nil
 end
 if not host() then status(q,c,"failed","tracked creation unavailable");return end
 if not a.cast then
  local ok,cast=pcall(Director.Director.new,{auto_cleanup_on_unload=false,default_cleanup_mode="release"})
  if not ok or not cast then status(q,c,"failed","director unavailable");return end
  a.cast=cast
 end
 local x,y,z,heading,radius=landing(q,c,false)
 if not x then status(q,c,"looking","waiting for safe streamed pin");return end
 local req=call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",c.model,x,y,z,heading)
 if req==0 then status(q,c,"looking","create declined, retrying");q.retry=4;return end
 a.seen[c]=m.at
 if not numberId(req) then status(q,c,"failed","unknown create result, duplicate prevented");return end
 q.landings=0
 status(q,c,"summoning","tracked proxy requested "..radius.." m from pin")
 a.job={proxy=true,req=req,c=c,me=d.me,m=m,at=m.at,model=c.model,outfit=c.outfit,
  age=0,sx=x,sy=y,sz=z}
end
local function releaseDress(j)
 if j.dress then
  call("MISC::_RELEASE_OUTFIT_REQUEST","h->",j.dress)
  j.dress=nil
 end
end
local function outfitFor(j,h)
 local look=actual(h)
 if look and look==j.outfit then releaseDress(j);return look end
 local wanted=if type(j.outfit)=="string" and j.outfit:match("^[1-9]%d*$") then tonumber(j.outfit) else nil
 if not numberId(wanted) then j.fallback="no saved outfit" end
 if not j.fallback and not j.applied and not j.dress then
  local request=call("VISE::_REQUEST_MODEL_OUTFIT","u64,u32->h",j.model,wanted)
  if handle(request) then
   j.dress=request;j.requestAt=j.age;pending(j,"loading outfit");return
  end
  j.fallback="outfit request unavailable"
 end
 if j.dress then
  if call("MISC::_HAS_OUTFIT_REQUEST_LOADED","h->b",j.dress)==true then
   if call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED","h,h,b->b",h,j.dress,false)==true then
    releaseDress(j);j.applied=j.age;pending(j,"awaiting outfit readback");return
   end
   j.fallback="outfit apply rejected"
  elseif j.age-j.requestAt<6 then return
  else j.fallback="outfit load timeout" end
  releaseDress(j)
 end
 if j.applied then
  if j.age-j.applied<3 then return end
  j.fallback="outfit readback mismatch"
 end
 if not look then pending(j,"awaiting a valid equipped outfit");return end
 -- Accept a valid, stable runtime look only on this fresh result. Do not
 -- write it to the profile or relax the checks for a world resident.
 if look~=j.observed then j.observed=look;return end
 pending(j,j.fallback..", using current outfit "..look)
 return look
end
local function proxyTick(a,dt,d)
 if a.bound then
  local j=a.bound
  if j.me~=d.me or not yes(d.keep,j.c,j.h) then
   if j.me==d.me and j.c.meeting==j.m and j.c.plan==j.m.kind and call("ENTITY::DOES_ENTITY_EXIST","h->b",j.h)~=true then
    j.lost=(j.lost or 0)+dt
    if j.lost<2 then return end
   end
   if j.c.meeting==j.m then abandon(a,j,"binding ended") else finish(a) end
  else j.lost=nil;agiiTick(j,dt) end
  return
 end
 local j=a.job
 if not j then proxyStart(a,dt,d);return end
 local c=j.c
 -- The same accepted appointment and exact result must survive every tick.
 -- An unrelated app, pause or hidden UI cannot authorize another request.
 local same=j.me==d.me and c.meeting==j.m and j.at==j.m.at and c.model==j.model and c.outfit==j.outfit
   and pinned(c,j.me,j.m)
 if not same then j.aborted=true end
 if d.blocked and same then return end
 if d.c~=c or d.pin~=true or d.proxy~=true or d.point~=j.m or not yes(d.canSpawn,c) then j.aborted=true end
 j.age+=dt
 if not j.result then
  local state,h=call("VISE::_CREATE_RESULT","u32->i32,h",j.req)
  if state==1 and j.age<40 then
   if j.age>=15 then pending(j,"streaming delayed, keeping the original request") end
   return
  end
  if state~=2 or not handle(h) then
   pending(j,"create status "..tostring(state)..", no confirmed result")
   finish(a);return
  end
  j.age=0;j.result=h;j.candidate=h
 end
 if j.aborted then pending(j,"request cancelled");finish(a);return end
 local h=j.result
 local ok,why,mission=proxyCheck(j,h)
 if not ok then
  if j.age>=12 then abandon(a,j,"validation timed out / "..why) else pending(j,why) end
  return
 end
 if j.owned==nil then j.owned=mission end
 j.h=h
 if not yes(d.free,h) then
  if j.age>=12 then abandon(a,j,"actor unavailable") else pending(j,"awaiting exclusive binding") end
  return
 end
 local x,y,z=coords(h)
 if not x or (x-j.sx)^2+(y-j.sy)^2+(z-j.sz)^2>6^2 then
  if j.age>=12 then abandon(a,j,"wrong spawn position") else pending(j,"checking spawn position") end
  return
 end
 local safe,reason=calm(h,j.me)
 if not safe or Arrival.danger(j.me,h) then
  local why=reason or "unsafe disposition"
  if j.age>=12 then abandon(a,j,"actor unsafe / "..why) else pending(j,why) end
  return
 end
 if not j.tracked then
  if not yes(a.cast.track,a.cast,h,c.id) then abandon(a,j,"director declined result");return end
  j.tracked=true
 end
 local look=outfitFor(j,h)
 if not look then
  if j.age>=18 then abandon(a,j,"outfit verification timeout / "..tostring(j.lastNote)) end
  return
 end
 j.actualOutfit=look
 if not proxyCheck(j,h) or actual(h)~=look then
  if j.age>=18 then abandon(a,j,"final verification failed") end
  return
 end
 if not yes(d.arrived,c,h,nil,look) then abandon(a,j,"coordinator declined binding");return end
 releaseRequests(j)
 j.candidate=nil;a.job=nil;a.bound=j
 local q=route(a,c,j.me)
 q.wait=0;q.idle=0;q.h=h;q.best=math.huge
 status(q,c,"at_pin",if j.owned then "script-owned proxy bound at pin" else "ambient proxy bound at pin")
 agiiStart(j,d)
 call("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,true)
 call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",h,255,false)
end
function Arrival.tick(a,dt,d)
 if not a or not d then return end
 local prior=a.job or a.bound
 if (prior and prior.proxy) or (not prior and d.pin and d.proxy) then
  proxyTick(a,if num(dt) then math.clamp(dt,0,.5) else 0,d)
  return
 end
 if a.bound then
  if a.bound.me~=d.me or not yes(d.keep,a.bound.c,a.bound.h) then finish(a)
  else agiiTick(a.bound,dt) end
  return
 end
 local step=if num(dt) then math.clamp(dt,0,.5) else 0
 local j=a.job
 if not j then
  a.wait=math.max(0,a.wait-step)
  if a.wait>0 or not d.c or d.blocked or d.phoneOpen then return end
  a.wait=2
  if not active(d,nil) or a.seen[d.c]==d.c.meeting.at or not host() then return end
  if not a.cast then
   local good,cast=pcall(Director.Director.new,{auto_cleanup_on_unload=false,default_cleanup_mode="release"})
   if not good or not cast then return end
   a.cast=cast
  end
  local q=route(a,d.c,d.me)
  local x,y,z,heading,radius
  if not d.preload or (q.rings or 0)%4<3 then
   x,y,z,heading,radius=place(q,d.c)
  else
   x,y,z,heading,radius=spot(d.me,d.c.meeting,q.scan,true)
   q.scan+=1
   if x then radius=math.floor(radius+.5);q.nearMoved=true end
  end
  if not x then q.rings=(q.rings or 0)+1;return end
  local c=d.c
  a.seen[c]=c.meeting.at -- No duplicate requests even after an ambiguous timeout.
  if d.preload then call("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",x,y,z) end
  local req=call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",c.model,x,y,z,heading)
  if not numberId(req) then status(q,c,"failed","tracked request rejected");return end
  status(q,c,"summoning","tracked spawn requested "..radius.." m from pin")
  a.job={req=req,c=c,me=d.me,sx=x,sy=y,sz=z,model=c.model,outfit=c.outfit,age=0,m=c.meeting,at=c.meeting.at,
   generation=d.resident and d.resident.generation,key=c.memory and c.memory.key,
   clearClaim=d.resident and d.clearClaim}
  return
 end
 -- The phone can briefly hide the selected contact. Retain the same request,
 -- never dispatch another, and recheck eligibility and proximity on resume.
 local hold=d.phoneOpen==true and j.me==d.me and j.c.meeting==j.m and j.m.at==j.at
   and j.c.plan==j.m.kind and j.c.model==j.model and j.c.outfit==j.outfit and
   (Arrival.canArrive(j.c) or (j.generation and Arrival.residentCandidate(j.c) and j.c.memory.key==j.key))
 if not hold or j.req then j.age+=step end
 if not hold and not active(d,j) then j.aborted=true end
 if j.req then
  -- Drain an already posted request on cancellation, releasing only its own result.
  local status,h=2,j.candidate
  if not h then status,h=call("VISE::_CREATE_RESULT","u32->i32,h",j.req) end
  if status==1 and j.age<10 then return end
  if status~=2 or not handle(h) then
   log(j.c,"create status "..tostring(status).." / no valid result");finish(a);return
  end
  if not available(d,j,h) then
   local why=problem(d,j,h)
   if hold and not j.aborted and j.age<10 and (why=="mission flag true" or why=="mission status unavailable") then
    j.candidate=h;return
   end
   if why=="mission flag true" and not j.handoff and not j.aborted and not hold and d.allowHandoff then
    local result=handoff(d,j,h)
    if result~=j.lastHandoff then log(j.c,"tracked owner check / "..result);j.lastHandoff=result end
   end
   if not j.aborted and j.age<10 and (j.reads or 0)<12 and
     (why=="not streamed" or why=="native reads not settled" or why=="mission flag true" or why=="mission status unavailable") then
    if not j.candidate then log(j.c,"holding exact result / "..why) end
    j.candidate=h;j.reads=(j.reads or 0)+1;return
   end
   log(j.c,"tracked result rejected / "..why);finish(a);return
  end
  if j.handoff then
   if j.candidate~=h or h==j.me or not d.free or not yes(d.free,h) then finish(a);return end
   log(j.c,"ambient handoff confirmed, mission flag false")
  end
  if not yes(a.cast.track,a.cast,h,j.c.id) then log(j.c,"director declined actor");finish(a);return end
  j.h=h;j.candidate=nil;j.age=0;releaseRequests(j)
 end
 if j.aborted or j.age>=6 or not available(d,j,j.h) then
  log(j.c,if j.aborted then "request cancelled" else "actor or outfit not confirmed");finish(a);return
 end
 if hold then return end
 if sameLook(j.c,j.h) then
  releaseRequests(j)
  if j.generation then
   local okClaim,confirmed,why=pcall(d.claim,j.c,j.h,j.generation)
   if okClaim and confirmed==false and why=="pending" then return end
   if not okClaim or confirmed~=true then log(j.c,"resident claim refused");finish(a);return end
   if j.clearClaim then pcall(j.clearClaim);j.clearClaim=nil end
  end
  if yes(d.arrived,j.c,j.h,j.generation) then
   a.job=nil;a.bound=j
   agiiStart(j,d)
   local q=route(a,j.c,j.me)
   q.stage=nil;q.idle=0
   log(j.c,"tracked actor bound, outfit confirmed")
   call("ENTITY::SET_ENTITY_VISIBLE","h,b->",j.h,true)
   call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",j.h,255,false)
  else finish(a) end
  return
 end
 if j.applied then return end
 if not j.dress then
  local req=call("VISE::_REQUEST_MODEL_OUTFIT","u64,u32->h",j.model,tonumber(j.outfit))
  if not handle(req) then finish(a);return end
  j.dress=req
 elseif call("MISC::_HAS_OUTFIT_REQUEST_LOADED","h->b",j.dress)==true then
  j.applied=call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED","h,h,b->b",j.h,j.dress,false)==true
  releaseRequests(j)
  if not j.applied then finish(a) end
 end
end
return Arrival
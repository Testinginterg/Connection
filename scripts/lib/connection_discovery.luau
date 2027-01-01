-- Connection Discover only. Never use this result as a greeting or scene target.
-- Probe a small ring around the player using the existing closest-ped native;
-- a skipped or already photographed person should not hide everyone behind them.
local Discovery={}
local diagonal=1.91
local points={
    {2.70,0}, {-2.70,0}, {0,2.70}, {0,-2.70},
    {diagonal,diagonal}, {-diagonal,-diagonal},
    {diagonal,-diagonal}, {-diagonal,diagonal}
}
local function finite(v)
    return type(v)=="number" and v==v and math.abs(v)<1e8
end
function Discovery.new()
    return {cursor=1,wait={},reportAt=-1}
end
local function report(s,now,reason)
    if now<s.reportAt or not vise or type(vise.log)~="function" then return end
    s.reportAt=now+30
    pcall(vise.log,"[ConnectionPhoto] discovery "..reason)
end
function Discovery.pick(s,now,me,closest,nearAt,pos,eligible,safe,model,kinds,handles,profiles)
    if not me or not finite(now) then return nil end
    for who,untilTime in pairs(s.wait) do
        if now>=untilTime then s.wait[who]=nil end
    end
    local best,rank=nil,0
    local seen={}
    local found,available,visible=false,false,false
    local function try(h)
        if not h or h==me or seen[h] then return end
        seen[h]=true
        if not eligible(h,me) then return end
        found=true
        local id=handles[h]
        local c=id and profiles[id]
        if id and (not c or c.id~=id or c.matched or c.attempted or c.portrait or c.source~="app") then return end
        available=true
        if safe("ENTITY::IS_ENTITY_ON_SCREEN","h->b",h)~=true
            or safe("ENTITY::IS_ENTITY_VISIBLE","h->b",h)~=true
            or safe("ENTITY::IS_ENTITY_OCCLUDED","h->b",h)~=false
            or safe("ENTITY::HAS_ENTITY_CLEAR_LOS_TO_ENTITY","h,h,b,b->b",h,me,true,true)~=true then return end
        visible=true
        local m=model(h)
        if not m or m=="" or (c and c.model~=m) then return end
        local kind=kinds[m]
        local allowed=kind=="m" or kind=="f"
        -- A known card is useful only if its own live actor needs a photograph.
        if c and not allowed then return end
        local value=if allowed then (if c then 3 else 4) else 2
        if s.wait[h] then value=1 end
        if value>rank then best=h;rank=value end
    end
    try(closest(me))
    if rank<4 then
        local x,y,z=pos(me)
        if finite(x) and finite(y) and finite(z) then
            for i=1,#points do
                local p=points[s.cursor]
                s.cursor=s.cursor%#points+1
                try(nearAt(me,x+p[1],y+p[2],z,1.92,true))
                if rank==4 then break end
            end
        end
    end
    if not best then
        local why=if not found then "no nearby actor" elseif not available then "all already known" elseif not visible then "no clear visible candidate" else "no new photo candidates"
        report(s,now,why)
        return nil
    end
    -- Avoid one stationary person monopolizing each discovery pulse. Revalidate
    -- identity before returning. Portrait.tick independently checks again.
    if not eligible(best,me) then return nil end
    s.wait[best]=now+12
    return best
end
return Discovery
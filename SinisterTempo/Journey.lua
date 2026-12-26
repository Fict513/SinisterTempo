-- Named field sessions. Wall-clock XP includes every readable reward.
-- Enemy level comparisons require a separate matched kill/return pair.
local _,ns=...
local min,max=math.min,math.max
local state
local function int(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi and n%1==0
end
local function get(f,...)
    if not f then return end
    local ok,x=pcall(f,...)
    if ok and issecretvalue and not issecretvalue(x) and canaccessvalue and canaccessvalue(x) then return x end
end
local counters={"combat","travel","rest","dead","other","xp","deaths","visits","kills"}
local function valid(r)
    if type(r)~="table" or type(r.name)~="string" or #r.name>16 or not r.name:match("^[a-z0-9][a-z0-9_%-]*$")
        or not int(r.level,1,100) then return end
    local b={name=r.name,level=r.level,bands={}}
    for _,k in ipairs(counters) do
        local n=r[k]
        if not (type(n)=="number" and n>=0 and n<=1e10) then return end
        b[k]=n
    end
    b.kind=(r.kind=="grind" or r.kind=="quest") and r.kind or "mixed"
    b.rests=int(r.rests,0,1e7) and r.rests or 0
    if type(r.bands)=="table" then
        for i=-10,10 do
            local x=r.bands[i]
            if type(x)=="table" and int(x.n,1,1e6) and int(x.xp,1,1e9)
                and type(x.dt)=="number" and x.dt>=x.n and x.dt<=x.n*330 then
                local y={n=x.n,xp=x.xp,dt=x.dt}
                -- Earlier saves measured total time but did not separate rests.
                if int(x.fresh,1,x.n) and int(x.reward,1,x.xp) and type(x.timed)=="number"
                    and x.timed>=x.fresh and x.timed<=x.dt and type(x.recovery)=="number"
                    and x.recovery>=0 and x.recovery<=x.timed-x.fresh then
                    y.fresh,y.reward,y.timed,y.recovery=x.fresh,x.reward,x.timed,x.recovery
                end
                b.bands[i]=y
            end
        end
    end
    return b
end
function ns.InitJourney(reset)
    local old=ns.db.journey
    state={list={},seen={}}
    ns.db.fieldHUD=not reset and ns.db.fieldHUD==true
    if not reset and type(old)=="table" and old.version==1 and type(old.rows)=="table" then
        for j=1,32 do
            local x=valid(old.rows[j])
            if x then state.list[#state.list+1]=x end
        end
    end
    ns.db.journey={version=1,rows=state.list}
    ns.journey=state
end
local function selectRoute(level)
    local name=ns.maestro.db.route
    if not name or not int(level,1,100) then return end
    local list=state.list
    for j,r in ipairs(list) do
        if name==r.name and r.level==level then
            table.remove(list,j)
            list[#list+1]=r
            return r
        end
    end
    if #list>=32 then state.seen[table.remove(list,1)]=nil end
    local row={name=name,level=level,bands={}}
    for _,k in ipairs(counters) do row[k]=0 end
    list[#list+1]=row
    return row
end
local function accrue(now)
    local t=state
    local r=t.active
    if not r or not t.at then return end
    local dt=now-t.at
    t.at=now
    if dt<=0 or dt>86400 then return end
    if t.dead then r.dead=r.dead+dt
    elseif t.combat then r.combat=r.combat+dt
    elseif t.moving then r.travel=r.travel+dt
    else
        local a=ns.apex and ns.apex.pending
        local rest=a and a.rest and max(0,min(now,a.restEnd or now,a.rest+30)-max(now-dt,a.rest)) or 0
        if rest>0 and state.lastRest~=a.rest then r.rests=(r.rests or 0)+1 state.lastRest=a.rest end
        r.rest,r.other=r.rest+rest,r.other+dt-rest
    end
end
function ns.JourneySelect(clear)
    if not state then return end
    local now=GetTime()
    accrue(now)
    if clear then ns.InitJourney(true) end
    local t=state
    t.active,t.at=nil,nil
    if not ns.db.enabled or not ns.maestro.db.route then return end
    local r=selectRoute(get(UnitLevel,"player"))
    if not r then return end
    if not t.seen[r] then t.seen[r]=true r.visits=r.visits+1 end
    t.active,t.at,t.combat=r,now,InCombatLockdown()
    local speed=get(GetUnitSpeed,"player")
    t.moving=type(speed)=="number" and speed>0
    t.dead=get(UnitIsDeadOrGhost,"player")==true
end
local transitions={PLAYER_DEAD=true,PLAYER_REGEN_DISABLED=true,PLAYER_REGEN_ENABLED=true,
    PLAYER_ALIVE=true,PLAYER_UNGHOST=true,PLAYER_STOPPED_MOVING=true,PLAYER_STARTED_MOVING=true,
    PLAYER_LEVEL_UP=true,PLAYER_LEAVING_WORLD=true,PLAYER_LOGOUT=true,ADDON_RESTRICTION_STATE_CHANGED=true}
function ns.JourneyEvent(event)
    if not state then return end
    if event=="PLAYER_ENTERING_WORLD" then return ns.JourneySelect() end
    local t=state
    if not t.active or not transitions[event] then return end
    accrue(GetTime())
    if event=="PLAYER_DEAD" then
        if not t.dead then t.active.deaths=t.active.deaths+1 end
        t.dead,t.combat=true,false
    elseif event=="PLAYER_ALIVE" or event=="PLAYER_UNGHOST" then
        if get(UnitIsDeadOrGhost,"player")==false then t.dead=false end
    elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then t.combat=event=="PLAYER_REGEN_DISABLED"
    elseif event=="PLAYER_STARTED_MOVING" or event=="PLAYER_STOPPED_MOVING" then t.moving=event=="PLAYER_STARTED_MOVING"
    elseif event=="PLAYER_LEAVING_WORLD" or event=="PLAYER_LOGOUT" then t.active=nil
    else ns.JourneySelect() end
end
function ns.JourneyXP(value,level)
    if not state or not ns.maestro.db.route or not ns.db.enabled then return end
    local r=state.active
    if r and int(value,1,1e7) then r.xp=r.xp+value end
    if not r or r.level~=level then ns.JourneySelect() end
end
function ns.JourneyStart(p)
    if state and state.active and p and p.key and p.key:match("/field$") and p.full then
        local n=get(UnitLevel,"target")
        if int(n,1,100) then p.mobLevel=n end
    end
end
function ns.JourneyPair(r,dt,rest)
    local a=state and state.active
    if not a or r.route~=a.name or a.level~=tonumber(r.level) or not int(r.mobLevel,1,100) then return end
    local delta=r.mobLevel-a.level
    if math.abs(delta)>10 or dt<1 or dt>330 then return end
    local b=a.bands[delta] or {n=0,xp=0,dt=0}
    b.n,b.xp,b.dt=b.n+1,b.xp+r.xp,b.dt+dt
    a.bands[delta]=b
    if type(rest)=="number" and rest>=0 and rest<=dt-1 then
        b.fresh,b.reward=(b.fresh or 0)+1,(b.reward or 0)+r.xp
        b.timed,b.recovery=(b.timed or 0)+dt,(b.recovery or 0)+rest
        if ns.RouteSplit then ns.RouteSplit(a,r,dt,rest) end
    end
end
function ns.JourneyRows()
    accrue(GetTime())
    local rows={}
    for _,r in ipairs(state.list) do
        local t=r.other+r.rest+r.dead+r.travel+r.combat
        local rate=t>0 and 3600*r.xp/t or 0
        local x={name=r.name,kind=r.kind or "mixed",level=r.level,rate=rate,seconds=t,dead=r.dead,travel=r.travel,rest=r.rest,
            deaths=r.deaths,active=r==state.active,combat=r.combat,visits=r.visits,other=r.other,xp=r.xp,
            ready=t>=180 and r.xp>0,kills=r.kills}
        local best,ordered=0,{}
        for gap,b in pairs(r.bands) do
            if b.n>=5 and b.dt>=45 then
                local v=3600*b.xp/b.dt
                ordered[gap]=v
                if v>best then best,x.best=v,gap end
            end
        end
        if x.best then
            local low,high=x.best,x.best
            while (ordered[low-1] or 0)>=best*.93 do low=low-1 end
            while (ordered[high+1] or 0)>=best*.93 do high=high+1 end
            x.low,x.high=low+r.level,high+r.level
            x.rateBand=best
        end
        rows[#rows+1]=x
    end
    table.sort(rows,function(a,b)
        if a.level~=b.level then return a.level>b.level end
        if a.ready~=b.ready then return a.ready end
        if a.rate~=b.rate then return a.rate>b.rate end
        return a.name<b.name
    end)
    return rows
end

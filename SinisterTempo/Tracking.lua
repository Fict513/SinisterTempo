local _,ns=...
local L=ns.L
local max,min,abs=math.max,math.min,math.abs
local sample,stats,lastKill,cycles,xp
local function sane(x) return type(x)=="number" and x>=0 and x<math.huge end
function ns.ResetTicks()
    sample={}
end
function ns.ResetTracking()
    ns.ResetTicks()
    lastKill,xp=nil,nil
    cycles={}
    stats={frames=0,modeled=0,plans=0,budget=0,cpu=0,max=0,count=0,reasons={},kept=0}
end
ns.ResetTracking()
function ns.Clock()
    if not debugprofilestop or not InCombatLockdown() then return end
    local ok,n=pcall(debugprofilestop)
    if ok and issecretvalue and not issecretvalue(n) and canaccessvalue and canaccessvalue(n) and sane(n) then return n end
end
function ns.EndClock(start)
    if not start then return end
    local finish=ns.Clock()
    if not finish or finish<start then return end
    local dt=finish-start
    if ns.monitor then
        local d=ns.monitor
        d.frames=d.frames+1
        if dt>.50 then d.overruns=d.overruns+1 end
    end
    if ns.ApexBudget then ns.ApexBudget(dt) end
    if ns.VirtuosoCost then ns.VirtuosoCost(dt) end
    stats.cpu,stats.max,stats.count=stats.cpu+dt,max(dt,stats.max),stats.count+1
end
function ns.CountForecast(s)
    if not s.valid or s.busy or not s.config.adaptive then return end
    stats.frames=stats.frames+1
    if s.model then stats.modeled=stats.modeled+1 end
    if s.plan then
        stats.plans=stats.plans+1
        if s.plan.limited then stats.budget=stats.budget+1 end
        if s.model.preferredKey==s.plan.first then stats.kept=stats.kept+1 end
        return
    end
    local category=s.stealth and "stealth" or (s.interruptible or s.defense or s.controlled) and "urgent"
        or s.melee~=true and "range" or not s.environment and "context" or s.modelIssue
        or s.confirmEnergy and "resources" or not s.model and "inputs" or s.planSuperseded and "priority" or "deadline"
    local r=stats.reasons
    r[category]=(r[category] or 0)+1
end
-- Only positive, uncapped, regular gains matching the observed regeneration
-- rate can establish a cadence. A late or irregular pulse retires it.
function ns.TrackEnergy(s,now)
    local r=sample
    if not s or not s.model or not sane(s.energy) or not sane(s.maximum) or not sane(s.regen)
        or not (s.regen>0) or s.energy>=s.maximum or not InCombatLockdown() then
        if r.energy then ns.ResetTicks() end
        return
    end
    if r.rate~=s.regen or r.cap~=s.maximum or r.last and (now<r.last or now-r.last>(r.period or 4)+.12) then
        ns.ResetTicks()
        r=sample
    end
    local gain=r.energy and s.energy-r.energy
    r.energy,r.rate,r.cap=s.energy,s.regen,s.maximum
    if gain and gain>0 then
        local dt=r.last and now-r.last
        if dt and dt>=.2 and dt<=4 and gain==r.gain and abs(gain-s.regen*dt)<=max(.5,gain*.08)
            and (not r.period or abs(dt-r.period)<=min(.09,dt*.12)) then
            if r.period and r.matches>=3 and ns.VirtuosoTick then ns.VirtuosoTick(dt-r.period) ns.PulseClock("tick",dt-r.period) end
            -- Clip one delayed frame's influence once a pulse train is established.
            if r.period and r.matches>=3 then dt=max(r.period-.04,min(r.period+.04,dt)) end
            r.period=r.period and (.75*r.period+.25*dt) or dt
            r.matches=min(8,(r.matches or 0)+1)
        else
            r.period,r.matches=nil,0
        end
        r.last,r.gain=now,gain
    end
    if r.period and r.matches>=3 then
        local delay=r.last+r.period-now
        if delay>=.01 and delay<=4 then
            s.model.tickDelay,s.model.tickPeriod,s.model.tickGain=delay,r.period,r.gain
        end
    end
end
function ns.TickWait(m,need)
    if m and m.tickDelay and need>0 then
        return m.tickDelay+max(0,math.ceil(need/m.tickGain)-1)*m.tickPeriod
    end
end
function ns.TrackEnd(now)
    lastKill=now
end
function ns.TrackStart(a,now)
    if not lastKill then return end
    local dt=now-lastKill
    lastKill=nil
    if dt<0 or dt>8 or not a.full or not a.key or not a.key:match("/field$") then return end
    if #cycles==9 then table.remove(cycles,1) end
    cycles[#cycles+1]=dt
end
function ns.PullGap()
    if #cycles<3 then return end
    local copy={}
    for i,v in ipairs(cycles) do copy[i]=v end
    table.sort(copy)
    return copy[math.floor((#copy+1)/2)]
end
L.perfMain="Sinister Tempo   %d decisions   %d readable models   %d matching forecasts   %d budget fallbacks"
L.perfCPU="Combat updates   %d sampled   %.3f ms mean   %.3f ms peak   Includes display work"
L.perfMissing="No combat update timing samples available."
L.perfSkip="Forecast gaps   "
L.perfTick="Energy   +%.0f every %.2fs   %d consistent intervals"
L.perfPlain="Energy   Using readable average regeneration until a cadence is confirmed."
L.perfGap="Between field pulls   Median %.2fs over %d quick returns"
function ns.PerformanceReport()
    print(L.perfMain:format(stats.frames,stats.modeled,stats.plans,stats.budget))
    if stats.count>0 then print(L.perfCPU:format(stats.count,stats.cpu/stats.count,stats.max))
    else print(L.perfMissing) end
    local rows={}
    for k,n in pairs(stats.reasons) do rows[#rows+1]=k.." "..n end
    table.sort(rows)
    if #rows>0 then print(L.perfSkip..table.concat(rows,"   ")) end
    if sample.matches and sample.matches>=3 and GetTime()-sample.last<=sample.period+.12 then
        print(L.perfTick:format(sample.gain,sample.period,sample.matches))
    else print(L.perfPlain) end
    if ns.PullGap() then print(L.perfGap:format(ns.PullGap(),#cycles)) end
end

-- Player XP is a session measurement that includes quests and travel.
-- Break the sample when a counter is missing or a level jump is ambiguous.
local function publicNumber(fn)
    if not fn then return end
    local ok,v=pcall(fn,"player")
    if ok and issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v) and sane(v) then return v end
end
function ns.MeasureXP()
    if not UnitXP or not UnitXPMax or not ns.db.enabled then xp=nil return end
    local value,cap,level=publicNumber(UnitXP),publicNumber(UnitXPMax),publicNumber(UnitLevel)
    if not value or not cap or not level or level<1 or cap<=0 or value>cap then xp=nil return end
    local now=GetTime()
    if xp then
        if xp.level==level and xp.cap==cap and value>=xp.value then
            xp.total=xp.total+value-xp.value
        elseif level==xp.level+1 then
            xp.total=xp.total+(xp.cap-xp.value)+value
        else xp=nil end
    end
    xp=xp or {total=0,start=now}
    if ns.JourneyXP then ns.JourneyXP(xp.reported and xp.total-xp.reported or 0,level) end
    if ns.ApexXP and xp.reported and xp.total>xp.reported then ns.ApexXP(xp.total-xp.reported,now) end
    xp.reported=xp.total
    xp.value,xp.cap,xp.level=value,cap,level
end
function ns.XPProgress()
    if xp then return xp.value,xp.cap,xp.level end
end
function ns.XPRate()
    if xp and GetTime()-xp.start>=60 then return xp.total*3600/(GetTime()-xp.start) end
end
L.xpWaiting="XP pace   No readable leveling sample."
L.xpEarly="XP pace   %d XP gained   Rate available after one minute."
L.xpPace="XP pace   %.0f XP/hour   %d XP in %.1f min including quests, breaks and travel"
function ns.XPReport()
    ns.MeasureXP()
    if not xp then return print(L.xpWaiting) end
    local elapsed=GetTime()-xp.start
    if elapsed<60 then return print(L.xpEarly:format(xp.total)) end
    print(L.xpPace:format(xp.total*3600/elapsed,xp.total,elapsed/60))
end

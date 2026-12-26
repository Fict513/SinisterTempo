-- Studio comparisons are manual and run out of combat only. A fight supplies
-- a single matched starting point so longer fights don't count more often.
local _,ns=...
local moves={strike=true,backstab=true,evis=true,slice=true,riposte=true,rupture=true}
local function first(f)
    for _,r in ipairs(f.rows) do
        if r.model then return r.model,r end
    end
end
function ns.EventAlternative(key)
    if InCombatLockdown() or not moves[key] then return end
    local _,r,s=ns.RehearsalFrame()
    if not s then return nil,"This event has no model." end
    local i=ns.NormalizeMix(s)
    i.first=key
    local c,why=ns.LabCompare(i)
    if not c then return nil,why end
    if not c.whatIf then return nil,c.whatIfError end
    c.actual=r.actual
    if moves[r.actual] then
        i.first=r.actual
        c.observed=ns.LabRun(i)
    end
    return c
end
local fields={"main","off","speed","offSpeed","crit","avoid","strike","backstab","strikeCost","poisonHit"}
local default={crit=.10,avoid=.08,off=0,offSpeed=1.6}
local function apply(s,origin,edit,move)
    local i=ns.NormalizeMix(s)
    -- Gear deltas are portable only within the same recorded baseline.
    for _,k in ipairs(fields) do
        if edit[k]~=origin[k] then
            local v,b=i[k] or default[k],origin[k] or default[k]
            if k=="strikeCost" then
                local full=({[0]=45,42,40})[origin.talents.efficient or 0]
                v,b=v or full,b or full
            end
            if not v or not b or not edit[k] then return end
            i[k]=v+edit[k]-b
        end
    end
    for _,k in ipairs({"dagger","poison","offPoison","strategy","threshold","finishMode"}) do
        if origin[k]~=edit[k] then i[k]=edit[k] end
    end
    for _,k in ipairs({"known","talents"}) do
        for key,v in pairs(edit[k]) do if v~=origin[k][key] then i[k][key]=v end end
    end
    i.first=move
    return ns.LabRun(i)
end
local function compatible(a,b)
    if a.pair~=b.pair or a.level~=b.level then return false end
    for _,k in ipairs({"efficient","lethality","sliceTalent"}) do
        if (a.talents or {})[k]~=(b.talents or {})[k] then return false end
    end
    return true
end
function ns.PairedSetup(s,origin)
    return s.pair and origin.pair and compatible(origin,s) and s.main and s.speed
end
function ns.PairedBuild(s,origin,edit)
    if InCombatLockdown() or not ns.PairedSetup(s,origin) then return end
    return apply(s,origin,edit)
end
function ns.BatchCompare(move)
    if InCombatLockdown() or move and not moves[move] then return end
    local m=ns.maestro.mix
    local fights=ns.virtuoso.fights
    local out={n=0,missing=0,unmatched=0,rejected=0,riskN=0,clearA=0,clearB=0,delta=0,
        duration=0,secondsN=0,risk=0,rows={},move=move}
    if not m then
        for j=#fights,1,-1 do
            local data=first(fights[j])
            if data then m=ns.NewMix(data,"Session") break end
        end
    end
    for j=#fights,1,-1 do
        local s,r=first(fights[j])
        if not s then out.missing=out.missing+1
        elseif not m or not compatible(m.origin,s) or (not s.pair and m.source=="Practice data") then out.unmatched=out.unmatched+1
        else
            local a=apply(s,m.origin,m.a)
            local b=apply(s,m.origin,m.b,move)
            if a and b then
                out.n=out.n+1
                out.delta=out.delta+b.dps-a.dps
                out.rows[out.n]={fight=#fights+1-j,observed=fights[j].dt,actual=r.actual,a=a.dps,b=b.dps,firstA=a.first,firstB=b.first}
                out.clearA,out.clearB=out.clearA+a.clear,out.clearB+b.clear
                if a.clear>.999 and b.clear>.999 then
                    out.duration=out.duration+b.seconds-a.seconds
                    out.secondsN=out.secondsN+1
                end
                if a.riskKnown and b.riskKnown then
                    out.risk=out.risk+b.risk-a.risk
                    out.riskN=out.riskN+1
                end
            else out.rejected=out.rejected+1 end
        end
    end
    if out.n>0 then out.delta=out.delta/out.n end
    if out.riskN>0 then out.risk=out.risk/out.riskN end
    if out.secondsN>0 then out.duration=out.duration/out.secondsN end
    return out
end

-- The health graph represents sampled target losses from all sources.
-- Segment counters prevent inventing damage across different targets.
local _,ns=...
local max,min,fmt=math.max,math.min,string.format
function ns.FightTimeline(f,index)
    if InCombatLockdown() or not f or not f.rows or not f.rows[1] then return end
    index=max(1,min(#f.rows,index or 1))
    local t={at=index,rows={},damage=0,high=1,known=0,cap=0,delay=0,slow=0}
    for j,r in ipairs(f.rows) do
        local p=f.rows[j-1]
        local a={at=r.at,energy=r.energy,cp=r.cp,move=r.actual or r.key}
        if p and p.segment and p.segment==r.segment and p.targetHP and r.targetHP then
            a.damage=max(0,p.targetHP-r.targetHP)
            t.damage,t.known,t.high=t.damage+a.damage,t.known+1,max(t.high,a.damage)
        end
        if r.energy and r.energy>=((r.model and r.model.maximum) or 100) then t.cap=t.cap+1 end
        if r.delay and r.delay>1.5 and r.key==r.actual and r.reason~="POOL" and r.reason~="WAIT" then
            t.delay,t.slow=t.delay+(r.delay-1.5),t.slow+1
        end
        t.rows[j]=a
    end
    t.first=max(1,min(index-7,#f.rows-15))
    t.last=min(#f.rows,t.first+15)
    t.tip=(f.over or 0)>0 and fmt("%d builders at 5 CP. Check for a finisher before the next builder.",f.over)
        or t.cap>=2 and fmt("Energy capped at %d cues. Review the time before each builder.",t.cap)
        or t.slow>0 and fmt("%d responses over 1.5s. Check range and cooldowns before blaming timing.",t.slow)
        or (f.pooled or 0)>2 and "Check whether pooling protected an interrupt or a useful finisher."
        or "Compare the recorded opener with another first action."
    return t
end
-- Retain at most one independent build comparison per recorded fight.
-- It expires with that fight and never replaces the observed sample.
function ns.EditFight()
    if InCombatLockdown() then return end
    local f,r,s=ns.RehearsalFrame()
    if not s then return end
    local m=ns.maestro
    if f.editor and f.editor.at==r then
        m.mix,m.trials=f.editor.mix,nil
    else
        local mix=ns.NewMix(s,"Replay at "..fmt("%.1fs",r.at))
        f.editor={at=r,mix=mix}
    end
    return m.mix
end
function ns.ReviewChoice(move)
    if InCombatLockdown() then return end
    local m=ns.maestro
    local f,r=ns.RehearsalFrame()
    m.swap=nil
    if not f then return end
    local c,err=ns.EventAlternative(move)
    if not c then return nil,err end
    local a,b=c.observed or c.base,c.whatIf
    local v={row=r,move=move,baseline=c.observed and r.actual or "model",dps=b.dps-a.dps,
        damage=b.damage-a.damage,risk=a.riskKnown and b.riskKnown and b.risk-a.risk or nil,
        seconds=a.clear>.999 and b.clear>.999 and b.seconds-a.seconds or nil}
    m.swap=v
    return v
end
function ns.Trials(n,seed)
    if InCombatLockdown() then return end
    local m=ns.maestro
    local mix=m.mix or ns.NewMix()
    ns.CancelResearch()
    m.trials=nil
    local a,err=ns.SampleLab(ns.TrialInput(mix,"a"),n,seed)
    if not a then return nil,err end
    local b,why=ns.SampleLab(ns.TrialInput(mix,"b"),n,seed)
    if not b then return nil,why end
    m.trials={a=a,b=b,delta=b.dps-a.dps,source=mix.source}
    return m.trials
end

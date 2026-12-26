-- Full-duration comparisons on explicit Studio inputs. These functions
-- cannot set the live action, infer parries or assume a successful cast.
local _,ns=...
local abs,min,max=math.abs,math.min,math.max
function ns.CheckForecasts()
    if InCombatLockdown() then return end
    local out={count=0,total=0,offset=0,within=0,skipped=0,values={}}
    for _,fight in ipairs(ns.virtuoso.fights) do
        local v=fight.verdict
        if v and v.actual>0 and v.predicted>0 then
            local diff=v.predicted-v.actual
            out.count=out.count+1
            out.total,out.offset=out.total+abs(diff),out.offset+diff
            if abs(diff)<=max(.5,v.actual*.1) then out.within=out.within+1 end
            out.values[out.count]=abs(diff)
        else out.skipped=out.skipped+1 end
    end
    if out.count>0 then
        table.sort(out.values)
        out.p90=out.values[math.ceil(.90*out.count)]
        out.mae,out.bias=out.total/out.count,out.offset/out.count
    end
    return out
end
-- Offline comparisons share the selected objective. A failed or riskier
-- build never wins on DPS alone. Time is a proxy, never reported as XP.
function ns.CadenceOrder(a,b,x,y,goal)
    if a.risk~=b.risk then return a.risk<b.risk end
    if a.clear~=b.clear then return a.clear>b.clear end
    if goal=="survivor" and a.taken and b.taken and a.taken~=b.taken then return a.taken<b.taken end
    if goal=="assassin" and a.dps~=b.dps then return a.dps>b.dps end
    if a.clear>.999 and a.seconds~=b.seconds then return a.seconds<b.seconds end
    if a.dps~=b.dps then return a.dps>b.dps end
    return x<y
end
function ns.Sequence(source)
    if InCombatLockdown() then return end
    local m=ns.maestro
    m.sequence=nil
    local a=source or ns.TrialInput(m.mix or ns.NewMix(),"a")
    local t={rows={},base=ns.NormalizeMix(a),skipped=0}
    local cds={}
    for _,k in ipairs({"blade","rush","cold"}) do
        if a.known and a.known[k] then cds[#cds+1]=k end
    end
    local short={blade="BF",rush="AR",cold="CB"}
    local function offer(mode,first,mask)
        local i=ns.NormalizeMix(a)
        i.finishMode,i.first=mode,first
        local enabled={}
        for j,k in ipairs(cds) do
            local use=math.floor(mask/2^(j-1))%2==0
            i.known[k]=use
            if use then enabled[#enabled+1]=short[k] end
        end
        local held=#cds>0 and #enabled==0
        local label=held and "hold" or mask>0 and table.concat(enabled,"+") or nil
        local r=ns.LabRun(i)
        if not r then t.skipped=t.skipped+1 return end
        local n=#t.rows+1
        t.rows[n]={order=n,run=r,input=i,mode=mode,held=held,first=first,label=label}
        if n==1 then t.normal=r end
    end
    for _,mode in ipairs({"direct","upkeep","bleed"}) do
        for mask=0,2^#cds-1 do
            offer(mode,nil,mask)
            if a.riposteReady then offer(mode,"riposte",mask) end
        end
    end
    if not t.normal then return end
    t.goal=ns.db.crescendoObjective or "adaptive"
    table.sort(t.rows,function(x,y) return ns.CadenceOrder(x.run,y.run,x.order,y.order,t.goal) end)
    t.best=t.rows[1]
    t.delta=t.best.run.dps-t.normal.dps
    t.page=1
    m.sequence=t
    return t
end
-- Work in explicit batches, with one pending continuation at most.
function ns.CancelResearch()
    local m=ns.maestro
    if m and m.job then
        local j=m.job
        m.job=nil
        if j.timer then j.timer:Cancel() end
    end
end
function ns.Research(kind,step,finish)
    if InCombatLockdown() then return end
    ns.CancelResearch()
    local m=ns.maestro
    local job={kind=kind,count=0}
    m.job=job
    local function work()
        if ns.maestro~=m or m.job~=job then return end
        job.timer=nil
        if InCombatLockdown() then m.job=nil return end
        local result,why,done=step()
        job.count=done or job.count+1
        if result==false then
            job.timer=C_Timer.NewTimer(.01,work)
        else
            m.job=nil
            if result then finish(result) else m.issue=why end
            ns.RefreshStudio()
        end
    end
    work()
    return true
end
function ns.StartTrials(n,seed)
    if InCombatLockdown() then return end
    ns.CancelResearch()
    local m=ns.maestro
    local mix=m.mix or ns.NewMix()
    m.trials=nil
    local left,why=ns.LabSampler(ns.TrialInput(mix,"a"),n,seed)
    if not left then return nil,why end
    local right,err=ns.LabSampler(ns.TrialInput(mix,"b"),n,seed)
    if not right then return nil,err end
    local a,b
    return ns.Research("trials",function()
        local j,k
        a,why,j=left(10)
        if a==nil then return nil,why end
        b,err,k=right(10)
        if b==nil then return nil,err end
        if not a or not b then return false,nil,j or k end
        return {a=a,b=b,delta=b.dps-a.dps,source=mix.source}
    end,function(t) if mix==m.mix then m.trials=t end end)
end

-- Optional sensitivity assumptions belong to this pair of Studio inputs.
-- A new pair or reset drops them without touching observed combat timing.
function ns.TrialTiming(arg)
    if InCombatLockdown() then return end
    local m=ns.maestro
    local t
    if arg~="reset" then
        local miss,dodge,parry,ms=arg:match("^model%s+(%d+)%s+(%d+)%s+(%d+)%s+(%d+)$")
        if not ms then return end
        miss,dodge,parry,ms=tonumber(miss),tonumber(dodge),tonumber(parry),tonumber(ms)
        local total=miss+dodge+parry
        if total>100 or ms>2000 then return end
        t={avoid=total/100,dodge=dodge/100,parry=parry/100,reaction=ms/1000}
    end
    ns.CancelResearch()
    local mix=m.mix or ns.NewMix()
    m.trials,m.sequence,mix.timing=nil,nil,t
    return true
end
function ns.TrialInput(mix,side)
    if not mix.timing then return mix[side] end
    local a=ns.NormalizeMix(mix[side])
    for k,v in pairs(mix.timing) do a[k]=v end
    return a
end

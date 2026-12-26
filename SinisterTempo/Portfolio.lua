-- Search gear, both coatings and one next rank jointly. Each setup has
-- one finalist. Only these finalists are replayed against matched fights.
local _,ns=...
local min,max=math.min,math.max
local coats={"none","instant","deadly"}
local ranks={{"efficient",2,"Improved SS"},{"sliceTalent",3,"Improved SnD"},{"lethality",5,"Lethality"}}
local function nextRank(i,t)
    if not t then return "Current ranks" end
    local k=t[1]
    local v=i.talents[k]
    if not v or v>=t[2] then return end
    if k=="efficient" then
        local discount=v==0 and 3 or 2
        i.strikeCost=(i.strikeCost or (v==0 and 45 or 42))-discount
    end
    i.talents[k]=v+1
    return t[3].." "..(v+1)
end
local function compare(a,b)
    return ns.CadenceOrder(a,b,a.order,b.order,a.goal)
end
local function scored(job,v)
    if not v then return end
    local r=v.run
    v.order,v.goal=#job.final+1,job.goal
    v.taken=v.run.taken
    v.risk,v.clear,v.seconds,v.dps=r.risk,r.clear,r.seconds,r.dps
    job.final[#job.final+1]=v
end
local function evidence(o)
    local list={}
    local f=ns.virtuoso.fights
    for j=#f,1,-1 do
        for _,r in ipairs(f[j].rows) do
            if r.model then
                local x=r.model
                if ns.PairedSetup(x,o.a) and x.level and x.enemy and o.a.enemy and x.enemy==o.a.enemy then
                    local a=ns.NormalizeMix(x)
                    a.pack,a.seconds,a.pulls,a.burstFrom=o.a.pack,o.a.seconds,1,1
                    if o.mode=="boss" then a.hp=o.a.hp end
                    list[#list+1]=a
                end
                break
            end
        end
        if #list>=12 then break end
    end
    return list
end
local function resetRound(job)
    job.j,job.temp=1,{}
end
local function replay(job)
    local f=job.final
    local s=job.samples[job.round]
    if not s then
        local n=job.matched+1
        for _,v in ipairs(f) do
            v.taken=v.taken/n
            v.dps,v.clear,v.seconds,v.risk=v.dps/n,v.clear/n,v.seconds/n,v.risk/n
        end
        table.sort(f,compare)
        job.best=f[1]
        job.delta=job.best.dps-job.base.dps
        job.done=true
        return job
    end
    local v=f[job.j]
    local b=ns.PairedBuild(s,job.origin,v.input)
    if b then job.temp[job.j]=b end
    if b and job.j<#f then job.j=job.j+1 return false end
    -- A rejected model removes this starting point from every candidate.
    if b then
        for k,t in ipairs(job.temp) do
            local row=f[k]
            row.taken=row.taken+t.taken
            row.dps,row.clear=row.dps+t.dps,row.clear+t.clear
            row.seconds,row.risk=row.seconds+t.seconds,row.risk+t.risk
        end
        job.matched=job.matched+1
    else job.rejected=job.rejected+1 end
    job.round=job.round+1
    resetRound(job)
    return false
end
local function search(job)
    local g=job.gear[job.index]
    if not g then
        job.round=1
        resetRound(job)
        return replay(job)
    end
    -- Mixed radix enumeration. A missing off hand only has "none".
    local k=job.k
    local i=ns.NormalizeMix(g.input)
    local hands=(i.off or 0)>0 and 3 or 1
    local talent=nextRank(i,ranks[k%4])
    i.poison=coats[1+math.floor(k/(hands*4))]
    i.offPoison=coats[1+math.floor(k/4)%hands]
    if talent then
        local r=ns.LabRun(i)
        job.tested=job.tested+1
        if r then
            local x={order=k,goal=job.goal,input=i,run=r,gear=g.name,partial=g.partial,talent=talent,
                dps=r.dps,risk=r.risk,clear=r.clear,seconds=r.seconds,taken=r.taken}
            if not job.winner or compare(x,job.winner) then job.winner=x end
        else job.invalid=job.invalid+1 end
    end
    job.k=k+1
    if job.k==12*hands then
        scored(job,job.winner)
        job.winner,job.index,job.k=nil,job.index+1,0
    end
    return false
end
function ns.BuildPortfolio(o)
    if InCombatLockdown() or not o or not o.base or not o.a then return end
    local job={goal=ns.db.crescendoObjective or "adaptive",origin=o.a,mode=o.mode,source=o.source,final={},gear=o.gear,index=1,k=0,matched=0,rejected=0,
        tested=0,invalid=0,samples=evidence(o)}
    job.base={run=o.base,input=o.a,gear="Baseline",talent="Current ranks"}
    scored(job,job.base)
    return job
end
function ns.PortfolioStep(job,budget)
    if InCombatLockdown() or not job or not budget or budget<1 or budget>32 then return end
    if job.done then return job end
    for j=1,budget do
        local result
        if job.round then result=replay(job) else result=search(job) end
        if result then return result end
    end
    return false
end
function ns.StartPortfolio(mode)
    if InCombatLockdown() then return end
    ns.CancelResearch()
    local m=ns.maestro
    m.portfolio=nil
    local o,why=ns.ArsenalRanking(mode)
    if not o then return nil,why end
    local job=ns.BuildPortfolio(o)
    return ns.Research("portfolio",function() return ns.PortfolioStep(job,4) end,
        function(result) m.portfolio=result end)
end
function ns.InvalidatePortfolio()
    local m=ns.maestro
    if not m then return end
    if m.job and m.job.kind=="portfolio" then ns.CancelResearch() end
    m.portfolio=nil
end
function ns.SendPortfolio()
    local o=ns.maestro.portfolio
    if not o or InCombatLockdown() then return end
    local m=ns.NewMix(o.origin,o.source)
    m.b=ns.NormalizeMix(o.best.input)
    return m
end

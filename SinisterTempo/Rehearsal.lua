-- Two independent builds, one encounter. All edits stay in the studio.
local _,ns=...
local max,min,fmt=math.max,math.min,string.format
local function copy(t)
    local c={}
    for k,v in pairs(t) do c[k]=type(v)=="table" and copy(v) or v end
    return c
end
local function normalize(t)
    t.known,t.talents=t.known or {},t.talents or {}
    t.strategy,t.poison=t.strategy or "balanced",t.poison or "none"
    t.offPoison=t.offPoison or t.poison
    t.threshold,t.pulls,t.burstFrom,t.pack=t.threshold or 3,t.pulls or 1,t.burstFrom or 1,t.pack or 1
    t.poisonHit=t.poisonHit or .25*t.main
    t.strike,t.backstab=t.strike or 1.2*t.main,t.backstab or 1.75*t.main
    if not t.evis then
        t.evis={}
        for i=1,5 do t.evis[i]=t.main*(.35+.9*i) end
    end
    t.upgrade,t.first=nil,nil
    return t
end
function ns.NormalizeMix(t) return normalize(copy(t)) end
function ns.NewMix(sample,source)
    if InCombatLockdown() then return end
    if not sample then sample,source=ns.LabSource() end
    local i=normalize(copy(sample))
    local m={a=i,b=copy(i),origin=copy(i),source=source or "Replay",side="b",page=1}
    ns.CancelResearch()
    ns.maestro.trials,ns.maestro.sequence,ns.maestro.portfolio=nil,nil,nil
    ns.maestro.mix=m
    return m
end
local modes={balanced="aggressive",aggressive="survival",survival="balanced"}
local coats={none="instant",instant="deadly",deadly="none"}
local limits={efficient=2,sliceTalent=3,lethality=5}
local discount={[0]=0,3,5}
local function cycle(x,n) return x%n+1 end
function ns.ChangeMix(k)
    if InCombatLockdown() then return end
    ns.CancelResearch()
    ns.maestro.trials,ns.maestro.sequence,ns.maestro.portfolio=nil,nil,nil
    local m=ns.maestro.mix or ns.NewMix()
    local i=m[m.side]
    if k=="a" or k=="b" then m.side=k
    elseif k=="copy" then m[m.side=="a" and "b" or "a"]=copy(i)
    elseif k=="page" then m.page=cycle(m.page,3)
    elseif k=="strategy" then i.strategy=modes[i.strategy]
    elseif k=="threshold" then i.threshold=cycle(i.threshold,5)
    elseif k=="burst" then i.burstFrom=cycle(i.burstFrom,i.pulls)
    elseif k=="poison" or k=="offPoison" then i[k]=coats[i[k]]
    elseif k=="dagger" then
        i.dagger=not i.dagger
        if i.dagger then i.known.backstab=true end
    elseif k=="slice" or k=="blade" then i.known[k]=not i.known[k]
    elseif limits[k] then
        local before=i.talents[k] or 0
        i.talents[k]=(before+1)%(limits[k]+1)
        if k=="efficient" and i.strikeCost then i.strikeCost=i.strikeCost+discount[before]-discount[i.talents[k]] end
    elseif k=="pack" or k=="pulls" then
        local x=cycle(i[k],k=="pack" and 4 or 5)
        for _,t in ipairs({m.a,m.b}) do t[k]=x t.burstFrom=min(t.pulls,t.burstFrom) end
    elseif k=="hp+" or k=="hp-" then
        m.a.hp=max(1,min(1e9,i.hp+(k=="hp+" and 250 or -250)))
        m.b.hp=m.a.hp
    elseif k=="main+" or k=="main-" then
        local delta=max(k=="main+" and 5 or -5,1-i.main,(1-i.backstab)/1.5,1-i.strike)
        i.main,i.strike,i.backstab=i.main+delta,i.strike+delta,i.backstab+1.5*delta
    elseif k=="off+" or k=="off-" then
        i.off=max(0,(i.off or 0)+(k=="off+" and 3 or -3))
        i.offSpeed=i.offSpeed or 1.6
    elseif k=="speed+" or k=="speed-" then
        i.speed=max(.5,min(5,i.speed+(k=="speed+" and .1 or -.1)))
    else return end
    return m
end
function ns.MixResults()
    if InCombatLockdown() then return end
    local m=ns.maestro.mix or ns.NewMix()
    local a,why=ns.LabRun(m.a)
    local b,issue=ns.LabRun(m.b)
    return m,a,b,why or issue
end
-- Marginal value of the next rank, with no assumptions about available
-- points, path prerequisites or the player's planned respec.
function ns.RankTests()
    local base,source=ns.LabSource()
    base.first=nil
    local list={}
    for _,r in ipairs({{"efficient","Improved Sinister Strike"},{"lethality","Lethality"},{"sliceTalent","Improved Slice and Dice"}}) do
        local k,name=r[1],r[2]
        local rank=(base.talents or {})[k]
        if rank==nil and source=="Practice data" then rank=0 end
        if rank and rank<limits[k] then
            base.upgrade={talents={[k]=rank+1}}
            local result=ns.LabCompare(base)
            if result and result.upgrade then
                local u=result.upgrade
                list[#list+1]={name=name,rank=rank+1,dps=u.deltaDps,time=u.deltaSeconds,
                    clear=u.riskKnown and u.clear>=result.base.clear and u.risk<=result.base.risk}
            end
        end
    end
    table.sort(list,function(a,b)
        if a.clear~=b.clear then return a.clear end
        if a.dps==b.dps then return a.name<b.name end
        return a.dps>b.dps
    end)
    return list,source
end
function ns.RehearsalFrame(fight,index)
    local v,m=ns.virtuoso,ns.maestro
    local n=#v.fights
    if n==0 then return end
    m.fight=max(1,min(n,fight or m.fight or 1))
    local f=v.fights[n+1-m.fight]
    if f~=m.selected then m.index,m.selected=1,f end
    m.index=max(1,min(#f.rows,index or m.index))
    local a=ns.apex.last
    local source=m.fight==1 and a and a.rows[m.index]
    local row=f.rows[m.index]
    local sample=row.model or source and source.key==row.key and source.at==row.at and source.model
    return f,row,sample
end

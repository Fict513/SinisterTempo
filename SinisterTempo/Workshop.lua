-- Evaluate the same scenario across complete manually assembled outfits.
-- Candidates never escape the session. No bag scan or equipment changes.
local _,ns=...
function ns.RememberPiece(p)
    local m=ns.maestro
    if not m or InCombatLockdown() or not p.id then return end
    if (p.slot==16 or p.slot==17) and (not m.pieces or not m.pieces[p.slot] or m.pieces[p.slot][1].id~=p.id) then
        ns.InvalidatePortfolio()
    end
    m.pieces=m.pieces or {}
    local list=m.pieces[p.slot] or {}
    for j=#list,1,-1 do if list[j].id==p.id then table.remove(list,j) end end
    table.insert(list,1,p)
    list[4]=nil
    m.pieces[p.slot]=list
    m.ranking=nil
end
local horizons={level=30,dungeon=45,boss=90}
local function scene(sample,mode)
    local i=ns.NormalizeMix(sample)
    i.swingDelay,i.offDelay,i.riposteReady=nil,nil,nil
    i.seconds,i.pulls,i.burstFrom=horizons[mode],1,1
    i.cp,i.energy,i.pack=0,i.maximum or 100,mode=="dungeon" and 3 or 1
    if mode=="boss" then i.hp=1e8 end
    return i
end
local function better(x,y)
    local a,b=x.run,y.run
    if a.risk~=b.risk then return a.risk<b.risk end
    if a.clear~=b.clear then return a.clear>b.clear end
    if a.clear>.999 and a.seconds~=b.seconds then return a.seconds<b.seconds end
    if a.dps~=b.dps then return a.dps>b.dps end
    return x.name<y.name
end
local function add(t,name,i,run,partial)
    if run then t[#t+1]={name=name,input=i,run=run,partial=partial} end
end
local function talent(t,i,k,limit,title)
    local v=i.talents[k]
    if not v or v>=limit then return end
    local a=ns.NormalizeMix(i)
    a.upgrade={talents={[k]=v+1}}
    local c=ns.LabCompare(a)
    if c and c.upgrade then
        a.upgrade=nil
        a.talents[k]=v+1
        if k=="efficient" then a.strikeCost=(a.strikeCost or 45)-(v==0 and 3 or 2) end
        add(t,title.." "..(v+1),a,c.upgrade)
    end
end
local function variants(out,i)
    local coats={"none","instant","deadly"}
    for _,a in ipairs(coats) do
        for _,b in ipairs(coats) do
            if b=="none" or (i.off or 0)>0 then
                local alt=ns.NormalizeMix(i)
                alt.poison,alt.offPoison=a,b
                add(out.coats,a.." / "..b,alt,ns.LabRun(alt))
            end
        end
    end
    table.sort(out.coats,better)
    local t=out.talents
    talent(t,i,"efficient",2,"Improved SS")
    talent(t,i,"sliceTalent",3,"Improved SnD")
    talent(t,i,"lethality",5,"Lethality")
    table.sort(t,better)
end
function ns.ArsenalRanking(mode)
    if InCombatLockdown() then return end
    local m=ns.maestro
    m.ranking=nil
    if not horizons[mode] then return end
    local o={mode=mode,gear={},talents={},coats={},skipped=0}
    local live,why=ns.OutfitResult({})
    if live then
        o.source="Equipped + worksheet"
        o.a=scene(live.a,mode)
        local x,y=o.a.pair:match("^(%d+)/(%d+)$")
        local items=m.pieces or {}
        local main,off=items[16] or {},items[17] or {}
        local set,used={},{}
        for k,p in pairs(m.outfit) do
            if k~=16 and k~=17 then
                if used[p.id] then return nil,"Duplicate item in worksheet" end
                set[k],used[p.id]=p,true
            end
        end
        for j=0,#main do
            for k=0,#off do
                set[16],set[17]=main[j],off[k]
                local a,b=main[j] and main[j].id or tonumber(x),off[k] and off[k].id or tonumber(y)
                if a~=b or j+k==0 then
                    local r=(j+k==0 and not next(set)) and live or ns.OutfitResult(set)
                    if r then
                        local i=scene(r.b,mode)
                        add(o.gear,a.."/"..b,i,ns.LabRun(i),r.stats.partial)
                    else o.skipped=o.skipped+1 end
                else o.skipped=o.skipped+1 end
            end
        end
    elseif ns.apex.sample and ns.apex.sample.pair then return nil,why
    else
        local mix=m.mix or ns.NewMix()
        o.source="Composer / "..mix.source
        o.a=scene(mix.a,mode)
        local b=scene(mix.b,mode)
        add(o.gear,"Build A",o.a,ns.LabRun(o.a))
        add(o.gear,"Build B",b,ns.LabRun(b))
    end
    table.sort(o.gear,better)
    o.best,o.base=o.gear[1],ns.LabRun(o.a)
    if not o.best or not o.base then return nil,"No valid model" end
    variants(o,o.best.input)
    m.ranking=o
    return o
end
function ns.SendRanking(kind)
    local o=ns.maestro.ranking
    if not o or InCombatLockdown() then return end
    local x=kind=="coats" and o.coats[1] or kind=="talents" and o.talents[1] or kind=="gear" and o.best
    if not x then return end
    local m=ns.NewMix(o.a,o.source)
    m.b=ns.NormalizeMix(x.input)
    return m
end

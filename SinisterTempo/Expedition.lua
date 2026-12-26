-- The ledger keeps same-route segments in memory only. Long-term route
-- rates still include turn-ins and downtime. Never label an XP tick a quest.
local _,ns=...
local max,min=math.max,math.min
local recent=setmetatable({},{__mode="k"})
function ns.RouteSplit(a,r,dt,rest)
    local list=recent[a] or {}
    if #list>=40 then table.remove(list,1) end
    list[#list+1]={level=r.mobLevel,xp=r.xp,seconds=dt,combat=r.dt,rest=rest}
    recent[a]=list
end
local function window(list,a,b)
    local n,t,xp,combat,rest=0,0,0,0,0
    for j=a,b do
        local v=list[j]
        n,t,xp,rest=n+1,t+v.seconds,xp+v.xp,rest+v.rest
        combat=combat+(v.combat or 0)
    end
    if n<5 or t<45 or xp<=0 then return end
    return {n=n,rate=3600*xp/t,combat=combat/t,rest=rest/t,other=max(0,t-combat-rest)/t}
end
function ns.Expedition()
    if InCombatLockdown() then return end
    local f=ns.FieldReview()
    local r=ns.journey.active
    if not r or not f.route then return f end
    local list=recent[r] or {}
    local n=#list
    local width=min(20,n>=10 and math.floor(n*.5) or n)
    f.recent=window(list,n-width+1,n)
    if n>=10 then f.prior=window(list,n-2*width+1,n-width) end
    if f.recent and f.prior then f.change=100*(f.recent.rate/f.prior.rate-1) end
    local paired=0
    for _,b in pairs(r.bands) do paired=paired+b.xp end
    f.paired,f.unclassified=paired,max(0,r.xp-paired)
    f.gaps={}
    if f.route.ready then
        for gap,b in pairs(r.bands) do
            if b.n>=5 and b.dt>=45 and f.route.rateBand and b.xp>0 then
                local rate=b.xp*3600/b.dt
                local loss=1-rate/f.route.rateBand
                if loss>=.15 then f.gaps[#f.gaps+1]={level=gap+r.level,n=b.n,loss=loss,rate=rate} end
            end
        end
        table.sort(f.gaps,function(a,b) if a.loss==b.loss then return a.level<b.level end return a.loss>b.loss end)
    end
    if f.remaining and f.rate and f.recent and f.prior then
        -- Not a confidence interval. These are three observed paces.
        f.fast=3600*f.remaining/max(f.rate,f.recent.rate,f.prior.rate)
        f.slow=3600*f.remaining/min(f.rate,f.recent.rate,f.prior.rate)
    end
    if f.quest and f.grind then f.questLead=100*(f.quest/f.grind-1) end
    if f.rest then f.restShare=f.rest/(f.pullTime+f.rest) end
    return f
end

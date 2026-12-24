-- Only the inputs already used by a successful public forecast are eligible.
-- No game API queries for new combat data, saved unit tables or combat events.
local _,ns=...
local limit,nextCapture=24,nil
local actions={strike=1,backstab=2,evis=3,shank=4}
local preferences={[1]="strike",[2]="backstab",[4]="shank"}
local reasons={BUILD=true,WAIT=true,SPEND=true,ENERGY=true}
local playable={strike="BUILD",backstab="BUILD",evis="SPEND",shank="ENERGY"}
local fields={
    "cp","energy","maximum","rate","window","margin","reserve","depth","cadence","calibration",
    "first","noBoot","strike","strikeCost","backstab","backstabCost","evisCost",
    "e2","e3","e4","e5","shank","shankCost","gain","maxGain",
    "hp","minStrike","minBackstab","minShank","min2","min3","min4","min5",
}
local legacyFields=#fields
for _,field in ipairs({"baseline","prior","dying","preference","tickDelay","tickPeriod","tickGain"}) do
    fields[#fields+1]=field
end

local function bounded(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi
end

-- All values are unsigned decimal numbers. A zero attack and zero cost
-- together mean unavailable. No spell IDs, names, timestamps or free text.
local function decode(row)
    if type(row)~="string" or #row>640 then return end
    local legacy=row:sub(1,5)=="TRS1|"
    if not legacy and row:sub(1,5)~="TRS2|" then return end
    local v,i={},0
    for part in (row:sub(6).."|"):gmatch("([^|]*)|") do
        i=i+1
        if i>#fields or #part>17 or not (part:match("^%d+$") or part:match("^%d+%.%d+$")) then return end
        local n=tonumber(part)
        if not bounded(n,0,1000000000) then return end
        v[fields[i]]=n
    end
    if i~=(legacy and legacyFields or #fields) then return end
    if legacy then
        v.baseline,v.prior,v.dying,v.preference=3,0,0,0
        v.tickDelay,v.tickPeriod,v.tickGain=0,0,0
    end
    if v.baseline%1~=0 or v.baseline<2 or v.baseline>5
        or (v.prior~=0 and (v.prior%1~=0 or v.prior<2 or v.prior>5))
        or (v.dying~=0 and v.dying~=1) or (v.preference~=0 and not preferences[v.preference])
        or v.cp>5 or v.cp%1~=0 or v.maximum<=0 or v.maximum>1000 or v.energy>v.maximum
        or v.reserve>v.maximum or v.rate<=0 or v.rate>1000 or v.window>15 or v.margin>=v.window
        or v.depth%1~=0 or v.depth<1 or v.depth>15 or v.cadence<1 or v.cadence>2
        or v.calibration<0.25 or v.calibration>0.6 or v.first%1~=0 or v.first<1 or v.first>4
        or (v.noBoot~=0 and v.noBoot~=1) or v.evisCost<=0 or v.evisCost>v.maximum
        or (v.strike==0 and v.backstab==0) or v.minStrike>v.strike
        or v.minBackstab>v.backstab or v.minShank>v.shank then return end
    for key,id in pairs(actions) do
        if key~="evis" then
            local hit,cost=v[key],v[key.."Cost"]
            if (hit==0)~=(cost==0) or hit>1000000 or cost>v.maximum or (v.first==id and hit==0) then return end
        end
    end
    if v.shankCost>v.energy or v.maxGain>v.maximum or v.gain>v.maxGain
        or (v.shank==0 and v.maxGain>0) or (v.shank>0 and v.gain==0) then return end
    local m={window=v.window,margin=v.margin,reserve=v.reserve,depth=v.depth,
        secondsPerAction=v.cadence,calibration=v.calibration,strictFinish=true,evisCost=v.evisCost,evis={}}
    m.preferredKey=preferences[v.preference]
    if v.tickPeriod~=0 or v.tickDelay~=0 or v.tickGain~=0 then
        if not bounded(v.tickDelay,.01,4) or not bounded(v.tickPeriod,.2,4)
            or v.tickDelay>v.tickPeriod+.001 or v.tickGain<=0 or v.tickGain>v.maximum then return end
        m.tickDelay,m.tickPeriod,m.tickGain=v.tickDelay,v.tickPeriod,v.tickGain
    end
    if v.hp>0 then
        m.hp=v.hp
        m.minimum={strike=v.minStrike,backstab=v.minBackstab,shank=v.minShank,evis={}}
    end
    for cp=2,5 do
        local hit,low=v["e"..cp],v["min"..cp]
        if hit<=0 or hit>1000000 or low>hit then return end
        m.evis[cp]=hit
        if m.minimum then m.minimum.evis[cp]=low end
    end
    local s={cp=v.cp,energy=v.energy,maximum=v.maximum,regen=v.rate,model=m,
        config={fight="level",dagger=v.backstab>0,threshold=v.baseline},
        priorFinish=v.prior~=0 and v.prior or nil,context=v.dying==1 and "dying" or nil,
        short=true,boot=v.noBoot==0,known={},ready={},usable={},low={}}
    -- The recorder already checked eligibility. Restore Energy readiness
    -- from the saved costs without trying to query the character again.
    for key in pairs(actions) do
        if key=="evis" or v[key]>0 then
            local cost=v[key.."Cost"]
            s.known[key],s.ready[key]=true,true
            s.usable[key],s.low[key]=v.energy>=cost,v.energy<cost
            if key=="shank" then
                m.shankDamage,m.shankGain,m.shankMax,m.shankCost=v.shank,v.gain,v.maxGain,cost
            elseif key~="evis" then m[key],m[key.."Cost"]=v[key],cost end
        end
    end
    return s,v.first,legacy
end

local function encode(s,key)
    local m=s.model
    if type(m.evis)~="table" or type(s.config)~="table" or type(s.known)~="table"
        or type(s.usable)~="table" or type(s.low)~="table" or (s.ready~=nil and type(s.ready)~="table")
        or not bounded(m.window,0,15) or not bounded(s.energy,0,1000)
        or (s.lifetime~=nil and not bounded(s.lifetime,0,1000000000)) then return end
    local builder=ns.Builder(s)
    if not builder or not s.known.evis then return end
    local low=m.minimum or {}
    if type(low)~="table" or (m.hp and type(low.evis)~="table") then return end
    local v={cp=s.cp,energy=s.energy,maximum=s.maximum,rate=m.forecastRate or s.routeRegen or s.regen,
        baseline=s.config.threshold,prior=s.priorFinish or 0,dying=s.context=="dying" and 1 or 0,
        preference=actions[m.preferredKey] or 0,tickDelay=m.tickDelay or 0,
        tickPeriod=m.tickPeriod or 0,tickGain=m.tickGain or 0,
        window=math.min(m.window,s.lifetime or m.window),margin=m.margin,reserve=m.reserve or 0,
        depth=m.depth or 5,cadence=m.secondsPerAction or 1,calibration=m.calibration or 0.6,
        first=actions[key],noBoot=s.boot==false and 1 or 0,evisCost=m.evisCost,hp=m.hp or 0,
        strike=0,strikeCost=0,backstab=0,backstabCost=0,shank=0,shankCost=0,gain=0,maxGain=0,
        minStrike=0,minBackstab=0,minShank=0}
    for cp=2,5 do
        v["e"..cp]=m.evis[cp]
        v["min"..cp]=m.hp and low.evis[cp] or 0
    end
    -- A plan establishes the primary builder and Eviscerate. Only save a
    -- second builder when the same cheaper Strike route was actually open.
    local price=m.strikeCost
    local cheap=builder=="backstab" and s.known.strike and (not s.ready or s.ready.strike~=false)
        and bounded(price,0,1000) and bounded(m.backstabCost,0,1000) and price<m.backstabCost
        and ((price>s.energy and s.usable.strike==false and s.low.strike==true)
        or (price<=s.energy and s.usable.strike==true and not s.low.strike))
    if builder=="strike" or (cheap and m.strike) then
        v.strike,v.strikeCost,v.minStrike=m.strike,price,low.strike or 0
    end
    if builder=="backstab" then
        v.backstab,v.backstabCost,v.minBackstab=m.backstab,m.backstabCost,low.backstab or 0
    end
    if m.shankDamage and s.known.shank and s.usable.shank==true and s.ready and s.ready.shank==true then
        v.shank,v.shankCost,v.gain,v.maxGain=m.shankDamage,m.shankCost,m.shankGain,m.shankMax
        v.minShank=low.shank or 0
    end
    local out={"TRS2"}
    for i,name in ipairs(fields) do
        local n=v[name]
        if not bounded(n,0,1000000000) then return end
        -- Tick boundaries can decide whether the last attack fits. Keep
        -- sub-microsecond precision for timing values near a deadline.
        local fmt=(name=="tickDelay" or name=="tickPeriod" or name=="window" or name=="margin")
            and "%.12f" or "%.6f"
        out[i+1]=n%1==0 and tostring(n) or (string.format(fmt,n):gsub(",","."))
    end
    local row=table.concat(out,"|")
    if decode(row) then return row,v.window end
end

function ns.InitScenarios()
    local rows,clean=ns.db.simRows,{}
    if type(rows)=="table" then
        for i=1,limit do
            if decode(rows[i]) then clean[#clean+1]=rows[i] end
        end
    end
    ns.db.simRows=#clean>0 and clean or nil
    nextCapture=nil
end

function ns.CaptureScenario(s,key,reason,now)
    local db=ns.db
    if not db or db.simRecord~=true or type(s)~="table" or type(s.model)~="table"
        or type(s.plan)~="table" or not actions[key] or not reasons[reason] or key~=s.plan.first
        or not bounded(now,0,1e12) or (nextCapture and now<nextCapture)
        or (InCombatLockdown and not InCombatLockdown()) then return end
    local row,window=encode(s,key)
    if not row then return end
    local rows=db.simRows or {}
    if #rows>=limit then table.remove(rows,1) end
    rows[#rows+1]=row
    db.simRows,nextCapture=rows,now+math.max(2,window)
    return true
end

-- Only decoded copies reach this path. A budget fallback must shorten
-- every route before the production selector sees the candidates.
local function compare(s)
    for pass=1,2 do
        local plans={}
        for cp=2,5 do
            local p=ns.PlanHorizon(s,cp)
            if not p then return end
            if p.limited then break end
            plans[cp]=p
        end
        if plans[5] then
            ns.SelectFinisher(s,s.priorFinish,plans)
            if not s.selectedPlan then return end
            plans.adaptive=s.selectedPlan
            return plans,pass==2
        end
        if s.model.depth<=5 then return end
        s.model.depth=5
    end
end

local policies={2,3,4,5,"adaptive"}
function ns.SimulationReport(rows)
    rows=rows or (ns.db and ns.db.simRows) or {}
    local r={count=0,skipped=0,limited=0,legacy=0,total={},changes={},finishes={},chosen={},best=0}
    for _,k in ipairs(policies) do r.total[k],r.changes[k],r.finishes[k]=0,0,0 end
    for cp=2,5 do r.chosen[cp]=0 end
    for i=1,limit do
        local row=rows[i]
        if row~=nil then
            local s,first,legacy=decode(row)
            local plans,limited
            if s then plans,limited=compare(s) end
            if plans then
                r.count=r.count+1
                if limited then r.limited=r.limited+1 end
                if legacy then r.legacy=r.legacy+1 end
                local choice=plans.adaptive.threshold
                r.chosen[choice]=r.chosen[choice]+1
                for _,k in ipairs(policies) do
                    local plan=plans[k]
                    r.total[k]=r.total[k]+plan.damage
                    if plan.finish then r.finishes[k]=r.finishes[k]+1 end
                    if actions[plan.first]~=first then r.changes[k]=r.changes[k]+1 end
                end
            else r.skipped=r.skipped+1 end
        end
    end
    for cp=2,5 do r.best=math.max(r.best,r.total[cp]) end
    r.bestAll=math.max(r.best,r.total.adaptive)
    return r
end

function ns.PrintSimulation(r)
    print(("Sinister Tempo   %d comparable snapshots, %d skipped. Projected damage. DPS is not measured."):format(r.count,r.skipped))
    if r.count==0 then return print("Use /stempo sim on and collect readable combat forecasts first.") end
    if r.limited>0 then print(("Five-action budget fallback on %d snapshots."):format(r.limited)) end
    if r.legacy>0 then
        print(("%d legacy windows may overlap. Assumed 3 CP, no prior preference or Energy ticks."):format(r.legacy))
    end
    print("Short fights   Total   Gap from highest total   Possible kills   First prompt changes")
    for _,k in ipairs(policies) do
        print(("%s   %.1f   %.1f   %d   %d/%d"):format(k=="adaptive" and "Adaptive" or k.." CP",
            r.total[k],r.bestAll-r.total[k],r.finishes[k],r.changes[k],r.count))
    end
    print(("Adaptive choices   2 CP %d   3 CP %d   4 CP %d   5 CP %d"):format(unpack(r.chosen,2,5)))
    print("An earlier kill can lower the total. A prompt change says nothing about what you cast.")
end

-- Shadow comparisons never enter SavedVariables. Hold only paired damage
-- estimates and opening agreement, never the snapshot or a target identifier.
local shadow,shadowLimit=nil,32
function ns.ResetShadow()
    shadow={skipped=0}
end
ns.ResetShadow()

local function shadowPlans(s,baseline)
    if s.config.autoFinish then
        -- The live optimizer has already compared these. An incomplete
        -- search falls back to locked, which supplies no evidence here.
        if s.selectedPlan==s.plan then return s.fixedPlan,s.plan end
        return
    end
    if s.plan.threshold~=baseline then return end
    local plans={[baseline]=s.plan}
    for cp=2,5 do
        if cp~=baseline then
            local p=ns.PlanHorizon(s,cp)
            if p and p.limited then return end
            plans[cp]=p
        end
    end
    -- The selector writes to this private result, never the live choice.
    local copy={config=s.config,context=s.context,cp=s.cp,usable=s.usable}
    ns.SelectFinisher(copy,s.priorFinish,plans)
    return s.plan,copy.selectedPlan
end

function ns.ShadowObserve(s,key,reason,now)
    if not bounded(now,0,1e12) or (shadow.nextAt and now<shadow.nextAt)
        or type(s)~="table" or type(s.plan)~="table" or s.planAt~=now or s.plan.first~=key
        or not actions[key] or reason~=playable[key] or s.planSuperseded
        or not s.valid or not s.short or s.melee~=true or s.busy or s.stealth or s.confirmEnergy
        or s.controlled or s.defense or s.interruptible or s.switchLeft or s.pooling
        or not s.known or not s.known[key] or not s.usable or s.usable[key]~=true
        or not s.low or s.low[key] or (s.ready and s.ready[key]==false)
        or not InCombatLockdown or not InCombatLockdown() then return end
    local cfg,m=s.config,s.model
    if type(cfg)~="table" or cfg.fight~="level" or cfg.preset~="normal" or cfg.strategy~="balanced"
        or cfg.held or not cfg.adaptive or type(m)~="table" or not m.strictFinish or not ns.db
        or not bounded(cfg.threshold,2,5) or cfg.threshold%1~=0 or cfg.threshold~=ns.db.threshold
        or not bounded(s.cp,0,5) or s.cp%1~=0 or not bounded(m.window,0,15)
        or not bounded(s.maximum,1,1000) or not bounded(s.energy,0,s.maximum)
        or not bounded(m[key.."Cost"],0,s.energy) or m[key.."Cost"]<=0
        or (s.lifetime~=nil and not bounded(s.lifetime,0,1e9)) then return end
    local window=math.min(m.window,s.lifetime or m.window)
    if not bounded(m.margin,0,window) or window<=m.margin then return end
    if shadow.baseline~=cfg.threshold then
        ns.ResetShadow()
        shadow.baseline=cfg.threshold
    end
    local fixed,auto
    if not s.plan.limited then fixed,auto=shadowPlans(s,cfg.threshold) end
    -- A possible kill ends a route early, making raw totals misleading.
    if not fixed or not auto or fixed.threshold~=cfg.threshold or fixed.finish or auto.finish
        or fixed.limited or auto.limited or not bounded(fixed.damage,0,1e9)
        or not bounded(auto.damage,0,1e9) or fixed.damage==0 or auto.damage==0 then
        shadow.skipped=shadow.skipped+1
        shadow.nextAt=now+2
        return
    end
    -- Switching targets does not restore the Energy this route spends.
    shadow.nextAt=now+math.max(2,window)
    if #shadow==shadowLimit then table.remove(shadow,1) end
    shadow[#shadow+1]={fixed=fixed.damage,auto=auto.damage,changed=fixed.first~=auto.first}
    return true
end

function ns.ShadowReport()
    local r={count=0,skipped=0,fixed=0,auto=0,wins=0,losses=0,changes=0}
    local baseline=ns.db.threshold
    if baseline==shadow.baseline then
        r.count,r.skipped=#shadow,shadow.skipped
        for _,v in ipairs(shadow) do
            r.fixed,r.auto=r.fixed+v.fixed,r.auto+v.auto
            if v.changed then r.changes=r.changes+1 end
            if v.auto>v.fixed*1.025 then r.wins=r.wins+1
            elseif v.auto<v.fixed*.975 then r.losses=r.losses+1 end
        end
    end
    print(("Session   Adaptive vs locked %d CP   %d matched windows   %d skipped since reset"):format(
        baseline,r.count,r.skipped))
    if r.count>0 then
        print(("Projected damage   Adaptive %.1f   Locked %.1f   Adaptive ahead %d   Behind %d   Close %d   Different openings %d"):format(
            r.auto,r.fixed,r.wins,r.losses,r.count-r.wins-r.losses,r.changes))
    end
    if r.count>=12 and r.wins*3>=r.count*2 and r.auto>=r.fixed*1.03 then
        r.favorsAdaptive=true
        print(ns.db.autoFinish and "These forecasts favor the active adaptive setting."
            or "These forecasts favor adaptive finishers. To try them, use /stempo finishers auto.")
    else
        print("No clear advantage yet. Need at least 12 matched short Balanced leveling windows and a consistent lead.")
    end
    print("Forecasts only. Possible kills and incomplete pairs are excluded. No DPS measurement or setting changes.")
    return r
end

function ns.ScenarioCommand(arg)
    local cmd=(arg or ""):lower():match("^%s*(.-)%s*$")
    local db=ns.db
    if cmd=="report" or cmd=="clear" then
        if InCombatLockdown and InCombatLockdown() then return print("Wait until combat ends.") end
        if cmd=="report" then return ns.PrintSimulation(ns.SimulationReport()) end
        db.simRows=nil
        print("Sinister Tempo   Cleared saved simulator snapshots.")
    elseif cmd=="on" or cmd=="off" then
        ns.SetSimulationRecording(cmd=="on")
    else
        print("/stempo sim on, off, report or clear")
    end
    print(("Sinister Tempo   Recording %s   %d/%d saved snapshots"):format(db.simRecord and "on" or "off",#(db.simRows or {}),limit))
end

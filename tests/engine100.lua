local create=dofile("tests/client.lua")
local w=create("ROGUE",{fight="level",levelDirect=true,threshold=2,margin=.2,levelKick="heals",burst=false,dagger=false})
local e,ns=w.env,w.ns
w.cp,w.energy=1,85
w.learned[53],w.cost[53]=true,60
w.learned[1766],w.cost[1766]=true,25
w.learned[6774],w.cost[6774]=true,25
w.learned[13877],w.cost[13877]=true,25
w.learned[13750],w.learned[14177]=true,true
e.UnitHealth=function() return 100 end
e.UnitHealthMax=function() return 100 end
e.UnitClassification=function() return "normal" end
e.UnitIsPlayer=function() return false end
e.UnitLevel=function() return 32 end
e.UnitIsUnit=function(a,b) return a=="targettarget" and b=="player" end
e.UnitGUID=function() return "Creature-0-0-0-0-510-abcd" end
e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
e.C_Secrets.ShouldUnitStatsBeSecret=function() return w.restricted or false end
e.UnitDamage=function() return 50,70,10,20 end
e.UnitAttackSpeed=function() return 2,1.5 end
e.GetCritChance=function() return 12 end
e.C_Spell.GetSpellDescription=function(id)
    if id==1752 then return "Deals 20 damage in addition to your normal weapon damage." end
    if id==53 then return "Does 150% weapon damage plus 30." end
    if id==2098 then return "1 point: 30-40 damage\n2 points: 120-150 damage\n3 points: 300-350 damage\n4 points: 510-520 damage\n5 points: 800-850 damage" end
end
w.login()
local function plan(s,life)
    s.lifetime=life
    ns.PrepareOptimizer(s,nil,nil,w.time)
    local k,r,d=ns.Choose(s)
    k,r,d=ns.RefineChoice(s,k,r,d)
    k,r,d=ns.Coordinate(s,k,r,d,w.time)
    local cp,energy,threshold=s.cp,s.energy,ns.FinishAt(s)
    k,r,d=ns.EvaluateRoutes(s,k,r,d,w.time)
    assert(cp==s.cp and energy==s.energy and threshold==ns.FinishAt(s))
    local p=s.encounterPlan
    if p then
        assert(p.steps[1]==k and p.times[1]==0 and #p.steps==#p.times)
        assert(p.safeCount>=1 and p.safeCount<=#p.steps and p.timedCount>=1 and p.timedCount<=p.safeCount)
        for i=1,p.safeCount do assert(p.earliest[i]<=p.times[i] and p.times[i]<=p.latest[i]) end
        for i=2,#p.steps do assert(p.times[i]>p.times[i-1] and p.times[i]<p.seconds) end
    end
    return p,k,r,d
end
local function field(hp,life,gap)
    local s=ns.Snapshot()
    s.targetHP,s.chain=hp,true
    s.nextPull={hp=700,life=10,gap=gap or .6,count=4}
    if life<=2.5 then
        s.swingDelay,s.context,s.pace,s.closeCost=.3,"dying","closing",40
        s.model.hp=hp
        s.model.minimum={strike=70,evis={30,120,300,510,800}}
    end
    return s
end
-- A missed opener keeps the old points. Only the current action agrees.
local p=assert(plan(ns.Snapshot(),20))
assert(p.steps[2]=="evis" and p.safeCount==1)
w.cp,w.energy=0,90
p=assert(plan(ns.Snapshot(),20))
assert(p.steps[2]=="strike" and p.steps[3]=="evis" and p.safeCount==2 and p.timedCount==2)
assert(p.branches>=6 and p.earliest[2]==1 and p.latest[2]==1)
p=assert(plan(ns.Snapshot(),1.4))
assert(#p.steps==2 and p.safeCount==1) -- Shorter lifetime loses the second step.
local rate=ns.BonusRate
ns.BonusRate=function(id) if id==1752 then return .5,8 end end
p=assert(plan(ns.Snapshot(),20))
assert(p.safeCount==1 and p.bonus==.5 and p.steps[2]=="strike")
ns.BonusRate=rate
w.cp,w.energy=2,80
p=assert(plan(ns.Snapshot(),20))
assert(p.steps[1]=="evis" and p.safeCount==1)

-- After a point-neutral Shank the builder still agrees but its wait does
-- not. Avoiding the second attack invalidates the third-slot finisher.
w.cp,w.energy=1,20
local gain=ns.Snapshot()
gain.known.shank,gain.ready.shank,gain.usable.shank,gain.boot=1329549,true,true,false
gain.model.shankDamage,gain.model.shankCost,gain.model.shankGain,gain.model.shankMax=50,10,20,35
gain.shankGain,gain.shankMinGain=35,20
gain.low.strike,gain.usable.strike,gain.low.evis,gain.usable.evis=true,false,true,false
p=assert(plan(gain,12))
assert(p.steps[1]=="shank" and p.steps[2]=="strike" and p.steps[3]=="evis")
assert(p.safeCount==2 and p.timedCount==1 and p.earliest[2]==1 and p.latest[2]==3)

-- A measured low-roll swing may buy a faster next pull. Run the live
-- priority chain, including the closing plan that already has a kill.
w.cp,w.energy=1,80
local s=field(20,1.5)
local k,r,d
p,k,r,d=plan(s,1.5)
assert(p and k=="strike" and r=="SAVE" and d=="MOMENTUM_SAVE")
local c=assert(p.chain)
assert(c.applied and c.stable and c.choice=="save" and c.branches>=4 and c.saved>1)
assert(c.current==.3 and c.energy==89 and c.left==83 and c.steps[1]=="strike" and c.steps[2]=="strike")
assert(#c.currentSteps==0 and c.total==c.current+c.gap+c.next and c.total<c.baseline)
assert(p.safeCount==1 and not s.plan and not s.routes and math.abs(s.momentumWake-.35)<1e-6)
ns.PrintRoutes(s)
assert(table.concat(w.logs):find("Two pulls") and table.concat(w.logs):find("Next target from zero points"))
local replay=assert(plan(field(20,1.5),1.5)).chain
assert(replay.total==c.total and replay.baseline==c.baseline and replay.saved==c.saved)
assert(table.concat(c.steps)==table.concat(replay.steps) and table.concat(c.times)==table.concat(replay.times))
s=field(20,1.5)
s.chain=nil -- A confirmed pair outlives the legacy eight-second cue.
p,k,r,d=plan(s,1.5)
assert(p.chain.applied and d=="MOMENTUM_SAVE")

-- No clock, weak evidence, pressure, a locked spend or any hard priority
-- must override the two-target comparison.
for _,mutate in ipairs({
    function(x) x.swingDelay=nil end,
    function(x) x.swingDelay=2 end,
    function(x) x.model.mainSwingLow=20 end,
    function(x) x.model.calibration=.3 end,
    function(x) x.nextPull.count=2 end,
    function(x) x.nextPull.gap=8.1 end,
    function(x) x.nextPull.hp=nil end,
    function(x) x.nextPull.life=0 end,
    function(x) x.nextPull=nil end,
    function(x) x.playerLife=1 end,
    function(x) x.pressure=w.time+.25 end,
    function(x) x.ccRisk=true end,
    function(x) x.poolCost,x.poolAt=25,w.time+.3 end,
    function(x) x.threatCost,x.threatDelay=25,.7 end,
    function(x) x.environment="party" end,
    function(x) x.controlled=true end,
    function(x) x.confirmEnergy=true end,
    function(x) x.actionDeadline=w.time+.1 end,
    function(x) x.interruptible,x.healing,x.ready.kick,x.usable.kick=true,true,true,true end,
}) do
    s=field(20,1.5)
    mutate(s)
    p,k,r,d=plan(s,1.5)
    assert(d~="MOMENTUM_SAVE" and not s.momentumWake)
end
w.cp=2
p,k,r=plan(field(20,1.5),1.5)
assert(p and p.chain and k=="evis" and r=="SPEND" and not p.chain.applied)
w.cp,w.energy=1,100
p,k,r=plan(field(20,1.5),1.5)
assert(r=="BUILD")
w.energy=80

-- The next pull inherits the original tick phase and outstanding GCD.
s=field(300,4)
s.model.tickDelay,s.model.tickPeriod,s.model.tickGain=.5,2,20
c=assert(plan(s,4)).chain
assert(c.left==25 and c.energy==25 and c.times[1]>0)
assert(math.abs(c.current+c.gap+c.times[1]-2.5)<1e-6)
assert(c.steps[1]=="strike" and c.steps[2]=="strike" and c.steps[3]=="evis")
c=assert(plan(field(100,4,.2),4)).chain
assert(c.lock>0 and c.times[1]==c.lock)
assert(math.abs(c.current+c.gap+c.times[1]-1)<1e-6)
s=field(300,4)
s.nextPull.hp=nil
c=assert(plan(s,4)).chain
assert(c and not c.hp and not c.applied)
local checked,compared,held=0,0,0
for cp=0,2 do
    w.cp=cp
    for energy=40,100,5 do
        w.energy=energy
        for _,gap in ipairs({0,.1,.6,1,2,4.9,8}) do
            for _,hp in ipairs({20,180,360,500}) do
                local life=math.max(1.5,hp/80)
                s=field(hp,life,gap)
                s.model.tickDelay,s.model.tickPeriod,s.model.tickGain=.5,2,20
                p,k,r,d=plan(s,life)
                checked=checked+1
                if cp==2 then assert(k=="evis" and r=="SPEND") end
                c=p and p.chain
                if c then
                    compared=compared+1
                    assert(c.energy>=0 and c.energy<=100 and c.ending>=0 and c.ending<=100)
                    assert(c.current+c.gap+c.next==c.total and c.total<=c.baseline and c.gap==gap)
                    assert(c.steps[1]=="strike" and c.times[1]>=c.lock)
                    for i=2,#c.steps do assert(c.times[i]>=c.times[i-1]+1-1e-6) end
                end
                if d=="MOMENTUM_SAVE" then
                    held=held+1
                    assert(cp<2 and hp==20 and c.applied and c.stable and c.saved>s.momentumWake)
                end
            end
        end
    end
end
assert(checked==1092 and compared>1000 and held>0)
w.cp,w.energy=1,80
for _,goal in ipairs({"safe","dps"}) do
    w.command("goal "..goal)
    p=plan(field(300,4),4)
    assert(not p or not p.chain)
end
w.command("goal xp")
w.command("dagger on")
w.cp,w.energy=1,60
s=field(300,3.75)
p,k,r,d=plan(s,3.75)
assert(k=="strike" and r=="BUILD" and d=="MOMENTUM_BUILD")
assert(p.chain.applied and p.chain.choice=="builder" and p.chain.saved>1 and p.chain.stable)
assert(s.plan.first==k and s.planSuperseded and not s.routes and ns.FinishAt(s)==2)
w.command("dagger off")
w.command("burst on")
w.energy=85
s=field(300,9)
s.cooldownDurations={blade=120}
p,k=plan(s,9)
c=assert(p.chain)
assert(k=="blade" and c.blade>0 and c.cooldowns.blade>0)
assert(math.abs(c.blade+c.current+c.gap-15)<1e-6 and math.abs(c.cooldowns.blade+c.current+c.gap-120)<1e-6)
assert(not table.concat(c.steps):find("blade"))
w.command("long")
w.command("burst on")
w.command("dagger off")
w.cp,w.energy,w.poor[1752],w.poor[2098]=1,32,true,true
w.expires,w.auraID=w.time+9,6774
w.event("UNIT_AURA","player")
local function boss(d)
    local s=ns.Snapshot()
    s.environment,s.cooldownDurations="raidBoss",d
    return s
end
local verified={blade=120,rush=300,cold=180}
-- Only a previously admitted cooldown with observed duration may repeat.
p=assert(plan(boss(),350))
assert(p.complete and p.seconds==350 and p.reuses==0)
p=assert(plan(boss({blade=0,rush=math.huge,cold=0}),350))
assert(p.reuses==0)
local plain=assert(plan(boss(),180))
local extended=boss()
extended.model.sliceScale=1.15
local longer=assert(plan(extended,180))
assert(longer.renewals<plain.renewals)
p=assert(plan(boss(verified),350))
assert(p.complete and p.reuses==3 and p.downtime==0 and #p.steps<=384)
local seen={}
for i,key in ipairs(p.steps) do
    if verified[key] then
        if seen[key] then assert(p.times[i]>=seen[key]+verified[key]) end
        seen[key]=p.times[i]
    end
end
assert(seen.rush>=300 and seen.blade>=240 and not seen.cold)
s=boss(verified)
s.ccRisk=true
p=plan(s,350)
assert(not p or not table.concat(p.steps):find("blade"))
s=boss(verified)
s.ready.blade,s.usable.blade=false,false
p=assert(plan(s,350))
assert(not table.concat(p.steps):find("blade") and p.reuses<=1)
w.command("kick predictive")
s=boss(verified)
s.interruptible,s.healing,s.ready.kick,s.usable.kick=true,true,true,true
p,k=plan(s,350)
assert(not p and k=="kick")
p=assert(plan(boss(verified),1000))
assert(not p.complete and p.seconds==360 and #p.steps<=384)
s=boss(verified)
s.playerLife=40
p=assert(plan(s,350))
assert(p.pressure and not p.complete and p.seconds<40 and p.reuses==0)
w.expires=w.time+15
w.cp,w.energy,w.poor[1752],w.poor[2098]=5,85,false,false
w.cooling[13877]=true
w.event("UNIT_AURA","player")
s=boss(verified)
s.regen=35 -- Synthetic funding for a second five-point finisher.
p=assert(plan(s,350))
assert(p.steps[1]=="cold" and p.steps[2]=="evis" and p.reuses==1)
for i,move in ipairs(p.steps) do
    if move=="cold" then assert(p.steps[i+1]=="evis" and (i==1 or p.times[i]>=180)) end
end
w.restricted=true
w.event("ADDON_RESTRICTION_STATE_CHANGED")
assert(not plan(ns.Snapshot(),18))
assert(w.protectedOps+w.forbiddenCalls==0)
print(("Momentum engine passed opening branches, timing, verified cooldown reuse and %d field cases (%d comparisons, %d supported holds)."):format(checked,compared,held))

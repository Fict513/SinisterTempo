local create=dofile("tests/client.lua")
local function world(auto,threat)
    local w=create("ROGUE",{autoMode=auto,adaptive=true,dagger=true,threshold=3,
        fight="level",levelDirect=true,burst=false,goal="dps"})
    local n,e=w.ns,w.env
    w.hp,w.energy,w.cp,w.mob,w.weapon=1000,50,2,572,801
    w.learned[1766],w.cost[1766]=true,25
    w.learned[53],w.cost[53],w.poor[53]=true,60,true
    e.IsInInstance=function() return false,"none" end
    e.IsInGroup=function() return false end
    e.UnitIsTapDenied=function() return false end
    e.UnitIsPlayer=function() return false end
    e.UnitPlayerControlled=function() return false end
    e.UnitLevel=function() return 29 end
    e.UnitIsBossMob=function() return false end
    e.UnitClassification=function() return "normal" end
    e.UnitGUID=function() return "Creature-0-1-1-1-"..w.mob.."-01" end
    e.UnitHealthMax=function() return 1000 end
    e.UnitHealth=function(u) return u=="player" and 1000 or w.hp end
    e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
    e.C_Secrets.ShouldUnitStatsBeSecret=function() return w.hidden or false end
    e.UnitDamage=function() assert(not w.hidden) return 50,70,10,20 end
    e.UnitAttackSpeed=function() return 2,1.5 end
    e.GetCritChance=function() return 10 end
    e.Enum.ItemWeaponSubclass,e.Enum.ItemClass={Dagger=15},{Weapon=2}
    e.GetInventoryItemID=function(_,slot) if slot==16 then return w.weapon end end
    e.C_Item={GetItemInfoInstant=function(id) return id,"","","INVTYPE_WEAPON",1,2,15 end}
    e.C_UnitAuras.GetUnitAuras=function() return w.hiddenCC and w.secret or {} end
    e.C_Spell.GetSpellDescription=function(id)
        if id==1752 then return "Deals 20 damage in addition to your normal weapon damage." end
        if id==53 then return "Deals 150% weapon damage plus 15." end
        if id==2098 then return "1 point: 50 damage\n2 points: 100 damage\n3 points: 240 damage\n4 points: 260 damage\n5 points: 290 damage" end
    end
    local render=n.Render
    n.Render=function(s,k,r,...)
        w.s,w.k,w.r=s,k,r
        return render(s,k,r,...)
    end
    function w.drop(dt,hp)
        w.step(dt)
        w.hp=hp
        w.event("UNIT_HEALTH","target")
    end
    function w.open()
        w.alive,w.hp,w.energy,w.cp=true,1000,threat and 70 or 50,2
        w.poor[53]=not threat
        w.event("PLAYER_TARGET_CHANGED")
        local loss=threat and 50 or 100
        for i=1,3 do w.drop(.5,1000-i*loss) end
    end
    w.login()
    w.open()
    return w,n
end

-- Predicting a possible heal takes two actual observations. This decision
-- is earlier than Hunt's 850 ms reserve. A real cast still wins immediately.
local function heal(w)
    w.targetCast,w.castID,w.castStarted,w.castEndMs,w.noKick="Heal",2054,w.time*1000,(w.time+1)*1000,false
    w.event("UNIT_SPELLCAST_START","target")
    assert(w.k=="kick" and w.r=="INTERRUPT" and not w.s.outlook)
    w.targetCast=nil
    w.event("UNIT_SPELLCAST_STOP","target")
end
local w,n=world(true,true)
for i=1,2 do
    assert(not w.s.outlook or not w.s.outlook.changed)
    w.drop(1.2,780)
    heal(w)
    w.step(.5)
    w.hp,w.alive=0,false
    w.event("UNIT_HEALTH","target")
    w.open()
end

local reserve=assert(w.s.outlook)
assert(w.k=="strike" and w.r=="BUILD" and reserve.changed and reserve.reserve)
assert(reserve.energy[1]==30 and reserve.points[1]==3 and #reserve.steps==1)
assert(math.abs(w.s.threatDelay-1.2)<.0001 and w.s.threatCost==25)
assert(not w.s.plan and not w.s.encounterPlan and not w.s.routes and w.s.planSuperseded)
w.command("why")
assert(w.logs[#w.logs]:find("possible Kick"))
w.command("foresight")
assert(w.logs[#w.logs]:find("30 Energy, 3 CP"))
local s=w.s
local function choice()
    return n.OutlookChoice(s,"backstab","BUILD",nil,w.time)
end
local function keep() assert(choice()=="backstab") end
s.kickBlocked=true keep() s.kickBlocked=nil
s.ready.kick=false keep() s.ready.kick=true
s.threatDelay=.4 keep()
s.threatDelay=nil s.threatCost=nil
s.phaseDeadline=w.time+2.7
s.energy=65
assert(choice()=="strike")
assert(math.abs(s.planExpiry-(w.time+.35))<1e-6) -- preserve the earlier Kick recheck
assert(s.outlook.finish==1 and #s.outlook.steps==2 and s.outlook.steps[2]=="evis")
assert(s.outlook.points[2]==0 and s.outlook.energy[2]==0 and s.outlook.paths==4)
assert(not n.OutlookWhy(s,"kick","INTERRUPT"):find("timing"))
local m=s.model
m.tickDelay,m.tickPeriod,m.tickGain=.8,2,20
assert(choice()=="strike" and s.outlook.finish==1 and s.outlook.energy[2]==10)
m.tickDelay=1.9
assert(choice()=="strike" and math.abs(s.outlook.finish-1.9)<.001)
s.phaseDeadline=w.time+2.12
keep() -- next tick lands too late for the reaction margin
m.tickPeriod=nil keep()
m.tickDelay,m.tickGain=nil,nil
s.phaseDeadline,s.planExpiry,s.phaseBurst=nil,nil,w.time+2.7
assert(choice()=="strike" and math.abs(s.planExpiry-(w.time+1.4))<1e-6)
s.phaseDeadline,s.phaseBurst=w.time+2.7,nil
s.short,s.cp,s.cost,s.usable.slice=false,3,{slice=25},true
s.sliceLeft=4
keep() -- a spend would strand the renewal
s.sliceLeft=9
assert(choice()=="strike")
s.short,s.cp,s.cost=true,2,nil
s.phaseDeadline=w.time+1.1
s.chain=nil
m.evis[2]=170
keep() -- locked finish threshold
s.config.autoFinish=true
local k,r,d=choice()
assert(k=="evis" and r=="SPEND" and d=="OUTLOOK_SPEND")
n.OutlookObserve(s,k,"CONFIRM",w.time)
assert(not s.outlook and not s.dynamicFinish)
k,r,d=choice()
n.OutlookObserve(s,k,r,w.time)
assert(s.dynamicFinish==2 and n.db.threshold==3)
s.config.autoFinish,s.dynamicFinish=false,nil
s.phaseDeadline=w.time+2.7
for _,flag in ipairs({"stealth","busy","switchOnly","switchLeft","interruptible","castActive","controlled",
    "targetControl","ccRisk","damageImmune","defense","pressure","threatWarning","pressureHold","phaseHold",
    "focusRisk","kickReserved","escapeCost","extraRisk","mechanic","protectSlice","actionDeadline","afterKick",
    "confirmEnergy","recheck","follow","rearBlocked","tickUncertain","capRisk","huntRoute","pooling"}) do
    local old=s[flag]
    s[flag]=true
    assert(choice()=="backstab" and not s.outlook,flag)
    s[flag]=old
end
for key,value in pairs({preset="boss",strategy="finish",fight="short",autoMode=false,adaptive=false,held=true}) do
    local old=s.config[key]
    s.config[key]=value
    keep()
    s.config[key]=old
end
s.controlRisk=nil keep() s.controlRisk=false
s.fightCount=2 keep() s.fightCount=nil keep() s.fightCount=1
s.ready.strike=false keep() s.ready.strike=nil
s.usable.strike=false keep() s.usable.strike=true
s.low.strike=true keep() s.low.strike=nil
s.energy=0/0 keep() s.energy=65
m.strikeCost=math.huge keep() m.strikeCost=40
m.budget=1 keep() m.budget=nil
s.cp=1.5 keep() s.cp=2
s.phaseDeadline=w.time-1 keep() s.phaseDeadline=w.time+2.7
s.enemyID=373 keep() s.enemyID=w.mob
n.CurrentPull().spentCP=s.cp keep() n.CurrentPull().spentCP=nil
assert(choice()=="strike")
assert(n.OutlookChoice(s,"backstab","BUILD","CARRY",w.time)=="backstab")
assert(n.OutlookChoice(s,"kick","INTERRUPT",nil,w.time)=="kick")
assert(w.protectedOps+w.forbiddenCalls==0)
local off=world(false,true)
assert(not off.s.outlook and off.ns.OutlookStatus().checked==0)

-- Cross-check projected balances independently using the HUD funding meter.
local matrix,planner=world(true,true)
local live=matrix.s
local compared,changes=0,0
for cp=1,2 do
    for energy=40,100,5 do
        live.energy,live.cp,live.usable.backstab,live.low.backstab=energy,cp,energy>=60,energy<60
        for tick=0,4 do
            local model=live.model
            if tick==0 then model.tickDelay,model.tickPeriod,model.tickGain=nil,nil,nil
            else model.tickDelay,model.tickPeriod,model.tickGain=tick*.5,2,20 end
            for _,span in ipairs({1.1,2.1,4.25,7.8}) do
                live.phaseDeadline=matrix.time+span
                local first,reason=planner.OutlookChoice(live,"backstab",energy<60 and "WAIT" or "BUILD",nil,matrix.time)
                local p=live.outlook
                if p then
                    compared=compared+1
                    if p.changed then
                        changes=changes+1
                        assert(first=="strike" and p.times[1]==0 and live.usable[first] and reason=="BUILD" and p.finish)
                    end
                    local at,balance,points=0,energy,cp
                    for i,move in ipairs(p.steps) do
                        local t=p.times[i]
                        assert(t+model.margin<math.min(live.lifetime,span) and (i==1 or t-at>=1))
                        local income=planner.FundingAt(live,0,t)-planner.FundingAt(live,0,at)
                        balance=math.min(live.maximum,balance+income)-model[move.."Cost"]
                        points=move=="evis" and 0 or points+1
                        assert(balance>-.001 and math.abs(balance-p.energy[i])<.001 and points==p.points[i])
                        at=t
                    end
                end
            end
        end
    end
end
assert(changes>0 and compared>changes and matrix.protectedOps+matrix.forbiddenCalls==0)

-- Use real combat events and kills for the calibration set.
local function kill(w,seconds,condition)
    w.open()
    w.drop(.5,600)
    local n=w.ns
    local a=assert(n.CurrentPull())
    local sample=assert(a.outlookSample)
    assert(math.abs(sample.life-3)<1e-6)
    if condition~="passive" then w.event("UNIT_SPELLCAST_SUCCEEDED","player","builder",1752) end
    if condition=="mixed" then a.mixed=true end
    if condition=="identity" then w.mob=w.mob+1 end
    if condition=="healed" then w.drop(.1,610) end
    w.drop(seconds*.5,300)
    w.step(seconds*.5)
    w.hp,w.alive=0,false
    w.event("UNIT_HEALTH","target")
    return a
end

local a,b=world(true)
local function latest()
    a.open()
    local s=a.s
    s.lifetime=3.6
    local k=b.OutlookChoice(s,"backstab","WAIT",nil,a.time)
    return assert(s.outlook),k
end
for _,condition in ipairs({"passive","mixed","healed","identity"}) do
    kill(a,2.4,condition)
    assert(b.OutlookStatus().samples==0,condition)
end
a.mob=572
for i=1,8 do
    local old=kill(a,2.4)
    b.FinishOutlook(old,a.time) -- repeated defeat signal
    local p,key=latest()
    local t=b.OutlookStatus()
    assert(t.samples==i and t.tested==math.max(0,i-5) and p.samples==i)
    if i<8 then
        assert(p.scale==1 and p.state==(i<5 and "learning" or "checking"))
        assert(key=="strike",i)
    else
        assert(p.scale>=.85 and p.scale<=.9 and p.state=="calibrated" and t.personal<t.baseline)
        assert(key=="backstab" and not p.changed)
        assert(b.OutlookWhy(a.s,key,"WAIT"):find("8 similar kills"))
    end
end
a.command("foresight")
assert(table.concat(a.logs," "):find("3 checks on later kills"))
assert(table.concat(a.logs," "):find("8 comparable kills   calibrated"))
-- A setup change invalidates timing instantly. Restoring the identical
-- loadout within the same spellbook is safe, a different NPC never matches.
local weapon=b.book.weaponID
b.book.weaponID=weapon+1
assert(latest().samples==0)
b.book.weaponID=weapon
a.mob=573
assert(latest().samples==0)
a.mob=572
assert(latest().samples==8)
for i=1,5 do kill(a,4.4) end
local noisy=latest()
assert(noisy.samples==12 and noisy.state=="uncertain" and not noisy.changed and noisy.scale==1)
a.step(1801)
assert(latest().samples==0)
for i=1,51 do
    a.mob=520000+i
    kill(a,2.4)
end
assert(b.OutlookStatus().groups==48)
a.mob=520001
assert(latest().samples==0)
a.command("learn reset")
assert(b.OutlookStatus().groups==0 and b.OutlookStatus().samples==0)
a.hidden=true
a.open()
assert(not a.s.model and not a.s.outlook)
a.hidden,a.hiddenCC=false,true
a.open()
assert(not a.s.outlook)
a.secretPowers=true
a.open()
assert(not a.s.outlook)
assert(a.forbiddenCalls+a.protectedOps+w.forbiddenCalls+w.protectedOps==0)
print("Outlook passed live-TOC reserve and cast priorities, tick and phase deadlines, Slice funding, safeguards and prospective calibration.")

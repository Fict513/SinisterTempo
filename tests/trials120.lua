-- Real TOC, slash dispatcher, combat loop and SavedVariables. No live API required.
local create=dofile("tests/client.lua")
local function start(saved)
    local w=create("ROGUE",{fight="level",threshold=4,levelDirect=true,combatTrials=saved})
    local e=w.env
    w.engaged,w.hp,w.player,w.mob,w.xp,w.level,w.enemy=false,1000,100,510,0,26,26
    w.weapon=999
    e.UnitHealth=function(u) if u=="player" then return w.player end return w.hp end
    e.UnitHealthMax=function(u) return u=="player" and 100 or 1000 end
    e.C_Secrets.ShouldUnitHealthMaxBeSecret=function(u) return u=="player" and w.private or false end
    e.UnitLevel=function(u) if u=="player" then return w.level end return w.enemy end
    e.UnitIsPlayer=function() return false end
    e.UnitClassification=function() return "normal" end
    e.UnitGUID=function() return "Creature-0-0-0-0-"..w.mob.."-abcdef" end
    e.IsInGroup=function() return w.group or false end
    e.UnitIsTapDenied=function() return w.shared or false end
    e.UnitXP=function() return w.xp end
    e.UnitXPMax=function() return 100000 end
    e.Enum.ItemWeaponSubclass,e.Enum.ItemClass={Dagger=15},{Weapon=2}
    e.GetInventoryItemID=function(_,slot) if slot==16 then return w.weapon end end
    e.C_Item={GetItemInfoInstant=function(id) return id,"","","INVTYPE_WEAPON",1,2,7 end}
    w.login()
    return w
end
local function check(w,cmd,expected)
    local at=#w.logs
    w.command(cmd)
    local out=table.concat(w.logs," ",at+1)
    assert(out:find(expected,1,true),out)
end
local function begin(w,arm)
    w.command("threshold "..arm)
    w.hp,w.player,w.alive,w.cp,w.energy=w.startHP or 1000,w.startPlayer or 100,true,0,w.startEnergy or 100
    w.event("PLAYER_TARGET_CHANGED")
    w.combat,w.engaged=true,true
    w.event("PLAYER_REGEN_DISABLED")
end
local function finish(w)
    w.combat,w.engaged=false,false
    w.event("PLAYER_REGEN_ENABLED")
    w.step(w.gap or 2)
    assert(w.protectedOps+w.forbiddenCalls==0)
end
local function kill(w,arm,seconds,reward,loss)
    begin(w,arm)
    local t=w.time
    for i=1,arm do
        w.step(.5)
        w.event("UNIT_SPELLCAST_SUCCEEDED","player","builder",1752)
        w.cp,w.energy=i,65
        w.event("UNIT_POWER_UPDATE","player","COMBO_POINTS")
    end
    w.step(.5)
    w.hp=750
    w.event("UNIT_HEALTH","target")
    w.step(.5)
    assert(w.icon()==2098,tostring(w.icon()))
    w.event("UNIT_SPELLCAST_SUCCEEDED","player","finisher",2098)
    w.cp,w.energy=0,30
    w.event("UNIT_POWER_UPDATE","player","COMBO_POINTS")
    w.step(seconds-2-(w.time-t))
    w.energy=100
    w.event("UNIT_POWER_UPDATE","player","ENERGY")
    w.hp,w.player=310,100-(loss or 15)
    w.event("UNIT_HEALTH","player")
    w.event("UNIT_HEALTH","target")
    w.step(2)
    w.hp,w.alive=0,false
    w.event("UNIT_HEALTH","target")
    if reward then
        w.xp=w.xp+reward
        w.event("PLAYER_XP_UPDATE","player")
        if w.extraXP then
            w.xp=w.xp+1
            w.event("PLAYER_XP_UPDATE","player")
        end
    end
    finish(w)
    return w.ns.TrialSummary()
end

local w=start()
local ns=w.ns
assert(not ns.TrialSummary().enabled and not ns.db.combatTrials)
check(w,"trials","Session trials")
for _,cmd in ipairs({"start 3 3","start 1 2","start 2 5","start 2 4 extra","resume","on"}) do
    w.command("trials "..cmd)
    assert(not ns.db.combatTrials)
end
check(w,"trials start 2 3","Saving up to 32 pairs")
assert(ns.db.threshold==4 and not ns.db.autoFinish and not ns.db.saveHistory)
check(w,"trials start 2 4","reset")
assert(ns.TrialSummary().b==3)
local r=kill(w,2,8,100)
assert(r.waiting==1 and r.pairs==0 and r.nextArm==3,r.lastReason)
r=kill(w,3,10,100)
assert(r.pairs==1 and r.waiting==0 and r.nextArm==3,r.lastReason)
assert(r.capPairs==1 and r.hpPairs==1 and r.xpPairs==1)
assert(r.capA==2 and r.capB==2 and math.abs(r.hpA-15)<1e-6 and math.abs(r.hpB-15)<1e-6)
assert(r.timeA==8 and r.timeB==10 and not r.winner)
for i=2,8 do
    local a=i%2==0 and 3 or 2
    r=kill(w,a,a==2 and 8 or 10,100)
    assert(not r.winner and r.pairs==i-1 and r.waiting==1)
    r=kill(w,5-a,a==2 and 10 or 8,100)
end
assert(r.pairs==8 and r.winsA==8 and r.winner==2 and r.delta==2)
assert(r.startsA==4 and r.startsB==4 and r.rateA==45000 and r.rateB==36000)
check(w,"trials status","Favor 2 CP")
local saved=ns.db.combatTrials
for _,p in ipairs(saved.rows) do
    for k,v in pairs(p) do
        assert(type(v)=="number" or k=="firstA" and type(v)=="boolean")
    end
end
w.command("trials pause")
r=kill(w,2,8,100)
assert(not r.enabled and r.pairs==8 and r.waiting==0 and saved==ns.db.combatTrials)
w=start(saved)
ns=w.ns
assert(not ns.TrialSummary().enabled and ns.TrialSummary().winner==2)
w.command("trials resume")
assert(ns.TrialSummary().enabled)
assert(ns.db.threshold==4)

-- Neither another mob nor a different level can complete a pair.
kill(w,2,9)
w.mob=511
r=kill(w,3,10)
assert(r.waiting==2 and r.pairs==8)
w.mob=510
w.enemy=27
r=kill(w,3,10)
assert(r.waiting==3 and r.pairs==8)
w.enemy=26
w.command("strategy finish")
r=kill(w,3,10)
assert(r.waiting==4 and r.pairs==8)
w.command("strategy balanced")
w.step(601)
assert(ns.TrialSummary().waiting==0)
kill(w,2,9)
w.startHP=930
assert(kill(w,3,10).waiting==2)
w.startHP,w.startPlayer=nil,80
assert(kill(w,3,10).waiting==3)
w.startPlayer,w.startEnergy=nil,80
assert(kill(w,3,10).waiting==4)
w.startEnergy=nil
w.weapon=1020
w.event("PLAYER_EQUIPMENT_CHANGED",16)
r=kill(w,3,10)
assert(r.waiting==1 and r.pairs==8)
w.command("trials reset")
assert(not ns.db.combatTrials and not ns.TrialSummary().enabled)

-- Transient casts, mixed targets, death and secret values cannot earn evidence.
w.command("trials start 2 3")
local n=0
local function skip(fn)
    begin(w,2)
    if fn then fn() end
    finish(w)
    n=n+1
    local t=ns.TrialSummary()
    assert(t.rejected==n and not t.winner and t.waiting==0 and t.pairs==0,t.lastReason)
end
skip(function()
    w.command("trials reset")
    ns.TrialCommand("pause")
    assert(ns.TrialSummary().enabled)
    w.event("PLAYER_TARGET_CHANGED")
end)
skip(function() w.event("PLAYER_DEAD") end)
skip(function() w.event("ADDON_RESTRICTION_STATE_CHANGED") end)
skip(function() w.event("PLAYER_TALENT_UPDATE") end)
skip(function() w.command("threshold 3") end)
skip(function() w.event("UNIT_SPELLCAST_SUCCEEDED","player","early",2098) end)
skip(function() w.event("UNIT_SPELLCAST_SUCCEEDED","player","extra",5171) end)
skip(function() w.event("UNIT_MAXHEALTH","player") end)
skip(function() w.event("UNIT_MAXPOWER","player") end)
w.command("finishers auto")
skip()
w.command("finishers locked")
w.command("adaptive off")
skip()
w.command("adaptive on")
w.command("leveling auto")
skip()
w.command("leveling direct")
w.group=true
skip()
w.group=w.secret
skip()
w.group,w.shared=false,true
skip()
w.shared,w.enemy=false,w.secret
skip()
w.enemy,w.secretPowers=26,true
skip()
w.secretPowers=false
assert(w.protectedOps+w.forbiddenCalls==0)

-- Partial or ambiguous metrics stay absent, never silently converted to zero.
w.private=true
kill(w,2,7,80)
r=kill(w,3,8,100)
assert(r.pairs==1 and r.hpPairs==0 and not r.hpA and r.xpPairs==0 and not r.rateA)
w.private,w.extraXP=false,true
kill(w,2,9,100)
r=kill(w,3,8,100)
assert(r.pairs==2 and r.hpPairs==1 and r.xpPairs==0)
w.extraXP=false
r=kill(w,2,8)
assert(r.waiting==1)
w=start(w.ns.db.combatTrials)
ns=w.ns
assert(ns.TrialSummary().pairs==2 and ns.TrialSummary().waiting==0)
kill(w,2,9,100)
w.gap=.2
kill(w,3,10,100)
w.gap=2
kill(w,2,9,100)
assert(ns.TrialSummary().xpPairs==0 and ns.TrialSummary().pairs==3)

-- Exercise the sign filter, practical effect, order bias and health tradeoff.
local function evaluate(fn,count)
    local rows={}
    for i=1,count or 8 do
        local p={a=10,b=8,firstA=i%2==0}
        fn(p,i)
        rows[i]=p
    end
    ns.db.combatTrials={version=1,enabled=true,a=4,b=2,rows=rows}
    ns.InitTrials()
    return ns.TrialSummary()
end
assert(evaluate(function() end).winner==2)
assert(not evaluate(function(p) p.firstA=true end).winner)
assert(not evaluate(function(p,i) p.firstA=i<=14 if i>14 then p.b=14 end end,16).winner)
assert(not evaluate(function(p) p.b=9.8 end).winner)
assert(not evaluate(function(p) p.a,p.b=30,29 end).winner)
assert(not evaluate(function(p,i) if i%2==0 then p.b=12 end end).winner)
assert(not evaluate(function(p,i) if i==1 then p.b=12 end end).winner)
assert(not evaluate(function(p) p.ha,p.hb=9,20 end).winner)
assert(not evaluate(function(p) p.a,p.b=4,3.7 end).winner)
assert(evaluate(function(p,i) if i==1 then p.b=12 end end,9).winner==2)
assert(evaluate(function() end,100).pairs==32)
kill(w,4,9)
kill(w,2,8)
assert(ns.TrialSummary().pairs==32 and ns.db.combatTrials.rows[32].a==9)
local t=ns.db.combatTrials
t.rows[1].a=0/0
t.rows[2].b=math.huge
t.rows[3].ca=1
t.rows[4].firstA="yes"
t.rows[5].xp=1.2
t.rows[6].ha,t.rows[6].hb=10,500
t.rows[7].private="drop"
t.rows[8]=false
ns.InitTrials()
assert(ns.TrialSummary().pairs==25 and not ns.db.combatTrials.rows[1].private)
ns.db.combatTrials.enabled=1
ns.InitTrials()
assert(not ns.db.combatTrials)
w.command("trials start 3 4")
w.command("learn reset")
assert(not ns.db.combatTrials and not ns.TrialSummary().configured)
assert(w.protectedOps+w.forbiddenCalls==0)
print("Personal combat trials passed pairing, evidence, controls, optional metrics, privacy and persistence.")

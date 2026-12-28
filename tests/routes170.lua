local create=dofile("tests/client.lua")
local function fight(damage,auto,hidden)
    local w=create("ROGUE",{autoMode=auto,adaptive=true,fight="long",burst=false,goal="dps"})
    local n,e=w.ns,w.env
    w.hp,w.energy,w.cp=100,90,5
    w.learned[6774],w.cost[6774]=true,25
    e.IsInInstance=function() return true,"party" end
    e.UnitIsPlayer=function() return false end
    e.UnitLevel=function() return 60 end
    e.UnitIsBossMob=function() return false end
    e.UnitClassification=function() return "elite" end
    e.UnitGUID=function() return "Creature-0-1-1-1-310-01" end
    e.UnitHealthMax=function() return 100 end
    e.UnitHealth=function(u) return u=="player" and 100 or w.hp end
    e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
    e.C_Secrets.ShouldUnitStatsBeSecret=function() return hidden or false end
    e.UnitDamage=function() assert(not hidden) return 50,70,10,20 end
    e.UnitAttackSpeed=function() return 2,1.5 end
    e.GetCritChance=function() return 10 end
    e.C_Spell.GetSpellDescription=function(id)
        if id==1752 then return "Deals 20 damage in addition to your normal weapon damage." end
        if id==2098 then return "1 point: 10 damage\n2 points: 15 damage\n3 points: 20 damage\n4 points: 25 damage\n5 points: "..damage.." damage" end
    end
    local render=n.Render
    n.Render=function(s,k,r,...)
        w.s,w.k,w.r=s,k,r
        return render(s,k,r,...)
    end
    w.login()
    for i=1,3 do
        w.step(.5)
        w.hp=100-5*i
        w.event("UNIT_HEALTH","target")
    end
    assert(w.protectedOps+w.forbiddenCalls==0)
    return w,n
end
local w,n=fight(800,true)
local s=w.s
assert(s.huntRoute and s.huntRoute.first=="evis" and w.k=="evis" and w.r=="SPEND")
assert(s.huntRoute.spend[1]=="evis" and s.huntRoute.refresh[1]=="slice" and #s.huntRoute.spend>=3 and #s.huntRoute.spend<=5)
w.command("why")
assert(w.logs[#w.logs]:find("three fight lengths"))
w.step(2.6)
assert(w.k=="slice" and not w.s.huntRoute)
w,n=fight(35,true)
assert(w.k=="slice" and w.s.huntRoute and w.s.huntRoute.first=="slice")
assert(fight(800,false).k=="slice")
assert(fight(800,true,true).k=="slice")

-- No damage tooltip is needed to compare affordable builders before a
-- repeated cast. Neither comparison may create a cast or a Kick action.
local function threat()
    return {autoScene="autoSingle",config={adaptive=true,autoMode=true,preset="normal",strategy="balanced",
        kick=true,kickPredict=true,fight="level",threshold=3},known={kick=1766,strike=1752,backstab=53},
        melee=true,huntStrike=true,valid=true,short=true,ready={kick=true,strike=true,backstab=true},cp=1,
        usable={kick=true,strike=true,backstab=true},poolCost=25,poolAt=100.55,energy=70,regen=10,maximum=100,
        huntCost={strike=40,backstab=60}}
end
local function choose(t) return n.HuntChoice(t,"backstab","BUILD",nil,100) end
local x=threat()
assert(choose(x)=="strike" and x.huntRoute.first=="strike")
x=threat()
x.energy=60
assert(select(2,choose(x))=="SAVE" and x.pooling)
for _,flag in ipairs({"castActive","defense","switchLeft","controlled","confirmEnergy","kickBlocked","actionDeadline","ccRisk"}) do
    x=threat() x[flag]=true
    assert(choose(x)=="backstab" and not x.huntRoute and not x.pooling,flag)
end
x=threat() x.poolAt=99.8
assert(choose(x)=="backstab" and not x.pooling)
x=threat() x.config.held=true
assert(choose(x)=="backstab")
x=threat() x.config.preset="boss"
assert(choose(x)=="backstab")
print("Predator routes passed live-TOC paired finishers, expiry, fallback, price-only reserves and explicit settings.")

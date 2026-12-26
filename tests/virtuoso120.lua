local create=dofile("tests/client.lua")
local w=create("ROGUE",{fight="level",levelDirect=true,threshold=2})
local e=w.env
local area,hp="Westfall",95
e.GetRealZoneText=function() return area end
e.UnitHealth=function() return hp end
e.UnitHealthMax=function() return 100 end
e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
w.login()
local ns=w.ns
local v=ns.virtuoso
assert(ns.db.vTheme=="classic" and not ns.db.keepTiming)
local total=0
for id,b in pairs(ns.roster) do
    total=total+1
    assert(ns.ApexBoss({key=id.."/28/party"})==b and b.hint)
    assert(ns.ApexBoss({key=id.."/28/field"})==nil)
    local test={boss=b}
    ns.BossCast(test,12039,"Heal",(w.time+1)*1000)
    assert((test.bossObserved or test.bossHeal) and not test.interruptible)
    local old={boss=b}
    ns.BossCast(old,12039,"Heal",(w.time-1)*1000)
    assert(not old.bossObserved and not old.mechanic)
end
assert(total==150 and not ns.ApexBoss({key="99/32/party"}))
local old=ns.CurrentPull
local state={key="4275/26/party"}
ns.CurrentPull=function() return state end
local s={castEnd=14,castIdentity={started=11000},dangerCast=true,kickCooldown=true}
ns.VirtuosoCast(s,77)
ns.VirtuosoCast(s,77)
assert(s.askKick and not s.repeatCast)
s.castIdentity.started=14000
ns.VirtuosoCast(s,77)
assert(s.repeatCast==2 and #v.casts==1)
ns.CurrentPull=old
for j=1,300 do ns.VirtuosoCost(j/100) end
local med,p95,peak=ns.CostStats()
assert(#v.cpu==256 and med>1.72 and med<1.73 and p95==2.88 and peak==3)
for j=1,3 do ns.VirtuosoForecast("strike","evis") end
assert(not ns.VirtuosoTrust("strike"))
ns.VirtuosoForecast("strike","strike")
assert(ns.VirtuosoTrust("strike") and v.scores.strike.ok==1)
ns.VirtuosoDamage("strike",110,100)
ns.VirtuosoDamage("strike",80,100)
ns.VirtuosoLost("strike",26)
assert(v.scores.strike.err==30 and v.scores.strike.actual==200 and v.delayed==1)
ns.VirtuosoCue({}, {reason="POOL"})
assert(v.pooled==1)
for j=1,16 do ns.ApexReaction("strike",.08+j*.025) end
ns.db.apexWeapons="451/0"
ns.KeepTiming(true)
local a=ns.apex.responses.strike
assert(#a.times==15 and a.upper>a.median and ns.db.vTiming.gear=="451/0")
local m={margin=.2}
ns.AdaptApex({known={strike=1752},config=ns.db,usable={},low={},cp=0,short=true,regen=10},m)
assert(m.margin>a.median and m.margin<=.6 and m.personalPool<0)
ns.ResetApex()
assert(ns.apex.responses.strike.n==15)
ns.KeepTiming(false)
assert(not ns.db.vTiming)
v=ns.virtuoso
local function chain(key,n,amount,at)
    for j=1,n do
        local t=at+j*11
        local p={key=key,time=t,full=true}
        hp=95
        ns.ApexStart(p,t)
        assert(p.area==area)
        hp=70
        ns.ApexXP(amount,t+8)
        ns.ApexKill(p,t+8)
    end
end
chain("510/26/field",7,110,0)
area="Duskwood"
chain("530/26/field",7,70,100)
local list,fast,slow=ns.AreaRates()
assert(#list==2 and fast.area=="Westfall" and slow.area=="Duskwood" and fast.n==6)
hp=43
for i=1,2 do
    for _,k in ipairs({"food","bandage"}) do
        ns.VirtuosoReturn({kind=k,restStartHP=.45,restHP=.95},nil,9,k=="food" and 8 or 5)
    end
end
local r=assert(ns.Recovery())
assert(r.low and r.food>r.bandage and r.n==7)
area=w.secret
local p={key="530/26/field",full=true}
ns.VirtuosoStart(p,250)
assert(not p.area and not ns.Recovery())
local risk={config={survival=true},extraRisk=true,riskTime=2}
ns.VirtuosoSurvival(risk)
assert(risk.escapeNow)
w.event("PLAYER_EQUIPMENT_CHANGED",16)
assert(not next(ns.virtuoso.scores) and not ns.db.vTiming and w.forbiddenCalls==0)
print("Virtuoso passed 150 profiles, repeated priority casts, forecast accuracy, timing memory, routes, recovery and privacy.")

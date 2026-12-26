local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
s.recheck="MISS"
for _,k in ipairs({"defense","interruptible","riskTime","threatWarning","pooling","confirmEnergy","ccRisk","controlled","switchLeft","mechanic"}) do
    s[k]=true assert(not ns.ContextCue(s),k) s[k]=nil
end
assert(ns.ContextCue(s):find("MISS"))
w.clean() print("Cadence suppress passed.")

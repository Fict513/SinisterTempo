local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
local a=ns.apex.sample
a.talents={efficient=0,lethality=1,sliceTalent=2}
a.level,a.enemy=24,"123/24/field"
local function job()
    return assert(ns.BuildPortfolio(assert(ns.ArsenalRanking("level"))))
end
local function run(t)
    for i=1,200 do if ns.PortfolioStep(t,8) then return t end end
    error("no result")
end
local function record(x)
    ns.VirtuosoFight({elapsed=10,rows={{at=1,model=x,key="strike",actual="strike"}}})
end
local x={dps=110,risk=.1,clear=1,seconds=13}
local y={dps=105,risk=.1,clear=1,seconds=11}
assert(ns.CadenceOrder(x,y,1,2,"assassin") and not ns.CadenceOrder(x,y,1,2,"velocity"))
x.risk=.2 assert(not ns.CadenceOrder(x,y,1,2,"assassin"))
w.clean() print("Cadence gearrank passed.")

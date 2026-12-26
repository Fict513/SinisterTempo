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
local t=job()
assert(not ns.PortfolioStep(t,0) and not ns.PortfolioStep(t,33) and t.k==0)
assert(ns.PortfolioStep(t,3)==false and t.k==3)
w.combat=true assert(ns.PortfolioStep(t,5)==nil and not ns.StartPortfolio("level"))
w.clean() print("Cadence gearbound passed.")

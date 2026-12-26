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
w.command("optimize level")
for j=1,15 do w.step(.02) end
assert(m.portfolio.done and not m.job and m.portfolio.mode=="level")
w.command("optimize boss") assert(m.job) w.command("optimize stop") assert(not m.job)
w.clean() print("Cadence gearasync passed.")

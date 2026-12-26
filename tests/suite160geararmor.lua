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
ns.RecordPiece(1,501,{agi=0,str=0,ap=140,hitPct=0,critPct=0})
assert(ns.OutfitEdit("add 1"))
local t=run(job()) assert(t.gear[1].input.main==106 and t.origin.main==81)
w.clean() print("Cadence geararmor passed.")

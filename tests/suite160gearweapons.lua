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
ns.RecordPiece(16,400,nil,35,2.5,7) ns.RecordPiece(17,400,nil,11,1.7,7)
local t=run(job()) assert(t.tested==108 and #t.final==4 and a.pair=="101/102")
w.clean() print("Cadence gearweapons passed.")

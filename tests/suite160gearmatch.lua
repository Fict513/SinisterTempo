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
for _,k in ipairs({"enemy","pair","level","talents"}) do
    local x=ns.NormalizeMix(a) x[k]=k=="talents" and {} or "other" record(x)
end
record(ns.NormalizeMix(a))
local t=run(job()) assert(t.matched==1 and #t.samples==1)
w.clean() print("Cadence gearmatch passed.")

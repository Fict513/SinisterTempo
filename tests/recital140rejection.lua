local w,ns,m=dofile("tests/maestro130client.lua")()
local function record(j,pair,hp)
    local s={hp=hp or 1150,main=80+j,off=28,speed=2.6,offSpeed=1.6,cp=2,energy=80,pair=pair,crit=.15,known={slice=true},talents={lethality=1}}
    ns.VirtuosoFight({elapsed=11,rows={{key="strike",reason="BUILD",actual="strike",at=.2,model=s,cp=2,energy=80}}})
    return s
end
local first=record(1,"1/2")
first.cp=0
record(2,"1/2")
local t=ns.BatchCompare("evis")
assert(t.n==1 and t.rejected==1)
assert(ns.BatchCompare("backstab").rejected==2)
assert(ns.BatchCompare("kick")==nil)
w.clean() print("Recital rejection passed.")

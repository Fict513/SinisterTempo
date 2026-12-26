local w,ns,m=dofile("tests/maestro130client.lua")()
local function record(j,pair,hp)
    local s={hp=hp or 1150,main=80+j,off=28,speed=2.6,offSpeed=1.6,cp=2,energy=80,pair=pair,crit=.15,known={slice=true},talents={lethality=1}}
    ns.VirtuosoFight({elapsed=11,rows={{key="strike",reason="BUILD",actual="strike",at=.2,model=s,cp=2,energy=80}}})
    return s
end
local base=record(1,"1/2")
base.incoming=10 base.playerHP=1000
ns.NewMix(base,"Replay")
ns.ChangeMix("hp+") ns.ChangeMix("pack") ns.ChangeMix("pulls")
local t=ns.BatchCompare()
assert(t.n==1 and t.delta==0 and t.riskN==1 and t.duration==0)
assert(base.hp==1150 and not base.pack and not base.pulls and not base.first)
w.clean() print("Recital isolation passed.")

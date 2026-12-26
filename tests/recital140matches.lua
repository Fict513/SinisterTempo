local w,ns,m=dofile("tests/maestro130client.lua")()
local function record(j,pair,hp)
    local s={hp=hp or 1150,main=80+j,off=28,speed=2.6,offSpeed=1.6,cp=2,energy=80,pair=pair,crit=.15,known={slice=true},talents={lethality=1}}
    ns.VirtuosoFight({elapsed=11,rows={{key="strike",reason="BUILD",actual="strike",at=.2,model=s,cp=2,energy=80}}})
    return s
end
record(1,"1/2") record(2,"8/5")
ns.VirtuosoFight({elapsed=3,rows={{at=0,key="strike",cp=0,energy=50}}})
local baseline=record(3,"1/2")
ns.NewMix(baseline,"Replay") ns.ChangeMix("main+")
local t=ns.BatchCompare()
assert(t.n==2 and t.missing==1 and t.unmatched==1 and t.delta>0 and t.riskN==0)
assert(t.rows[1].observed==11 and t.rows[1].fight==1 and t.rows[2].fight==4)
w.clean() print("Recital matches passed.")

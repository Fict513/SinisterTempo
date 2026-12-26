local w,ns,m=dofile("tests/maestro130client.lua")()
local function record(j,pair,hp)
    local s={hp=hp or 1150,main=80+j,off=28,speed=2.6,offSpeed=1.6,cp=2,energy=80,pair=pair,crit=.15,known={slice=true},talents={lethality=1}}
    ns.VirtuosoFight({elapsed=11,rows={{key="strike",reason="BUILD",actual="strike",at=.2,model=s,cp=2,energy=80}}})
    return s
end
local s=record(1,"1/2")
local a=ns.EventAlternative("evis")
assert(a.actual=="strike" and a.observed.first=="strike" and a.whatIf.first=="evis")
assert(not ns.EventAlternative("backstab") and not ns.EventAlternative("unknown"))
assert(not s.first)
w.command("whatif evis") w.clickKey("toForce")
assert(m.batch.move=="evis" and m.batch.n==1 and m.batch.rows[1].firstB=="evis")
w.clean() print("Recital alternatives passed.")

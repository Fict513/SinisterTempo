local w,ns,m=dofile("tests/maestro130client.lua")()
local function record(j,pair,hp)
    local s={hp=hp or 1150,main=80+j,off=28,speed=2.6,offSpeed=1.6,cp=2,energy=80,pair=pair,crit=.15,known={slice=true},talents={lethality=1}}
    ns.VirtuosoFight({elapsed=11,rows={{key="strike",reason="BUILD",actual="strike",at=.2,model=s,cp=2,energy=80}}})
    return s
end
for j=1,102 do record(j,"1/2") end
local f,r,s=ns.RehearsalFrame(100,1)
assert(#ns.virtuoso.fights==100 and s.main==83)
ns.NewMix(s,"Replay") ns.ChangeMix("lethality")
assert(s.talents.lethality==1 and m.mix.b.talents.lethality==2)
w.command("batch")
assert(m.batch.n==100 and m.batch.delta>0)
w.event("ADDON_RESTRICTION_STATE_CHANGED")
assert(not m.batch and #ns.virtuoso.fights==0 and not m.mix)
w.clean() print("Recital history passed.")

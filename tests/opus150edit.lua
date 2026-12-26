local w,ns,m=dofile("tests/maestro130client.lua")()
local data={pair="101/102",level=24,main=80,speed=2.5,cp=3,energy=90,hp=1000,talents={efficient=1},known={slice=true}}
local f={elapsed=30,rows={}}
for j=1,20 do
    f.rows[j]={at=j,key="strike",actual="strike",cp=3,energy=90,targetHP=1200-j*40,segment=j<=10 and 0 or 1,model=data}
end
ns.VirtuosoFight(f)
w.command("scrub 1 5") w.clickKey("cue1512")
assert(m.index==12)
w.clickKey("edit15") ns.ChangeMix("main+")
assert(m.mix.a.main==80 and m.mix.b.main>80 and f.rows[12].model.main==80)
w.clean() print("Opus edit passed.")

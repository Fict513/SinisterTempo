local w,ns,m=dofile("tests/maestro130client.lua")()
local data={pair="101/102",level=24,main=80,speed=2.5,cp=3,energy=90,hp=1000,talents={efficient=1},known={slice=true}}
local f={elapsed=30,rows={}}
for j=1,20 do
    f.rows[j]={at=j,key="strike",actual="strike",cp=3,energy=90,targetHP=1200-j*40,segment=j<=10 and 0 or 1,model=data}
end
ns.VirtuosoFight(f)
local a=ns.FightTimeline((ns.RehearsalFrame()))
assert(a.damage==720 and a.known==18 and a.high==40)
assert(not a.rows[11].damage and a.rows[10].damage==40)
w.clean() print("Opus loss passed.")

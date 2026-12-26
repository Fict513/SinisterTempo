local w,ns,m=dofile("tests/maestro130client.lua")()
local data={pair="101/102",level=24,main=80,speed=2.5,cp=3,energy=90,hp=1000,talents={efficient=1},known={slice=true}}
local f={elapsed=30,rows={}}
for j=1,20 do
    f.rows[j]={at=j,key="strike",actual="strike",cp=3,energy=90,targetHP=1200-j*40,segment=j<=10 and 0 or 1,model=data}
end
ns.VirtuosoFight(f)
local a=ns.RehearsalFrame()
a.rows[3].targetHP=1300 a.rows[5].targetHP=nil
local v=ns.FightTimeline(a)
assert(v.rows[3].damage==0 and not v.rows[6].damage and v.known==16)
w.clean() print("Opus healing passed.")

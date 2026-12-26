local w,ns,m=dofile("tests/maestro130client.lua")()
local data={pair="101/102",level=24,main=80,speed=2.5,cp=3,energy=90,hp=1000,talents={efficient=1},known={slice=true}}
local f={elapsed=30,rows={}}
for j=1,20 do
    f.rows[j]={at=j,key="strike",actual="strike",cp=3,energy=90,targetHP=1200-j*40,segment=j<=10 and 0 or 1,model=data}
end
ns.VirtuosoFight(f)
local f,r,s=ns.RehearsalFrame(1,16)
local a=ns.FightTimeline(f,m.index)
assert(a.first==5 and a.last==20 and a.at==16 and r.at==16 and s.hp==1000)
assert(ns.FightTimeline(f,-1).at==1 and ns.FightTimeline(f,50).at==20)
w.clean() print("Opus scrub passed.")

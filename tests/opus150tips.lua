local w,ns,m=dofile("tests/maestro130client.lua")()
local data={pair="101/102",level=24,main=80,speed=2.5,cp=3,energy=90,hp=1000,talents={efficient=1},known={slice=true}}
local f={elapsed=30,rows={}}
for j=1,20 do
    f.rows[j]={at=j,key="strike",actual="strike",cp=3,energy=90,targetHP=1200-j*40,segment=j<=10 and 0 or 1,model=data}
end
ns.VirtuosoFight(f)
f.over=1
assert(ns.FightTimeline(f).tip:match("5 CP"))
f.over=0 f.rows[3].energy=100 f.rows[4].energy=100
assert(ns.FightTimeline(f).tip:match("capped"))
w.clean() print("Opus tips passed.")

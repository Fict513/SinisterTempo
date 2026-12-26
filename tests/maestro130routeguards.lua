local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("pathfinder unsafe|reload")
assert(not m.db.route)
w.command("pathfinder alpha")
local k="541/24/field"
local t={route="alpha",area="Town",xp=100,dt=10,key=k,playerLevel=24,level=24}
ns.VirtuosoReturn(t,k,40,1,"Town")
ns.VirtuosoReturn(t,k,3,1,"Field")
ns.VirtuosoReturn(t,"99/1/field",3,1,"Town")
t.ambiguous=true ns.VirtuosoReturn(t,k,3,1,"Town")
t.ambiguous=nil t.level=26 ns.VirtuosoReturn(t,k,3,1,"Town")
assert(#m.db.routes==0)
for i=1,75 do w.pair("north",i.."/24/field",2,.5) end
assert(#m.db.routes==48 and m.db.routes[1].key=="28/24/field")
m.db.routes[1].n=0/0
m.db.routes[2].key="Player-secret"
m.db.routes[3].player="test"
ns.InitMaestro()
assert(#ns.db.maestro.routes==46 and not ns.db.maestro.routes[1].player)
w.clean()
print("Maestro routeguards checks passed.")

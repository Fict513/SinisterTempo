local make=dofile("tests/crescendo150client.lua")
local w=make()
w.seed(function(x,i,fast)
    if fast then x.energy=x.energy-2 end
end)
w.mid()
assert(w.status().confidence=="Learning" and w.status().evidence:find("Strike 0"))
w.complete(1752,10)
local v=make()
v.qualified()
v.command("crescendo shadow")
local s=v.mid()
assert(v.status().confidence=="Strong")
v.energy=80
s=v.refresh()
assert(v.status().confidence=="Learning" and not s.crescendoObservation.shadow)
v.energy=100
s=v.refresh()
assert(v.status().confidence=="Strong")
v.cp=4
s=v.refresh()
assert(v.status().confidence=="Learning" and s.crescendoObservation.cp==4)
v.cp=3
v.hit(630,1)
assert(not v.last.crescendoKey and not (v.last.crescendoObservation and v.last.crescendoObservation.shadow))
v.finish()
print("Starting resources, current Energy, CP and enemy health bands isolate otherwise comparable manual actions.")

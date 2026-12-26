local make=dofile("tests/cadence160client.lua")
local w=make()
w.seed()
local s=w.mid()
local r=w.ns.CrescendoPull(s,w.time)
s.model.speed=20
s.model.strikeCost,s.model.evisCost,s.model.backstabCost=127,127,127
s.cost={slice=127}
s.ready.blade,s.ready.rush,s.ready.cold=true,true,true
local code=w.ns.CadenceContext(s,r,r.at+180)
assert(code==8*61*201*128^4-1 and w.ns.CadenceValidContext(code))
assert(tonumber(tostring(code))==code and code<1e14)
assert(not w.ns.CadenceValidContext(code+1) and not w.ns.CadenceValidContext(0))
w.finish()
print("The largest saved decision context round-trips exactly through Lua 5.1 number serialization.")

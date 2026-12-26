local make=dofile("tests/cadence160client.lua")
local w=make("assassin")
w.seed(function(x,i,fast)
    x.dps=fast and 210 or 125
    if fast then x.cooldown,x.timing=2,"late" end
end)
local s=w.mid()
assert(s.crescendoObservation.result.n==0 and w.report().evidence:find("Strike 0"))
assert(not s.crescendoObservation.shadow and not s.crescendoKey)
w.finish()
print("A later Adrenaline Rush cannot make an earlier builder look better in an otherwise unbuffed comparison.")

local make=dofile("tests/cadence160client.lua")
local w=make("assassin")
w.seed(function(x,i,fast)
    x.xp=100
    x.dps=fast and 90 or 175
end)
local s=w.mid()
assert(w.report().why:find("support the normal choice") and not s.crescendoObservation.shadow)
assert(w.report().source:find("matched damage meter") and w.report().xpSamples==24)
w.finish()
local v=make("assassin")
v.seed(function(x,i,fast)
    x.xp=100
    if fast then x.dps=190 end
end)
s=v.mid()
assert(v.report().confidence=="Learning" and v.report().evidence:find("Eviscerate 0"))
assert(not s.crescendoObservation.shadow)
v.finish()
print("Assassin honors matched personal DPS even when XP and kill times favor the opposite action.")

local make=dofile("tests/cadence160client.lua")
for _,unknown in ipairs({"secret","denied","missing"}) do
    local w=make("velocity")
    w.cadence("shadow")
    w.mid()
    w.defeat()
    w.xp=w[unknown]
    w.event("PLAYER_XP_UPDATE","player")
    w.finish()
    w.begin()
    assert(w.report().cycleSamples==1 and w.report().xpSamples==0)
    w.finish()
    w.quiet()
end
print("Protected, inaccessible and missing XP stay opaque. A valid time measurement remains usable.")

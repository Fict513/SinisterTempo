local make=dofile("tests/cadence160client.lua")
local w=make("velocity")
w.cadence("shadow")
w.begin()
for _,cmd in ipairs({"on","off","objective assassin","survivor","adaptive","list"}) do
    w.cadence(cmd)
    assert(w.report().mode=="shadow" and w.report().objective=="Velocity")
    assert(w.logs[#w.logs]:find("combat ends"))
end
w.finish()
assert(not w.report().enabled)
w.quiet()
print("Cadence mode, objective and list commands honor combat lockdown.")

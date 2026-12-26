local make=dofile("tests/cadence160client.lua")
local w=make("velocity")
w.qualified()
w.cadence("shadow")
local rows=w.ns.db.playbook.rows
for _,r in ipairs(rows) do if r.gap then r.xp=100 end end
w.ns.InitPlaybook()
w.cadence("on")
local s=w.mid()
assert(s.crescendoObservation.metric==7 and w.report().confidence=="Strong")
assert(w.report().checks==0 and not s.crescendoKey and s.crescendoObservation.shadow)
w.finish()
print("Completed cycle-proxy checks cannot activate a newly measured XP comparison.")

local w,ns,m=dofile("tests/maestro130client.lua")()
local p={key="482/23/field"}
ns.CurrentPull=function() return p end
for j=1,5 do ns.MaestroForecast(p.key,"strike","evis") end
assert(ns.MaestroTrust())
ns.MaestroForecast(p.key,"strike","evis")
assert(not ns.MaestroTrust())
p.key="400/23/field"
assert(ns.MaestroTrust())
p.key="482/23/field"
for j=1,15 do ns.MaestroForecast(p.key,"strike","strike") end
assert(ns.MaestroTrust() and m.latest.n==12 and m.latest.hits==12)
for j=1,80 do ns.MaestroForecast(j.."/23/field","strike","strike") end
assert(#m.enemies==48 and not m.scores[p.key])
ns.MaestroEvent("PLAYER_EQUIPMENT_CHANGED")
assert(#m.enemies==0 and not m.latest)
w.clean()
print("Maestro reliability checks passed.")

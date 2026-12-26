local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("cadence")
for _,k in ipairs({"Assassin","Survivor","Velocity","Adaptive"}) do
    w.clickKey("goal"..k)
    assert(ns.CadenceSummary().objective==k and not ns.CadenceSummary().enabled)
end
w.clean() print("Cadence objectives passed.")

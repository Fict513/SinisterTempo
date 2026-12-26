local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("cadence")
for n,k in ipairs({"cadence","clocks","rotations","optimize","pace","watch","audit","cockpit"}) do
    w.command("cadence") if n>1 then w.clickKey("deck"..n) end
    assert(ns.studio.page==ns.DeckViews[k],k)
end
w.clean() print("Cadence navigator passed.")

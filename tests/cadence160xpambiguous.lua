local make=dofile("tests/cadence160client.lua")
for _,timing in ipairs({"before","after","both"}) do
    local w=make()
    w.cadence("shadow")
    w.mid()
    w.cast(1752)
    w.hit(390,5)
    if timing~="after" then w.earn(100) end
    if timing=="before" then w.earn(10) end
    w.hit(0,.35)
    if timing~="before" then w.earn(10) end
    if timing=="after" then w.earn(100) end
    w.finish()
    w.mid()
    local x=w.ns.db.playbook.rows[1]
    assert(x.gap==2 and not x.xp and w.report().xpSamples==0,timing)
    w.finish()
end
print("Multiple increments before, after or across a kill never become a measured XP cycle.")

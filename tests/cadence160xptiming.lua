local make=dofile("tests/cadence160client.lua")
for _,delta in ipairs({-.8,-.4,.8,1.4}) do
    local w=make()
    w.cadence("shadow")
    w.mid()
    w.cast(1752)
    w.hit(390,4)
    if delta<0 then w.earn(98) end
    w.hit(0,math.abs(delta))
    if delta>0 then w.step(delta) w.earn(98) end
    w.finish()
    w.begin()
    local x=w.ns.db.playbook.rows[1]
    assert(x and x.gap and (x.xp==98)==(delta>=-.65 and delta<=1.2),delta)
    w.finish()
end
print("XP pairing respects the existing narrow early and late reward windows.")

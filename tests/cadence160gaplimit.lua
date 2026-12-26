local make=dofile("tests/cadence160client.lua")
for _,gap in ipairs({29.9,30,30.1,80}) do
    local w=make("velocity")
    w.cadence("shadow")
    w.gap=gap
    local x=w.cycle(85)
    w.begin()
    local t=w.report()
    if gap<=30 then
        assert(x.xp==85 and math.abs(x.gap-gap)<.001 and t.gapSkips==0)
    else
        assert(not x.xp and not x.gap and t.gapSkips==1 and t.gapReason:find("more than 30 seconds"))
    end
    w.finish()
end
print("Velocity includes an exact 30-second return and reports longer gaps separately.")

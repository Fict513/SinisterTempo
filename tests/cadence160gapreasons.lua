local make=dofile("tests/cadence160client.lua")
for _,case in ipairs({"enemy","level","setup","grouped","clock"}) do
    local w=make("velocity")
    w.cadence("shadow")
    local x=w.cycle(100)
    if case=="enemy" then w.mob=605
    elseif case=="level" then w.enemy=27
    elseif case=="setup" then w.weapon=505 w.event("PLAYER_EQUIPMENT_CHANGED",16)
    elseif case=="grouped" then w.group=true
    else w.clock=w.secret end
    w.begin()
    local t=w.report()
    assert(not x.gap and not x.xp and t.gapSkips==1 and t.gapReason:lower():find(case),t.gapReason)
    w.finish()
    w.quiet()
end
print("Changed enemy, level, equipment, ownership and missing clock produce distinct return exclusions.")

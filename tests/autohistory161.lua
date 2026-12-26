local make=dofile("tests/cadence160client.lua")
local w=make("velocity",7,nil,function(w,e)
    e.IsInInstance=function() return false,"none" end
    e.UnitIsBossMob=function() return false end
end)
w.cadence("shadow")
local first=assert(w.cycle(100))
w.command("auto on")
assert(w.ns.db.autoMode)
local second=assert(w.cycle(100))
assert(second~=first and second.setup~=first.setup and second.setup:find(".1.0.0/",1,true))
w.ns.InitPlaybook()
local rows=w.ns.db.playbook.rows
assert(#rows==2 and rows[1].setup==first.setup and rows[2].setup==second.setup)
w.command("auto off")
assert(w.cycle(100).setup==first.setup)
w.quiet()
print("Automatic and manual Playbook histories stay separate across reload, preserving old samples.")

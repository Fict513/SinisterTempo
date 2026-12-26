local w,ns,m=dofile("tests/maestro130client.lua")()
local s={askKick=true,interruptible=true,groupCast=true,castEnd=w.time+1,healing=true,extraRisk=true}
ns.CommanderCue(s,w.time)
assert(s.combination:match("Heal") and ns.ApexLabel(s):match("backup"))
s.defense="evasion" ns.CommanderCue(s,w.time) assert(s.combination:match("Defend"))
s.defense=nil s.askKick=nil s.castEnd=w.time
ns.CommanderCue(s,w.time) assert(not s.combination)
s.interruptible=nil s.threatWarning=true ns.CommanderCue(s,w.time)
assert(s.combination:match("aggro"))
w.clean() print("Recital combos passed.")

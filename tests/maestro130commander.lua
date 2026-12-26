local w,ns,m=dofile("tests/maestro130client.lua")()
local s={askKick=true,extraRisk=true,playbookCue="test"}
local line,urgent=ns.ApexLabel(s)
assert(urgent and line:match("backup"))
s.defense="evasion" s.confidence="Priority"
assert(ns.ApexLabel(s):match("Defend"))
s={config={survival=true},riskTime=2.9,extraRisk=true,playbookCue="test"}
ns.VirtuosoSurvival(s)
assert(s.escapeNow and ns.ApexLabel(s):match("escape"))
s={playbookCue="test",threatWarning=true}
assert(ns.ApexLabel(s)~="test")
s.threatWarning=nil
assert(ns.ApexLabel(s)=="test")
w.clean()
print("Maestro commander checks passed.")

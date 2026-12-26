local w=dofile("tests/encore140client.lua")()
w.seed()
w.command("encore on")
local ns=w.ns
local original=ns.EncoreChoice
local veto
ns.EncoreChoice=function(s,...)
    if veto then s[veto]=true end
    return original(s,...)
end
for _,field in ipairs({"groupCast","dangerCast","poolAt","personalHold","bossHeal","danger"}) do
    veto=field
    w.begin()
    assert(not w.last.encoreKey and w.icon()==53,field)
    w.finish()
end
veto=nil
w.begin()
assert(w.last.encoreKey=="strike" and w.icon()==1752)
w.finish()
print("An independent Encore tie-break cannot bypass the same danger, hold or reserve veto as Cadence.")

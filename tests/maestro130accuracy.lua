local w,ns,m=dofile("tests/maestro130client.lua")()
local s={valid=true,known=ns.book.known,melee=true,energy=100,maximum=100,cp=1,usable={strike=true,evis=true},ready={strike=true,evis=true},lifetime=.12}
ns.apex.active={at=0}
for j=1,5 do ns.ApexReaction("strike",.33) end
local f={elapsed=5,rows={}}
for j,k in ipairs({"strike","backstab","strike","strike","strike"}) do
    if j==5 then s.cp=5 end
    local r={enemy="540/24/field",key=k,reason=j==4 and "SAVE" or "BUILD",at=j==5 and 3 or j*.2,cp=s.cp}
    ns.apex.current=r
    f.rows[j]=r
    for n=1,2 do ns.MaestroDecision(s,k,r.reason,r.at) end
end
f.rows[5].actual="strike"
ns.MaestroFight(f)
assert(m.late==3 and m.repeats==1 and m.changes==2 and m.holds==1 and m.waste==1)
s.pooling=true s.cp=3 ns.apex.current={enemy="2",reason="SAVE",at=0}
ns.MaestroDecision(s,"strike","SAVE",6)
assert(not ns.apex.current.fullSince)
w.clean()
-- Exercise the spellbook's real snapshot shape (no cooldown probe for Eviscerate).
local live=dofile("tests/playbook130client.lua")()
live.begin()
live.cp,live.energy=5,100
live.event("UNIT_POWER_UPDATE","player","ENERGY")
assert(live.last.usable.evis and not live.last.ready.evis and live.ns.apex.current.canSpend)
live.cast(1752)
live.finish()
assert(live.ns.maestro.waste==1)
print("Maestro accuracy checks passed.")

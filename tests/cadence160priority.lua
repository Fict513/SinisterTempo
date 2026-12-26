local make=dofile("tests/cadence160client.lua")
local w=make()
w.qualified()
w.cadence("shadow")
local s=w.mid()
w.ns.db.playbook.crescendo="live"
for _,field in ipairs({"groupCast","dangerCast","poolAt","personalHold","bossHeal","castEnd","askKick","defense"}) do
    local old=s[field]
    s[field]=true
    local k,reason,detail=w.ns.CrescendoChoice(s,"evis","SPEND","HORIZON_FINISH",w.time)
    assert(k=="evis" and reason=="SPEND" and detail=="HORIZON_FINISH",field)
    assert(not s.crescendoKey and not s.crescendoObservation and not s.crescendoCue)
    s[field]=old
end
for move,reason in pairs({kick="KICK",evasion="DEFEND",gouge="DEFEND",rush="BURST",blade="HASTE",cold="BURST"}) do
    local k,actual=w.ns.CrescendoChoice(s,move,reason,nil,w.time)
    assert(k==move and actual==reason and not s.crescendoObservation)
end
assert(w.report().changes==0)
w.finish()
w.quiet()
print("Kick, defenses, dangerous casts, cooldowns and explicit holds retain their original priorities and explanations.")

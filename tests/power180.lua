-- A resource-only burst may reuse future setup costs and negative
-- lockouts briefly. No other event may consume a previous quote.
local w=dofile("tests/client.lua")("ROGUE",{preset="pack",burst=true,dagger=true})
for _,id in ipairs({53,13877,14251,14177,13750,1329549,1766}) do
    w.learned[id],w.cooling[id]=true,true
end
w.cost[53],w.cost[13877],w.cost[14251]=60,25,10
w.cp,w.expires,w.energy=2,w.time+14,80
local seen={}
local base=w.env.C_Spell.GetSpellPowerCost
w.env.C_Spell.GetSpellPowerCost=function(id)
    seen[id]=true
    return base(id)
end
w.login()
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
local function power()
    seen={}
    w.event("UNIT_POWER_UPDATE","player","ENERGY")
    assert(seen[53])
    return seen[5171]
end
assert(not power() and w.icon()==53)
w.time=w.time+.05
assert(not power())
w.time=w.time+.05
assert(power()) -- anchored to the full read, never sliding
w.cost[53]=65
assert(power())
w.time=w.time+.01
seen={}
w.fire("UNIT_POWER_UPDATE","player","ENERGY")
w.fire("UNIT_AURA","player")
w.flush()
assert(seen[5171])
w.cooling[13877]=false
w.fire("UNIT_POWER_UPDATE","player","ENERGY")
w.fire("SPELL_UPDATE_COOLDOWN")
w.flush()
assert(w.icon()==13877)
w.secretPowers=true
w.event("ADDON_RESTRICTION_STATE_CHANGED")
assert(w.forbiddenCalls+w.protectedOps==0)
print("Sustained advice passed anchored quote expiry, live builder price, mixed-event and cooldown invalidation.")

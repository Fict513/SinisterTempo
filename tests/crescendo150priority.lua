local make=dofile("tests/crescendo150client.lua")
local w=make()
w.qualified()
assert(w.mid().crescendoKey)
w.targetCast,w.noKick,w.castID="Heal",false,2054
w.castStarted,w.castEndMs=w.time*1000,(w.time+1)*1000
w.event("UNIT_SPELLCAST_START","target")
assert(w.icon()==1766 and not w.last.crescendoKey and not w.last.playbookCue)
w.finish()
local v=make()
v.qualified()
v.command("crescendo shadow")
local s=v.mid()
assert(s.crescendoObservation.shadow)
v.ns.db.playbook.crescendo="live"
for _,field in ipairs({"defense","controlled","confirmEnergy","actionDeadline","threatCost","poolCost",
    "pooling","switchOnly","switchLeft","askKick","castEnd","interruptible","escapeCost","pressure","danger",
    "threatWarning","ccRisk","crowded","cleaveWindow","extraRisk","holdBurst","protectSlice","packReserve",
    "mechanic","tickUncertain","follow","saveForNext","momentumWake","planSuperseded","encoreKey"}) do
    local old=s[field]
    s[field]=true
    local k,r=v.ns.CrescendoChoice(s,"evis","SPEND",nil,v.time)
    assert(k=="evis" and r=="SPEND" and not s.crescendoKey and not s.crescendoObservation,field)
    s[field]=old
end
assert(v.status().changes==0)
v.finish()
print("Kick takes over the real icon. Defense, control, cooldowns, unknown resources and reserves all veto live changes.")

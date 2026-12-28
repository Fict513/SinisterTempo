-- Integration and regression scenes. All calls load the distributed TOC.
local fixture=assert(loadfile("tests/hunt170.lua"))("preview")
local w,n=fixture(672)
local probes=0
w.env.C_Secrets.ShouldUnitIdentityBeSecret=function()
    probes=probes+1
    return true
end
local hidden=n.Snapshot()
assert(not hidden.enemyID and probes==1)
w.env.C_Secrets.ShouldUnitIdentityBeSecret=function() return false end
-- Two complete kills with the same observed heal; no seeded model.
for k=1,2 do
    w.start()
    assert(n.CurrentPull().full)
    w.step(1) w.hp=80 w.event("UNIT_HEALTH","target")
    w.step(1)
    w.cast(11986,false)
    assert(w.move=="kick" and w.snap.healing)
    w.step(.2)
    w.targetCast=nil
    w.event("UNIT_SPELLCAST_STOP","target")
    w.step(1) w.hp=25 w.event("UNIT_HEALTH","target")
    w.step(1)
    w.alive,w.hp=false,0
    w.event("UNIT_HEALTH","target")
    w.engaged,w.combat=false,false
    w.event("PLAYER_REGEN_ENABLED")
    w.alive,w.hp=true,100
    w.event("PLAYER_TARGET_CHANGED")
end
w.energy=44
w.start()
w.cast(9532,false)
assert(w.snap.kickReserved==11986 and w.move~="kick" and w.reason=="SAVE")
w.command("why")
assert(w.logs[#w.logs]:find("Save Kick"))
w.cast(3333333,false)
assert(not w.snap.kickReserved and w.move=="kick")
n.db.dangerIDs[9532]=true
w.cast(9532,false)
assert(w.move=="kick" and not w.snap.kickReserved)
n.db.dangerIDs[9532]=nil
w.cast(11986,false)
assert(w.move=="kick" and w.snap.healing and not w.snap.kickReserved)
w.cast(11986,true)
assert(w.move~="kick" and w.snap.castLocked)
w.command("foresight")
assert(#w.logs>1)
assert(w.protectedOps+w.forbiddenCalls==0)

-- Rank two nearby enemies. Keep the previous one on slight timing drift.
w,n=fixture(589)
local e=w.env
local names={nameplate1=672,nameplate2=780}
local ends={nameplate1=101.8,nameplate2=102}
e.UnitGUID=function(u) return ("Creature-0-0-1-1-%d-01"):format(names[u] or w.mob) end
e.UnitIsUnit=function(u,t) return t=="player" and u:find("target$")~=nil end
e.UnitCastingInfo=function(u)
    if ends[u] then return "Heal",nil,nil,100000,ends[u]*1000,nil,"bar",false,11986 end
end
e.UnitName=function(u) return u end
w.start()
w.event("NAME_PLATE_UNIT_ADDED","nameplate1")
w.event("NAME_PLATE_UNIT_ADDED","nameplate2")
assert(w.snap.fightCount==3 and w.snap.focusUnit=="nameplate1" and w.snap.focusRisk and w.snap.holdBurst)
ends.nameplate2=101.75
w.event("UNIT_SPELLCAST_DELAYED","nameplate2")
assert(w.snap.focusUnit=="nameplate1")
ends.nameplate2=101.5
w.event("UNIT_SPELLCAST_START","nameplate2")
assert(w.snap.focusUnit=="nameplate2")
w.cc={{spellId=118,expirationTime=w.time+3}}
w.event("UNIT_AURA","nameplate2")
assert(not w.snap.focusRisk and not w.snap.cleaveWindow and w.reason~="SWITCH")
w.cc=nil
w.event("NAME_PLATE_UNIT_REMOVED","nameplate2")
assert(w.snap.focusUnit=="nameplate1")
w.step(2.1)
assert(not w.snap.focusRisk)
w.event("NAME_PLATE_UNIT_REMOVED","nameplate1")
assert(w.snap.fightCount==1 and not w.snap.focusName)
assert(w.protectedOps+w.forbiddenCalls==0)

-- A nearby engaged attacker can threaten the player while the primary is tanked.
local function survival(w)
    w.learned[5277],w.learned[2983]=true,true
    w.names[5277],w.names[2983]="Evasion","Sprint"
end
w,n=fixture(589,survival)
e=w.env
local health=54
e.UnitHealth=function(u) return u=="player" and health or 100 end
w.start()
w.event("NAME_PLATE_UNIT_ADDED","nameplate1")
assert(w.snap.pressureHold and w.reason=="DEFEND" and w.move=="evasion")
w.cooling[5277]=true
health=20
w.event("UNIT_HEALTH","player")
assert(w.move=="sprint")
w.cooling[5277]=false
e.UnitIsUnit=function(u,t) return t=="player" and u=="nameplate1target" end
w.event("UNIT_TARGET","target")
assert(w.snap.attackers==1 and w.move=="evasion")
w.cast(20793,false)
assert(w.move=="kick")
w.combat,w.engaged=false,false
w.event("PLAYER_REGEN_ENABLED")
w.command("auto off")
w.start()
assert(not w.snap.autoScene and not w.snap.pressureHold)
assert(w.protectedOps+w.forbiddenCalls==0)

-- Learn a repeated window, never infer a real immunity or keep a missed phase.
w,n=fixture(6487)
w.start()
for i=1,3 do
    w.aura,w.untilTime=9438,w.time+1
    w.event("UNIT_AURA","target")
    assert(w.snap.damageImmune and w.reason=="CONTROL")
    w.aura=nil
    w.step(1.1)
    if i<3 then w.step(4.9) end
end
assert(w.snap.phaseDeadline and not w.snap.phaseHold)
w.step(3.5)
assert(w.snap.phaseHold=="downtime" and w.snap.holdBurst and not w.snap.damageImmune)
w.step(1.6)
assert(not w.snap.phaseHold and not w.snap.phaseDeadline)
w.event("PLAYER_TARGET_CHANGED")
assert(not w.snap.phaseHold)
w,n=fixture(15727)
w.zone=531
w.event("PLAYER_TARGET_CHANGED")
w.start()
w.aura,w.untilTime=26235,w.time+4
w.event("UNIT_AURA","target")
assert(w.snap.phaseBurst==w.untilTime)
w.step(4.1)
assert(not w.snap.phaseBurst and not w.snap.phaseAura)
assert(w.protectedOps+w.forbiddenCalls==0)
print("Foresight passed real pull history, interrupt reserves, nearby priority, pressure, phase forecasts and expiry.")

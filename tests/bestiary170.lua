local create=dofile("tests/client.lua")
local w=create("ROGUE",{fight="level",levelDirect=true,levelKick="heals",utility=true})
local e,ns=w.env,w.ns
local key="510/32/field"
w.mob,w.hp,w.spawn=510,100,1
w.learned[1766],w.cost[1766]=true,25
e.IsInInstance=function() return false,"none" end
e.UnitIsPlayer=function() return false end
e.UnitPlayerControlled=function() return w.pet or false end
e.UnitIsBossMob=function() return false end
e.UnitLevel=function() return 32 end
e.UnitClassification=function() return "normal" end
e.UnitGUID=function()
    if w.hideID then error("Should not read restricted identity") end
    return ("Creature-0-1-2-3-%d-%d"):format(w.mob,w.spawn)
end
e.UnitName=function() return "Field test" end
e.UnitHealth=function(unit) return unit=="player" and 100 or w.hp end
e.UnitHealthMax=function() return 100 end
e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
e.C_Secrets.ShouldUnitIdentityBeSecret=function() return w.hideID or false end
w.login()

-- Neither anonymous results nor text errors imply a poison immunity.
w.event("UNIT_COMBAT","target","IMMUNE")
w.event("UI_ERROR_MESSAGE",0,"Immune")
assert(ns.Immunity("target").count==1 and not ns.Immunity("target").poison)
w.command("immune poison")
w.command("immune stun")
w.command("immune bleed")
assert(#ns.db.immuneMarks==1)
ns.LoadImmunity()
local marks=ns.Immunity("target")
assert(marks.poison and marks.stun and marks.bleed and not marks.kick and marks.count==0)
assert(ns.L.immuneNames.stun:find("Kidney Shot"))
w.hideID=true
assert(not ns.Immunity("target"))
w.hideID,w.pet=false,true
assert(not ns.Immunity("target"))
w.pet=nil
w.command("immune clear")
assert(#ns.db.immuneMarks==0)

local function start()
    w.alive,w.hp,w.spawn=true,100,w.spawn+1
    w.event("PLAYER_TARGET_CHANGED")
    assert(ns.CurrentPull() and ns.CurrentPull().full)
end
local function hit(dt,hp)
    w.step(dt)
    w.hp=hp
    w.event("UNIT_HEALTH","target")
end
local function cast(id,channel)
    local event=channel and "UNIT_SPELLCAST_CHANNEL_" or "UNIT_SPELLCAST_"
    if channel then w.targetChannel="Localized" else w.targetCast="Localized" end
    w.castID,w.castStarted,w.castEndMs,w.noKick=id,w.time*1000,(w.time+1)*1000,false
    w.event(event.."START","target")
    w.event(event.."START","target")
    w.targetChannel,w.targetCast=nil,nil
    w.event(event.."STOP","target")
end
local function finish()
    w.step(.5)
    w.alive,w.hp=false,0
    w.event("UNIT_HEALTH","target")
end
local flee="%s attempts to run away in fear!"
local function emote(text,guid)
    w.event("CHAT_MSG_MONSTER_EMOTE",text,"Field test",nil,nil,nil,nil,nil,nil,nil,nil,nil,guid)
end
local function train()
    start()
    hit(.5,93)
    cast(777777) -- Seen but unclassified. No danger inference.
    hit(.5,89)
    cast(5782)
    hit(1,71)
    cast(2054,true)
    hit(2,42)
    cast(2054,true)
    emote(flee,e.UnitGUID())
    assert(not ns.CurrentPull().fled)
    hit(.5,21)
    emote(flee,"Creature-0-1-2-3-510-FFFF")
    emote(w.secret,e.UnitGUID())
    emote(flee,w.denied)
    emote("Field test is afraid!",e.UnitGUID())
    assert(not ns.CurrentPull().fled)
    emote(flee,e.UnitGUID())
    emote("Field test attempts to run away in fear!",e.UnitGUID())
    assert(ns.CurrentPull().fled)
    finish()
end
train()
start()
assert(not ns.BestiaryThreat(w.time))
train()
local row=assert(ns.BestiaryEntry(key))
assert(#row.spells==3 and row.flees==2)
assert(row.spells[1].kind=="ability" and row.spells[1].count==2)
assert(row.spells[2].kind=="control" and row.spells[3].kind=="heal" and row.spells[3].channel)
assert(row.spells[3].period==2 and row.spells[3].periodCount==2)
for _,c in ipairs(row.spells) do assert(not (c.name or c.guid or c.last or c.label)) end
ns.InitBestiary()
start()
local origin=w.time
local first=assert(ns.BestiaryThreat(w.time))
assert(first.id==5782 and first.due==origin+1)
hit(1,90)
cast(5782)
local nextCast=assert(ns.BestiaryThreat(w.time))
assert(nextCast.id==2054 and nextCast.due==origin+2 and nextCast.period==2)
hit(1,50)
cast(2054,true)
assert(ns.BestiaryThreat(w.time).due==origin+4)
hit(.5,25)
local s=ns.Snapshot()
ns.ObserveBestiary(s,w.time)
assert(s.fleeRisk and s.enemyThreat and s.enemyThreat.kind=="heal")
w.hideID=true
assert(not ns.BestiaryThreat(w.time))
w.hideID=false
w.step(2)
assert(not ns.BestiaryThreat(w.time)) -- no automatic timer rollover
hit(.1,34)
assert(not ns.CurrentPull() and not ns.BestiaryThreat(w.time)) -- healed
w.mob=511
start()
assert(not ns.BestiaryThreat(w.time))
cast(w.secret)
assert(not ns.CurrentPull().enemySpells)
hit(.5,70)
cast(2054)
hit(.5,35)
ns.CurrentPull().mixed=true
finish()
assert(not ns.BestiaryEntry("511/32/field"))
w.mob=510
start()
hit(.5,70)
hit(.5,33)
finish()
assert(not ns.BestiaryEntry(key)) -- comparable pull without the signals

-- Profile spell priority is scoped to the matched NPC. A player danger
-- mark is checked again when predicting, including after removal.
w.mob=476
ns.db.dangerIDs[777777]=true
for i=1,2 do
    start()
    hit(.5,90)
    cast(777777)
    hit(.5,65)
    cast(20793)
    finish()
end
start()
assert(ns.BestiaryThreat(w.time).id==777777)
ns.db.dangerIDs[777777]=nil
local profileCast=assert(ns.BestiaryThreat(w.time))
assert(profileCast.id==20793 and profileCast.kind=="danger")
assert(not ns.BestiaryThreat(w.time,{enemyID=w.secret}))
assert(not ns.BestiaryThreat(w.time,{enemyID=510}))
w.mob=510

-- Rebuild the allowlist on load. Over-limit, malformed and private data
-- must neither escape the save boundary nor become a threat.
local saved={}
for i=1,60 do
    local r={key=i.."/32/field",flees=2,spells={},name="Do not retain"}
    for j=1,9 do
        r.spells[j]={id=j,kind="heal",count=2,time=1,channel=false,guid="Do not retain"}
    end
    saved[i]=r
end
ns.db.bestiary=saved
ns.InitBestiary()
assert(#ns.db.bestiary==48 and not ns.BestiaryEntry("1/32/field"))
local last=assert(ns.BestiaryEntry("60/32/field"))
assert(#last.spells==6 and not last.name and not last.spells[1].guid)
ns.db.bestiary={w.secret,w.denied,{key=w.secret},{key="0/32/field",flees=3,spells={}},
    {key=key,flees=0,spells={{id=w.secret},{id=2054,channel=false,kind="heal",count=2,time=0/0}}}}
ns.InitBestiary()
assert(#ns.db.bestiary==0)
train()
w.command("learn reset")
assert(#ns.db.bestiary==0 and not ns.BestiaryEntry(key))
assert(w.forbiddenCalls+w.protectedOps==0)
print("Bestiary passed immunity marks, cast and channel windows, retreat evidence, resets and bounded storage.")

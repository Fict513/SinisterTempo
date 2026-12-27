local create=dofile("tests/client.lua")
local w=create("ROGUE",{fight="short",kick=true})
local e,ns=w.env,w.ns
w.hp,w.kind,w.cp,w.group,w.rank,w.aggro=25,7,1,false,3,true
e.IsInInstance=function() return false,"none" end
e.UnitIsPlayer=function() return w.player or false end
e.IsInGroup=function() return w.group end
e.UnitIsUnit=function(unit,v) return unit=="targettarget" and v=="player" and w.aggro end
e.UnitCreatureType=function() return "Humanoïde",w.kind end
e.UnitClassification=function() return "normal" end
e.UnitIsBossMob=function() return w.boss or false end
e.UnitThreatSituation=function() return w.rank end
e.C_Secrets.ShouldUnitThreatStateBeSecret=function() return w.noThreat or false end
e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return w.noHealth or false end
e.UnitHealth=function(u) return u=="player" and 100 or w.hp end
e.UnitHealthMax=function() return 100 end
e.C_UnitAuras.GetUnitAuras=function() return w.control and {{spellId=118}} or {} end
local range=e.C_Spell.IsSpellInRange
e.C_Spell.IsSpellInRange=function(id,u)
    if w.far==id then return false end
    return range(id,u)
end
for id,cost in pairs({[1966]=20,[25302]=20,[408]=25,[8643]=25,[1766]=25}) do
    w.learned[id],w.cost[id]=true,cost
end
w.names[25302],w.names[8643]="Feint","Kidney Shot"
local function cue(want)
    local actual
    for _,t in ipairs(w.labels) do
        if t:IsVisible() and t.text and (t.text:find("May flee") or t.text:find("Aggro  ")) then
            assert(t.parent.mouse==false and not actual)
            actual=t.parent.image.texture-7000000
            assert(t.text:find(w.names[actual],1,true))
        end
    end
    assert(actual==want,("Cue %s expected %s"):format(tostring(actual),tostring(want)))
    assert(w.protectedOps+w.forbiddenCalls==0)
end
local function refresh(want)
    w.event("SPELL_UPDATE_USABLE")
    cue(want)
end
w.login()
cue(nil)
assert(w.icon()==1752)
w.command("utility on")
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
cue(8643)
assert(w.icon()==1752)
w.command("why") assert(w.logs[#w.logs]:find("Kidney Shot"))
w.hp=26 w.event("UNIT_HEALTH","target") cue(nil)
w.hp=24 w.event("UNIT_HEALTH","target") cue(8643)
w.aggro=false w.event("UNIT_TARGET","target") cue(nil)
w.aggro=true w.event("UNIT_TARGET","target") cue(8643)
for _,pair in ipairs({{"hp",w.secret},{"kind",w.denied},{"noHealth",true},{"cp",0},{"cp",3},{"kind",1},
    {"secretCP",true},{"energy",20},{"secretPowers",true},{"hiddenCD",true},{"unreadable",8643},{"boss",true},
    {"far",8643},{"group",w.secret},{"player",true}}) do
    local key,val=unpack(pair)
    local old=w[key]
    w[key]=val refresh(nil)
    w[key]=old refresh(8643)
end
w.cooling[8643]=true refresh(nil)
w.cooling[8643]=nil
w.group=true w.event("GROUP_ROSTER_UPDATE") cue(25302)
assert(w.icon()==1752)
w.rank=1 w.event("UNIT_THREAT_SITUATION_UPDATE","player") cue(nil)
w.rank=2 w.event("UNIT_THREAT_SITUATION_UPDATE","player") cue(25302)
w.noThreat=true refresh(nil)
w.noThreat=false w.rank=w.secret refresh(nil)
w.rank=3 w.far=25302 refresh(nil)
w.far=nil refresh(25302)
w.control=true w.event("UNIT_AURA","target") cue(nil)
assert(w.icon()==118)
w.control=false w.event("UNIT_AURA","target") cue(25302)
w.targetCast,w.noKick,w.castEndMs="Healing Touch",false,(w.time+3)*1000
w.event("UNIT_SPELLCAST_START","target")
cue(nil)
assert(w.icon()==1766)
w.targetCast=nil w.event("UNIT_SPELLCAST_STOP","target")
cue(25302)
local s=ns.Snapshot()
assert(not ns.AcceptClient(s,"feint") and not ns.AcceptClient(s,"kidney"))
w.combat=false
w.event("PLAYER_REGEN_ENABLED")
w.command("utility off") cue(nil)
assert(not ns.db.utility and w.icon()==1752)
print("Situational utility passed solo and group cues, ranks, costs, range, suppression, priority and inaccessible values.")

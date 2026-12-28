-- Load the real manifest and client event loop. None of these switches
-- should require an action button, an automatic cast or a settings write.
local create=dofile("tests/client.lua")
local function setup(options,instance)
    local w=create("ROGUE",options or {autoMode=true,levelDirect=true,fight="level",burst=false})
    local e=w.env
    w.cp,w.energy,w.hp,w.classification=0,95,100,"normal"
    w.learned[13877],w.cost[13877]=true,25
    w.kind=instance or "none"
    e.IsInInstance=function() return w.kind~="none",w.kind end
    e.UnitHealth=function(u) return u=="player" and 100 or w.hp end
    e.UnitHealthMax=function() return 100 end
    e.UnitClassification=function() return w.classification end
    e.UnitIsBossMob=function() return w.boss or false end
    e.UnitIsPlayer=function(u) return u=="nameplate1target" or u=="nameplate2target" or w.pvp or false end
    e.UnitLevel=function() return 32 end
    e.UnitGUID=function() return "Creature-0-0-0-0-510-abcd" end
    e.UnitIsUnit=function(u,v)
        if v=="target" then return w.same or false end
        return v=="player" and (u=="targettarget" or not w.other)
    end
    e.UnitInParty=function(u) return w.party or false end
    e.UnitInRaid=function(u) return w.raid end
    e.UnitExists=function(u) return u~="target" or w.target end
    e.UnitCanAttack=function() return true end
    e.UnitIsVisible=function() return not w.hidden end
    e.UnitAffectingCombat=function(u) return w.engaged and (u~="nameplate2" or not w.bystander) or false end
    e.C_Spell.IsSpellInRange=function(id,u)
        if u=="target" then return w.inRange end
        if w.rangeUnknown then return w.secret end
        return not w.far
    end
    e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
    e.C_UnitAuras.GetUnitAuras=function(u)
        if u=="target" then return w.targetAuras or {} end
        return w.auras or {}
    end
    w.login()
    w.combat,w.engaged=true,true
    w.event("PLAYER_REGEN_DISABLED")
    function w.add() w.event("NAME_PLATE_UNIT_ADDED","nameplate1") end
    function w.remove() w.event("NAME_PLATE_UNIT_REMOVED","nameplate1") end
    function w.check(scene,allowed)
        local s=w.ns.Snapshot()
        assert(s.autoScene==scene,tostring(s.autoScene).." expected "..tostring(scene))
        if allowed~=nil then assert((w.ns.BladeAllowed(s.config) and true or false)==allowed) end
        assert(w.protectedOps+w.forbiddenCalls==0)
        return s
    end
    return w,w.ns
end

-- Opt-in only. A saved manual cleave selection must survive auto on/off.
local w,ns=setup({fight="level",levelDirect=true,cleave=true})
assert(not ns.db.autoMode and not ns.db.playbook)
w.combat,w.engaged=false,false
w.event("PLAYER_REGEN_ENABLED")
w.command("auto on")
assert(ns.db.autoMode and ns.db.cleave and not ns.db.playbook)
w.combat,w.engaged=true,true w.event("PLAYER_REGEN_DISABLED")
w.check("autoSingle",false)
assert(w.icon()~=13877)
w.add()
local s=w.check("autoPack",true)
assert(w.icon()==13877 and s.config.strategy=="cleave" and s.cleaveWindow and not s.config.burst)
assert(ns.db.strategy=="balanced" and ns.db.preset=="normal" and ns.db.cleave)
w.command("auto status") assert(w.logs[#w.logs]:find("Auto · Multiple enemies",1,true))
w.command("status") assert(table.concat(w.logs," "):find("Cleave First",1,true))
w.remove() w.check("autoSingle",false) assert(w.icon()~=13877)
w.combat,w.engaged=false,false w.event("PLAYER_REGEN_ENABLED")
w.command("auto off")
assert(ns.db.cleave and not ns.db.autoMode and not ns.db.playbook)
w.check(nil,true)

-- A switch to an actual boss takes precedence over extra enemies, even
-- during direct leveling. The selected strategy stays per character.
w,ns=setup({fight="level",autoMode=true,levelDirect=true,bossStrategy="finish",packStrategy="balanced"},"party")
w.add()
assert(w.check("autoPack",true).config.strategy=="balanced")
w.boss=true w.event("PLAYER_TARGET_CHANGED")
s=w.check("autoBoss",false)
assert(not s.short and s.config.strategy=="finish" and w.icon()~=13877)
w.boss=false w.classification="worldboss" w.event("PLAYER_TARGET_CHANGED") w.check("autoBoss",false)
w.classification="normal" w.event("PLAYER_TARGET_CHANGED") w.check("autoPack",true)
assert(ns.db.fight=="level" and ns.db.strategy=="balanced" and ns.db.preset=="normal")
w.command("boss") w.check(nil,false)
w.command("pack") w.check(nil,true)
w.command("resume") w.check("autoPack",true)
w.command("hold on") w.check(nil,false)
w.command("hold off") w.check("autoPack",true)
w.command("st") assert(not ns.db.autoMode) w.check(nil,false)

-- Protect bystanders, crowd control, restricted values, range and plate cap.
w,ns=setup()
w.add() w.check("autoPack",true)
for _,list in ipairs({w.secret,w.denied,{{spellId=118}},{{spellId=w.secret}},{w.secret}}) do
    w.auras=list w.event("UNIT_AURA","nameplate1") w.check("autoBlocked",false)
    assert(w.icon()~=13877)
end
w.auras={} for j=1,12 do w.auras[j]={spellId=j} end
w.check("autoBlocked",false)
w.auras={} w.targetAuras={{spellId=6770}} w.event("UNIT_AURA","target") w.check("autoBlocked",false)
w.targetAuras=nil w.event("UNIT_AURA","target") w.check("autoPack",true)
w.bystander=true w.event("NAME_PLATE_UNIT_ADDED","nameplate2") w.check("autoBlocked",false)
w.event("NAME_PLATE_UNIT_REMOVED","nameplate2")
w.far=true w.step(.5) w.check("autoSingle",false) assert(w.icon()~=13877)
w.far=nil w.rangeUnknown=true w.check("autoBlocked",false)
w.rangeUnknown=nil w.same=w.secret w.check("autoBlocked",false)
w.same=true w.check("autoSingle",false)
w.same=nil w.hidden=true w.check("autoBlocked",false)
w.hidden=false w.boss=w.secret w.check("autoBlocked",false)
w.boss=nil w.pvp=true w.check(nil,false)
w.pvp,w.bystander=false,false w.check("autoPack",true)
for j=2,13 do w.fire("NAME_PLATE_UNIT_ADDED","nameplate"..j) end
assert(#w.pending==1) w.flush()
assert(w.check("autoBlocked",false).crowded)

-- Group membership must be readable. A roster change removes the cue.
w,ns=setup(nil,"raid")
w.other=true w.add() w.check("autoBlocked",false)
w.party=true w.event("GROUP_ROSTER_UPDATE") w.check("autoPack",true)
assert(w.icon()==13877)
w.party=nil w.raid=6 w.event("UNIT_TARGET","nameplate1") w.check("autoPack",true)
w.raid=w.secret w.event("GROUP_ROSTER_UPDATE") w.check("autoBlocked",false)
assert(w.icon()~=13877)
w.raid=nil w.other=false w.event("UNIT_TARGET","nameplate1") w.check("autoPack",true)
w.command("cleave") assert(not ns.db.autoMode and ns.db.cleave)

for _,kind in ipairs({"pvp","arena","scenario"}) do
    w,ns=setup(nil,kind) w.add() w.check(nil,false) assert(w.icon()~=13877)
end
w,ns=setup({autoMode=true,blade=false,burst=true})
w.add() w.check("autoSingle",false)
w,ns=setup({autoMode=true,adaptive=false})
w.add() w.check(nil,false)
w,ns=setup({autoMode=true,fight="short"})
w.add() w.check(nil,false)
w,ns=setup({autoMode="on"}) assert(not ns.db.autoMode)

-- The actual interrupt still wins. Counter hints never press it.
w,ns=setup({autoMode=true,levelDirect=true,fight="level",kick=true,levelKick="ready"})
w.learned[1766],w.names[1766],w.cost[1766]=true,"Kick",25
w.event("SPELLS_CHANGED") w.add()
w.targetCast,w.noKick,w.castEndMs="Healing Touch",false,(w.time+3)*1000
w.event("UNIT_SPELLCAST_START","target")
assert(w.icon()==1766 and w.protectedOps+w.forbiddenCalls==0)
print("Automatic fight advice passed mode changes, holds, party, raid, control, unknowns, range, combat priorities and manual overrides.")

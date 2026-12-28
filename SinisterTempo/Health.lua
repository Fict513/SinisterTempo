local addonName, ns = ...
local reviewedVersion, reviewedBuild, reviewedInterface = "1.60.1", "71619", 16001
local warned

local function version()
    local v, b, _, ui = GetBuildInfo()
    return v == reviewedVersion and tostring(b) == reviewedBuild and ui == reviewedInterface,
        tostring(v) .. "." .. tostring(b) .. " / " .. tostring(ui)
end

function ns.CheckBuild()
    if warned or InCombatLockdown() then return end
    warned = true
    if not version() then
        print("Sinister Tempo   Client build changed. Use /stempo check to review compatibility.")
    end
end

local function access(v)
    return v ~= nil and "readable" or "unknown"
end

function ns.PrintHealthBuild()
    local matches, build = version()
    local release = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName,"Version")
    print("Sinister Tempo" .. " " .. (release or "") .. "   Rogue   " .. build ..
          (matches and "   Matches reviewed build" or "   Unverified build. Review required."))
end

local function printReadings(s)
    local known=s.known
    local slice = "not tracked"
    if known.slice and not s.short then slice = access(s.sliceLeft) end
    -- Unusable spells may skip the cooldown query entirely.
    local read,eligible=0,s.cooldownChecks or 0
    for _ in pairs(s.ready) do read=read+1 end
    print("Last update   CP " .. access(s.cp) .. "   Energy " .. access(s.energy) ..
        "   Slice and Dice " .. slice .. "   Cooldown flags " ..
        (eligible>0 and (read .. "/" .. eligible .. " readable") or "not applicable"))
end

-- Function presence does not imply access. Check names only on demand.
-- Never call a game data API to fill a gap in the last filtered snapshot.
function ns.PrintRestrictions(s,reason,why)
    local missing={}
    local function need(name,fn)
        if type(fn)~="function" then missing[#missing+1]=name end
    end
    need("UnitExists",UnitExists)
    need("UnitCanAttack",UnitCanAttack)
    need("UnitIsDeadOrGhost",UnitIsDeadOrGhost)
    need("IsMounted",IsMounted)
    need("GetComboPoints",GetComboPoints)
    need("UnitPower",UnitPower)
    need("UnitPowerMax",UnitPowerMax)
    need("GetPowerRegen",GetPowerRegen)
    need("UnitCastingInfo",UnitCastingInfo)
    need("UnitChannelInfo",UnitChannelInfo)
    local cfg=ns.RotationConfig()
    local leveling=cfg.preset=="normal" and cfg.fight=="level"
    if leveling then
        need("UnitHealth",UnitHealth)
        need("UnitHealthMax",UnitHealthMax)
        need("ShouldUnitHealthMaxBeSecret",C_Secrets and C_Secrets.ShouldUnitHealthMaxBeSecret)
        need("UnitClassification",UnitClassification)
        if not cfg.kickHeals then
            need("UnitIsPlayer",UnitIsPlayer)
            if cfg.survival then need("UnitIsUnit",UnitIsUnit) end
        end
    end
    if cfg.kick then need("UnitAffectingCombat",UnitAffectingCombat) end
    if cfg.kickHeals then
        need("UnitName",UnitName)
        need("UnitIsUnit",UnitIsUnit)
        need("UnitIsVisible",UnitIsVisible)
        need("UnitIsPlayer",UnitIsPlayer)
    end
    need("IsStealthed",IsStealthed)
    need("canaccesstable",canaccesstable)
    need("IsSpellKnown",C_SpellBook and C_SpellBook.IsSpellKnown)
    need("ShouldUnitPowerBeSecret",C_Secrets and C_Secrets.ShouldUnitPowerBeSecret)
    need("ShouldSpellAuraBeSecret",C_Secrets and C_Secrets.ShouldSpellAuraBeSecret)
    need("GetPlayerAuraBySpellID",C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID)
    for _,name in ipairs({"IsSpellUsable","IsSpellInRange","GetSpellCooldown","GetSpellPowerCost","GetSpellTexture"}) do
        need(name,C_Spell and C_Spell[name])
    end
    if ns.db.assist then
        need("C_AssistedCombat.IsAvailable",C_AssistedCombat and C_AssistedCombat.IsAvailable)
        need("C_AssistedCombat.GetNextCastSpell",C_AssistedCombat and C_AssistedCombat.GetNextCastSpell)
    end
    print(#missing>0 and "APIs unavailable   "..table.concat(missing,", ") or "Checked API functions present. Access can vary in combat.")
    if not s then return print("Combat data not sampled. "..why) end
    if leveling and not s.stealth then
        local target=s.targetHealthRead and "readable" or "unknown"
        local player=cfg.survival and access(s.danger) or "survival off"
        print("Leveling   Target health "..target.."   Player health "..player)
    end
    if s.melee==false and not s.interruptible and not s.switchLeft and reason~="DEFEND" then return print("Combat data not sampled. Move into melee range.") end
    if s.stealth then return print("Stealth active. Opener only. Energy "..access(s.energy)..".") end
    local source=reason=="CLIENT" and "WoW suggestion" or reason=="GUIDE" and "Conditional guide" or "Local rotation"
    print(source.."   "..ns.ModeLabel(s.short).."   Melee range "..access(s.melee))
    printReadings(s)
    if s.cp==nil then print("Check combo points manually before building or spending.") end
    if s.energy==nil or s.maximum==nil then print("Energy estimates are unavailable.") end
    if not s.short and s.known.slice and s.sliceLeft==nil then print("Check Slice and Dice manually.") end
    if s.kickNote then print("Kick   "..s.kickNote) end
    if cfg.kickHeals then
        print("Heals   "..(reason=="SWITCH" and "Nearby healer in Kick range." or s.healing and "Healing cast detected." or "No confirmed healing target.")
            .."   Nearby alerts require readable enemy nameplates.")
        if s.interruptible and s.healLimit=="cooldown" then
            print("Target heal   Kick shows an active cooldown.")
        elseif s.interruptible and s.healLimit=="energy" then
            print("Target heal   Kick needs more Energy.")
        end
    end
    if reason=="GUIDE" or reason=="CLIENT" then print(why) end
end

-- Only report what the active icon could actually read. Never query a
-- protected cooldown duration or try to recover a value from the bars.
function ns.PrintHealth(s, pending, shownKey)
    ns.PrintHealthBuild()
    local cfg, book = ns.RotationConfig(), ns.book
    if not book or pending then return print("Updating spell data. Try /stempo check again after the icon updates.") end
    ns.TrainingCheck()
    local known = book.known
    if s and shownKey and known[shownKey] and book.icons[shownKey] then
        print(string.format(ns.L.iconCheck, book.labels[shownKey] or ns.L.UNKNOWN, known[shownKey], book.icons[shownKey]))
    end
    print("Rotation   " .. (cfg.dagger and "Combat Daggers" or "Standard Combat") .. "   "
        .. ns.ModeLabel(s and s.short) .. "   Burst " .. (ns.db.burst and "on" or "off") .. ns.HoldLabel(cfg) .. "   Kick " .. ns.KickMode(cfg))
    print("Strategy   "..ns.L["strategy_"..cfg.strategy].."   Encounter "..(cfg.encounter or "untagged")
        .."   Weapon label "..(cfg.weapon or "unset").."   History saving "..(cfg.saveHistory and "on" or "off"))
    local notes = {}
    local function note(text) notes[#notes+1]=text end
    if not cfg.enabled then note("Rotation hidden. Use /stempo on.") end
    if cfg.unlocked then note("Preview active. Use /stempo lock.") end
    if not known.strike and not known.backstab then note("No learned builder was detected.") end
    if not known.evis then note("Eviscerate not detected.") end
    if cfg.dagger and not known.backstab then note("Backstab not detected. Check your dagger setup.") end
    if not ns.ShortFight(cfg,book) and not known.slice then note("Slice and Dice not detected. Direct damage applies.") end
    if cfg.kick and not known.kick then note("Kick reminders enabled, but Kick was not detected.") end
    if cfg.burstOnly then note("Adrenaline Rush and Cold Blood held. Use /stempo hold off to release.")
    elseif cfg.held then note("Major cooldowns held. Use /stempo hold off to release.") end
    if cfg.preset=="pack" and not ns.db.blade then note(ns.L.pack.." selected with Blade Flurry disabled.") end
    if ns.BladeAllowed(cfg) and not known.blade then note("Blade Flurry not detected.") end
    if cfg.preset=="normal" and not cfg.cleave and cfg.burst and cfg.blade then
        note("Burst permits Blade Flurry on single targets. Use Boss to exclude it.")
    end
    if cfg.burst and not (cfg.rush and known.rush or cfg.cold and known.cold or ns.BladeAllowed(cfg) and known.blade) then
        note("Burst is on with no permitted major cooldown detected.")
    end
    if #notes == 0 then print("Configuration   No conflicts detected.") end
    for _,message in ipairs(notes) do print("Check   " .. message) end
    if not s or not s.valid or s.busy or s.stealth or (s.melee == false and shownKey~="kick" and shownKey~="sprint") then
        return print("Combat data not sampled. Check with an active rotation and a living enemy in melee range.")
    end
    printReadings(s)
end

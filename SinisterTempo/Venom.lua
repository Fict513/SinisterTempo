-- A suggestion is only text. The buttons use the player's saved selection
-- and check the weapon and physical stock again on every left click.
local _,ns=...
local L=ns.L
L.venom={
    immune="Poison immunity marked · keep your current coating",
    blocked="Check the weapon and its current coating first",
    unavailable="No suitable poison verified in your bags",
    instant="Instant · immediate damage",
    short="Instant · short fights favor immediate damage",
    control="Instant · avoid periodic damage near possible crowd control",
    runner="Crippling · this enemy has fled repeatedly",
    caster="Mind-numbing · may slow a susceptible caster",
    observed="Mind-numbing · repeated casts on previous pulls",
    sustained="Deadly · longer fights on previous pulls",
    faster="%s · faster swings on this hand",
    spare="Crippling · optional movement slow",
    single="One vial at this rank · reserve it for the other hand",
}
local T=L.venom
local function readable(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end
local function readsFalse(fn)
    if not fn then return false end
    local ok,v=pcall(fn)
    return ok and readable(v) and v==false
end
local function speed(v)
    return readable(v) and type(v)=="number" and v>=.1 and v<math.huge
end

-- Attack intervals are a tie-breaker for assigning a utility or stacking
-- effect to one hand. They cannot establish hit chance or poison proc rate.
local function preferred(hands)
    if not hands[16] then return 17 end
    if not hands[17] then return 16 end
    if UnitAttackSpeed and readsFalse(C_Secrets and C_Secrets.ShouldUnitStatsBeSecret) then
        local ok,mh,oh=pcall(UnitAttackSpeed,"player")
        if ok and speed(mh) and speed(oh) and mh~=oh then return mh<oh and 16 or 17,true end
    end
    return 17
end

local function caster(x)
    if x.first and not x.first.channel then return T.observed end
    -- Bestiary also records interruptible but unclassified spells. A single
    -- sighting or an instant melee ability on the roster isn't a cast pattern.
    for _,cast in ipairs(x.memory and x.memory.spells or {}) do
        if cast.count>=2 and not cast.channel then return T.observed end
    end
    local b=x.profile
    if not b then return end
    if b.role=="caster" or b.role=="healer" or b.heal then return T.caster end
    for _,spell in pairs(b.spells or {}) do
        if spell.priority=="heal" or spell.phase=="heal" then return T.caster end
    end
end
local function controlPossible(x)
    local b=x.profile
    if ns.db.preset=="pack" or ns.db.cleave or b and b.role=="pack" then return true end
    for _,spell in pairs(b and b.spells or {}) do
        if spell.phase=="adds" then return true end
    end
    -- An incomplete aura or plate scan must never clear the periodic option.
    return not readsFalse(ns.CoatingControlRisk)
end

function ns.VenomAdvice(x,slot)
    if not x or (slot~=16 and slot~=17) then return end
    if x.notes and x.notes.poison then return T.immune end
    local hands,bag=ns.AvailableCoatings()
    if not hands then
        -- The general enemy reference can still describe a family when this
        -- character has no coating controls. No verified stock is implied.
        if ns.coatingButtons then return T.unavailable end
        return
    end
    if not hands[slot] then return T.blocked end
    local primary,faster=preferred(hands)
    local short=ns.db.fight=="short" or x.life and x.life<=6
    local long=not short and x.life and x.life>=15
    local slow=bag.crippling and x.runner
    local cast=bag.mind and caster(x)
    local special=slow and T.runner or cast
    local risk
    if not special and bag.deadly and long then
        risk=controlPossible(x)
        if not risk then special=T.sustained end
    end
    if special and slot==primary then
        return faster and T.faster:format(special) or special
    end
    if bag.instant then
        if not special and bag.instant==1 and hands[16] and hands[17] then
            -- Do not spend one bottle twice in a two-hand report. Give an
            -- uncoated weapon priority over one with time remaining.
            local first=hands[17].kind=="none" and hands[16].kind~="none" and 17 or 16
            if slot~=first then return bag.crippling and T.spare or T.single end
        end
        return short and T.short or risk and T.control or T.instant
    end
    if slow and cast then return cast end
    if bag.crippling and not slow then
        if not special and bag.crippling==1 and slot~=primary then return T.single end
        return T.spare
    end
    return T.unavailable
end

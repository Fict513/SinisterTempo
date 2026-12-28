-- Read only the requested hostile unit. A profile is independent of pull
-- history, training, role estimates, health and the selected preset.
local _,ns=...
local function readable(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end
local function read(fn,...)
    if not fn then return end
    local ok,v=pcall(fn,...)
    if ok and readable(v) then return v end
end
local function validID(id)
    return type(id)=="number" and id>0 and id<=2147483647 and id%1==0
end

function ns.PublicCreatureID(unit)
    if not C_Secrets then return end
    local guard=C_Secrets.ShouldUnitIdentityBeSecret
    if guard and read(guard,unit)~=false then return end
    if UnitCreatureID then
        -- No second identity probe after a denied, secret or invalid read.
        if not guard then return end
        local id=read(UnitCreatureID,unit)
        if validID(id) then return id end
        return
    end
    -- Older API surfaces can lack both the predicate and UnitCreatureID.
    -- Only accept a public, complete Creature GUID. Never keep the GUID.
    local guid=read(UnitGUID,unit)
    if type(guid)~="string" or #guid>128 then return end
    local digits=guid:match("^Creature%-%x+%-%x+%-%x+%-%x+%-(%d+)%-%x+$")
    local id=digits and #digits<=10 and tonumber(digits)
    if validID(id) then return id end
end

-- Roster zones use AreaTable IDs. GetInstanceInfo returns a Map ID in
-- slot eight (https://wowaddons.gg/forever-api/Instance). Never compare
-- a localized zone label or assume those two number spaces are equal.
local mapByZone={
    [209]=33,[491]=47,[717]=34,[718]=43,[719]=48,[721]=90,[722]=129,[796]=189,
    [1176]=209,[1337]=70,[1477]=109,[1581]=36,[1583]=229,[1584]=230,[1977]=309,
    [2017]=329,[2057]=289,[2100]=349,[2159]=249,[2557]=429,[2677]=469,
    [2437]=389,[2717]=409,[3428]=531,[3429]=509,[3456]=533,
}
local function matchesMap(profile)
    local expected=mapByZone[profile.zone]
    if not expected or not GetInstanceInfo then return true end
    local ok,_,_,_,_,_,_,_,map=pcall(GetInstanceInfo)
    if not ok or not readable(map) then return false end
    -- Defias Watchmen also patrol the uninstanced Westfall mines.
    return map==expected or (profile.id==1725 and map==0)
end
function ns.IdentifyEnemy(unit,validated)
    unit=unit or "target"
    -- Only the synchronous snapshot has already run ValidTarget. Every
    -- standalone, tooltip and plate lookup must establish hostility itself.
    if not (unit=="target" and validated==true) then
        if read(UnitExists,unit)~=true or read(UnitCanAttack,"player",unit)~=true
            or read(UnitIsDeadOrGhost,unit)~=false then return end
    end
    if read(UnitIsPlayer,unit)~=false or (UnitPlayerControlled and read(UnitPlayerControlled,unit)~=false) then return end
    local id=ns.PublicCreatureID(unit)
    if id then
        local b=ns.enemyProfiles and ns.enemyProfiles[id]
        if b and matchesMap(b) then return b,id end
        return nil,id
    end
end

-- A cast is evidence of an attempt. An expiring aura on this target is
-- evidence of a current effect. Neither proves that a Kick can land.
function ns.BossAuras(s)
    local list=s.boss and s.boss.auras
    if not list or not C_Secrets or not C_UnitAuras or not canaccesstable then return end
    for _,row in ipairs(list) do
        if read(C_Secrets.ShouldSpellAuraBeSecret,row.id)==false then
            local a=read(C_UnitAuras.GetUnitAuraBySpellID,"target",row.id)
            if type(a)=="table" and canaccesstable(a) and readable(a.spellId) and a.spellId==row.id then
                local expires=a.expirationTime
                if readable(expires) and type(expires)=="number" and expires>GetTime() and expires<math.huge then
                    s.planExpiry=math.min(s.planExpiry or math.huge,expires)
                    s.phaseAura,s.phaseExpires=row,expires
                    if row.immune then s.damageImmune,s.immuneEnd=row.id,expires end
                    -- Keep a concurrent cast's interrupt evidence. An observed
                    -- immunity takes precedence over a positive burst cue.
                    if not s.enemySpell or row.phase=="downtime" then
                        s.enemySpell,s.enemySource,s.enemyPhase=row,"aura",row.phase
                        if row.phase=="burst" then s.bossObserved=row.warning
                        else s.mechanic=row.warning end
                    end
                    return
                end
            end
        end
    end
end

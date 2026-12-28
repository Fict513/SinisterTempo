local _, ns = ...
local L = ns.L
L.poisonHeader = "Sinister Tempo   Poisons   "
L.poisonMain = "Main hand"
L.poisonOff = "Off hand"
L.poisonMissing = "no poison"
L.poisonSoon = "poison expires in 5 min or less"
L.poisonActive = "poison active"
L.poisonUnknown = "unidentified coating"
L.poisonUnavailable = "Poison status unavailable."
L.poisonSkill = "Requires level 20 and the Poisons skill."
L.poisonCombat = "Check poisons out of combat."

-- Each row is {item ID, minimum level, temporary enchant ID}, lowest rank first.
-- https://nether.wowhead.com/forever/tooltip/item/6947 (substitute each item ID)
-- https://warcraft.wiki.gg/wiki/EnchantId/Enchant_IDs
ns.coatingRanks = {
    instant={{6947,20,323},{6949,28,324},{6950,36,325},{8926,44,623},{8927,52,624},{8928,60,625}},
    crippling={{3775,20,22},{3776,50,603}},
    deadly={{2892,30,7},{2893,38,8},{8984,46,626},{8985,54,627},{20844,60,2630}},
    mind={{5237,24,35},{6951,38,23},{9186,52,643}},
}
local poison = {}
for kind, ranks in pairs(ns.coatingRanks) do
    for rank,row in ipairs(ranks) do poison[row[3]]={kind=kind,rank=rank} end
end
-- Recognise Wound for the passive readout, leave its application to the player.
for rank=1,4 do poison[702+rank]={kind="wound",rank=rank} end

local function readable(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end

local function inspectable(t)
    return readable(t) and type(t)=="table" and canaccesstable and canaccesstable(t)
end

local function read(fn, ...)
    if not fn then return end
    local ok, v = pcall(fn, ...)
    if ok and readable(v) then return v end
end

-- Read only the requested equipped weapon. Never infer an active poison from
-- the player's selection, bag contents, click, or the opposite weapon.
function ns.EquippedCoating(slot)
    if slot~=16 and slot~=17 then return end
    local slots=Enum.WeaponSlot
    if not (slots and Enum.ItemEnchantType and C_Item and C_Item.GetWeaponEnchantInfo
            and C_Item.GetItemInfoInstant and GetInventoryItemID) then return end
    local weaponSlot=slots[slot==16 and "MainHand" or "OffHand"]
    local equipLoc=slot==16 and "INVTYPE_WEAPONMAINHAND" or "INVTYPE_WEAPONOFFHAND"
    if type(weaponSlot)~="number" then return end
    local id = read(GetInventoryItemID, "player", slot)
    if type(id)~="number" or not (id>0 and id%1==0) then return end
    local ok, _, _, _, loc = pcall(C_Item.GetItemInfoInstant, id)
    if not ok or not readable(loc) or (loc~="INVTYPE_WEAPON" and loc~=equipLoc) then return end

    -- Forever returns multiple entries per weapon. A permanent enchant says
    -- nothing about a temporary coating. BuffFrame converts timeLeft from ms.
    local list = read(C_Item.GetWeaponEnchantInfo, weaponSlot)
    if not inspectable(list) then return end
    local kinds, status, remaining = Enum.ItemEnchantType, L.poisonMissing
    local result={weaponID=id,kind="none"}
    for _, row in pairs(list) do
        if not inspectable(row) or not readable(row.hasEnchant) or type(row.hasEnchant)~="boolean" then return end
        if row.hasEnchant then
            local kind = row.enchantType
            if not readable(kind) or type(kind)~="number" then return end
            if kind==kinds.Temporary or kind==kinds.Imbue then
                local enchant = row.enchantID
                if not readable(enchant) or type(enchant)~="number" or not (enchant%1==0) then return end
                local match=poison[enchant]
                if match then
                    local ms = row.timeLeft
                    if not readable(ms) or type(ms)~="number" or not (ms>0 and ms<86400000) then return end
                    remaining=math.min(remaining or ms,ms)
                    status = remaining<=300000 and L.poisonSoon or L.poisonActive
                elseif status==L.poisonMissing then
                    status = L.poisonUnknown
                end
                -- Multiple active non-permanent effects are ambiguous. Preserve
                -- legacy reminders, but never offer to overwrite this weapon.
                if result.kind~="none" or not match then
                    result={weaponID=id,kind="unknown"}
                else
                    result.kind,result.rank,result.enchantID,result.ms=match.kind,match.rank,enchant,remaining
                    local n=row.charges
                    if readable(n) and type(n)=="number" and n>=0 and n%1==0 then result.charges=n end
                end
            elseif kind~=kinds.Permanent then
                return
            end
        end
    end
    result.status=status
    return result
end

-- One warning per equipped weapon, hand and condition. A confirmed refresh
-- rearms that hand, as does equipping a different weapon with the same issue.
-- Missing data or an unequipped hand must not rearm duplicate notifications.
local previous = {}
function ns.CheckPoisons(manual)
    if not ns.db or (not manual and (not ns.db.enabled or not ns.db.poisonReminder)) then return end
    if read(InCombatLockdown)~=false or read(UnitAffectingCombat,"player")~=false then
        if manual then print(L.poisonCombat) end
        return
    end
    if read(ns.IsRogue)~=true or read(UnitIsDeadOrGhost,"player")~=false then return end
    local slots = Enum.WeaponSlot
    if not (slots and Enum.ItemEnchantType and C_Item and C_Item.GetWeaponEnchantInfo
            and C_Item.GetItemInfoInstant and GetInventoryItemID) then
        if manual then print(L.poisonUnavailable) end
        return
    end
    local known = read(C_SpellBook and C_SpellBook.IsSpellKnown, 2842)
    local level = known==true and read(UnitLevel, "player")
    if type(level)~="number" or not (level>=20) then
        if manual then print((known==false or type(level)=="number") and L.poisonSkill or L.poisonUnavailable) end
        return
    end
    local lines = {}
    local function check(slot, hand)
        local info=ns.EquippedCoating(slot)
        if not info then return end
        local status,ms=info.status,info.ms
        local warning = status==L.poisonMissing or status==L.poisonSoon
        local last=previous[slot]
        if manual or (warning and (not last or last.weaponID~=info.weaponID or last.status~=status)) then
            local suffix=""
            if manual and ms and ms<86400000 then
                local seconds=math.ceil(ms/1000)
                suffix=(" (%dmin %02ds)"):format(math.floor(seconds/60),seconds%60)
            end
            lines[#lines+1] = hand.." - "..status..suffix
        end
        if warning or status==L.poisonActive then
            previous[slot]={weaponID=info.weaponID,status=status}
        end
    end
    check(16, L.poisonMain)
    check(17, L.poisonOff)
    if #lines>0 then
        print(L.poisonHeader..table.concat(lines, "   "))
    elseif manual then
        print(L.poisonUnavailable)
    end
end

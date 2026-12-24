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

-- Enchant IDs, not spell or item IDs. Unknown coatings may be intentional.
-- https://warcraft.wiki.gg/wiki/EnchantId/Enchant_IDs
local poison = {
    [323]=true, [324]=true, [325]=true, [623]=true, [624]=true, [625]=true, -- Instant
    [7]=true, [8]=true, [626]=true, [627]=true, [2630]=true, -- Deadly
    [22]=true, [603]=true, -- Crippling
    [35]=true, [23]=true, [643]=true, -- Mind-numbing
    [703]=true, [704]=true, [705]=true, [706]=true, -- Wound
}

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

local function inspect(slot, weaponSlot, equipLoc)
    local id = read(GetInventoryItemID, "player", slot)
    if type(id)~="number" or not (id>0) then return end
    local ok, _, _, _, loc = pcall(C_Item.GetItemInfoInstant, id)
    if not ok or not readable(loc) or (loc~="INVTYPE_WEAPON" and loc~=equipLoc) then return end

    -- Forever returns multiple entries per weapon. A permanent enchant says
    -- nothing about a temporary coating. BuffFrame converts timeLeft from ms.
    local list = read(C_Item.GetWeaponEnchantInfo, weaponSlot)
    if not inspectable(list) then return end
    local kinds, status, remaining = Enum.ItemEnchantType, L.poisonMissing
    for _, row in pairs(list) do
        if not inspectable(row) or not readable(row.hasEnchant) or type(row.hasEnchant)~="boolean" then return end
        if row.hasEnchant then
            local kind = row.enchantType
            if not readable(kind) then return end
            if kind==kinds.Temporary or kind==kinds.Imbue then
                local enchant = row.enchantID
                if not readable(enchant) or type(enchant)~="number" then return end
                if poison[enchant] then
                    local ms = row.timeLeft
                    if not readable(ms) or type(ms)~="number" or not (ms>0) then return end
                    status = ms<=300000 and L.poisonSoon or L.poisonActive
                    remaining=math.min(remaining or ms,ms)
                elseif status==L.poisonMissing then
                    status = L.poisonUnknown
                end
            elseif kind~=kinds.Permanent then
                return
            end
        end
    end
    return status,remaining
end

-- One warning per hand and condition. A confirmed refresh rearms that hand.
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
    local function check(slot, weaponSlot, loc, hand)
        local status,ms = inspect(slot, weaponSlot, loc)
        if not status then return end
        local warning = status==L.poisonMissing or status==L.poisonSoon
        if manual or (warning and previous[slot]~=status) then
            local suffix=""
            if manual and ms and ms<86400000 then
                local seconds=math.ceil(ms/1000)
                suffix=(" (%dmin %02ds)"):format(math.floor(seconds/60),seconds%60)
            end
            lines[#lines+1] = hand.." - "..status..suffix
        end
        if warning or status==L.poisonActive then previous[slot] = status end
    end
    check(16, slots.MainHand, "INVTYPE_WEAPONMAINHAND", L.poisonMain)
    check(17, slots.OffHand, "INVTYPE_WEAPONOFFHAND", L.poisonOff)
    if #lines>0 then
        print(L.poisonHeader..table.concat(lines, "   "))
    elseif manual then
        print(L.poisonUnavailable)
    end
end

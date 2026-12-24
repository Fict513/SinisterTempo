local _, ns = ...

-- Forever trainer levels, in the rank order used by Rogue.lua.
-- https://foreverdb.net/guide/leveling-rogue
-- Omit rank IX books and talents from trainer advice. They still count
-- as learned if the spellbook confirms them.
local skills = {
    {"strike", "Sinister Strike", {1,6,14,22,30,38,46,54}},
    {"evis", "Eviscerate", {1,8,16,24,32,40,48,56}},
    {"slice", "Slice and Dice", {10,42}},
    {"kick", "Kick", {12,26,42,58}},
    {"evasion", "Evasion", {8}},
    {"gouge", "Gouge", {6,18,32,46,60}},
    {"sprint", "Sprint", {10,34,58}},
    {"backstab", "Backstab", {4,12,20,28,36,44,52,60}},
    {"garrote", "Garrote", {14,22,30,38,46,54}},
    {"shank", "Shank", {24,44}},
    {"cheap", "Cheap Shot", {26}},
    {"ambush", "Ambush", {18,26,34,42,50,58}},
    {"riposte", "Riposte"}, {"blade", "Blade Flurry"},
    {"rush", "Adrenaline Rush"}, {"cold", "Cold Blood"},
}

local function readable(value)
    return issecretvalue and not issecretvalue(value) and canaccessvalue and canaccessvalue(value)
end

local function read(fn, ...)
    if not fn then return end
    local ok, value = pcall(fn, ...)
    if ok and readable(value) then return value end
end

-- A zero rank means a confirmed absence. Unknown or replaced ranks must
-- never produce training advice or become the starting rank for a change.
local function rankOf(book, key)
    if not book.rankTrusted[key] then return end
    local id = book.order[key]
    if id ~= book.known[key] then return end
    if not id then return 0 end
    for rank, base in ipairs(ns.spellRanks[key]) do
        if id == base then return rank end
    end
end

local initial = {}
local pendingLevel,lastLevel

local function remindersEnabled()
    local cfg=ns.db
    return cfg.enabled and cfg.trainer and cfg.preset=="normal" and cfg.fight=="level"
end

function ns.TrainingLevelUp(level)
    if not readable(level) or type(level)~="number" or not (level>=1 and level<=60 and level%1==0)
        or (lastLevel and level<=lastLevel) then return end
    lastLevel=level
    pendingLevel=remindersEnabled() and level or nil
end

function ns.TrainingPending()
    return pendingLevel~=nil
end

-- Use the level-up event and a fresh, public spellbook. Never inspect
-- action slots here or announce ranks that became available long ago.
local function trainerReminder(book)
    local level=pendingLevel
    pendingLevel=nil
    if not remindersEnabled() then return end
    local ranks={}
    for _,skill in ipairs(skills) do
        local key,name,levels=unpack(skill)
        local rank=levels and rankOf(book,key)
        if rank and levels[rank+1]==level then
            ranks[#ranks+1]=name..(#ns.spellRanks[key]>1 and " R"..(rank+1) or "")
        end
    end
    if #ranks>0 then
        print("Sinister Tempo   Level "..level.."   Check your trainer for "..table.concat(ranks,", ")..".   /stempo check")
    end
end

function ns.TrainingRefresh()
    if InCombatLockdown() then return end
    local book = ns.book
    if not book or not book.rankTrusted or not (book.known.strike or book.known.evis) then return end
    for _, skill in ipairs(skills) do
        local key = skill[1]
        if initial[key] == nil then initial[key] = rankOf(book, key) end
    end
    if pendingLevel then trainerReminder(book) end
    return book
end

-- Only /stempo check inspects lower-rank slots. Match the exact spell ID and
-- require the client's rank check to agree before flagging a button.
local function checkSlots(ids, rank, name, outdated, seen)
    local bar = C_ActionBar
    if not (bar and bar.FindSpellActionButtons and bar.GetSpell and bar.IsHighestSpellRank) then return end
    for lower = 1, rank - 1 do
        local id = ids[lower]
        local slots = read(bar.FindSpellActionButtons, id)
        if type(slots) == "table" and canaccesstable and canaccesstable(slots) then
            for _, slot in ipairs(slots) do
                if readable(slot) and type(slot) == "number" and slot > 0 and slot % 1 == 0
                    and not seen[slot] and read(bar.GetSpell, slot) == id
                    and read(bar.IsHighestSpellRank, id) == false
                    and read(C_Spell and C_Spell.GetOverrideSpell, id, 0, true) == id then
                    seen[slot] = true
                    outdated[#outdated+1] = "slot "..slot.." "..name.." R"..lower.." to R"..rank
                end
            end
        end
    end
end

function ns.TrainingCheck()
    if InCombatLockdown() then return end
    local book = ns.TrainingRefresh()
    if not book then return print("Training   Spellbook unavailable.") end
    local level = read(UnitLevel, "player")
    if type(level) ~= "number" or not (level >= 1 and level <= 60 and level % 1 == 0) then level = nil end
    local learned, new, missing, outdated, seen = {}, {}, {}, {}, {}
    for _, skill in ipairs(skills) do
        local key, name, levels = skill[1], skill[2], skill[3]
        local rank = rankOf(book, key)
        if rank then
            local ids = ns.spellRanks[key]
            if rank > 0 then
                local label = name..(#ids > 1 and " R"..rank or "")
                learned[#learned+1] = label
                if rank > initial[key] then new[#new+1] = label end
                if rank > 1 then checkSlots(ids, rank, name, outdated, seen) end
            end
            local required = levels and levels[rank+1]
            if level and required and level >= required then
                local label = name..(#ids > 1 and " R"..(rank+1) or "")
                missing[#missing+1] = label.." (level "..required..")"
            end
        end
    end
    if #learned > 0 then print("Learned   "..table.concat(learned, ", ")) end
    if #new > 0 then print("New this session   "..table.concat(new, ", ")) end
    if #missing > 0 then print("Check your trainer   "..table.concat(missing, ", ")) end
    if #outdated > 0 then print("Update action bars   "..table.concat(outdated, ", ")) end
end

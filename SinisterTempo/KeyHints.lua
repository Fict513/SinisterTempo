local _, ns = ...
local hints

-- Forever 71542, Blizzard_ActionBar/Shared/MultiActionBars.xml.
-- Binding numbers and action pages have different orders.
local bars = {
    {"MultiBarBottomLeftButton", 6}, {"MultiBarBottomRightButton", 5},
    {"MultiBarRightButton", 3}, {"MultiBarLeftButton", 4},
    {"MultiBar5Button", 13}, {"MultiBar6Button", 14}, {"MultiBar7Button", 15},
}
local modifiers = {SHIFT="S", CTRL="C", ALT="A"}

local function readable(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end

local function shortKey(key, command)
    if not readable(key) or type(key)~="string" then return end
    local prefix, base = "", key
    while true do
        local mod, rest = base:match("^(%u+)%-(.+)$")
        if not mod then break end
        local letter = modifiers[mod]
        if not letter or prefix:find(letter,1,true) then return end
        prefix, base = prefix..letter.."-", rest
    end
    if not (base:match("^[A-Z0-9=%-]$") or base:match("^F[1-9]$") or base:match("^F1[0-2]$")) then return end
    if #prefix + #base > 6 then return end
    -- A key may be temporarily rebound by another UI. Check overrides too.
    local action = GetBindingAction(key, true)
    if readable(action) and action==command then return prefix..base end
end

local function scanBar(result, wanted, name, command, page)
    for i=1,12 do
        local button = _G[name..i]
        local slot, binding = (page-1)*12+i, command..i
        if readable(button) and type(button)=="table" and canaccesstable(button)
           and readable(button.action) and button.action==slot
           and readable(button.bindingAction) and button.bindingAction==binding then
            local visible = button:IsVisible()
            if readable(visible) and visible==true then
                local kind, id = GetActionInfo(slot)
                if readable(kind) and kind=="spell" and readable(id) and wanted[id] and not result[id] then
                    local first, second = GetBindingKey(binding)
                    result[id] = shortKey(first,binding) or shortKey(second,binding)
                end
            end
        end
    end
end

local function clear(flag)
    return readable(flag) and flag==false
end

local function collect(book)
    local bar = C_ActionBar
    if not clear(InCombatLockdown()) or not clear(bar.HasVehicleActionBar())
       or not clear(bar.HasOverrideActionBar()) or not clear(bar.HasTempShapeshiftActionBar())
       or not clear(bar.IsPossessBarVisible()) then return end

    -- Follow ActionBarController's page rule, including Rogue stealth.
    local page, bonus = bar.GetActionBarPage(), bar.HasBonusActionBar()
    if not readable(page) or type(page)~="number" or page%1~=0 or page<1 or page>6
       or not readable(bonus) or type(bonus)~="boolean" then return end
    if page==1 and bonus then
        page = bar.GetBonusBarIndex()
        if not readable(page) or type(page)~="number" or page%1~=0 or page<7 or page>12 then return end
    end

    local result, wanted = {}, {}
    for key,id in pairs(book.known) do
        if book.rankTrusted[key] and readable(id) and type(id)=="number" and id>0 then wanted[id]=true end
    end
    scanBar(result,wanted,"ActionButton","ACTIONBUTTON",page)
    for index,row in ipairs(bars) do
        scanBar(result,wanted,row[1],"MULTIACTIONBAR"..index.."BUTTON",row[2])
    end
    return result
end

function ns.InvalidateKeyHints()
    hints = nil
end

function ns.RefreshKeyHints()
    hints = nil
    if not (ns.db and ns.db.keyhints and ns.book) then return end
    -- Optional APIs and frames can be absent or restricted. Publish only a complete scan.
    local ok, result = pcall(collect,ns.book)
    if ok then hints=result end
end

function ns.KeyHint(key)
    local book = ns.book
    if hints and ns.db.keyhints and book and book.rankTrusted[key] then
        return hints[book.known[key]]
    end
end

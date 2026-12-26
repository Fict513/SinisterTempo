local _, ns = ...

local messages = {
    PROFILE_HELP = "/stempo profile list, save NAME, load NAME, overwrite NAME or delete NAME.",
    PROFILE_NAME = "Use 1–24 letters (a-z), digits, hyphens or underscores.",
    PROFILE_EMPTY = "No profiles yet. Use /stempo profile save NAME.",
    PROFILE_LIST = "Profiles  %s",
    PROFILE_EXISTS = "Already saved. Use /stempo profile overwrite %s to replace it.",
    PROFILE_MISSING = "No profile named %s.",
    PROFILE_INVALID = "Invalid profile. No settings changed.",
    PROFILE_SAVE_FAILED = "Invalid settings. Profile was not saved.",
    PROFILE_SAVED = "Saved profile %s.",
    PROFILE_LOADED = "Loaded profile %s.",
    PROFILE_DELETED = "Deleted profile %s.",
    COMBAT = "Wait until combat ends to change this setting.",
}

local function say(key, ...)
    local message = (ns.L and ns.L[key]) or messages[key]
    print("|cffd1adffSinister Tempo|r  " .. string.format(message, ...))
end

local function validName(name)
    return type(name) == "string" and #name <= 24 and name:match("^[a-z0-9_-]+$")
end

local toggles = {"cleave", "burst", "dagger", "assist", "resources", "blade", "rush", "cold", "kick", "summary"}
local layout = {opacity={30,100}, idleopacity={30,100}, scale={75,150}, size={32,100}, x={-8192,8192}, y={-8192,8192}}

-- Make independent snapshots in both directions. Never copy character state,
-- nested tables, enabled or unlocked, even from a hand-edited saved profile.
local function snapshot(source)
    if type(source) ~= "table" then return end
    local preset, fight, threshold = source.preset, source.fight, source.threshold
    if preset ~= "normal" and preset ~= "boss" and preset ~= "pack" then return end
    if fight ~= "long" and fight ~= "short" and fight ~= "level" then return end
    if threshold ~= 2 and threshold ~= 3 and threshold ~= 4 then return end
    local margin = source.margin
    if type(margin) ~= "number" or not (margin > 0 and margin < 1) then return end
    local rounded = math.floor(margin * 10 + 0.5) / 10
    if rounded < 0.1 or rounded > 0.6 or math.abs(margin - rounded) > 1e-8 then return end
    local copy = {preset=preset, fight=fight, threshold=threshold, margin=rounded}
    for _,key in ipairs({"strategy","bossStrategy","packStrategy","levelStrategy"}) do
        local value=source[key]
        if value~=nil then
            if value~="balanced" and value~="cleave" and value~="finish"
                and not (key~="strategy" and value=="inherit") then return end
            copy[key]=value
        end
    end
    -- Older profiles keep the character's preferences for missing fields.
    if source.layoutMode~=nil then
        local mode=source.layoutMode
        if mode~="minimal" and mode~="predictive" and mode~="advanced" and mode~="training" and mode~="momentum" and mode~="apex" and mode~="compact" then return end
        copy.layoutMode=mode
    end
    if source.goal~=nil then
        if source.goal~="xp" and source.goal~="dps" and source.goal~="safe" then return end
        copy.goal=source.goal
    end
    if source.opener~=nil then
        local key=source.opener
        if key~="auto" and key~="cheap" and key~="garrote" and key~="ambush" and key~="builder" then return end
        copy.opener=key
    end
    if source.style~=nil then
        if source.style~="ornate" and source.style~="clean" then return end
        copy.style=source.style
    end
    if source.levelKick~=nil then
        local mode=source.levelKick
        if mode~="inherit" and mode~="off" and mode~="ready" and mode~="heals" and mode~="predictive" then return end
        copy.levelKick=mode
    end
    for _, key in ipairs({"poisonReminder","adaptive","autoFinish","levelDirect","coach","trainer","motion","smooth","highlights","marker","timers","urgency","keyhints","prediction","kickPredict","healSound","survival","warning","contrast"}) do
        if source[key]~=nil then
            if type(source[key])~="boolean" then return end
            copy[key]=source[key]
        end
    end
    if copy.kickPredict==nil then copy.kickPredict=copy.prediction end
    for _, key in ipairs(toggles) do
        if type(source[key]) ~= "boolean" then return end
        copy[key] = source[key]
    end
    for key, range in pairs(layout) do
        local n = source[key]
        if n ~= nil then
            if type(n) ~= "number" or not (n >= range[1] and n <= range[2]) or n ~= math.floor(n) then return end
            copy[key] = n
        end
    end
    return copy
end

ns.ProfileSnapshot = snapshot

function ns.ProfileNames(profiles)
    if type(profiles)~="table" then return {} end
    local names = {}
    for name in pairs(profiles) do
        if validName(name) then names[#names+1] = name end
    end
    table.sort(names)
    return names
end

local function list(profiles)
    local names=ns.ProfileNames(profiles)
    if #names == 0 then return say("PROFILE_EMPTY") end
    for i = 1, #names, 8 do
        say("PROFILE_LIST", table.concat(names, ", ", i, math.min(i+7, #names)))
    end
end

function ns.ProfileCommand(arg)
    if type(arg) ~= "string" or type(ns.db) ~= "table" then return say("PROFILE_HELP") end
    local cmd, name = arg:lower():match("^%s*(%S*)%s*(.-)%s*$")
    local profiles = ns.db.profiles
    if type(profiles) ~= "table" or profiles == ns.db then profiles = {} end
    if (cmd == "" or cmd == "list") and name == "" then return list(profiles) end
    if cmd ~= "save" and cmd ~= "overwrite" and cmd ~= "load" and cmd ~= "delete" then
        return say("PROFILE_HELP")
    end
    if not validName(name) then return say("PROFILE_NAME") end
    if InCombatLockdown() then return say("COMBAT") end

    local saved = profiles[name]
    if cmd == "save" and saved ~= nil then return say("PROFILE_EXISTS", name) end
    if cmd ~= "save" and saved == nil then return say("PROFILE_MISSING", name) end
    if cmd == "delete" then
        profiles[name] = nil
        return say("PROFILE_DELETED", name)
    elseif cmd == "load" then
        local values = snapshot(saved)
        if not values or not ns.ApplyProfile(values) then return say("PROFILE_INVALID") end
        return say("PROFILE_LOADED", name)
    end

    local values = snapshot(ns.db)
    if not values then return say("PROFILE_SAVE_FAILED") end
    profiles[name] = values
    ns.db.profiles = profiles
    say("PROFILE_SAVED", name)
end

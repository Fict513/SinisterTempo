-- Run with Lua 5.1 from the project root. Simulates the Settings proxy API.
local checks, updates, statuses = 0, 0, 0
local function eq(a, b)
    assert(a == b, ("expected %s, got %s"):format(tostring(b), tostring(a)))
    checks = checks + 1
end

local combat, logs = false, {}
local env = setmetatable({
    InCombatLockdown = function() return combat end,
    SlashCmdList = {},
    print = function(line) logs[#logs+1] = line end,
}, {__index=_G})

local function loadAddon(saved)
    local ns = {
        SettingsChanged = function() updates = updates + 1 end,
        Status = function() statuses = statuses + 1 end,
    }
    env.SinisterTempoDB = saved
    for _, file in ipairs({"Locale", "Settings"}) do
        local code = assert(loadfile("SinisterTempo/" .. file .. ".lua"))
        setfenv(code, env)("SinisterTempo", ns)
    end
    eq(ns.db, nil)
    ns.InitSettings()
    return ns, env.SlashCmdList.SINISTERTEMPO
end

local defaults = loadAddon(false)
eq(defaults.db.size, 64)
eq(defaults.db.enabled, true)
eq(defaults.db.norwegian, nil)
eq(defaults.L.WAIT, "Wait")
eq(defaults.db.fight, "long")
eq(defaults.db.preset, "normal")
eq(loadAddon({preset="unexpected"}).db.preset, "normal")
eq(loadAddon({short=true}).db.fight, "short")
eq(loadAddon({short=false}).db.fight, "long")
eq(loadAddon({short=true, fight="level"}).db.fight, "level")
eq(loadAddon({fight="invalid"}).db.fight, "long")

local db = {enabled=false, assist=false, size=180, x=0/0, y=-math.huge, burst="false", unlocked=true, norwegian=true}
local ns, cmd = loadAddon(db)
local L = ns.L
eq(ns.db, db)
eq(db.norwegian, nil)
eq(L.enabled, "Show rotation")
eq(L.fight, "Fight type")
eq(db.enabled, false)
eq(db.assist, false)
eq(db.burst, false)
eq(db.unlocked, false)
eq(db.size, 64)
eq(db.x, 0)
eq(db.y, -90)
eq(env.SLASH_SINISTERTEMPO1, "/stempo")
eq(env.SLASH_SINISTERTEMPO2, "/sinistertempo")
eq(env.SLASH_SINISTERTEMPO3,"/trg")
eq(env.SLASH_SINISTERTEMPO4,"/temporogue")
cmd("options")
assert(logs[#logs]:find(L.NO_MENU, 1, true))
cmd(" On   ")
eq(db.enabled, true)
eq(updates, 1)

local registry, categories, opened, rows, notices = {}, 0, nil, 0, 0
local children,owners = {},{}
local category = {GetID=function() return 17 end}
local function control(cat, setting, tip)
    eq(cat, setting.owner)
    eq(type(tip), "string")
    assert(#tip>12 and tip~=setting.label)
    rows = rows + 1
end
env.Settings = {
    RegisterVerticalLayoutCategory = function(name)
        eq(name, "Sinister Tempo")
        return category
    end,
    RegisterVerticalLayoutSubcategory=function(parent,name)
        eq(parent,category)
        eq(children[name],nil)
        children[name]={label=name}
        return children[name]
    end,
    RegisterProxySetting = function(cat, id, kind, label, default, get, set)
        eq(cat==category or children[cat.label]==cat,true)
        owners[id]=cat
        eq(type(default), kind)
        eq(type(get()), kind)
        eq(type(label), "string")
        eq(registry[id], nil)
        registry[id] = {
            owner=cat,
            GetValue=get,
            SetValue=function(self, value)
                if value ~= self:GetValue() then set(value) end
            end,
            NotifyUpdate=function(self)
                eq(combat, false)
                if self==registry.SinisterTempo_preset then
                    eq(self:GetValue(), "normal")
                    notices = notices + 1
                end
            end,
        }
        return registry[id]
    end,
    CreateCheckbox=control,
    CreateControlTextContainer=function()
        return {
            Add=function(self, value, label, tip)
                eq(type(label),"string")
                eq(type(tip),"string")
                assert(#tip>12 and tip~=label,label)
                self[#self+1]=value
            end,
            GetData=function(self) return self end,
        }
    end,
    CreateDropdown=function(cat, setting, choices, tip)
        control(cat, setting, tip)
        if setting == registry.SinisterTempo_setup then
            eq(table.concat(choices(),","), "custom,level,combat,daggers")
        elseif setting == registry.SinisterTempo_layoutMode then
            eq(table.concat(choices(),","),"minimal,predictive,advanced,training,momentum,apex,compact")
        elseif setting == registry.SinisterTempo_goal then
            eq(table.concat(choices(),","),"xp,dps,safe")
        elseif setting == registry.SinisterTempo_opener then
            eq(table.concat(choices(),","),"auto,cheap,garrote,ambush,builder")
        elseif setting == registry.SinisterTempo_style then
            eq(table.concat(choices(),","), "ornate,clean")
        elseif setting == registry.SinisterTempo_strategy then
            eq(table.concat(choices(),","), "balanced,cleave,finish")
        elseif setting==registry.SinisterTempo_bossStrategy or setting==registry.SinisterTempo_packStrategy or setting==registry.SinisterTempo_levelStrategy then
            eq(table.concat(choices(),","),"inherit,balanced,cleave,finish")
        elseif setting == registry.SinisterTempo_preset then
            eq(table.concat(choices(),","), "normal,boss,pack")
        elseif setting == registry.SinisterTempo_levelKick then
            eq(table.concat(choices(),","),"inherit,off,ready,heals,predictive")
        else
            eq(setting, registry.SinisterTempo_fight)
            eq(table.concat(choices(),","), "long,short,level")
        end
    end,
    CreateSliderOptions=function(low, high, step)
        if low==30 then eq(high,100) eq(step,1) return {} end
          if low==75 then eq(high,150) eq(step,1) return {} end
        if low==0.1 then eq(high,0.6) eq(step,0.1) return {} end
        eq(low==2 or low==32, true)
        eq(high, low==2 and 4 or 100)
        eq(step, 1)
        return {}
    end,
    CreateSlider=function(cat, setting, opts, tip) control(cat, setting, tip) end,
    RegisterAddOnCategory=function(cat) eq(cat, category) categories = categories + 1 end,
    OpenToCategory=function(id) opened = id end,
}
combat = true
ns.RegisterOptions()
eq(categories, 0)
combat = false
ns.RegisterOptions()
ns.RegisterOptions()
cmd("options")
eq(categories, 1)
eq(rows, 56)
eq(registry.SinisterTempo_poisonButtons:GetValue(),true)
eq(registry.SinisterTempo_flank:GetValue(),true)
eq(registry.SinisterTempo_ccguard:GetValue(),true)
eq(registry.SinisterTempo_utility:GetValue(),false)
eq(registry.SinisterTempo_autoMode:GetValue(),false)
eq(registry.SinisterTempo_goal:GetValue(),"xp")
eq(registry.SinisterTempo_poisonReminder:GetValue(),true)
eq(registry.SinisterTempo_opener:GetValue(),"auto")
eq(registry.SinisterTempo_adaptive:GetValue(),true)
eq(registry.SinisterTempo_autoFinish:GetValue(),false)
eq(registry.SinisterTempo_simRecord:GetValue(),false)
eq(owners.SinisterTempo_trainer,children.Diagnostics)
eq(registry.SinisterTempo_trainer:GetValue(),true)
eq(owners.SinisterTempo_keyhints,children.Appearance)
eq(registry.SinisterTempo_keyhints:GetValue(),false)
eq(owners.SinisterTempo_urgency,children.Appearance)
eq(registry.SinisterTempo_urgency:GetValue(),false)
eq(owners.SinisterTempo_survival,children["Cooldowns and interrupts"])
eq(owners.SinisterTempo_levelKick,children["Cooldowns and interrupts"])
eq(owners.SinisterTempo_healSound,children["Cooldowns and interrupts"])
eq(owners.SinisterTempo_kickPredict,children["Cooldowns and interrupts"])
eq(owners.SinisterTempo_marker,children.Appearance)
eq(registry.SinisterTempo_marker:GetValue(),false)
eq(ns.db.saveHistory,false)
ns.SetHistorySaving(true)
eq(ns.db.saveHistory,true)
registry.SinisterTempo_saveHistory:SetValue(false)
eq(ns.db.saveHistory,false)
eq(owners.SinisterTempo_coach,children.Diagnostics)
eq(registry.SinisterTempo_coach:GetValue(),false)
eq(owners.SinisterTempo_kick,children["Cooldowns and interrupts"])
eq(owners.SinisterTempo_size,children.Appearance)
eq(owners.SinisterTempo_summary,children.Diagnostics)
eq(owners.SinisterTempo_setup,category)
local rootCount=0
for _,cat in pairs(owners) do if cat==category then rootCount=rootCount+1 end end
eq(rootCount,5)
for _,k in ipairs({"preset","enabled","autoMode","fight"}) do eq(owners["SinisterTempo_"..k],category) end
for _,k in ipairs({"strategy","packStrategy","flank","ccguard","cleave","margin"}) do
    eq(owners["SinisterTempo_"..k],children.Rotation)
end
eq(registry.SinisterTempo_norwegian, nil)
eq(opened, 17)
registry.SinisterTempo_cleave:SetValue(true)
eq(db.cleave, true)
eq(updates, 2)
eq(db.margin,0.3)
eq(owners.SinisterTempo_style,children.Appearance)
eq(owners.SinisterTempo_scale,children.Appearance)
eq(owners.SinisterTempo_smooth,children.Appearance)
eq(owners.SinisterTempo_motion,children.Appearance)
eq(owners.SinisterTempo_highlights,children.Appearance)
registry.SinisterTempo_scale:SetValue(110)
eq(db.scale,110)
registry.SinisterTempo_scale:SetValue(151)
eq(db.scale,110)
cmd("style clean")
eq(db.style,"clean")
registry.SinisterTempo_style:SetValue("ornate")
eq(db.style,"ornate")
cmd("motion off")
eq(db.motion,false)
cmd("motion on")
eq(db.motion,true)
eq(db.kick,false)
registry.SinisterTempo_margin:SetValue(0.30000000000004)
eq(db.margin,0.3)
registry.SinisterTempo_margin:SetValue(0.25)
eq(db.margin,0.3)
cmd("margin 0.6")
eq(db.margin,0.6)
cmd("kick on")
eq(db.kick,true)
eq(db.threshold,3)
eq(db.blade and db.rush and db.cold,true)
registry.SinisterTempo_threshold:SetValue(4)
registry.SinisterTempo_threshold:SetValue(2.5)
eq(db.threshold,4)
cmd("threshold 2")
eq(registry.SinisterTempo_threshold:GetValue(),2)
for _,key in ipairs({"blade","rush","cold"}) do
    cmd(key.." off")
    eq(registry["SinisterTempo_"..key]:GetValue(),false)
    registry["SinisterTempo_"..key]:SetValue(true)
    eq(db[key],true)
end
cmd("st")
eq(registry.SinisterTempo_cleave:GetValue(), false)
local preset = registry.SinisterTempo_preset
eq(L.preset, "Encounter Preset")
eq(preset:GetValue(), "normal")
preset:SetValue("pack")
eq(db.preset, "pack")
eq(db.cleave, false)
eq(db.burst, false)
preset:SetValue("unknown")
eq(db.preset, "pack")
cmd("st")
eq(preset:GetValue(), "normal")
eq(notices, 1)
cmd("boss")
eq(preset:GetValue(), "boss")
registry.SinisterTempo_fight:SetValue("level")
eq(preset:GetValue(), "normal")
eq(notices, 2)
preset:SetValue("boss")
cmd("cleave")
eq(preset:GetValue(), "normal")
eq(notices, 3)
registry.SinisterTempo_fight:SetValue("level")
eq(db.fight, "level")
registry.SinisterTempo_fight:SetValue("invalid")
eq(db.fight, "level")
cmd("short")
eq(registry.SinisterTempo_fight:GetValue(), "short")
cmd("BURST ON")
cmd("dagger on")
cmd("assist on")
cmd("resources off")
eq(db.cleave and db.burst and db.dagger and db.assist, true)
eq(db.resources, false)
cmd("size 32")
eq(registry.SinisterTempo_size:GetValue(), 32)
registry.SinisterTempo_size:SetValue(100)
eq(db.size, 100)
cmd("pos 115 -30")
eq(db.x, 115)
eq(db.y, -30)
for _, bad in ipairs({"size 101", "size 31", "pos 0", "pos 0 100000", "reset junk", "burst 0",
                      "boss on", "pack on", "resume off","threshold 1","threshold 5","threshold 2.5","blade 1"}) do
    local old = updates
    cmd(bad)
    eq(old, updates)
end
ns.SetPosition(-15.8, 11.2)
eq(db.x, -16)
eq(db.y, 11)
cmd("unlock")
eq(db.unlocked, true)
combat, opened = true, nil
ns.LockForCombat()
eq(registry.SinisterTempo_unlocked:GetValue(), false)
local old = updates
for _, restricted in ipairs({"unlock","lang en","options","size 40","reset","pos 0 1","resources on","assist off"}) do
    cmd(restricted)
end
registry.SinisterTempo_size:SetValue(42)
eq(ns.SetPosition(0, 1), false)
eq(opened, nil)
eq(old, updates)
cmd("pack")
eq(preset:GetValue(), "pack")
cmd("level")
eq(preset:GetValue(), "normal")
eq(notices, 3)
eq(db.fight,"level")
cmd("long")
cmd("st")
cmd("burst off")
cmd("dagger off")
cmd("off")
eq(db.fight,"long")
eq(db.cleave or db.burst or db.dagger or db.enabled, false)
cmd("status")
eq(statuses, 1)
combat = false
local setup=registry.SinisterTempo_setup
eq(setup:GetValue(),"combat")
setup:SetValue("daggers")
eq(db.dagger,true)
eq(setup:GetValue(),"daggers")
setup:SetValue("level")
eq(db.fight,"level")
eq(db.dagger,false)
cmd("setup combat")
eq(setup:GetValue(),"combat")
cmd("reset")
eq(db.scale,100)
eq(db.size, 64)
eq(db.x, 0)
eq(db.y, -90)
eq(db.assist, true)
eq(db.resources, false)
eq(db.enabled, false)
eq(L.WAIT, "Wait")
cmd("lang en")
eq(ns.L, L)
eq(L.WAIT, "Wait")
cmd("lang no")
eq(L.WAIT, "Wait")
eq(db.norwegian,nil)
assert(logs[#logs]:find("Sinister Tempo uses English.",1,true))
cmd("help")
assert(logs[#logs-3]:find("/stempo boss   /stempo pack   /stempo resume",1,true))
assert(logs[#logs-2]:find("short/long/level",1,true))
assert(not logs[#logs]:find("lang",1,true))
cmd("level")
cmd("unlock")
local after = loadAddon(db)
eq(after.db, db)
eq(after.L.WAIT, "Wait")
eq(after.db.unlocked, false)
eq(after.db.enabled, false)
eq(after.db.fight,"level")
eq(after.db.threshold,2)
eq(after.db.margin,0.6)
eq(after.db.kick,true)
eq(loadAddon({margin=-1}).db.margin,0.3)
eq(loadAddon({threshold=30}).db.threshold,3)
print(("Settings: %d checks passed (simulated Settings and slash commands)"):format(checks))

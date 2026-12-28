local addonName, ns = ...
local L = ns.L
local defaults = {
    flank=true, ccguard=true, utility=false,
    autoMode=false, bossStrategy="inherit", packStrategy="inherit", levelStrategy="inherit", levelDirect=false, adaptive=true, autoFinish=false, goal="xp", simRecord=false, opener="auto",
    enabled = true, strategy = "balanced", preset = "normal", cleave = false, fight = "long", burst = false, dagger = false,
    assist = true, resources = true, unlocked = false, summary = false, coach = false, saveHistory = false,
    levelKick="inherit", healSound=true, survival=true, trainer=true, poisonReminder=true, poisonButtons=true,
    threshold = 3, blade = true, rush = true, cold = true, margin = 0.3, kick = false, kickPredict = false,
    layoutMode="minimal", style = "ornate", scale = 100, motion = true, smooth = true, highlights = true, marker = false,
    timers = false, urgency=false, keyhints=false, prediction = false, warning = false, contrast = false,
    opacity = 100, idleopacity = 100,
    size = 64, x = 0, y = -90,
}
local combatOptions = {adaptive=true,autoFinish=true,opener=true,bossStrategy=true, packStrategy=true, levelStrategy=true, levelDirect=true, strategy=true, enabled=true, preset=true, cleave=true, fight=true, burst=true, dagger=true,
                  threshold=true, blade=true, rush=true, cold=true, margin=true, kick=true, kickPredict=true}
local sections = {
    {"home","enabled","setup","preset","fight","autoMode"},
    {"rotation","flank","ccguard","strategy","bossStrategy","packStrategy","levelStrategy","levelDirect","adaptive","autoFinish","goal","opener","cleave","dagger","threshold","margin"},
    {"cooldowns","burst","blade","rush","cold","kick","kickPredict","levelKick","healSound","survival","utility","poisonReminder","poisonButtons"},
    {"appearance","layoutMode","style","size","scale","resources","motion","smooth","highlights","marker","timers","urgency","keyhints","prediction","warning","contrast","opacity","idleopacity","unlocked"},
    {"diagnostics","assist","summary","coach","saveHistory","simRecord","trainer"},
}
local choices = {style={"ornate","clean"}, strategy={"balanced","cleave","finish"}, preset={"normal", "boss", "pack"}, fight={"long", "short", "level"},
                 setup={"custom","level","combat","daggers"}}
local overrides={boss="bossStrategy",pack="packStrategy",level="levelStrategy"}
choices.layoutMode={"minimal","predictive","advanced","training","momentum","apex","compact"}
choices.goal={"xp","dps","safe"}
choices.opener={"auto","cheap","garrote","ambush","builder"}
choices.levelKick={"inherit","off","ready","heals","predictive"}
local priorities={"inherit","balanced","cleave","finish"}
for _,key in pairs(overrides) do choices[key]=priorities end

-- Resolve the character's choices without writing temporary permissions
-- into saved settings. Reuse the view until the active override changes.
local hold="off"
function ns.HoldLabel(cfg)
    return cfg.burstOnly and "   Hold burst" or cfg.held and "   Hold on" or ""
end
local view
function ns.RotationConfig()
    local db=ns.db
    local mode=db.preset=="normal" and db.fight or db.preset
    local strategy=db[overrides[mode]]
    if not strategy or strategy=="inherit" then strategy=db.strategy end
    local held,burstOnly=hold~="off" or nil,hold=="burst" or nil
    local kickMode=mode=="level" and db.levelKick or "inherit"
    if not held and strategy==db.strategy and kickMode=="inherit" then return db end
    if not view or view.strategy~=strategy or view.held~=held or view.burstOnly~=burstOnly or view.modeKick~=kickMode then
        view=setmetatable({strategy=strategy,held=held,burstOnly=burstOnly,modeKick=kickMode},{__index=db})
        if kickMode~="inherit" then
            view.kick=kickMode~="off"
            view.kickPredict=kickMode=="predictive" or kickMode=="heals"
            view.kickHeals=kickMode=="heals"
        end
        if held then
            view.rush,view.cold,view.burst=false,false,false
            if not burstOnly then view.blade=false end
        end
    end
    return view
end

local sliders = {opacity={30,100,1}, idleopacity={30,100,1}, scale={75,150,1}, size={32,100,1}, threshold={2,4,1}, margin={0.1,0.6,0.1}}
local category, settings = nil, {}
local welcomePending

local function validChoice(key, value)
    for _, option in ipairs(choices[key]) do
        if option == value then return true end
    end
    return false
end

local function exitsPreset(key)
    return (key == "cleave" or key == "fight") and ns.db.preset ~= "normal"
end

local function say(message)
    print("|cffd1adffSinister Tempo|r  " .. message)
end

function ns.Welcome()
    if not welcomePending or InCombatLockdown() then return end
    welcomePending = false
    say(L.welcome.."   /stempo onboarding")
end

local function notify(key)
    local setting = settings[key]
    if setting and setting.NotifyUpdate and not InCombatLockdown() then setting:NotifyUpdate() end
end

-- Commit the full selection once. Individual setters exit the current preset
-- when changing fight type, which would lose a saved Boss or Pack selection.
local function commit(values)
    local changed = {}
    for key, value in pairs(values) do
        if ns.db[key] ~= value then
            ns.db[key] = value
            changed[#changed+1] = key
        end
    end
    for _, key in ipairs(changed) do notify(key) end
    notify("setup")
    ns.SettingsChanged()
end

function ns.ApplyProfile(values)
    if InCombatLockdown() then return false end
    local validated = ns.ProfileSnapshot(values)
    if not validated then return false end
    commit(validated)
    return true
end

local function selection()
    local db = ns.db
    if db.preset ~= "normal" then return "custom" end
    if db.fight == "long" then return db.dagger and "daggers" or "combat" end
    if db.fight == "level" and not db.dagger then return "level" end
    return "custom"
end

local function configure(mode)
    if InCombatLockdown() then return say(L.COMBAT) end
    if mode=="custom" then return notify("setup") end
    if not validChoice("setup",mode) then return say(L.setupHelp) end
    commit({preset="normal",fight=mode=="level" and "level" or "long",dagger=mode=="daggers"})
    say(L.setup .. "   " .. L[mode])
end

local function validNumber(v, min, max)
    return type(v) == "number" and v >= min and v <= max
end

local function round(v)
    return math.floor(v + 0.5)
end

local function validMargin(value)
    if not validNumber(value, 0.09999, 0.60001) then return end
    local normalized = round(value * 10) / 10
    if math.abs(normalized - value) < 0.00001 then return normalized end
end

local function blocked(key)
    if not combatOptions[key] and InCombatLockdown() then
        say(L.COMBAT)
        return true
    end
end

-- Proxy setters validate the same way whether invoked by the menu or chat.
local function apply(key, value)
    if blocked(key) or type(value) ~= type(defaults[key]) then return end
    if choices[key] and not validChoice(key, value) then return end
    if key == "margin" then
        value = validMargin(value)
        if not value then return end
    elseif key == "threshold" then
        if value ~= 2 and value ~= 3 and value ~= 4 then return end
    elseif sliders[key] then
        if not validNumber(value, sliders[key][1], sliders[key][2]) then return end
        value = round(value)
    end
    -- Presets never overwrite the usual rotation. Manual fight/target
    -- commands return to it, even when reselecting a saved preference.
    if key=="cleave" and ns.db.autoMode then
        ns.db.autoMode=false
        notify("autoMode")
        say(L.autoStop)
        -- Reselecting ST or Cleave is also an explicit override.
        ns.db.preset="normal"
        notify("preset")
    elseif exitsPreset(key) then
        ns.db.preset = "normal"
        notify("preset")
    elseif key == "enabled" and not value and ns.db.unlocked then
        ns.db.unlocked = false
    elseif ns.db[key] == value then return end
    ns.db[key] = value
    if key=="fight" or key=="dagger" or key=="preset" or key=="cleave" then notify("setup") end
    if key~="saveHistory" then ns.SettingsChanged(key)
    elseif ns.RefreshControls then ns.RefreshControls() end
end

local function optionsFor(key)
    return function()
        local menu = Settings.CreateControlTextContainer()
        for _, option in ipairs(choices[key]) do
            local label = (key=="strategy" or choices[key]==priorities) and ("strategy_"..option) or option
            if key=="levelKick" then label="kick_"..option end
            menu:Add(option, L[label], L[label .. "Tip"])
        end
        return menu:GetData()
    end
end

local function register(owner,key)
    if key == "setup" then
        settings.setup = Settings.RegisterProxySetting(owner, addonName .. "_setup",
            "string", L.setup, "custom", selection, configure)
        return settings.setup
    end
    local default = defaults[key]
    settings[key] = Settings.RegisterProxySetting(owner, addonName .. "_" .. key,
        type(default), L[key], default,
        function() return ns.db[key] end,
        function(value) apply(key, value) end)
    return settings[key]
end

local function control(owner,key)
    if sliders[key] then
        if not (Settings.CreateSlider and Settings.CreateSliderOptions) then return end
        local labels = MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label
        local opts = Settings.CreateSliderOptions(unpack(sliders[key]))
        if labels and labels.Right and opts.SetLabelFormatter then
            opts:SetLabelFormatter(labels.Right, function(n)
                return key=="margin" and string.format("%.1f",n) or tostring(round(n))
            end)
        end
        Settings.CreateSlider(owner, register(owner,key), opts, L[key .. "Tip"])
    elseif choices[key] then
        if Settings.CreateDropdown and Settings.CreateControlTextContainer then
            Settings.CreateDropdown(owner, register(owner,key), optionsFor(key), L[key .. "Tip"])
        end
    else
        Settings.CreateCheckbox(owner, register(owner,key), L[key .. "Tip"])
    end
end

function ns.RegisterOptions()
    if category or not ns.db or InCombatLockdown() then return end
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting
            and Settings.CreateCheckbox and Settings.RegisterAddOnCategory) then return end
    category = Settings.RegisterVerticalLayoutCategory("Sinister Tempo")
    local owners={}
    for index, section in ipairs(sections) do
        local owner = category
        if index > 1 and Settings.RegisterVerticalLayoutSubcategory then
            owner = Settings.RegisterVerticalLayoutSubcategory(category,L[section[1]]) or category
        end
        owners[section[1]]=owner
        for i=2,#section do control(owner,section[i]) end
    end
    if ns.EncoreCommand then
        local opt=Settings.RegisterProxySetting(owners.diagnostics,addonName.."_encore","boolean","Encore personal tie-breaks",false,
            function() return ns.db.playbook and ns.db.playbook.encore==true or false end,
            function(value) if not InCombatLockdown() then ns.EncoreCommand(value and "on" or "off") end end)
        Settings.CreateCheckbox(owners.diagnostics,opt,"Enables Playbook recording. Disabling keeps recording. Use /stempo playbook off to stop.")
    end
    if ns.DeckCommand then
        local opt=Settings.RegisterProxySetting(owners.appearance,addonName.."_contextHUD","boolean","Cadence contextual HUD",false,
            function() return ns.db.contextHUD end,
            function(value) ns.DeckCommand("cockpit",value and "on" or "off") end)
        Settings.CreateCheckbox(owners.appearance,opt,"Fit the forecast to the available screen width and show contextual warnings.")
    end
    Settings.RegisterAddOnCategory(category)
end

local function set(key, value)
    if blocked(key) then return false end
    if (key=="cleave" and ns.db.autoMode) or (key == "enabled" and not value and ns.db.unlocked) or (exitsPreset(key) and ns.db[key] == value) then
        -- The Settings proxy skips its setter if the saved value is unchanged.
        apply(key, value)
        return true
    end
    local setting = settings[key]
    if setting and not InCombatLockdown() then
        setting:SetValue(value, true)
    else
        -- The next time Settings opens, its proxy reads the current preference.
        apply(key, value)
    end
    return true
end

ns.SetOption,ns.ranges,ns.choices=set,sliders,choices

function ns.SetSimulationRecording(enabled)
    return set("simRecord",enabled)
end

function ns.SetHistorySaving(enabled)
    return set("saveHistory",enabled)
end

function ns.SetPosition(x, y)
    if InCombatLockdown() or not validNumber(x, -8192, 8192)
            or not validNumber(y, -8192, 8192) then return false end
    ns.db.x, ns.db.y = round(x), round(y)
    ns.SettingsChanged()
    return true
end

function ns.LockForCombat()
    if ns.db and ns.db.unlocked then
        ns.db.unlocked = false
        ns.SettingsChanged()
    end
end

local function help()
    say("Setup   /stempo setup   check   restrictions   profile help   summary on/off")
    say("Timing   /stempo margin 0.1–0.6   kick off/ready/predictive   Leveling   kick heals/inherit   healsound on/off")
    say("Reports   /stempo session   history   compare   clear")
    say("Default   /stempo strategy balanced/cleave/finish")
    say("Overrides   /stempo strategy boss/pack/level balanced/cleave/finish/inherit")
    say("Leveling   /stempo leveling auto/direct   Cooldowns   /stempo hold burst/on/off")
    say(L.autoHelp)
    say(L.tacticsHelp162)
    say("Cadence   /stempo cadence   clocks   rotations   optimize   pace   watch   audit   cockpit")
    say("Crescendo   /stempo crescendo   meter   workshop   field   raidplan   scrub   monte   design   arrange")
    say("Encore   /stempo encore   evidence   calibration   itinerary   loadout   whatif   batch   stage   commander")
    say("Maestro   /stempo maestro   playbook   validation   pathfinder   armory   rehearsal   composer   editor")
    say("Virtuoso   /stempo virtuoso   trials help   timeline   upgrades   efficiency   accuracy   recovery   encounters   theme")
    say(L.visualHelp)
    say(L.awarenessHelp)
    say("Last pull   /stempo availability   /stempo restrictions last")
    say(L.previewHelp)
    say("Practice   /stempo practice next/reset/off   /stempo practice heal/switch/recover")
    say(L.practiceHelp)
    say(L.replayHelp)
    say(L.reviewHelp)
    say(L.insightsHelp)
    say(L.trendHelp)
    say(L.tagHelp)
    say(L.archiveHelp)
    say(L.referenceHelp)
    say(L.mapHelp)
    say("Decisions   /stempo why   explain   plan   diagnostics   learn   learn reset")
    say("Short fights   /stempo threshold 2/3/4")
    say("Leveling defenses   /stempo survival on/off")
    say("Cooldowns   /stempo blade on/off   rush on/off   cold on/off")
    say(L.immuneHelp)
    say(L.openerHelp)
    say(L.poisonUsage)
    say(L.adaptiveHelp)
    say(L.optimizerHelp)
    say(L.goalHelp)
    say(L.instinctHelp)
    say(L.momentumHelp)
    say(L.preset .. "   " .. L.boss .. " / " .. L.pack .. " / " .. L[ns.db.fight] .. "   /stempo boss   /stempo pack   /stempo resume")
    say(L.HELP_MODE .. "   /stempo st/cleave   short/long/level   burst on/off   dagger on/off")
    say(L.HELP_UI .. "   /stempo on/off   unlock/lock   size 32–100   pos X Y   reset")
    say(L.HELP_TOOLS .. "   /stempo options   status   restrictions   recap   resources on/off   assist on/off")
end

local shortcuts = {
    boss={"preset", "boss"}, pack={"preset", "pack"}, resume={"preset", "normal"},
    on={"enabled", true}, off={"enabled", false}, st={"cleave", false}, cleave={"cleave", true},
    unlock={"unlocked", true}, lock={"unlocked", false},
}

local function slash(input)
    local cmd, arg = input:lower():match("^%s*(%S*)%s*(.-)%s*$")
    local key, value
    if cmd=="flank" or cmd=="ccguard" or cmd=="utility" then
        if arg=="on" or arg=="off" then
            if not set(cmd,arg=="on") then return end
        elseif arg~="" and arg~="status" then return say(L.tacticsHelp162) end
        return say(L[cmd].."   "..(ns.db[cmd] and L.ON or L.OFF))
    end
    if cmd=="auto" then
        if arg=="on" or arg=="off" then
            if not set("autoMode",arg=="on") then return end
        elseif arg~="" and arg~="status" then return say(L.autoHelp) end
        if not ns.db.autoMode then return say(L.autoMode.."   "..L.OFF) end
        if not ns.db.adaptive then return say(L.autoNeeds) end
        local cfg=ns.RotationConfig()
        local state=cfg.preset~="normal" or cfg.fight=="short" or cfg.held
        local mode=not state and ns.AutoReading and ns.AutoReading()
        return say(L.autoMode.."   "..L.ON.."   "..(state and L.autoPaused or mode or L.autoWaiting))
    elseif (cmd=="panel" or cmd=="ui") and ns.OpenPanel then
        if not blocked(cmd) then ns.OpenPanel(arg~="" and arg or nil) end
        return
    elseif ns.DeckViews and ns.DeckViews[cmd] then
        if not blocked(cmd) then ns.DeckCommand(cmd,arg) end
        return
    elseif cmd=="crescendo" then
        if not blocked(cmd) then
            if arg=="" and ns.AtriumViews then ns.OpenStudio("crescendo")
            elseif ns.CrescendoCommand then ns.CrescendoCommand(arg) end
        end
        return
    elseif ns.AtriumViews and ns.AtriumViews[cmd] then
        if not blocked(cmd) then ns.AtriumCommand(cmd,arg) end
        return
    elseif cmd=="encore" then
        if not blocked(cmd) then
            if arg=="" and ns.EncoreViews then ns.OpenStudio("encore")
            elseif ns.EncoreCommand then ns.EncoreCommand(arg) end
        end
        return
    elseif ns.EncoreViews and ns.EncoreViews[cmd] then
        if not blocked(cmd) then ns.ConcertCommand(cmd,arg) end
        return
    elseif cmd=="playbook" then
        if not blocked(cmd) and ns.PlaybookCommand then
            ns.PlaybookCommand(arg)
            if (arg=="" or arg=="status") and ns.MaestroCommand then ns.MaestroCommand(cmd,arg) end
        end
        return
    elseif ns.MaestroViews and ns.MaestroViews[cmd] then
        if not blocked(cmd) then ns.MaestroCommand(cmd,arg) end
        return
    elseif cmd=="trials" then
        if not blocked(cmd) then
            if ns.TrialCommand then ns.TrialCommand(arg) else ns.TrialReport() end
            if (arg=="" or arg=="status") and ns.VirtuosoCommand then ns.VirtuosoCommand(cmd,arg) end
        end
        return
    elseif cmd=="timeline" and arg=="" or cmd=="trends" then
        if cmd=="timeline" then ns.Timeline() else ns.AnalysisCommand(cmd,arg) end
        if arg=="" and not InCombatLockdown() and ns.VirtuosoCommand then ns.VirtuosoCommand(cmd,arg) end
        return
    elseif ns.VirtuosoCommands and ns.VirtuosoCommands[cmd] then
        if not blocked(cmd) then ns.VirtuosoCommand(cmd,arg) end
        return
    elseif ns.ApexCommands and ns.ApexCommands[cmd] then
        if not blocked(cmd) then return ns.ApexCommand(cmd,arg) end
    elseif cmd=="dashboard" or cmd=="wizard" or cmd=="export" or cmd=="import" then
        if not blocked(cmd) then return ns.OpenStudio(cmd,arg) end
    elseif cmd=="danger" or cmd=="momentum" or cmd=="scores" or cmd=="food" then
        if blocked(cmd) then return end
        if cmd=="danger" then return ns.DangerCommand(arg) end
        if cmd=="food" then return ns.FoodCommand(arg) end
        if cmd=="scores" then
            if arg=="reset" then ns.ClearScores() return say("Saved Momentum scores cleared.") end
            return ns.ScoreReport()
        end
        return ns.MomentumReport()
    elseif cmd=="start" then
        if blocked(cmd) then return end
        local play,weapon,goal=arg:match("^(%a+)%s+(%a+)%s+(%a+)$")
        if (play~="level" and play~="dungeon") or (weapon~="dagger" and weapon~="swords" and weapon~="auto")
            or not validChoice("goal",goal) then return say(L.startHelp) end
        local dagger=weapon=="dagger"
        if weapon=="auto" then
            if not ns.book or ns.book.hasDagger==nil then return say(L.startUnknown) end
            dagger=ns.book.hasDagger
        end
        commit({preset="normal",fight=play=="level" and "level" or "long",levelDirect=play=="level",
            cleave=false,dagger=dagger,goal=goal})
        return say(L.started:format(play,dagger and "dagger" or "strike",goal))
    elseif cmd=="hud" then
        if validChoice("layoutMode",arg) then set("layoutMode",arg)
        elseif arg~="" then return say(L.instinctHelp) end
        return say(L.layoutMode.."   "..L[ns.db.layoutMode])
    elseif cmd=="instinct" or cmd=="supplies" then
        if blocked(cmd) then return end
        if cmd=="supplies" then return ns.SupplyReport(arg) end
        return ns.InstinctReport()
    elseif cmd=="goal" then
        if validChoice("goal",arg) then set("goal",arg)
        elseif arg~="" then return say(L.goalHelp) end
        return say(L.goal.."   "..L[ns.db.goal])
    elseif cmd=="xp" and arg=="" then return ns.XPReport()
    elseif cmd=="performance" and arg=="" then return ns.PerformanceReport()
    elseif cmd=="outcomes" and arg=="" then return ns.OutcomeReport()
    elseif cmd=="tactics" and arg=="" then return ns.TacticsReport()
    elseif cmd=="shadow" and arg=="" then return ns.ShadowReport()
    elseif cmd=="sim" then
        return ns.ScenarioCommand(arg)
    elseif cmd=="foresight" and arg=="" then
        ns.ForesightReport()
        return ns.OutlookReport()
    elseif cmd=="enemy" and arg=="" then
        ns.ForesightReport(true)
        return ns.EnemyReport()
    elseif cmd=="optimizer" and arg=="" then
        return ns.OptimizerReport()
    elseif cmd=="finishers" then
        if arg=="auto" or arg=="locked" then set("autoFinish",arg=="auto")
        elseif arg~="" then return say(L.optimizerHelp) end
        return say(ns.db.autoFinish and L.finishAuto or L.finishLocked:format(ns.db.threshold))
    elseif (cmd=="plan" or cmd=="diagnostics") and arg=="" then
        return ns.PlanReport(cmd=="diagnostics")
    elseif cmd=="learn" then
        return ns.LearningReport(arg)
    elseif cmd=="immune" then
        return ns.ImmuneCommand(arg)
    elseif cmd=="opener" then
        if arg=="" then return say(L.opener.."   "..L[ns.db.opener]) end
        if not validChoice("opener",arg) then return say(L.openerHelp) end
        key,value="opener",arg
    elseif cmd=="poisons" then
        if arg=="" then return ns.CheckPoisons(true) end
        if arg~="on" and arg~="off" then return say(L.poisonUsage) end
        key,value="poisonReminder",arg=="on"
    elseif cmd=="minimap" and ns.MinimapCommand then
        if not blocked(cmd) then ns.MinimapCommand(arg) end
        return
    elseif cmd=="practice" then
        return ns.PracticeCommand(arg)
    elseif cmd=="replay" then
        return ns.ReplayCommand(arg)
    elseif cmd=="analysis" and arg=="" then
        if not blocked(cmd) then return ns.FightAnalysis() end
        return
    elseif ns.replayStep and (cmd=="clear" or cmd=="lock") and arg=="" then
        ns.ReplayCommand("off")
        if cmd=="clear" then return ns.ClearSession() end
        return
    elseif cmd == "preview" then
        if blocked("unlocked") or not ns.SelectPreview(arg) then return end
        local unlock=arg~="off"
        if ns.db.unlocked==unlock then ns.SettingsChanged("unlocked") else set("unlocked",unlock) end
        return
    elseif cmd=="unlock" and arg=="" and ns.db.unlocked then
        if blocked("unlocked") then return end
        ns.SelectPreview("off")
        ns.SettingsChanged("unlocked")
        return say(L.HELP_DRAG)
    elseif cmd == "profile" then
        ns.ProfileCommand(arg)
        if ns.RefreshControls then ns.RefreshControls() end
        return
    elseif cmd=="tune" then
        if InCombatLockdown() then return say("Wait until combat ends to review tuning.") end
        if arg~="" then return say("Use /stempo tune to review a trial. Only the suggested settings command changes it.") end
        return ns.Tune()
    elseif cmd=="insights" then
        if not blocked(cmd) then return ns.Insights(arg) end
        return
    elseif cmd=="focus" and arg=="level" then
        if not blocked(cmd) then return ns.LevelFocus() end
        return
    elseif cmd=="focus" and arg=="" then
        if not blocked(cmd) then return ns.Focus() end
        return
    elseif cmd == "review" and arg == "" then
        return ns.Review()
    elseif cmd == "decisions" and arg == "" then
        return ns.Decisions()
    elseif cmd == "waste" and arg == "" then
        return ns.Waste()
    elseif cmd == "encounter" or cmd == "weapon" then
        return ns.FightLabel(cmd,arg)
    elseif cmd == "records" then
        return ns.AnalysisCommand(cmd,arg)
    elseif cmd == "history" and arg~="" then
        ns.HistoryCommand(arg)
        if ns.RefreshControls then ns.RefreshControls() end
        return
    elseif cmd == "compare" and arg~="" then
        return ns.CompareSetups(arg)
    elseif cmd == "baseline" then
        return ns.Baseline(arg)
    elseif cmd == "benchmark" then
        return ns.Benchmark(arg)
    elseif (cmd=="restrictions" and arg=="last") or (cmd=="availability" and arg=="") then
        return ns.Availability()
    elseif cmd == "restrictions" and arg == "" then
        return ns.Restrictions()
    elseif cmd == "check" and arg == "" then
        return ns.HealthCheck()
    elseif cmd == "setup" and arg ~= "" then
        return configure(arg)
    elseif shortcuts[cmd] and arg == "" then
        key, value = shortcuts[cmd][1], shortcuts[cmd][2]
    elseif validChoice("fight", cmd) and arg == "" then
        key, value = "fight", cmd
    elseif cmd=="style" and arg=="" then
        return say(L.style .. "  " .. L[ns.db.style])
    elseif cmd=="style" and validChoice(cmd,arg) then
        key, value=cmd,arg
    elseif (cmd=="opacity" or cmd=="idleopacity") and arg:match("^%d+$") and validNumber(tonumber(arg),30,100) then
        key,value=cmd,tonumber(arg)
    elseif cmd=="scale" and arg=="" then
        return say(L.scale .. "  " .. ns.db.scale)
    elseif cmd=="scale" and arg:match("^%d+$") and validNumber(tonumber(arg),75,150) then
        key, value=cmd,tonumber(arg)
    elseif cmd=="hold" and (arg=="" or arg=="on" or arg=="off" or arg=="burst") then
        if arg~="" and hold~=arg then
            hold=arg
            ns.SettingsChanged("hold")
        end
        if hold=="burst" then
            return say("Adrenaline Rush and Cold Blood held until /stempo hold off or reload. Blade Flurry follows your cleave settings.")
        end
        return say(hold=="on" and "Major cooldowns held until /stempo hold off or reload." or "Hold off. Using your cooldown preferences.")
    elseif cmd=="leveling" and (arg=="direct" or arg=="auto") then
        key,value="levelDirect",arg=="direct"
    elseif cmd=="strategy" then
        local mode,choice=arg:match("^(%a+)%s*(%a*)$")
        local option=overrides[mode]
        if arg=="" then
            return say("Active   "..L["strategy_"..ns.RotationConfig().strategy].."   Default   "..L["strategy_"..ns.db.strategy])
        elseif validChoice("strategy",arg) then
            key,value="strategy",arg
        elseif option and choice=="" then
            return say(L[option].."   "..L["strategy_"..ns.db[option]])
        elseif option and validChoice(option,choice) then
            key,value=option,choice
        else
            return say("/stempo strategy [boss/pack/level] balanced/cleave/finish   Use inherit to clear an override.")
        end
    elseif cmd == "margin" and arg == "" then
        return say(L.margin .. "  " .. ns.db.margin)
    elseif cmd == "margin" and arg:match("^0%.[1-6]$") then
        key, value = cmd, tonumber(arg)
    elseif cmd=="healsound" and (arg=="on" or arg=="off") then
        key,value="healSound",arg=="on"
    elseif cmd=="kick" and (arg=="" or arg=="ready" or arg=="predictive" or arg=="on" or arg=="off" or arg=="heals" or arg=="inherit") then
        local level=ns.db.preset=="normal" and ns.db.fight=="level"
        if level and arg~="" and not (arg=="on" and ns.db.levelKick=="inherit") then
            if arg=="on" then arg=ns.db.levelKick=="off" and "heals" or ns.db.levelKick end
            commit({levelKick=arg})
        elseif arg=="heals" or arg=="inherit" then
            return say("Select Leveling to change its Kick mode.")
        elseif arg=="ready" or arg=="predictive" then
            commit({kick=true,kickPredict=arg=="predictive"})
        elseif arg~="" then
            set("kick",arg=="on")
        end
        return say("Kick   "..ns.KickMode(ns.RotationConfig()))
    elseif cmd == "threshold" and arg == "" then
        return say(L.threshold .. "  " .. ns.db.threshold)
    elseif cmd == "threshold" and arg:match("^[234]$") then
        key, value = cmd, tonumber(arg)
    elseif cmd=="survival" and arg=="" then
        return say(L.survival.."   "..(ns.db.survival and L.ON or L.OFF))
    elseif (cmd == "adaptive" or cmd == "burst" or cmd == "dagger" or cmd == "resources" or cmd == "assist" or cmd=="survival"
            or cmd=="timers" or cmd=="urgency" or cmd=="keyhints" or cmd=="prediction" or cmd=="warning" or cmd=="contrast"
            or cmd == "motion" or cmd == "smooth" or cmd == "highlights" or cmd == "marker"
            or cmd == "blade" or cmd == "rush" or cmd == "cold" or cmd == "summary" or cmd == "coach" or cmd=="trainer")
            and (arg == "on" or arg == "off") then
        key, value = cmd, arg == "on"
    elseif cmd == "lang" then
        return say(L.LANGUAGE)
    elseif cmd == "size" and arg:match("^%d+$") and validNumber(tonumber(arg), 32, 100) then
        key, value = "size", tonumber(arg)
    elseif cmd == "pos" then
        if blocked(cmd) then return end
        local x, y = arg:match("^([+-]?%d+)%s+([+-]?%d+)$")
        if not ns.SetPosition(tonumber(x), tonumber(y)) then return help() end
        return say(L.POSITION .. "  " .. ns.db.x .. ", " .. ns.db.y)
    elseif cmd == "reset" and arg == "" then
        if blocked(cmd) then return end
        ns.SetPosition(defaults.x, defaults.y)
        set("size", defaults.size)
        set("scale", defaults.scale)
        return say(L.RESET)
    elseif cmd == "explain" and arg == "" then
        return ns.Explain()
    elseif cmd == "session" and arg == "" then
        return ns.SessionPrint()
    elseif cmd == "history" and arg == "" then
        return ns.HistoryPrint()
    elseif cmd == "compare" and arg == "" then
        return ns.ComparePrint()
    elseif cmd == "clear" and arg == "" then
        return ns.ClearSession()
    elseif cmd == "why" and arg == "" then
        return ns.Why()
    elseif cmd == "recap" and arg == "" then
        return ns.RecapPrint()
    elseif cmd == "status" and arg == "" then
        return ns.Status()
    elseif (cmd == "options" or cmd == "setup") and arg == "" then
        if blocked(cmd) then return end
        if cmd == "setup" then say(L.setupHelp) end
        ns.RegisterOptions()
        if category and Settings.OpenToCategory then
            return Settings.OpenToCategory(category:GetID())
        end
        return say(L.NO_MENU)
    else
        return help()
    end
    if set(key, value) then
        if key == "unlocked" and value then return say(L.HELP_DRAG) end
        if key=="strategy" or choices[key]==priorities then
            return say(L[key].."   "..L["strategy_"..value].."   Active   "..L["strategy_"..ns.RotationConfig().strategy])
        end
        if choices[key] then
            local label=key=="preset" and value=="normal" and ns.db.fight or value
            return say(L[key] .. "  " .. L[label])
        end
        say(L[key] .. "  " .. (type(value) == "number" and tostring(value) or (value and L.ON or L.OFF)))
    end
end

ns.Command=slash

-- WoW loads Bindings.xml separately. Never assign or overwrite a key.
BINDING_NAME_SINISTERTEMPO_BOSS = "Boss preset"
BINDING_NAME_SINISTERTEMPO_PACK = L.pack .. " preset"
BINDING_NAME_SINISTERTEMPO_RESUME = "Resume normal rotation"
BINDING_NAME_SINISTERTEMPO_HOLD = "Toggle major cooldown hold"
BINDING_NAME_SINISTERTEMPO_PRACTICE = L.practiceBinding
function SinisterTempo_PracticeRespond()
    if ns.practice and ns.practice.timed then ns.PracticeResponse() end
end
function SinisterTempo_ToggleHold()
    if ns.db then slash(hold=="off" and "hold on" or "hold off") end
end
function SinisterTempo_SelectPreset(cmd)
    if ns.db and (cmd == "boss" or cmd == "pack" or cmd == "resume") then slash(cmd) end
end

function ns.KickMode(cfg)
    if not cfg.kick then return "Off" end
    if cfg.kickHeals then return "Heals" end
    return cfg.kickPredict and "Predictive" or "Ready only"
end

function ns.InitSettings()
    if type(SinisterTempoDB) ~= "table" then SinisterTempoDB = {} end
    local db = SinisterTempoDB
    welcomePending = next(db) == nil
    -- Migrate the original short-fight toggle without changing existing characters.
    if not validChoice("fight", db.fight) then db.fight = db.short == true and "short" or "long" end
    if not validChoice("preset", db.preset) then db.preset = defaults.preset end
    if not validChoice("strategy", db.strategy) then db.strategy = defaults.strategy end
    for _,key in pairs(overrides) do
        if not validChoice(key,db[key]) then db[key]="inherit" end
    end
    if not validChoice("layoutMode",db.layoutMode) then db.layoutMode="minimal" end
    if not validChoice("goal",db.goal) then db.goal="xp" end
    if not validChoice("opener",db.opener) then db.opener="auto" end
    if not validChoice("style", db.style) then db.style = defaults.style end
    -- Before 2.5.1 the Energy estimate also controlled Kick forecasts.
    if db.kickPredict==nil then db.kickPredict=db.prediction==true end
    if not validChoice("levelKick",db.levelKick) then db.levelKick="inherit" end
    -- Do this only once. Character-wide controls still apply to Boss and Pack.
    if db.kickUpgrade~=1 then
        if db.fight=="level" and db.kick~=true and db.levelKick=="inherit" then db.levelKick="heals" end
        db.kickUpgrade=1
    end
    db.kickHeals=nil
    db.fieldHUD=db.fieldHUD==true
    db.contextHUD=db.contextHUD==true
    db.supplyAlerts=db.supplyAlerts==true
    if not validNumber(db.foodID,1,9999999) or db.foodID%1~=0 then db.foodID=nil end
    db.held,db.burstOnly=nil,nil
    db.short = nil
    db.norwegian = nil
    for key, default in pairs(defaults) do
        if type(db[key]) ~= type(default) then db[key] = default end
    end
    db.unlocked = false
    db.margin = validMargin(db.margin) or defaults.margin
    if db.threshold ~= 2 and db.threshold ~= 4 then db.threshold = defaults.threshold end
    for _,key in ipairs({"opacity","idleopacity"}) do
        db[key]=validNumber(db[key],30,100) and round(db[key]) or defaults[key]
    end
    db.scale = validNumber(db.scale, 75, 150) and round(db.scale) or defaults.scale
    db.size = validNumber(db.size, 32, 100) and round(db.size) or defaults.size
    db.x = validNumber(db.x, -8192, 8192) and round(db.x) or defaults.x
    db.y = validNumber(db.y, -8192, 8192) and round(db.y) or defaults.y
    ns.db = db
    if ns.LoadImmunity then ns.LoadImmunity() end
    if ns.InitLearning then ns.InitLearning() end
    if ns.InitScenarios then ns.InitScenarios() end
    if ns.InitReports then ns.InitReports() end
    SLASH_SINISTERTEMPO1, SLASH_SINISTERTEMPO2 = "/stempo", "/sinistertempo"
    SLASH_SINISTERTEMPO3, SLASH_SINISTERTEMPO4 = "/trg", "/temporogue"
    SlashCmdList.SINISTERTEMPO = slash
end

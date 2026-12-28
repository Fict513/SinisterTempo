-- English fallback for UI help. Resolve against stable keys and commands,
-- never the translated caption, a profile name or the contents of an edit box.
local _,ns=...
local L=ns.L
local help={
    tabs={
        overview="Choose a fight preset, check the HUD preview and change common combat options.",
        rotation="Set strategy overrides, your builder, combo point threshold and reaction margin.",
        cooldowns="Decide which cooldowns, interrupts and survival moves the addon may recommend.",
        appearance="Adjust the size, position, colors and information on the combat HUD.",
        insights="Review fight summaries and find one change to try on your next pull.",
        replay="Step through earlier recommendations on the HUD. Stop replay to return to live advice.",
        profiles="Save or load a named set of settings for this character.",
        diagnostics="Check client support, restricted data and the last fight's advice coverage.",
    },
    fields={
        profileName="Enter 1–24 letters, digits, underscores or hyphens. Choose Save, Load or Delete to use this name.",
        shareView="Copy the selected settings with Ctrl+C, or paste a code and press Enter to check it. Only Apply changes your settings.",
        reportView="Press Ctrl+C to copy this fight report. Editing the text here does not change your saved fights.",
        position="Drag the main icon into place. Use /stempo lock when finished. Entering combat also locks it.",
        practice="Left-click to start or respond to the simulated Kick cue. Right-click to end practice. No spell is cast.",
        done="Finish arranging the HUD. Your changes are already saved.",
        queue="Drag to move the row of predicted abilities relative to the main icon.",
        note="Drag to move the Training explanation and contextual warnings.",
        bar="Drag to move Momentum's Energy tick indicator.",
        badge="Drag to move the Momentum status label.",
        swing="Drag to move the weapon swing timers together.",
    },
    wizard={
        {"Plan for solo leveling and favor direct damage.","Plan for longer pulls and maintain Slice and Dice."},
        {"Build combo points with Sinister Strike.","Prefer Backstab with a main-hand dagger when you can get behind the enemy."},
        {"Prioritize XP over the full fight and recovery cycle.","Prioritize damage during combat.","Favor health and reserve Energy for survival."},
        {L.minimalTip,L.predictiveTip,L.advancedTip,L.trainingTip,L.momentumTip,L.apexTip,L.compactTip},
    },
    objectives={
        adaptive="Balance damage, recovery and leveling pace using available evidence.",
        velocity="Favor faster kills and shorter recovery between pulls.",
        assassin="Favor higher personal damage per second during combat.",
        survivor="Favor lower health loss, then shorter recovery.",
    },
    -- Some controls reuse a key for unrelated actions on different pages.
    pages={
        profiles={load="Apply the named profile to this character. Save your current settings first if you want to keep them.",
            previous="Show the previous page of saved profiles.",next="Show the next page of saved profiles."},
        reviewView={replay="Close this window and replay your recorded recommendations on the HUD.",
            practice="Close this window and practice interrupt timing without casting Kick."},
        replay={previous="Show the previous recorded recommendation on the HUD.",next="Show the next recorded recommendation on the HUD.",
            off="Stop replay and return the HUD to live recommendations."},
        timelineView={previous="Inspect the previous cue in this fight.",next="Inspect the next cue in this fight."},
        rehearsalView={nextCue="Inspect the next recorded event and its Energy and combo points."},
        setupView={back="Revisit the previous step. Your choices remain in the draft."},
        sessionView={check="Print a diagnostic report on the addon's current state and available data."},
        diagnostics={check="Print the addon version, current setup and client compatibility checks."},
    },
    buttons={
        dashboard="Open the session dashboard for training, equipment, setup and performance reports.",
        close="Close this window. Drag its background to reposition it.",
        closeQuick="Close quick settings and keep your changes.",
        vStatus="Print the addon version, current setup and client compatibility checks.",
        availability="Print how often the addon could offer advice in your last fight.",
        restrictions="Print which client restrictions may limit recommendations.",
        filterCurrent="Show insights for your current fight mode.",
        filterLeveling="Review fights recorded in Leveling mode.",
        filterBoss="Review fights recorded with the Boss preset.",
        filterPack="Review fights recorded with the Multiple enemies preset.",
        filterSession="Compare fight modes across this login session.",
        report="Print the report for the selected filter in chat.",
        profilePick="Put this name in the box. Choose Load to apply the saved settings.",
        saveNew="Save your current settings under the name above. Replacing an existing profile requires confirmation.",
        saveConfirm="Click again to replace the named profile with your current settings.",
        deleteFirst="Request deletion of the named profile. You will need to confirm.",
        deleteConfirm="Click again to permanently delete the named profile.",
        sessionView="Review your session totals, combat timing and next practice suggestion.",
        reviewView="Review response times, lost Energy and areas to practice.",
        gearView="Review your equipment, poisons, supplies and upgrade options.",
        setupView="Start a four-step setup. Changes take effect only when you choose Apply.",
        shareView="Copy a settings code or check someone else's code before applying it.",
        apexView="Review combat goals, try simulations and compare leveling routes.",
        virtuosoView="Explore personal trials, timing accuracy, equipment and encounter reports.",
        forward="Keep this choice in the draft and continue to the next setup step.",
        finish="Apply the four setup choices and return to Normal mode with manual cleave off.",
        export="Replace the box with your current settings code and select it. Press Ctrl+C to copy.",
        hudExport="Select a code with your profile, theme and HUD layout. Recordings and audio preferences are excluded.",
        validate="Check the pasted code and preview the settings before applying them.",
        apply="Apply the checked settings, including the icon position and any shared layout. Your saved profiles and history stay intact.",
        goalStart="Start a practice goal based on your current combat review.",
        goalStop="Clear your current practice goal and its progress.",
        prev="Show the previous page of results in this report.",
        next="Show the next page of results in this report.",
        pair="Cycle through older fights to compare with the selected timeline.",
        casts="Print the priority casts observed this session and how often each occurred.",
        legacy="Print your personal trial results for this session.",
        motion="Toggle motion effects on the combat display.",
        tryNow="Close the dashboard and start a simulated practice exercise.",
        levelSwords="Apply the solo leveling setup with Sinister Strike and the XP goal.",
        levelDaggers="Apply the solo leveling setup with Backstab and the XP goal. Requires a main-hand dagger.",
        drag="Close this window and unlock the main icon so you can drag it. Use /stempo lock when done.",
        lock="End the preview and lock the main HUD in its current position.",
        advancedHUD=L.advancedTip,apexHUD=L.apexTip,
        bookPrev="Review the previous learned rule or the Playbook summary.",
        bookNext="Review the next learned rule and its supporting fights.",
        vEnemy="Cycle through enemies with recorded predictions to check prediction accuracy.",
        rPage="Show the next page of route comparisons.",
        fightNext="Switch to the next recorded fight and select its first event.",
        backCue="Inspect the previous event in this replay.",
        fork="Open the Composer. If the event has a usable sample, replace the simulation with a copy of it.",
        sidea="Edit simulated build A. Your character's equipment and talents stay unchanged.",
        sideb="Edit simulated build B. Your character's equipment and talents stay unchanged.",
        mixPage="Cycle through the strategy, weapon and talent settings for the simulated builds.",
        mixstrategy="Cycle the edited build's simulated rotation strategy.",
        mixthreshold="Cycle the simulated finisher threshold from one to five combo points.",
        mixdagger="Switch the edited build between Backstab and Sinister Strike.",
        mixburst="Choose the first simulated pull on which burst cooldowns may be used.",
        mixslice="Include or exclude Slice and Dice in the edited simulation.",
        mixblade="Include or exclude Blade Flurry in the edited simulation.",
        mixpoison="Cycle the main-hand poison for the simulated build.",
        mixoffPoison="Cycle the off-hand poison for the simulated build.",
        mixefficient="Cycle the simulated Improved Sinister Strike rank and adjust its Energy cost.",
        mixlethality="Cycle the simulated Lethality rank for the edited build.",
        mixsliceTalent="Cycle Improved Slice and Dice ranks in the edited simulation.",
        mixpack="Cycle the number of enemies from one to four for both builds.",
        mixpulls="Cycle the number of consecutive pulls from one to five for both builds.",
        mixcopy="Replace the other simulated build with a copy of the one being edited.",
        ["mixhp-"]="Remove 250 enemy health from both simulations, down to a minimum of one.",
        ["mixhp+"]="Add 250 enemy health to both simulations.",
        ["mixmain-"]="Reduce simulated main-hand damage by 5 and adjust the builder damage.",
        ["mixmain+"]="Increase simulated main-hand damage by 5 and adjust the builder damage.",
        ["mixoff-"]="Reduce simulated off-hand damage by 3.",
        ["mixoff+"]="Increase simulated off-hand damage by 3.",
        ["mixspeed-"]="Shorten the simulated main-hand swing interval by 0.1 seconds.",
        ["mixspeed+"]="Lengthen the simulated main-hand swing interval by 0.1 seconds.",
        encoreToggle="Toggle personal finisher advice from eligible fights. Enabling Encore also enables Playbook recording.",
        eMore="Print the evidence behind personal finisher advice in chat.",
        jA="Use route A to track leveling progress and recovery between pulls.",
        jB="Use route B to compare leveling progress against route A.",
        jStop="Stop tracking the active route.",
        jNext="View the next page of entries in your route journal.",
        loadMix="Load the current comparison into the Composer. Requires a usable loadout comparison.",
        bNext="Inspect the next matched fight in this batch.",
        qElm="Select the forecast queue for the position controls below.",
        nElm="Select the Training note for the position controls below.",
        bElm="Select the Momentum badge for the position controls below.",
        tElm="Select the Energy tick bar for the position controls below.",
        nudgeLeft="Move the selected HUD element 8 units left.",
        nudgeRight="Move the selected HUD element 8 units right.",
        nudgeUp="Move the selected HUD element 8 units up.",
        nudgeDown="Move the selected HUD element 8 units down.",
        origin="Clear both offsets for the selected element and return it to its default anchor.",
        vertical="Switch the forecast queue between a row and a column.",
        compactQ="Switch between regular and compact forecast icons.",
        sMaster="Toggle Sinister Tempo sound cues. Individual sound categories keep their settings.",
        soundinterrupt="Toggle the cue for a ready interrupt. Requires addon sound effects.",
        soundrisk="Toggle the defensive or escape cue. Requires addon sound effects.",
        soundfinish="Toggle the closing Eviscerate cue. Requires addon sound effects.",
        learnShadow="Enable Playbook and compare personal decisions in the background. Your main icon stays unchanged.",
        learnLive="Enable Playbook and allow eligible personal advice to change the main recommendation.",
        learnOff="Disable Crescendo advice. Manage recording separately in Playbook.",
        learnInfo="Print the current learning mode, evidence and limits in chat.",
        scenelevel="Apply the Leveling scene with balanced priorities, the XP goal and the Momentum HUD.",
        scenedungeon="Apply the Multiple enemies preset with cleave priorities, the damage goal and the Momentum HUD.",
        sceneraid="Apply the Boss preset with balanced priorities, the damage goal and the Advanced HUD.",
        sendGear="Send the selected equipment comparison to the Composer as a simulation.",
        sendCoat="Send the coating comparison to the Composer to compare poisons.",
        sendTalent="Send the talent comparison to the Composer to test the modeled ranks.",
        older15="Go to the first event of an older recorded fight.",
        newer15="Go to the first event of a newer recorded fight.",
        back15="Inspect the previous decision in this fight.",
        next15="Inspect the next decision in this fight.",
        edit15="Edit or resume a simulation of this event. Requires a recorded combat sample.",
        designMain="Close the editor and unlock the main icon for dragging. Use /stempo lock to finish.",
        v15="Switch between a horizontal and vertical forecast queue.",
        compact15="Toggle smaller forecast icons and tighter spacing.",
        big15="Toggle larger key labels. Turning this on also enables key hints.",
        swings15="Show or hide timers for your main-hand and off-hand attacks.",
        motion15="Toggle animated feedback on the HUD.",
        soft15="Use the quieter tap sound for all enabled alerts, or restore their distinct sounds.",
        dawn15="Use the Dawn color palette for the HUD.",
        jade15="Use the Jade color palette for the HUD.",
        contrast15="Use high contrast and extra text markers to distinguish urgent advice.",
        share15="Select a profile code including HUD layout and colors. Press Ctrl+C to copy.",
        rotNext="Show the next page of simulated rotations if more results are available.",
        rotPrev="Show the previous page of simulated rotations.",
        optSend="Load the optimization result into simulated build B. Requires a completed comparison.",
        cockpitToggle="Toggle contextual warnings and fit the queue to the available screen width.",
    },
    -- Commands appear on multiple pages, sometimes under different captions.
    commands={
        panel="Open the main panel for combat settings, profiles and fight reviews.",
        ["panel insights"]="Open your fight summaries and coaching suggestions.",
        ["hold on"]="Pause suggestions for Blade Flurry, Adrenaline Rush and Cold Blood.",
        ["hold burst"]="Pause suggestions for Adrenaline Rush and Cold Blood only. Blade Flurry follows your normal settings.",
        ["hold off"]="Release the hold and resume your saved cooldown preferences.",
        ["kick off"]="Turn off interrupt reminders for the active mode.",
        ["kick ready"]="Switch to Ready mode. Suggest Kick when a cast can be interrupted and Kick is in reach.",
        ["kick predictive"]="Switch to Predictive mode. Show when you should have enough Energy to interrupt in time.",
        ["kick heals"]="Switch to Heals mode. Prioritize healing casts while leveling and flag nearby healers you may need to target.",
        ["minimap show"]="Restore the minimap shortcut for the panel and quick settings.",
        ["minimap hide"]="Hide the shortcut. Use /stempo minimap show to restore it.",
        maestro="Open tools for learning from fights, comparing builds and placing the HUD.",
        encore="Review personal finishers, compare recorded fights and adjust alerts.",
        crescendo="Choose a learning mode, goal or combat scene and inspect simulations.",
        cadence="Choose a personal objective and review timing, gear and forecast evidence.",
        momentum="Print the two-pull report in chat to review the transition between enemies.",
        trials="Open your personal trials and check how much evidence each strategy has.",
        ["trials status"]="Review the current personal trial and progress toward a comparison.",
        ["trials help"]="Print the commands for starting and managing a personal trial.",
        xp="Print your leveling pace and XP progress in chat.",
        scores="Print combat scores and response details in chat.",
        upgrades="Compare simulated equipment, poison and talent changes.",
        poisons="Check your current weapon poisons and remaining duration.",
        supplies="Print the supplies available in your bags.",
        outcomes="Print how well the combat estimates match observed outcomes.",
        apex="Return to the Apex overview and practice goals.",
        lab="Open the Combat Lab to simulate pulls and compare strategies.",
        ghost="Review the recorded fight against alternative simulated choices.",
        route="Print XP route and recovery figures in chat.",
        reportcode="Select a text report for copying with Ctrl+C.",
        ["lab demo"]="Replace the current lab scenario with sample combat data.",
        ["lab live"]="Load a recent eligible combat sample into the lab. Requires a recorded sample.",
        ["ghost back"]="Review the previous decision in the ghost rotation.",
        ["ghost next"]="Review the next decision in the ghost rotation.",
        diagnostics="Print diagnostics about the addon and available combat data.",
        virtuoso="Return to the Virtuoso overview of trials, timing and gear.",
        accuracy="Review how often forecasts matched the next move, broken down by ability.",
        timeline="Inspect individual cues and compare the timing of recorded fights.",
        trends="Compare the latest five saved fights with the preceding five.",
        chain="Simulate consecutive pulls to see how resources carry between enemies.",
        efficiency="Compare XP per hour and time between returns by area.",
        recovery="Review downtime, recovery and survival between fights.",
        encounters="Browse encounter reminders and priority casts recorded this session.",
        theme="Choose HUD colors, information density and motion effects.",
        ["virtuoso memory on"]="Save timing samples on this character across logins.",
        ["virtuoso memory off"]="Remove saved timing samples. Timing continues for this session.",
        ["upgrades gear"]="Compare modeled weapon changes without equipping anything.",
        ["upgrades enchant"]="Compare modeled enchantments without changing your weapons.",
        ["upgrades poisons"]="Compare simulated poison choices for your weapons.",
        ["upgrades talents"]="Compare modeled talent ranks without spending points.",
        death="Print a review of your recent death and potential recovery choices.",
        practice="Start a practice exercise without casting spells.",
        onboarding="Open the first steps for leveling, practice and HUD placement.",
        wizard="Choose your fight type, builder, goal and HUD in a four-step setup.",
        playbook="Review learned rules and manage recording for this character.",
        ["playbook status"]="Inspect recording status and the rules learned from comparable fights.",
        ["playbook list"]="Print the character's recorded Playbook rules in chat.",
        validation="Check prediction errors and see which observations are available for each enemy.",
        pathfinder="Compare XP rates, time between kills and recovery for different routes.",
        ["pathfinder a"]="Start tracking XP and recovery on route A.",
        ["pathfinder b"]="Track route B for comparison with route A.",
        ["pathfinder off"]="Stop tracking the active route.",
        armory="Review weapon comparisons and manage extra information in item tooltips.",
        ["armory on"]="Add weapon comparisons to item tooltips outside combat. This setting only affects items.",
        ["armory off"]="Turn off item comparisons and clear the simulated loadout and candidate items. Interface help stays on.",
        rehearsal="Review individual events and resources in recorded fights.",
        composer="Edit two simulated builds and compare them without changing your character.",
        ["composer reset"]="Replace both edited builds with a fresh comparison from the lab.",
        editor="Choose a HUD mode, move the main icon and position upcoming moves.",
        ["companion left"]="Move the compact HUD to the left with forecasts to the right. Your guide stays in place.",
        ["companion right"]="Move the compact HUD to the right with forecasts to the left. Your guide stays in place.",
        ["queue auto"]="Put upcoming moves on the side with more room.",
        ["queue left"]="Place predicted moves to the left of your main icon.",
        ["queue right"]="Place predicted moves to the right of your main icon.",
        ["audio on"]="Enable sound cues for the selected interrupt, defensive and finisher categories.",
        ["audio off"]="Silence the addon cues while keeping your individual sound preferences.",
        evidence="Review which personal comparisons have enough evidence to guide your rotation.",
        calibration="Compare measured timing with the forecasts used by the rotation planner.",
        itinerary="Browse XP, travel and recovery across recorded route segments.",
        loadout="Build a simulated gear comparison from inspected items and entered stats.",
        ["loadout add 16"]="Add the last eligible main-hand candidate from Armory to the comparison. Hover a weapon first.",
        ["loadout add 17"]="Add the last eligible off-hand candidate from Armory to the comparison. Hover a weapon first.",
        ["loadout clear"]="Clear the simulated loadout. Your equipped gear stays in place.",
        batch="Replay both simulated builds across eligible recorded fights.",
        whatif="Try another first move from the selected recorded event and compare the result.",
        stage="Select a HUD element, adjust its position and change the queue layout.",
        ["stage reset"]="Reset HUD offsets, queue layout, large keys, swing bars and tap-only mode. Individual sound categories are kept.",
        commander="Review group warnings for casts, threat, nearby enemies and boss mechanics.",
        sounds="Choose which combat alerts make a sound and preview each cue.",
        export="Open the profile code editor with your current rotation settings ready to copy.",
        import="Open the profile editor to paste and check a code before applying it.",
        meter="Inspect measurement checks, including interrupts, Energy, gear data and timing.",
        workshop="Rank simulated gear, coatings and talents for a leveling scenario.",
        field="Review leveling routes, XP pace and recovery time.",
        ["field quest"]="Label the current named route as questing. Start a route in Pathfinder first.",
        ["field grind"]="Label the current named route as grinding. Start a route in Pathfinder first.",
        ["field mixed"]="Label the current named route as mixed play. Start a route in Pathfinder first.",
        ["field hud"]="Show or hide the XP and recovery strip.",
        raidplan="Review group priorities, mechanics and interrupt coverage.",
        scrub="Select a fight and event to inspect or try a different move in simulation.",
        monte="Run 64 combat simulations and see how much the results vary.",
        design="Adjust the display, forecast depth, key labels, sound cues and HUD sharing.",
        arrange="Close the editor and show draggable handles for each HUD element. Choose Done when finished.",
        clocks="Inspect timing estimates for Energy, attacks and responses.",
        rotations="Compare simulated opening moves and follow-up sequences.",
        optimize="Review equipment search results or start a search for a specific fight type.",
        ["optimize stop"]="Cancel the current equipment search without changing your equipped items.",
        pace="Review leveling pace, downtime and time lost between pulls.",
        watch="Review group mechanics, threat and interrupt opportunities.",
        audit="Review forecast accuracy and the evidence supporting your recommendations.",
        cockpit="Choose how many predictions and warnings appear around the main icon.",
    },
    detail={
        wizard="This only changes the draft until you choose Apply.",
        reset="Reset only the main icon position.",
        off="Hide the main recommendations. Use /stempo on to restore them.",
        on="Resume recommendations for your target. You still cast every ability.",
        history=L.saveHistoryTip,
        hold="Temporary holds clear when you reload.",
        nextValue="Click to switch to %s.",
        value="Set %s to %s%s.",
        limit="Already at the %s value.", min="minimum",max="maximum",
        replay="Show this recommendation on the HUD.",
        example="Open the recorded example behind this insight.",
        event="Inspect this recorded event and its combat resources.",
        cue="Jump to this cue on the timeline.",
        preview="Play the %s cue once. Both addon sound effects and this category must be on.",
        previewOff="Enable addon sound effects and the %s category before previewing this cue.",
        scene="Also enables adaptive planning, predictions, key hints and survival advice.",
        interrupt="interrupt",risk="defensive",finish="finisher",
        startTrial="Begin comparing two versus three combo points. Saves up to 32 pairs on this character. Switch thresholds manually.",
        pauseTrial="Pause trial recording and keep your existing samples.",
        resumeTrial="Resume collecting comparable pulls for this trial.",
        n0="Hide follow-up moves and keep the primary cue.",
        n1="Show at most one predicted move after the main icon when the forecast is reliable.",
        depth="Show up to %d predicted moves after the main icon in Advanced or Momentum, when the forecast allows.",
        simulate="Test %s as the first move from this recorded state. Requires a usable event sample.",
        batch="Test %s across eligible fights and compare the simulated outcomes.",
        strike="Sinister Strike",evis="Eviscerate",backstab="Backstab",slice="Slice and Dice",
        theme="Apply the %s color palette to the HUD.",
        trial="Run %d simulated trials to compare outcomes and uncertainty. Larger samples take longer.",
        compare="Model the effect of fighting %d consecutive pulls with the current lab settings.",
        single="Model one pull without carrying resources into a second fight.",
        enemies="Set the number of enemies per simulated pull to %d.",
        pulls="Set the number of consecutive simulated pulls to %d.",
        search="Start an equipment search for %s. The results are simulated. Your gear stays equipped.",
        workshop="Compare modeled gear, poison and talent changes for %s.",
        level="leveling",dungeon="dungeon pulls",boss="boss fights",
        selection="Select this objective for personal comparisons. ",
        startRecording="Save eligible fights on this character for 21 days to compare similar pulls.",
        stopRecording="Pause recording and turn off dependent personal advice. Existing samples are kept.",
        stopEncore="Stop personal finisher suggestions. Playbook recording continues.",
        closeWizard="Close the window and discard the unfinished setup. Drag the background to move the window.",
        closeReplay="Close the panel and stop any replay started here.",
    },
}
L.controlHelp=help

local function actionHint(cmd)
    local c,d=help.commands,help.detail
    if c[cmd] then return c[cmd] end
    local op,arg=cmd:match("^(%a+) (.+)$")
    if op=="hud" then return L[arg.."Tip"] end
    if op=="whatif" or op=="scrub" or op=="batch" then
        local spell=d[arg:match("(%a+)$")]
        if spell then return (op=="batch" and d.batch or d.simulate):format(spell) end
    elseif op=="chain" then return arg=="1" and d.single or d.compare:format(tonumber(arg))
    elseif op=="lab" then
        local k,n=arg:match("^(%a+) (%d+)$")
        if n then return (k=="pack" and d.enemies or d.pulls):format(tonumber(n)) end
    elseif op=="monte" then return d.trial:format(tonumber(arg))
    elseif op=="optimize" or op=="workshop" then
        if d[arg] then return (op=="optimize" and d.search or d.workshop):format(d[arg]) end
    elseif op=="theme" or op=="stage" and (arg=="jade" or arg=="orchid") then
        return d.theme:format(arg)
    end
end

local function forecastDepth(n)
    local d=help.detail
    if n==0 then return d.n0 end
    if n==1 then return d.n1 end
    return d.depth:format(n)
end

-- Resolve on every draw. The same frame may be a replay tile on one page
-- and a destructive confirmation on the next.
function ns.ControlHint(p,key,action,supplied,active)
    local page,b,d=p.page,help.buttons,help.detail
    local scoped=help.pages[page]
    if scoped and scoped[key] then return scoped[key] end
    if key=="close" and not page then return b.closeQuick end
    if key=="close" and page=="setupView" then return d.closeWizard end
    if key=="close" and page=="replay" then return d.closeReplay end
    if key=="unlocked" then return ns.db.unlocked and b.lock or L.unlockedTip end
    if key=="enabled" then return ns.db.enabled and d.off or d.on end
    if key=="goal" then
        local q=ns.apex and ns.apex.course
        return q and not q.done and b.goalStop or b.goalStart
    end
    if key=="save" then
        if page=="reviewView" then return d.history end
        return p.pending and p.pending:match("^overwrite ") and b.saveConfirm or b.saveNew
    end
    if key=="delete" then return p.pending and p.pending:match("^delete ") and b.deleteConfirm or b.deleteFirst end
    if key:match("^profile%d+$") then return b.profilePick end
    if key=="forward" then return p.stage==4 and b.finish or b.forward end
    local i=key:match("^pick(%d+)$")
    if i and page=="setupView" then return help.wizard[p.stage][tonumber(i)].." "..d.wizard end
    if key=="example" then return d.example,supplied end
    if page=="replay" and supplied then return d.replay,supplied end
    if key:match("^cue%d+$") then return d.cue,supplied end
    if key:match("^event%d+$") then return d.event,supplied end
    local sound=key:match("^listen(%a+)$")
    if sound then
        local ready=ns.db.maestro.audio and ns.db.stage[sound]
        return (ready and d.preview or d.previewOff):format(d[sound])
    end
    if key:match("^scene") and b[key] then return b[key],d.scene end
    local goal=key:match("^obj(%a+)$") or key:match("^goal(%a+)$")
    if goal then return d.selection..help.objectives[goal:lower()] end
    local depth=key:match("^depth(%d+)$") or key:match("^q(%d+)$")
    if depth then return forecastDepth(tonumber(depth)) end
    local mode=key:match("^cockpit(%l+)$")
    if mode then return L[mode.."Tip"] end
    if key=="hold" then return help.commands[action],d.hold end
    if key=="burst" and type(action)=="string" then
        return L.burstTip,d.nextValue:format(ns.db.burst and L.OFF or L.ON)
    end
    if key=="reset" then return d.reset end
    if key=="reset15" then return help.commands["stage reset"] end
    if key=="bookToggle" or key=="recordToggle" then
        return active and d.stopRecording or d.startRecording
    end
    if key=="encoreToggle" then return active and d.stopEncore or b.encoreToggle end
    if type(action)=="string" then
        local text=actionHint(action)
        if text then return text end
    end
    return b[key] or supplied
end

-- Use the stock tooltip and never open a second frame over a control.
-- A hidden or recycled widget may no longer own the shared tooltip.
local owner
local function available(t)
    if not t then return false end
    if t.IsForbidden then
        local v=t:IsForbidden()
        if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) or v~=false then return false end
    end
    return true
end
local function show(b)
    local t=GameTooltip
    if not b.hint or InCombatLockdown() or not available(t) or not t.SetOwner or not t.AddLine or not t.Show then return end
    if b.IsVisible and not b:IsVisible() then return end
    t:SetOwner(b,"ANCHOR_RIGHT")
    owner=b
    if b.hintTitle and b.hintTitle~="" then t:AddLine(b.hintTitle,1,.82,.35,true) end
    t:AddLine(b.hint,1,.97,.9,true)
    if b.hintDetail then t:AddLine(b.hintDetail,.8,.76,1,true) end
    t:Show()
end
function ns.ShowHelp(b)
    -- Some tooltip replacements expose only a subset of GameTooltip.
    pcall(show,b)
end
local function hide(b)
    local t=GameTooltip
    if available(t) and t.IsOwned and t.Hide and t:IsOwned(b) then t:Hide() end
end
function ns.HideHelp(b)
    if b and b==owner then
        owner=nil
        pcall(hide,b)
    end
end
function ns.HideWindowHelp(p)
    if owner and owner.helpWindow==p then ns.HideHelp(owner) end
end
function ns.AttachHelp(b,window)
    b.helpWindow=window
    b:SetScript("OnEnter",ns.ShowHelp)
    b:SetScript("OnLeave",ns.HideHelp)
    b:SetScript("OnHide",ns.HideHelp)
end

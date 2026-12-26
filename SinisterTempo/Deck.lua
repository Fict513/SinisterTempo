-- Cadence uses the existing Studio window, settings and button pool.
local _,ns=...
local ui=ns.ui
local bar,card,line,act,flip=ns.venue.bar,ns.venue.card,ns.venue.line,ns.venue.act,ns.venue.flip
local fmt,min,max=string.format,math.min,math.max
local views={}
local keys={"cadence","clocks","rotations","optimize","pace","watch","audit","cockpit"}
local titles={
    enUS={"Cadence","Timing","Rotations","Equipment","Leveling","Group","Forecasts","HUD"},
    nbNO={"Cadence","Tidsvindu","Rotasjoner","Utstyr","Nivå","Gruppe","Prognoser","Visning"},
    deDE={"Cadence","Timing","Rotationen","Ausrüstung","Leveln","Gruppe","Prognosen","Anzeige"},
    frFR={"Cadence","Rythme","Rotations","Équipement","Niveaux","Groupe","Prévisions","Affichage"}
}
local labels=titles[GetLocale and GetLocale() or "enUS"] or titles.enUS
for _,cmd in ipairs(keys) do views[cmd]=cmd.."View" end
ns.DeckViews=views
local function nav(n)
    return {"deck"..n,labels[n],keys[n]}
end
local function head(p,n,tail)
    ui.rect(p,24,111,657,2,"line")
    ui.rect(p,24,111,83,2,"point")
    ui.text(p,24,117,280,labels[n],"gold",21,35)
    ui.text(p,307,119,374,tail,"muted",13,31,"RIGHT")
end
local function secs(x) return x and fmt("%.2f s",x) or "Unknown" end
local function rate(x) return x and fmt("%.0f XP/h",x) or "Need more XP" end
local function triad(p,y,k,a,l,b,m,c)
    card(p,24,y,213,63,k,a,"point")
    card(p,246,y,213,63,l,b,"blue")
    card(p,468,y,213,63,m,c,"gold")
end
local function home(p)
    local a=ns.CadenceSummary()
    head(p,1,"16.0    /    "..a.storage)
    card(p,24,157,425,78,a.headline,a.why,"point")
    card(p,458,157,223,78,a.confidence,fmt("%d checks   /   %d changes\n%d XP observations",a.checks or 0,a.changes,a.xpSamples),"blue")
    bar(p,244,{{"cadShadow","Shadow",act("cadence shadow"),a.mode=="shadow","Compare without changing the main icon. Enables Playbook."},
        {"cadLive","Live advice",act("cadence on"),a.enabled,"Enables Playbook. Only eligible choices can change after shadow checks."},
        {"cadOff","Off",act("cadence off"),a.mode=="off","Turns off Cadence. Recording is controlled by Playbook."},
        {"cadWhy","Evidence","evidence"}})
    local row={}
    for j,k in ipairs({"Adaptive","Velocity","Assassin","Survivor"}) do
        row[j]={"goal"..k,k,act("cadence "..k:lower()),a.objective==k}
    end
    bar(p,283,row)
    line(p,319,a.metric.."   /   "..a.source,"muted",45)
    bar(p,375,{nav(2),nav(3),nav(4),nav(5)})
    bar(p,418,{nav(6),nav(7),nav(8),{"cadLegacy","Playbook","playbook status"}})
end
local function clocks(p)
    local d=ns.monitor.window or {}
    head(p,2,d.signal or (d.uncertain and "Uncertain phase" or d.at and "Latest target snapshot" or "Awaiting a target"))
    triad(p,157,"Main hand",secs(d.main),"Off hand",secs(d.off),"Energy tick",secs(d.tick))
    triad(p,230,"Network",secs(d.link),"Response budget",secs(d.reaction),"Energy at risk",d.cap and fmt("%.0f",d.cap) or "Unknown")
    line(p,303,d.at and fmt("Within %.2f s     /     Main %d     Off %d     Ticks %d     Energy +%.0f",d.horizon,d.mh,d.oh,d.ticks,d.gain)
        or "Use adaptive advice on a melee target to sample the clocks.","white")
    line(p,341,"Studio only   /stempo clocks model 5 3 2 200   sets miss, dodge and parry % plus response in ms for both builds. Use clocks reset to restore.","muted",69)
    bar(p,428,{nav(1),nav(2),{"clocksMeter","Calibration","meter"},nav(8)})
end
local names={direct="Eviscerate",upkeep="Slice + Evis",bleed="Rupture"}
local function rotations(p)
    local t=ns.maestro.sequence
    head(p,3,t and fmt("Build A   /   %s   /   %d plans",t.goal,#t.rows) or "Use Composer to set up a comparison")
    if t then
        for j=1,4 do
            local n=(t.page-1)*4+j
            local x=t.rows[n]
            if x then
                local r=x.run
                local y=157+(j-1)*45
                ui.rect(p,24,y,657,39,n==1 and "selected" or "dark")
                ui.text(p,36,y,290,(x.first and "Riposte + " or "")..names[x.mode]..(x.label and "  /  "..x.label or ""),n==1 and "gold" or "white",14,39)
                ui.text(p,324,y,342,fmt("%.1f DPS     %.1f s     %.0f%% clear",r.dps,r.seconds,r.clear*100),"white",14,39,"RIGHT")
            end
        end
        line(p,341,fmt("Page %d of %d    /    %d unavailable    /    Hold reserves cooldowns.",t.page,math.ceil(#t.rows/4),t.skipped),"muted")
        line(p,376,"Rupture uses base damage. Riposte requires a ready proc. Studio only.","muted")
    else line(p,186,"No supported plan. Check the combat model in Composer.") end
    local function turn(d) return function()
        if t then t.page=max(1,min(math.ceil(#t.rows/4),t.page+d)) ns.RefreshStudio() end
    end end
    bar(p,428,{nav(1),{"rotPrev","Previous",turn(-1)},{"rotNext","Next",turn(1)},{"rotEdit","Composer","composer"},nav(3)})
end
local function optimize(p)
    local m=ns.maestro
    local o=m.portfolio
    local busy=m.job and m.job.kind=="portfolio"
    head(p,4,o and fmt("%s   /   %s   /   %d trials",o.mode,o.goal,o.tested) or "Gear, coatings and next talent rank")
    bar(p,157,{{"optLevel","Leveling","optimize level"},{"optParty","Dungeon","optimize dungeon"},
        {"optRaid","Boss","optimize boss"},{"optStop","Cancel","optimize stop"}})
    if o then
        local b=o.best
        card(p,24,201,411,80,b.gear,b.talent.."\n"..b.input.poison.."   /   "..b.input.offPoison,"point")
        card(p,444,201,237,80,"Modeled change",fmt("%+.2f DPS\n%.1f s mean",o.delta,b.seconds),"blue")
        line(p,296,fmt("Compared %d finalists on the scenario and %d matched fights. Skipped %d replays.",#o.final,o.matched,o.rejected),"white",42)
        line(p,347,(b.partial and "Partial stats. " or "").."Check talent access, poison availability and item effects yourself. Sending a build edits only Composer.","muted",58)
    else
        line(p,220,m.issue or (busy and "Comparing builds between frames. Combat cancels the search." or "Select a scenario to start an out-of-combat comparison."),"white",46)
        line(p,280,"Hover weapons with Armory enabled and add armor in the worksheet. If no gear sample is available, compare the two Composer builds.","muted",68)
    end
    bar(p,428,{nav(1),{"optItems","Workshop","workshop"},{"optSend","Send to B",function() if ns.SendPortfolio() then ns.OpenStudio("composer") end end},nav(3)})
end
local function pace(p)
    local f=ns.Expedition()
    local r=f.route
    head(p,5,r and r.name or "Start a named Pathfinder route")
    triad(p,157,"Route",rate(f.rate),"Questing",rate(f.quest),"Grinding",rate(f.grind))
    triad(p,230,"Recent cycles",rate(f.recent and f.recent.rate),"Change",f.change and fmt("%+.1f%%",f.change) or "Need 2 windows",
        "Level estimate",f.fast and fmt("%.0f–%.0f min",f.fast/60,f.slow/60) or f.eta and fmt("%.0f min",f.eta/60) or "Need XP and time")
    local b=f.gaps and f.gaps[1]
    line(p,303,b and fmt("Level %d enemies ran %.0f%% slower across %d pulls.",b.level,b.loss*100,b.n)
        or "A slow level band needs five pulls and at least 45 seconds.","white",36)
    line(p,343,(f.questLead and fmt("Quest vs grind   %+.1f%%.  ",f.questLead) or "")..
        (f.restShare and fmt("Observed recovery took %.0f%% of a cycle.  ",100*f.restShare) or "")..
        (f.recent and "Range uses observed rates. Kill cycles can exclude quest rewards." or "Complete clean kills and return to the same type of pull."),"muted",63)
    bar(p,428,{nav(1),{"paceField","Recovery","field"},{"paceLog","Journal","itinerary"},nav(5)})
end
local function watch(p)
    local e=ns.maestro.encounter or {}
    local t=e.window or {}
    head(p,6,"350 profiles    /    last encounter snapshot")
    card(p,24,157,657,69,e.name or e.kind or "Readiness",e.message or "A profile alone never requests an interrupt.","point")
    triad(p,236,"Cast time left",secs(t.left),"Kick margin",secs(t.margin),"Time to spare",secs(t.slack))
    line(p,311,e.backup and "Backup requested on the last cast." or "Kick timing requires a readable, interruptible priority cast.","white",45)
    line(p,359,"Negative time to spare means the response may be late. Check threat and nearby control before using burst damage.","muted",54)
    bar(p,428,{nav(1),{"watchRaid","Raid plan","raidplan"},{"watchList","Commander","commander"},nav(2)})
end
local function audit(p)
    local a=ns.CheckForecasts()
    head(p,7,fmt("%d compared   /   %d skipped   /   100 fight limit",a.count,a.skipped))
    triad(p,157,"Mean absolute error",secs(a.mae),"90th percentile",secs(a.p90),"Signed bias",a.bias and fmt("%+.2f s",a.bias) or "Unknown")
    card(p,24,232,657,73,"Predicted vs actual kill time",a.count>0 and fmt("%d of %d within 0.5 s or 10%%. Positive bias predicts a longer fight.",a.within,a.count) or "Awaiting complete, single-target solo kills with a prediction.","blue")
    local t=ns.maestro.trials
    line(p,320,t and fmt("%d trials per build    /    B vs A   %+.2f DPS",t.a.n,t.delta) or "Compare builds in up to 1,000 simulated trials per build.","white")
    local x=t and t.a
    local note=x and (x.unsplit>0 and fmt("Build A   /   %.2f avoided attacks per trial. The model has no split.",x.unsplit)
        or fmt("Build A per trial   /   %.2f misses    %.2f dodges    %.2f parries",x.misses,x.dodges,x.parries))
    line(p,357,note or "The audit counts at most one observation per fight. Trials are separate.","muted",54)
    bar(p,428,{nav(1),{"auditTrials","Trials","monte"},{"auditScrub","Replay","scrub"},nav(7)})
end
local function cockpit(p)
    local db=ns.db
    local v=db.stage
    local side,n=ns.FitQueue(UIParent:GetWidth(),db.x,db.size,db.scale/100,v,db.maestro.side)
    head(p,8,fmt("%s    /    %d%%    /    %d px",ns.L[db.layoutMode],db.scale,db.size))
    card(p,24,157,420,78,"Contextual HUD   /   "..flip(db.contextHUD),"Fit previews to the screen and flag timing changes. Minimal stays quiet.","point")
    card(p,453,157,228,78,"Space for previews",fmt("%s   /   %d tiles\nUp to 5 icons total",side==1 and "Right" or "Left",n),"blue")
    bar(p,246,{{"cockpitToggle",db.contextHUD and "Disable context" or "Enable context",act("cockpit "..(db.contextHUD and "off" or "on")),db.contextHUD},
        {"cockpitFit","Layout","stage"},{"cockpitMove","Arrange","arrange"}})
    local row={}
    for j,k in ipairs({"minimal","apex","momentum","advanced"}) do
        row[j]={"cockpit"..k,ns.L[k],act("hud "..k),db.layoutMode==k}
    end
    bar(p,292,row)
    line(p,344,"Choose Advanced for a queue or Momentum for Energy timing. A priority cast, defense or uncertain hit can hide the next moves.","muted",62)
    bar(p,428,{nav(1),{"cockpitDesign","Design","design"},{"cockpitScene","Scenes","crescendo"},nav(2)})
end
function ns.DeckCommand(cmd,arg)
    if InCombatLockdown() or not views[cmd] then return end
    local m=ns.maestro
    m.issue=nil
    if cmd=="cadence" and arg~="" then return ns.CadenceCommand(arg)
    elseif cmd=="cockpit" and arg~="" then
        if arg~="on" and arg~="off" then return print("/stempo cockpit on | off") end
        ns.db.contextHUD=arg=="on"
        ns.SettingsChanged("contextHUD")
        return
    elseif cmd=="clocks" and arg~="" then
        if not ns.TrialTiming(arg) then return print("/stempo clocks model <miss %> <dodge %> <parry %> <response ms> or clocks reset") end
        return ns.OpenStudio("monte")
    elseif cmd=="rotations" then ns.Sequence()
    elseif cmd=="optimize" and arg~="" then
        if arg=="stop" then
            if m.job and m.job.kind=="portfolio" then ns.CancelResearch() end
        else
            local ok,why=ns.StartPortfolio(arg)
            if not ok then m.issue=why or "Choose level, dungeon or boss." end
        end
    end
    ns.OpenStudio(cmd)
end
function ns.DeckPages(pages)
    for j,f in ipairs({home,clocks,rotations,optimize,pace,watch,audit,cockpit}) do pages[views[keys[j]]]=f end
end

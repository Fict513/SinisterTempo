-- Crescendo shares the Studio widget pool and remains out of combat.
local _,ns=...
local text,button,rect=ns.ui.text,ns.ui.button,ns.ui.rect
local bar,card,line,act,flip=ns.venue.bar,ns.venue.card,ns.venue.line,ns.venue.act,ns.venue.flip
local fmt,abs,min,max=string.format,math.abs,math.min,math.max
local views={arrange="designView",scene="designView"}
for _,k in ipairs({"crescendo","meter","workshop","field","raidplan","scrub","monte","design"}) do views[k]=k.."View" end
ns.AtriumViews=views
local function head(p,label,tail)
    rect(p,24,112,657,2,"line")
    text(p,24,119,316,label,"gold",20,34)
    text(p,340,121,341,tail,"muted",13,30,"RIGHT")
end
local function go(fn)
    return function()
        if InCombatLockdown() then return end
        fn()
        ns.RefreshStudio()
    end
end
local function page(k,label) return {"go"..k,label,k} end
local function pct(x) return x and fmt("%.0f%%",100*x) or "Unknown" end
local function rate(x) return x and fmt("%.0f XP/h",x) or "Need 3 min + XP" end
function ns.AtriumCommand(cmd,arg)
    if InCombatLockdown() or not views[cmd] then return end
    local m=ns.maestro
    m.issue=nil
    if cmd=="arrange" then return ns.Arrange()
    elseif cmd=="scene" then
        if not ns.ScenePreset(arg) then return print("/stempo scene level | dungeon | raid") end
    elseif cmd=="meter" then ns.PulseMemory()
    elseif cmd=="field" then
        if arg=="hud" then ns.db.fieldHUD=not ns.db.fieldHUD
        elseif arg~="" and not ns.LabelJourney(arg) then return print("Start a named route, then use field quest, grind or mixed.") end
        ns.ShowField()
    elseif cmd=="workshop" then
        local o,why=ns.ArsenalRanking(arg~="" and arg or "level")
        if not o then m.issue=why or "Choose level, dungeon or boss." end
    elseif cmd=="scrub" then
        local f,j=arg:match("^(%d+) +(%d+)$")
        if f then ns.RehearsalFrame(tonumber(f),tonumber(j))
        elseif arg~="" then
            local c,why=ns.ReviewChoice(arg)
            if not c then m.issue=why or "Select a modeled event." end
        end
    elseif cmd=="monte" then
        local n=arg=="" and 64 or tonumber(arg)
        local c,why
        if n and n>128 then c,why=ns.StartTrials(n,15001) else ns.CancelResearch() c,why=ns.Trials(n,15001) end
        if not c then m.issue=why or "Use 8–1000 trials." end
    end
    ns.OpenStudio(cmd)
end
local function choose(key,label,current)
    return {"obj"..key,label,act("crescendo "..key),current==key}
end
local function scene(mode,label,match)
    return {"scene"..mode,label,go(function() ns.ScenePreset(mode) end),ns.db.preset==match and (mode~="level" or ns.db.fight=="level")}
end
local function scenes(p,y)
    bar(p,y,{scene("level","Leveling","normal"),scene("dungeon","Dungeon","pack"),scene("raid","Raid","boss"),page("design","HUD & sound")})
end
local function home(p)
    local a=ns.CrescendoSummary()
    local o=a.objective:lower()
    head(p,"Crescendo   /   15",a.detail)
    card(p,24,158,414,79,a.headline,a.why,"point")
    card(p,447,158,234,79,a.confidence,fmt("%d comparisons\n%d icon changes",a.comparisons,a.changes),"blue")
    bar(p,246,{{"learnShadow","Shadow",act("crescendo shadow"),a.mode=="shadow"},
        {"learnLive","Enable live advice",act("crescendo on"),a.enabled},{"learnOff","Off",act("crescendo off"),a.mode=="off"},
        {"learnInfo","Evidence",act("crescendo status")}})
    bar(p,287,{choose("adaptive","Adaptive",o),choose("velocity","Velocity",o),choose("assassin","Assassin",o),choose("survivor","Survivor",o)})
    line(p,323,({adaptive="Balances health, recovery and pace.",velocity="Uses measured pull and recovery cycles.",
        assassin="Favors sustained personal damage.",survivor="Favors lower health loss and recovery time."})[o].."   /   Manual play only.","muted")
    bar(p,364,{page("meter","Accuracy"),page("workshop","Gear"),page("field","Routes"),page("raidplan","Group"),page("scrub","Replay"),page("monte","Trials")})
    scenes(p,428)
end
local gates={"Fight","Cast","Forecast","Price","Kick","Tick","Pair","Gear","Boss","XP","Tooltip","CPU"}
local function meter(p)
    local d,t,g,n=ns.MeterStatus()
    local m=ns.maestro
    head(p,"Calibration II",fmt("%d / 12 signals observed this session",n))
    card(p,24,157,215,64,"Forecast match",t.forecast,"blue")
    card(p,247,157,210,64,"Kill time error",t.error,"point")
    card(p,465,157,216,64,"Rapid changes",t.flips,"gold")
    line(p,228,fmt("%d checked    %d vetoes    %d priced    %d late Kicks    %d unanswered windows",d.checked,d.veto,d.price,d.late,d.unanswered),"white")
    line(p,258,fmt("Full Energy holds   %d      CP waste flags   %d      Late responses   %d      >0.5 ms   %d",m.holds,m.waste,m.late,d.overruns))
    line(p,288,fmt("CPU   %s median   /   %s p95       Memory   %s",t.median,t.p95,t.memory),"gold")
    for j,label in ipairs(gates) do
        local x,y=24+((j-1)%6)*111,j<=6 and 330 or 366
        rect(p,x,y,102,30,"dark")
        rect(p,x,y,3,30,g[j] and "energy" or "line")
        text(p,x+9,y,91,(g[j] and "+  " or "–  ")..label,g[j] and "green" or "muted",13,30)
    end
    bar(p,428,{page("meter","Refresh"),page("calibration","Clocks"),page("validation","Checks"),page("crescendo","Home")})
end
local function ranking(x,base)
    if not x then return "No supported rank" end
    return fmt("%s\n%+.1f DPS",x.name,x.run.dps-base.dps)
end
local function send(k) return function() if ns.SendRanking(k) then ns.OpenStudio("composer") end end end
local function workshop(p)
    local o=ns.maestro.ranking
    head(p,"Arsenal III",o and o.source or "Outfit comparison")
    bar(p,157,{{"rankLevel","Leveling","workshop level",o and o.mode=="level"},{"rankDungeon","Dungeon","workshop dungeon",o and o.mode=="dungeon"},
        {"rankBoss","Boss","workshop boss",o and o.mode=="boss"},page("loadout","Worksheet")})
    if not o then line(p,205,ns.maestro.issue or "Choose a scenario.","point") return end
    local b,i=o.best.run,o.best.input
    card(p,24,199,214,79,fmt("Best of %d loadouts",#o.gear),ranking(o.best,o.base),"point")
    card(p,246,199,214,79,"Coating vs best",ranking(o.coats[1],b),"blue")
    card(p,468,199,213,79,"Rank vs best",ranking(o.talents[1],b))
    line(p,285,fmt("%.0f damage    /    %.1f DPS    /    %s    /    Death risk   %s",b.damage,b.dps,b.clear>.999 and fmt("%.1fs to clear",b.seconds) or "Incomplete",b.riskKnown and pct(b.risk) or "Unknown"),"white")
    line(p,314,fmt("Main   %.1f @ %.2fs      Off   %.1f @ %.2fs      %d rejected      %s",i.main,i.speed,i.off or 0,i.offSpeed or 0,o.skipped,o.best.partial and "Partial stats" or "Modeled stats"))
    line(p,349,"Hover weapons with Armory on. Add armor in Worksheet. Estimates exclude item effects and talent prerequisites. Send one comparison to Composer below.","muted",58)
    bar(p,428,{{"sendGear","Gear",send("gear")},{"sendCoat","Coating",send("coats")},{"sendTalent","Talent",send("talents")},page("armory","Armory")})
end
local function field(p)
    local f=ns.FieldReview()
    local a=f.route
    head(p,"Pathfinder III",a and a.name or "Start a route in Pathfinder")
    card(p,24,157,390,63,"Current pace",ns.FieldText(f),"point")
    card(p,422,157,259,63,"Best rate at this level",f.best and f.best.name.."   "..rate(f.best.rate) or "Collect route time","blue")
    card(p,24,229,215,61,"Quest",rate(f.quest),"green")
    card(p,247,229,215,61,"Grind",rate(f.grind),"gold")
    card(p,470,229,211,61,"Suggested enemies",a and a.low and fmt("Level %d–%d",a.low,a.high) or "Need more kills","point")
    line(p,296,f.share and fmt("Largest time loss   /   %s  %.0f%%     ·     %d deaths   /   %d kills",f.loss,f.share,a.deaths,a.kills) or "Label the entire route at this level. XP includes turn-ins.","white")
    line(p,328,f.rest and fmt("One pull   %.0f XP in %.1fs     /     %.0f XP/h now vs %.0f with rest",f.pullXP,f.pullTime,f.immediate,f.afterRest) or "Rest comparison needs healthy pulls, measured rests and no deaths.")
    bar(p,366,{{"fQuest","Quest route","field quest",a and a.kind=="quest"},{"fGrind","Grind route","field grind",a and a.kind=="grind"},
        {"fMixed","Mixed","field mixed",a and a.kind=="mixed"}})
    bar(p,428,{{"fHUD","XP strip   /   "..flip(ns.db.fieldHUD),"field hud",ns.db.fieldHUD},page("pathfinder","Pathfinder"),page("itinerary","History"),page("crescendo","Home")})
end
local function raidplan(p)
    local a=ns.maestro.encounter
    head(p,"Commander III","350 encounters   /   manual coordination")
    card(p,24,158,657,74,a and a.kind.."   /   "..(a.name or "Recent encounter") or "Last observed warning",a and a.message or "Waiting for a relevant cast, threat or control signal.","point")
    card(p,24,241,214,65,"Backup interrupt",a and (a.backup and "Requested locally" or "No request") or "—","blue")
    card(p,246,241,214,65,"Cooldowns",a and (a.hold and "Hold burst" or "Normal") or "—")
    card(p,468,241,213,65,"Crowd control",a and (a.protect and "Avoid cleave" or "No alert") or "—","green")
    line(p,316,a and fmt("Priority   %d / 4     ·     Estimated survival   %s     ·     Last alert, not current state",a.rank,a.life and fmt("%.1fs",a.life) or "unknown") or "Urgent casts take priority over routine group prompts.","white")
    line(p,354,"A backup prompt is a reminder to call for help. No chat, interrupt assignment or party cooldown is inferred. Use /stempo encounters 1 to browse IDs.","muted",54)
    bar(p,428,{page("commander","Mechanics"),page("meter","Interrupts"),page("sounds","Sounds"),page("crescendo","Home")})
end
local function jump(f,i)
    return go(function() ns.maestro.issue=nil ns.RehearsalFrame(f,i) end)
end
local function scrub(p)
    local m=ns.maestro
    local f,r,s=ns.RehearsalFrame()
    if not f then
        head(p,"Combat Studio III","0 / 100 session fights")
        line(p,166,"Complete a fight with a recorded decision to unlock the timeline.")
        bar(p,428,{page("composer","Composer"),page("monte","Practice trials"),page("crescendo","Home")})
        return
    end
    local j,k=m.fight,m.index
    local t=ns.FightTimeline(f,k)
    head(p,"Combat Studio III",fmt("Fight %d / %d    ·    %.1fs    ·    Cue %d / %d",j,#ns.virtuoso.fights,f.dt,k,#f.rows))
    bar(p,155,{{"older15","Older",jump(j+1,1)},{"newer15","Newer",jump(j-1,1)},{"back15","Previous",jump(j,k-1)},
        {"next15","Next",jump(j,k+1)},{"edit15",f.editor and f.editor.at==r and "Resume" or "Edit copy",function() if ns.EditFight() then ns.OpenStudio("composer") end end,s~=nil}})
    local labels={"HP lost","Energy","CP"}
    local colors={"point","green","blue"}
    for n=1,3 do text(p,24,193+(n-1)*26,70,labels[n],colors[n],13,26) end
    for i=t.first,t.last do
        local a=t.rows[i]
        local x=94+(i-t.first)*37
        local vals={a.damage and a.damage/t.high,a.energy and a.energy/((f.rows[i].model or {}).maximum or 100),a.cp and a.cp/5}
        rect(p,x,193,32,78,i==k and "selected" or "dark")
        for n=1,3 do
            local v=vals[n]
            if v then
                local h=min(22,1+math.floor(21*v))
                rect(p,x+6,191+26*n-h,20,h,colors[n])
            end
        end
        button(p,"cue15"..i,x,274,32,tostring(i),jump(j,i),i==k,nil,fmt("%.1fs",a.at),22)
    end
    line(p,297,fmt("%.1fs    %s    /    Cast   %s    /    %d Energy    %d CP    /    Target loss   %s",r.at,r.key or "—",r.actual or "—",r.energy or 0,r.cp or 0,t.rows[k].damage or "—"),"white")
    bar(p,330,{{"tryStrike","Strike","scrub strike"},{"tryBack","Backstab","scrub backstab"},{"tryEvis","Eviscerate","scrub evis"},{"trySlice","Slice","scrub slice"}})
    local a=m.swap
    line(p,366,m.issue or a and a.row==r and fmt("%s vs %s   /   %+.1f DPS    %+.0f damage   /   %s",a.move,a.baseline,a.dps,a.damage,a.seconds and fmt("%+.2fs to clear",a.seconds) or "No paired clear") or t.tip,"gold",46)
    bar(p,428,{page("whatif","Compare"),page("batch","Matched fights"),page("monte","Build trials"),page("crescendo","Home")})
end
local function stat(p,x,a,label,tint)
    card(p,x,158,324,81,label,fmt("%.1f DPS   ·   %.0f damage\nP10 / 50 / 90     %.1f / %.1f / %.1f",a.dps,a.damage,a.low,a.median,a.high),tint)
    card(p,x,248,324,80,fmt("%.1fs mean   ·   %.0f poison",a.seconds,a.poison),fmt("Cleared   %s     Death   %s\n%.1f avoids per trial",pct(a.clear),a.riskKnown and pct(a.risk) or "unknown",a.avoids),tint)
end
local function trials(p)
    local t=ns.maestro.trials
    local mix=ns.maestro.mix
    local custom=mix and mix.timing
    head(p,custom and "Trials   /   custom timing" or "Monte Carlo",t and fmt("%d trials per build   /   seed %d",t.a.n,t.a.seed) or "Run builds from Composer")
    if t then
        stat(p,24,t.a,"A   /   "..t.source,"blue")
        stat(p,357,t.b,"B   /   "..fmt("%+.1f mean DPS",t.delta),"point")
        line(p,341,"DPS percentiles describe simulated variation. Rolls cover avoidance, critical strikes, bonus points and coatings. The model cannot predict a real pull.","muted",57)
    elseif ns.maestro.job and ns.maestro.job.kind=="trials" then line(p,172,"Simulating both builds. Combat cancels the comparison.","gold")
    elseif custom then line(p,172,fmt("Custom model   /   %.0f%% avoidance   /   %.0f ms response   /   choose a trial count.",custom.avoid*100,custom.reaction*1000),"gold")
    else line(p,172,ns.maestro.issue or "Select a trial count to update the results.","gold") end
    bar(p,428,{{"trial32","32 trials","monte 32"},{"trial128","128 trials","monte 128"},{"trial1000","1,000 trials","monte 1000"},page("composer","Composer"),page("batch","Match")})
end
local function design(p)
    local d,v=ns.db,ns.db.stage
    head(p,"Evolution III","Current icon + up to four supported cues")
    local limit=d.maestro.limit
    local queue={}
    for i=0,4 do
        local k=i
        queue[i+1]={"depth"..i,(i+1).." total",go(function() d.maestro.limit=k ns.SettingsChanged() end),limit==i}
    end
    bar(p,157,queue)
    local function stage(k) return go(function() ns.StageEdit(k) end) end
    bar(p,200,{{"designMain","Main icon",function() ns.CloseStudio() ns.Command("unlock") end},{"drag15","Arrange","arrange"},
        {"v15","Vertical",stage(v.vertical and "horizontal" or "vertical"),v.vertical},{"compact15","Compact",stage(v.compact and "normal" or "compact"),v.compact},
        {"reset15","Reset offsets",stage("reset")}})
    bar(p,243,{{"big15","Large keys",go(function() if not v.large then ns.Command("keyhints on") end ns.StageEdit("large") end),v.large},
        {"swings15","Swing bars",stage("swings"),v.swings},{"motion15","Motion",act("motion "..(d.motion and "off" or "on")),d.motion},
        {"soft15","Tap only",stage("soft"),v.soft},page("sounds","Sounds")})
    bar(p,286,{{"dawn15","Dawn",stage("dawn"),d.vTheme=="dawn"},{"jade15","Jade",stage("jade"),d.vTheme=="jade"},
        {"contrast15","Accessible",stage("accessible"),d.vTheme=="accessible"},page("stage","All offsets"),page("editor","HUD mode")})
    line(p,330,"Choose Advanced or Momentum for the longer queue. Drag the handles between pulls and press Done. Each group keeps its own offset.","white",52)
    line(p,384,"Sharing includes layout and profile only. Check the preview before applying.")
    bar(p,428,{{"share15","Share HUD",function() ns.OpenStudio("export") ns.studio.box:SetText(ns.StageExport() or "") if ns.studio.box.SetFocus and ns.studio.box.HighlightText then ns.studio.box:SetFocus() ns.studio.box:HighlightText() end end},
        page("import","Import"),page("wizard","Setup"),page("crescendo","Home")})
end
function ns.AtriumPages(pages)
    pages.crescendoView,pages.meterView,pages.workshopView,pages.fieldView=home,meter,workshop,field
    pages.raidplanView,pages.scrubView,pages.monteView,pages.designView=raidplan,scrub,trials,design
end

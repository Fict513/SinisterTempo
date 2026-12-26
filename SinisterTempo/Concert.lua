-- Encore pages. Nothing here starts a simulator or opens a window in combat.
local _,ns=...
local ui=ns.ui
local text,button,rect=ui.text,ui.button,ui.rect
local fmt,min,max=string.format,math.min,math.max
local views={}
for _,k in ipairs({"encore","evidence","calibration","itinerary","loadout","batch","whatif","stage","commander","sounds"}) do
    views[k]=k.."View"
end
ns.EncoreViews=views
local heads={
    enUS={"Evidence","Calibration","Route journal","Loadout","Batch replay","What if","HUD layout","Commander","Sound cues"},
    nbNO={"Grunnlag","Kalibrering","Rutelogg","Utstyr","Flere kamper","Hva om","Plassering","Gruppe","Lyder"},
    deDE={"Daten","Kalibrierung","Routen","Ausrüstung","Kampfreihe","Was wäre wenn","Anzeige","Gruppe","Töne"},
    frFR={"Données","Calibrage","Itinéraires","Équipement","Combats","Et si","Affichage","Groupe","Sons"}
}
local labels=heads[GetLocale and GetLocale() or "enUS"] or heads.enUS
local function header(p,n,tail)
    rect(p,24,112,657,2,"line")
    text(p,24,119,320,labels[n] or "Encore","gold",20,34)
    text(p,340,121,341,tail or "","muted",13,30,"RIGHT")
end
local function bar(p,y,list)
    local w=math.floor(665/#list)
    for j,t in ipairs(list) do button(p,t[1],24+(j-1)*w,y,w-8,t[2],t[3],t[4],nil,t[5]) end
end
local function card(p,x,y,w,h,name,value,tint)
    rect(p,x,y,w,h,"dark")
    rect(p,x,y,3,h,tint or "gold")
    text(p,x+13,y+4,w-23,name,tint or "gold",13,22)
    text(p,x+13,y+26,w-23,value or "Unavailable","white",15,h-30)
end
local function line(p,y,s,c,h)
    text(p,24,y,657,s,c or "muted",14,h or 32)
end
local function act(cmd) return function() ns.Command(cmd) ns.RefreshStudio() end end
local function route(arg)
    return function() ns.Command("pathfinder "..arg) ns.OpenStudio("itinerary") end
end
local function flip(x) return x and "On" or "Off" end
local function pick(k,v) return function() ns.maestro[k]=v ns.RefreshStudio() end end
local function title(k) return k and ns.MoveTitle(k) or "None" end
function ns.CommanderCue(s,now)
    local t
    local adds=s.extraRisk or s.cleaveWindow
    local hot=s.groupCast and s.castEnd and s.castEnd>now and s.interruptible
    if s.defense and s.askKick then t="Defend · call for backup Kick"
    elseif s.defense and adds and s.playerLife and s.playerLife<3 then t="Defend now · check escape"
    elseif not s.defense then
        if hot and s.askKick then t=s.healing and "Heal · call for backup Kick" or "Control · call for backup Kick"
        elseif hot and s.usable and s.usable.kick and s.ready and s.ready.kick and (adds or s.threatWarning) then
            t=s.healing and "Stop heal · check aggro" or "Stop control · check aggro"
        elseif not s.askKick and not s.interruptible then
            if s.mechanic and s.threatWarning then t="Threat · "..s.mechanic
            elseif adds and s.threatWarning then t="Adds · check aggro and defense"
            elseif adds and s.riskTime and s.riskTime<=3 then t=s.potion and "Adds · potion ready · escape" or "Adds · check escape now" end
        end
    end
    s.combination=t
    if t or s.mechanic then ns.maestro.combination=t or s.mechanic end
end
local options={strike=true,evis=true,backstab=true,slice=true}
function ns.ConcertCommand(cmd,arg)
    if InCombatLockdown() then return end
    local m=ns.maestro
    if cmd=="stage" and arg~="" then
        if not ns.StageEdit(arg) then return print("/stempo stage queue|note|badge|bar X Y   (-500 to 500)") end
    elseif cmd=="loadout" and arg~="" then
        if not ns.OutfitEdit(arg) then return print("Hover first. /stempo loadout add SLOT, remove SLOT, clear or stats AGI STR AP HIT% CRIT%") end
    elseif cmd=="calibration" then
        if arg=="text" then return ns.ApexCommand(cmd,"") end
        ns.PulseMemory()
    elseif cmd=="whatif" and (arg:match("^%d") or arg=="next" or arg=="back") then return ns.ApexCommand(cmd,arg)
    elseif cmd=="batch" or cmd=="whatif" then
        if arg~="" and not options[arg] then return print("Try strike, backstab, evis or slice.") end
        if cmd=="batch" then m.batch=ns.BatchCompare(arg~="" and arg or nil) m.batchPage=1
        else m.alt=arg~="" and arg or "strike" end
    elseif arg~="" then return print("/stempo "..cmd) end
    ns.OpenStudio(cmd)
end
ns.venue={bar=bar,card=card,line=line,act=act,flip=flip}
function ns.ConcertPages(pages)
    function pages.encoreView(p)
        local t=ns.EncoreSummary()
        header(p,0,"Playbook recording   /   "..flip(t.learning))
        card(p,24,157,657,75,t.headline,t.detail,t.enabled and "green" or "gold")
        line(p,238,t.why,"white",42)
        line(p,281,"Recorded choices stay local. Enabling Encore also turns on Playbook.","muted",35)
        bar(p,322,{{"evidence",labels[1],"evidence"},{"calibration",labels[2],"calibration"},{"itinerary",labels[3],"itinerary"},{"commander",labels[8],"commander"}})
        bar(p,367,{{"loadout",labels[4],"loadout"},{"rehearse","Timeline","rehearsal"},{"batch",labels[5],"batch"},{"stage",labels[7],"stage"}})
        bar(p,428,{{"encoreToggle",t.enabled and "Turn off" or "Enable Encore",act(t.enabled and "encore off" or "encore on"),t.enabled},
            {"recordToggle",t.learning and "Stop recording" or "Record only",act(t.learning and "playbook off" or "playbook on"),t.learning},
            {"bookHome","Playbook","playbook"},{"encSound",labels[9],"sounds"}})
    end
    function pages.evidenceView(p)
        local t=ns.EncoreSummary()
        header(p,1,t.goal)
        card(p,24,157,657,80,t.storage,t.deficit,"blue")
        line(p,242,t.experiment,"white",43)
        line(p,287,t.skips,"muted",45)
        line(p,333,fmt("%d changed cues   /   %s",t.changes,t.last),"gold",42)
        line(p,380,"Strong evidence needs 12 recent matches on each side. The two builders must project within 2.5%.","muted",40)
        bar(p,428,{{"eMore","List in chat",act("encore list")},{"eBook","Playbook","playbook"},{"eBias","Validation","validation"},{"eHome","Encore","encore"}})
    end
    function pages.calibrationView(p)
        local s=ns.PulseStatus()
        header(p,2,"Session   /   "..s.samples.." responses")
        card(p,24,157,324,61,"Next cue matched forecast",s.forecast,"point")
        card(p,357,157,324,61,"Manual cast followed cue",s.followed,"blue")
        card(p,24,226,324,61,"Mean absolute kill time error",s.error)
        card(p,357,226,324,61,"Rapid builder changes",s.flips)
        line(p,293,"Decision CPU   /   Median "..s.median.."     p95 "..s.p95.."     Peak "..s.peak,"white")
        line(p,324,"World "..s.linked.."    ·    Energy error "..s.tick.."    ·    Swing error "..s.swing)
        line(p,355,"Addon memory   /   "..s.memory.."    ·    Change since first reading")
        line(p,386,"Agreement measures consistency. Check fight outcomes separately.","gold")
        bar(p,428,{{"sample","Refresh","calibration"},{"calV","Validation","validation"},{"calE","Evidence","evidence"},{"calHome","Encore","encore"}})
    end
    function pages.itineraryView(p)
        local rows=ns.JourneyRows()
        local m=ns.maestro
        local pages=max(1,math.ceil(#rows/4))
        local n=min(m.jpage or 1,pages)
        header(p,3,fmt("Active   /   %s       %d of %d",m.db.route or "Off",n,pages))
        if #rows==0 then
            card(p,24,162,657,94,"Start a route","Choose A or B, or name one with /stempo pathfinder north. Session totals include observed combat and downtime.","blue")
        end
        for j=1,4 do
            local a=rows[(n-1)*4+j]
            if a then
                local y=155+(j-1)*53
                rect(p,24,y,657,50,a.active and "selected" or "dark")
                text(p,34,y+1,636,fmt("%s   /   Lv %d     %s     ·     %d visits     ·     %s",a.name,a.level,a.ready and fmt("%.0f XP/h",a.rate) or "Sampling",a.visits,
                    a.low and fmt("Try enemies %d–%d",a.low,a.high) or "No band yet"),a.active and "gold" or "white",14,24)
                text(p,34,y+23,638,fmt("Fight %.0fs     Move %.0fs     Rest %.0fs     Dead %.0fs (%d)     Other %.0fs",a.combat,a.travel,a.rest,a.dead,a.deaths,a.other),"muted",13,24)
            end
        end
        line(p,370,"Compare within level. Rate needs 3 minutes. Each enemy level needs 5 clean results spanning 45s. Stop timing when you leave the route.",nil,46)
        bar(p,428,{{"jA","Route A",route("a")},{"jB","Route B",route("b")},{"jStop","Stop",route("off")},{"jNext","Next",pick("jpage",n%pages+1)},{"jGuide","Zygor HUD","editor"}})
    end
    function pages.loadoutView(p)
        local m=ns.maestro
        local r,why=ns.OutfitResult()
        header(p,4,"Tooltip comparisons   /   "..flip(m.db.hover))
        if r then
            local d=r.stats
            local a,b=r.base,r.candidate
            local names={}
            for _,piece in ipairs(r.slots) do names[#names+1]=piece.slot end
            card(p,24,157,324,71,"Equipped   /   modeled",fmt("%.1f DPS     %.2fs",a.dps,a.seconds),"blue")
            card(p,357,157,324,71,d.partial and "Candidate   /   partial" or "Candidate   /   modeled",fmt("%.1f DPS     %.2fs    (%+.1f)",b.dps,b.seconds,r.delta))
            line(p,234,fmt("Agi %+.0f     Str %+.0f     AP %+.0f     Hit %+.2f%%     Crit %+.2f%%",d.agi,d.str,d.ap,d.hitPct,d.critPct+d.agiCrit),"white")
            line(p,266,"Selected slots   /   "..(#names>0 and table.concat(names,", ") or "None")..(m.bonus and "  +  manual stats" or ""),"gold")
            line(p,299,fmt("Hit / crit rating deltas   %+.0f / %+.0f. Unreadable conversions, procs and set effects are excluded. Check wear requirements.",d.hit,d.crit),nil,45)
        else
            card(p,24,157,657,89,"Start with a live fight",why,"blue")
            line(p,260,"Turn on Armory tooltips, then hover items out of combat. Pick both weapons here or use a slot number for armor.",nil,55)
        end
        local function add(slot)
            return {"add"..slot,m.candidates[slot] and "Add #"..m.candidates[slot].id or (slot==16 and "Main hand" or "Off hand"),"loadout add "..slot,m.outfit[slot]~=nil}
        end
        line(p,349,"/stempo loadout add SLOT   or   /stempo loadout stats AGI STR AP HIT% CRIT%",nil,48)
        bar(p,428,{{"armoryTips","Armory","armory"},add(16),add(17),{"loadClear","Clear","loadout clear"},{"loadMix","Edit builds",function()
            if r then local mix=ns.NewMix(r.a,"Loadout") mix.b=ns.NormalizeMix(r.b) ns.OpenStudio("composer") end
        end}})
    end
    function pages.whatifView(p)
        local m=ns.maestro
        local f,r=ns.RehearsalFrame()
        local key=m.alt or "strike"
        header(p,6,f and fmt("Fight %d   /   %.1fs     ·     %d CP",m.fight,r.at,r.cp or 0) or "Session only")
        local a,why=ns.EventAlternative(key)
        if a then
            local b=a.whatIf
            local base=a.observed or a.base
            card(p,24,157,324,76,a.observed and "Cast   /   "..title(r.actual) or "Free simulation",fmt("%.1f DPS   /   %.2fs",base.dps,base.seconds),"blue")
            card(p,357,157,324,76,"Force   /   "..title(key),fmt("%.1f DPS   /   %.2fs",b.dps,b.seconds))
            line(p,243,fmt("Modeled change   /   %+.2f DPS     %+.2fs      %s",b.dps-base.dps,b.seconds-base.seconds,
                b.riskKnown and base.riskKnown and fmt("%+.1f points of risk",(b.risk-base.risk)*100) or "Risk unavailable"),"white")
        else card(p,24,157,657,89,"Cannot simulate this choice",why or "Choose a sampled event in the timeline.","blue") end
        line(p,285,"Each trial starts with this event’s Energy and points. Results are simulated. An impossible first move is excluded.",nil,63)
        bar(p,362,{{"forceStrike","Strike","whatif strike",key=="strike"},{"forceBack","Backstab","whatif backstab",key=="backstab"},
            {"forceEvis","Eviscerate","whatif evis",key=="evis"},{"forceSlice","Slice","whatif slice",key=="slice"}})
        bar(p,428,{{"toReplay","Timeline","rehearsal"},{"toForce","Try across fights","batch "..key},{"toMix","Composer","composer"}})
    end
    function pages.batchView(p)
        local m=ns.maestro
        local t=m.batch or ns.BatchCompare()
        local page=m.batchPage or 1
        header(p,5,fmt("%d paired fights   /   %s",t.n,t.move and "B opens with "..title(t.move) or "A vs B"))
        if t.n>0 then
            card(p,24,157,324,71,"Mean DPS change   /   B minus A",fmt("%+.2f DPS     ·     %d pairs",t.delta,t.n),"blue")
            card(p,357,157,324,71,"Time change   /   both cleared",t.secondsN>0 and fmt("%+.2fs     ·     %d pairs",t.duration,t.secondsN) or "No paired clears")
            line(p,233,fmt("Clear rate    %.0f%% vs %.0f%%     /    %s",t.clearA*100/t.n,t.clearB*100/t.n,
                t.riskN>0 and fmt("Risk   %+.1f points   (%d pairs)",100*t.risk,t.riskN) or "Risk unavailable"),"white")
            local row=t.rows[page] or t.rows[1]
            line(p,267,fmt("Fight %d   /   %.1fs recorded   ·   %.1f vs %.1f DPS   ·   %s vs %s",row.fight,row.observed,row.a,row.b,title(row.firstA),title(row.firstB)),"gold")
        else card(p,24,157,657,90,"No matched sample","Open a recorded event in Composer, edit build B, then select Batch to compare against the same equipped weapons.","blue") end
        line(p,306,fmt("Skipped   /   %d missing models     %d build mismatches     %d invalid trials",t.missing,t.unmatched,t.rejected))
        line(p,345,"One sample per fight. Only build changes carry over. Target HP, Energy, points and encounter size come from the recording.",nil,61)
        bar(p,428,{{"bRun","Rerun","batch"..(t.move and " "..t.move or "")},{"bNext","Next pair",pick("batchPage",page%max(t.n,1)+1)},{"bEdit","Composer","composer"},{"bWhat","What if","whatif"},{"bRe","Timeline","rehearsal"}})
    end
    function pages.stageView(p)
        local m,v=ns.maestro,ns.db.stage
        local k=m.element or "queue"
        local x,y=v[k.."X"],v[k.."Y"]
        header(p,7,fmt("%s   /   X %d    Y %d    ·    %s",k,x,y,ns.db.vTheme))
        bar(p,161,{{"qElm","Queue",pick("element","queue"),k=="queue"},{"nElm","Training",pick("element","note"),k=="note"},
            {"bElm","Badge",pick("element","badge"),k=="badge"},{"tElm","Energy bar",pick("element","bar"),k=="bar"}})
        local function nudge(name,dx,dy)
            return {"nudge"..name,name,fmt("stage %s %d %d",k,x+dx,y+dy)}
        end
        bar(p,204,{nudge("Left",-8,0),nudge("Right",8,0),nudge("Up",0,8),nudge("Down",0,-8),{"origin","Center","stage "..k.." 0 0"}})
        bar(p,250,{{"vertical",v.vertical and "Vertical" or "Horizontal",v.vertical and "stage horizontal" or "stage vertical",v.vertical},
            {"compactQ",v.compact and "Compact" or "Regular",v.compact and "stage normal" or "stage compact",v.compact},
            {"jade","Jade","stage jade",ns.db.vTheme=="jade"},{"orchid","Orchid","stage orchid",ns.db.vTheme=="orchid"}})
        line(p,297,"Select an element, then move it in 8 px steps. For exact placement use /stempo stage "..k.." X Y. Each offset accepts -500 to 500.",nil,53)
        line(p,356,"Use Momentum for the queue, badge and tick bar, or Training for notes. Motion follows your reduced motion preference.","gold",54)
        bar(p,428,{{"sEdit","HUD editor","editor"},{"sTheme","Themes","theme"},{"sShare","Share","export"},{"sAudio",labels[9],"sounds"},{"sDefault","Reset HUD","stage reset"}})
    end
    function pages.soundsView(p)
        local v,d=ns.db.stage,ns.maestro.db
        header(p,9,"SFX   /   "..flip(d.audio))
        for j,k in ipairs({"interrupt","risk","finish"}) do
            local y=159+75*(j-1)
            card(p,24,y,411,67,({"Interrupt","Defensive","Finisher"})[j],({"Snap   /   time to Kick","Impact   /   defend or escape","Tap   /   closing Eviscerate"})[j],"blue")
            button(p,"sound"..k,447,y+15,106,flip(v[k]),function() ns.StageEdit(k) ns.RefreshStudio() end,v[k])
            button(p,"listen"..k,564,y+15,117,"Preview",function()
                ns.maestro.sound=nil
                ns.MaestroSound(k,GetTime())
            end)
        end
        line(p,383,"Preview requires SFX and the category on. Cues share a 1.25s cooldown.",nil,36)
        bar(p,428,{{"sMaster",d.audio and "Disable SFX" or "Enable SFX",function() d.audio=not d.audio ns.maestro.sound=nil ns.RefreshStudio() end,d.audio},
            {"sLayout",labels[7],"stage"},{"sHome","Encore","encore"}})
    end
    function pages.commanderView(p)
        local n=0
        for _ in pairs(ns.roster) do n=n+1 end
        header(p,8,n.." encounter IDs")
        card(p,24,157,657,75,"Most recent combined or mechanic warning",ns.maestro.combination or "No matching encounter this session.","blue")
        line(p,247,"If a heal or control cast will finish before Kick is available, ask the group for backup. No message is sent automatically.","white",51)
        line(p,302,"With multiple attackers, check incoming damage, threat and nearby control before committing to cleave. The icon keeps interrupt and survival priorities.",nil,57)
        line(p,367,"Creature hints are reminders. Spell warnings need a readable cast or aura with time left.","gold",44)
        bar(p,428,{{"cRoster","Encounters","encounters"},{"cReplay","Timeline","rehearsal"},{"cSound",labels[9],"sounds"},{"cHome","Encore","encore"}})
    end
end

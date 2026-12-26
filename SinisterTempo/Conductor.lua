-- Maestro studio. Strings in the command table are local addon settings only.
local _,ns=...
local ui=ns.ui
local text,button,rect=ui.text,ui.button,ui.rect
local fmt,min,max=string.format,math.min,math.max
local names={
    enUS={"Playbook","Validation","Pathfinder","Armory","Replay","Composer","HUD editor","First steps","Drag HUD","Lock HUD","Done","Begin with Leveling. Try a practice pull, then drag the HUD into place."},
    deDE={"Spielplan","Prüfung","Routen","Waffen","Rückblick","Planer","Anzeige","Einstieg","Verschieben","Sperren","Fertig","Wähle Leveln, übe einen Kampf und verschiebe die Anzeige."},
    frFR={"Stratégie","Contrôles","Itinéraires","Armes","Revoir","Simuler","Affichage","Débuter","Déplacer","Verrouiller","Terminé","Choisissez la progression, entraînez-vous et déplacez votre affichage."},
    nbNO={"Spillebok","Kontroll","Ruter","Våpen","Se igjen","Simulator","Visning","Kom i gang","Flytt","Lås","Ferdig","Velg nivåtrening, øv på en kamp og flytt visningen dit du vil."},
}
local tr=names[GetLocale and GetLocale() or "enUS"] or names.enUS
local keys={"playbook","validation","pathfinder","armory","rehearsal","composer","editor","onboarding"}
local views={maestro="maestroView",queue="editorView",audio="editorView",companion="editorView"}
for _,k in ipairs(keys) do views[k]=k.."View" end
ns.MaestroViews=views
local function toggle(x) return x and "On" or "Off" end
local function action(cmd) return function() ns.Command(cmd) ns.RefreshStudio() end end
local function change(k) return function() ns.ChangeMix(k) ns.RefreshStudio() end end
local function pick(k,x) return function() ns.maestro[k]=x ns.RefreshStudio() end end
local function pageHeader(p,n,tail)
    rect(p,24,112,657,2,"line")
    text(p,24,120,234,tr[n],"gold",20,34)
    text(p,260,122,420,tail or "","muted",13,30,"RIGHT")
end
local function footer(p,entries)
    local w=math.floor(665/#entries)
    for j,t in ipairs(entries) do button(p,t[1],24+(j-1)*w,428,w-8,t[2],t[3],t[4]) end
end
local function card(p,x,y,w,h,title,body,color)
    rect(p,x,y,w,h,"dark")
    rect(p,x,y,3,h,color or "gold")
    text(p,x+13,y+4,w-24,title,color or "gold",13,22)
    text(p,x+13,y+25,w-24,body,"white",15,h-29)
end
local function title(k) return k and ns.MoveTitle(k) or "—" end
function ns.MaestroCommand(cmd,arg)
    if InCombatLockdown() or not views[cmd] then return end
    local m,db=ns.maestro,ns.maestro.db
    if cmd=="queue" then
        if arg=="left" or arg=="right" or arg=="auto" then db.side=arg
        elseif arg=="0" or arg=="1" or arg=="2" or arg=="3" or arg=="4" then db.limit=tonumber(arg)
        else return print("/stempo queue 0|1|2|3|4|left|right|auto") end
        ns.SettingsChanged()
    elseif cmd=="audio" then
        if arg~="on" and arg~="off" then return print("/stempo audio on|off") end
        db.audio=arg=="on"
        m.sound=nil
    elseif cmd=="companion" then
        if arg~="" and arg~="left" and arg~="right" then return print("/stempo companion left|right") end
        local side=arg=="right" and 1 or -1
        db.side=side==1 and "left" or "right"
        ns.Command("hud compact")
        local half=UIParent and UIParent.GetWidth and UIParent:GetWidth()
        local x=type(half)=="number" and math.max(60,math.min(220,math.floor(half*.5-220))) or 220
        ns.SetPosition(x*side,-90)
    elseif cmd=="pathfinder" and arg~="" then
        if arg=="off" then db.route=nil
        elseif arg=="clear" then db.route,db.routes,m.seen=nil,{},{}
        elseif #arg<=16 and arg:match("^[a-z0-9][a-z0-9%-_]*$") then db.route=arg
        else return print("/stempo pathfinder north   /   off   /   clear") end
        ns.JourneySelect(arg=="clear")
        ns.ShowField()
        m.pathPage=1
    elseif cmd=="armory" and arg~="" then
        if arg~="on" and arg~="off" then return print("/stempo armory on|off") end
        db.hover=arg=="on"
        if db.hover then ns.EnableArmory() else ns.ResetOutfit() end
    elseif cmd=="composer" and arg=="reset" then ns.NewMix()
    elseif arg~="" and arg~="status" then return print("/stempo "..cmd) end
    ns.OpenStudio(cmd)
end
function ns.MaestroPages(pages)
    function pages.maestroView(p)
        local t=ns.PlaybookSummary()
        rect(p,24,117,657,102,"selected")
        rect(p,24,117,4,102,"point")
        text(p,42,123,448,"ROGUE     /     "..string.upper(t.confidence),"point",12,21)
        text(p,42,145,478,t.headline,"white",18,31)
        text(p,42,174,474,t.nextStep,"gold",13,34)
        button(p,"firstSteps",532,151,132,tr[8],"onboarding")
        local hints={"Compare matched kills","Review timing and accuracy","Track XP and recovery","Compare weapons and ranks",
            "Inspect Energy and casts","Test two builds","Arrange icons and alerts","Choose a setup"}
        for j=1,7 do
            local x,y=24+(j-1)%2*333,231+math.floor((j-1)/2)*57
            button(p,"go"..j,x,y,130,tr[j],keys[j],j==1,nil,hints[j],45)
            text(p,x+139,y,182,hints[j],"muted",13,45)
        end
        button(p,"bossList",357,402,130,"Commander","encounters",false,nil,nil,45)
        text(p,496,402,182,"350 encounter profiles","muted",13,45)
    end
    function pages.playbookView(p)
        local m,t=ns.maestro,ns.PlaybookSummary()
        local n=#t.rows
        local index=max(0,min(n,m.rule or 0))
        local x=t.rows[index] or t
        pageHeader(p,1,fmt("%d kills    /    %d situations    /    %d skipped",t.kills,t.situations,t.rejected))
        card(p,24,159,657,76,(x.axis or "Current setup").."    /    "..x.confidence,x.headline,"point")
        text(p,26,242,651,x.situation and x.situation.."    "..x.detail or x.detail,"white",14,39)
        text(p,26,285,650,x.evidence,"gold",13,37)
        text(p,26,327,648,index==0 and t.nextStep or x.metrics or t.nextStep,"muted",13,37)
        text(p,26,367,650,t.finish,"muted",13,50)
        footer(p,{{"bookToggle",t.enabled and "Pause" or "Enable",action("playbook "..(t.enabled and "off" or "on")),t.enabled},
            {"bookPrev","Previous",pick("rule",index>0 and index-1 or n)},{"bookNext",fmt("Next   %d / %d",index,n),pick("rule",(index+1)%(n+1))},{"bookList","Print report","playbook list"}})
    end
    function pages.validationView(p)
        local m=ns.maestro
        local med=ns.CostStats()
        local checks={{"Action",m.checks.cast},{"Forecast",m.checks.forecast},{"Gear event",m.checks.gear},{"Boss",m.checks.boss},{"XP pair",m.checks.xp},{"Tooltip",m.checks.item}}
        pageHeader(p,2,"Session observations   /   live sign-off pending")
        for j,x in ipairs(checks) do
            local pos=24+(j-1)*111
            rect(p,pos,161,101,3,x[2] and "green" or "line")
            text(p,pos,168,101,x[1],"white",14,24,"CENTER")
            text(p,pos,191,101,x[2] and "Seen" or "Pending",x[2] and "green" or "muted",12,21,"CENTER")
        end
        local info={{"Late cues",m.late},{"Full holds",m.holds},{"CP at risk",m.waste},{"Flips / returns",m.changes.." / "..m.repeats},{"Median",med and fmt("%.1f us",med*1000) or "—"}}
        for j,x in ipairs(info) do card(p,24+(j-1)*133,226,125,61,x[1],tostring(x[2]),j==5 and "blue" or "gold") end
        local r=m.latest
        if r then
            text(p,24,300,320,r.enemy,"gold",15,31)
            text(p,350,300,329,fmt("%d / %d next cues matched",r.hits,r.n),"white",14,31,"RIGHT")
            for j=1,12 do rect(p,24+(j-1)*55,337,50,9,r[j]==1 and "green" or r[j]==0 and "red" or "line") end
        else text(p,24,306,658,"Make the suggested attack to start checking follow-up predictions.","gold",14,36) end
        text(p,24,358,657,"Review flags only. Late means below your median response. Holds count 0.5s at full Energy. CP risk means a builder at five with a usable finisher.","muted",13,55)
        local i
        for j,k in ipairs(m.enemies) do if r==m.scores[k] then i=j end end
        footer(p,{{"vEnemy","Next enemy",pick("latest",m.scores[m.enemies[i and i%#m.enemies+1 or 1]])},{"vDetail","By ability","accuracy"},{"vTrace","Replay","rehearsal"},{"vStatus","Diagnostics","check"}})
    end
    function pages.pathfinderView(p)
        local m=ns.maestro
        local rows=ns.MaestroRoutes()
        local num=max(1,math.ceil(#rows/5))
        local page=min(num,m.pathPage or 1)
        pageHeader(p,3,fmt("Recording    %s     /     %d of %d",m.db.route or "Off",page,num))
        local cols={24,147,244,308,407,500,581}
        local function row(y,labels,c)
            for j,v in ipairs(labels) do text(p,cols[j],y,(cols[j+1] or 685)-cols[j]-4,tostring(v),c or "muted",13,27) end
        end
        row(157,{"Route","NPC / lvl","Pairs","XP / h","Gap · rest","Lost / h","vs best"})
        rect(p,24,186,657,1,"line")
        for j=1,5 do
            local r=rows[(page-1)*5+j]
            if not r then break end
            row(162+j*30,{r.name:sub(1,14),r.enemy,r.n,fmt("%.0f",r.rate),fmt("%.1f · %.1fs",r.gap,r.rest),fmt("~%.0f",r.ceiling),
                r.relative and fmt("%+.0f%%",r.relative) or r.ready and "Best" or "Learning"},r.weak and "red" or "white")
        end
        local a=rows[(page-1)*5+1]
        text(p,24,344,657,a and fmt("Top row   /   player level %d   /   sessions played   %d. Compare within player level.",a.level,a.visits)
            or "Save anonymous totals with /stempo pathfinder north or choose A or B below.","gold",14,32)
        text(p,24,379,657,"Loss is the upper bound if all downtime vanished. Same-enemy pairs need 5 samples and 45s. Use /stempo pathfinder clear to forget routes.","muted",13,40)
        footer(p,{{"rA","Route A","pathfinder a",m.db.route=="a"},{"rB","Route B","pathfinder b",m.db.route=="b"},
            {"rOff","Stop","pathfinder off"},{"rPage","Next",pick("pathPage",page%num+1)},{"rBreak","Recovery","recovery"}})
    end
    function pages.armoryView(p)
        local m=ns.maestro
        local a=m.armory
        local on=m.db.hover
        pageHeader(p,4,on and (m.registered and "Hover a one-handed weapon" or "Tooltip API unavailable") or "Tooltip comparisons are off")
        if a then
            card(p,24,159,324,73,fmt("Item %d    /    %s",a.id,a.confidence),a.verdict,"point")
            card(p,357,159,324,73,a.slot,fmt("%+.1f DPS    %+.1f Strike",a.dps,a.strike),"blue")
        else
            card(p,24,159,657,73,"Weapon preview","Use live combat to sample your gear, then hover a weapon out of combat.","blue")
        end
        local rows,source=ns.RankTests()
        text(p,24,241,655,"Next talent point    /    "..source,"gold",15,29)
        if #rows==0 then text(p,24,282,650,"No readable unfilled ranks. Try Lab practice data.","muted") end
        for j,r in ipairs(rows) do
            local y=245+j*31
            local good=j==1 and r.clear and r.dps>.01
            text(p,24,y,299,fmt("%s   %d",r.name,r.rank),"white",14)
            text(p,324,y,202,fmt("%+.2f DPS    %+.2fs",r.dps,r.time),"muted",13)
            text(p,515,y,166,good and "Test first" or r.clear and "Compare" or "Check risk",good and "green" or "muted",13,24,"RIGHT")
        end
        text(p,24,371,652,"Check talent prerequisites manually. Only readable stats count. Swing rate changes poison opportunities, not the chance per swing.","muted",13,43)
        footer(p,{{"tipToggle","Tooltips   "..toggle(on),"armory "..(on and "off" or "on"),on},
            {"aOutfit","Loadout","loadout"},{"aBuild","Composer","composer"},{"aCoat","Poisons","upgrades poisons"},{"aGear","Manual gear","upgrades gear"}})
    end
    function pages.rehearsalView(p)
        local m=ns.maestro
        local f,r,sample=ns.RehearsalFrame()
        if not f then
            pageHeader(p,5,"Session only")
            card(p,24,175,657,92,"No recorded cues","Finish a fight to review the timeline. Try a practice build in Composer.","blue")
            footer(p,{{"demo","Composer","composer"},{"sandbox","Simulation","lab"}})
            return
        end
        pageHeader(p,5,fmt("Fight %d of %d    /    %.1fs     /    event %d of %d",m.fight,#ns.virtuoso.fights,f.dt,m.index,#f.rows))
        local start=math.floor((m.index-1)/10)*10
        rect(p,24,161,657,127,"dark")
        for j=1,10 do
            local i=start+j
            local v=f.rows[i]
            if not v then break end
            local x=32+(j-1)*65
            local hue=i==m.index and "point" or "blue"
            rect(p,x+8,233-min(60,(v.energy or 0)*.6),39,min(60,(v.energy or 0)*.6),hue)
            for k=1,v.cp or 0 do rect(p,x+8+(k-1)*8,237,6,4,"green") end
            button(p,"event"..j,x,249,55,fmt("%.1f",v.at),pick("index",i),i==m.index,nil,title(v.key),29)
        end
        card(p,24,299,324,72,"Cue    /    "..(r.reason or "—"),title(r.key),"gold")
        card(p,357,299,324,72,"Observed    /    "..(r.delay and fmt("+%.2fs",r.delay) or "No response"),title(r.actual),"blue")
        text(p,24,380,657,fmt("%s Energy    /    %s CP    /    %.2fs visible     ·     %s",r.energy or "?",r.cp or "?",r.span,
            sample and "Sample ready for comparison" or "No model for this event"),"muted",14,35)
        footer(p,{{"fightNext","Next fight",function() ns.RehearsalFrame(m.fight%#ns.virtuoso.fights+1,1) ns.RefreshStudio() end},
            {"backCue","Previous",pick("index",m.index-1)},{"nextCue","Next",pick("index",m.index+1)},
            {"alternative","What if","whatif"},{"fork",sample and "Compare event" or "Composer",function() if sample then ns.NewMix(sample,"Replay at "..fmt("%.1fs",r.at)) end ns.OpenStudio("composer") end}})
    end
    function pages.composerView(p)
        local m,a,b,err=ns.MixResults()
        local i=m[m.side]
        pageHeader(p,6,m.source.."    /    Isolated simulation")
        for j,t in ipairs({m.a,m.b}) do
            local x=24+(j-1)*333
            local side=j==1 and "a" or "b"
            local v=j==1 and a or b
            rect(p,x,157,324,125,m.side==side and "selected" or "dark")
            button(p,"side"..side,x+9,165,74,"Edit "..side:upper(),change(side),m.side==side,nil,nil,28)
            text(p,x+94,165,224,t.strategy.."    /    "..t.threshold.." CP","gold",14,28)
            if v and not err then
                text(p,x+11,197,306,fmt("%.1f DPS    %.2fs    %s",v.dps,v.seconds,v.riskKnown and fmt("%.0f%% risk",v.risk*100) or "Risk unavailable"),"white",15)
                text(p,x+11,221,306,fmt("%.0f%% clear   /   %.0f Energy   /   %s",v.clear*100,v.energy,v.riskKnown and fmt("%.0f taken",v.taken) or "Damage ?"),"muted",13)
                for n=1,min(#v.steps,10) do
                    local key=v.steps[n]
                    local icon=ns.book.icons[key]
                    if icon then ui.icon(p,x+11+30*(n-1),249,23,icon)
                    else text(p,x+11+30*(n-1),249,26,key:sub(1,2),"gold",12,22) end
                end
            else text(p,x+11,203,300,err or "Check simulation","red",13,58) end
        end
        text(p,24,287,657,err or fmt("B vs A   %+.2f DPS    %+.2fs       /       %.0f HP  ·  %d target(s)  ·  %d pull(s)",b.dps-a.dps,b.seconds-a.seconds,i.hp,i.pack,i.pulls),"gold",14,28)
        local list
        if m.page==1 then
            list={{"strategy",i.strategy},{"threshold",i.threshold.." CP"},{"dagger",i.dagger and "Backstab" or "Strike"},{"burst","Burst pull "..i.burstFrom},
                {"slice","Slice   "..toggle(i.known.slice)},{"blade","Flurry   "..toggle(i.known.blade)},{"poison","Main   "..i.poison},{"offPoison","Off   "..i.offPoison}}
        elseif m.page==2 then
            list={{"main-","Main -5"},{"main+",fmt("%.1f   +5",i.main)},{"off-","Off -3"},{"off+",fmt("%.1f   +3",i.off or 0)},
                {"speed-",fmt("%.1fs   -0.1",i.speed)},{"speed+","Speed +0.1"},{"hp-","Both -250 HP"},{"hp+","Both +250 HP"}}
        else
            local t=i.talents
            list={{"efficient","Strike   "..(t.efficient or 0).."/2"},{"lethality","Lethality   "..(t.lethality or 0).."/5"},{"sliceTalent","Slice   "..(t.sliceTalent or 0).."/3"},{"pack","Enemies   "..i.pack},
                {"pulls","Pulls   "..i.pulls},{"hp-","Both -250 HP"},{"hp+","Both +250 HP"},{"copy","Copy "..m.side:upper().." to other"}}
        end
        for n,field in ipairs(list) do button(p,"mix"..field[1],24+(n-1)%4*166,323+math.floor((n-1)/4)*42,158,field[2],change(field[1])) end
        footer(p,{{"mixPage",({"Gear >","Talents >","Strategy >"})[m.page],change("page")},{"mixReset","Reload Lab","composer reset"},
            {"mixReplay","Replay","rehearsal"},{"mixBatch","Batch","batch"},{"mixBook","Playbook","playbook"}})
    end
    function pages.editorView(p)
        local db=ns.maestro.db
        pageHeader(p,7,fmt("X %d    /    Y %d     ·     %d%%     ·     %s",ns.db.x,ns.db.y,ns.db.scale,ns.db.layoutMode))
        card(p,24,158,657,74,"1    /    Position","Drag the icon out of combat. Type /stempo lock when finished.","blue")
        button(p,"drag",24,241,146,tr[9],function() ns.CloseStudio() ns.Command("unlock") end)
        button(p,"lock",178,241,137,tr[10],action("lock"),not ns.db.unlocked)
        button(p,"compLeft",323,241,175,"Zygor   /   Left","companion left")
        button(p,"compRight",506,241,175,"Zygor   /   Right","companion right")
        text(p,24,284,657,"2    /    Optional follow-up icons     ·     position and queue size","gold",14)
        for j,key in ipairs({"auto","left","right","0","1","2"}) do
            button(p,"q"..key,24+(j-1)*111,316,101,j>3 and key.." next" or key,"queue "..key,db.side==key or tostring(db.limit)==key)
        end
        text(p,24,357,657,"Advanced displays up to four supported predictions. Apex favors urgent cues and playbook advice. Audio uses short interrupt, defense and finish sounds.","muted",13,53)
        footer(p,{{"advancedHUD","Advanced",action("hud advanced"),ns.db.layoutMode=="advanced"},
            {"apexHUD","Apex",action("hud apex"),ns.db.layoutMode=="apex"},{"editTheme","Colors","theme"},
            {"silent","Audio   "..toggle(db.audio),"audio "..(db.audio and "off" or "on"),db.audio}})
    end
    function pages.onboardingView(p)
        pageHeader(p,8,"Sinister Tempo   /   15.0")
        card(p,24,159,657,76,"01    /    "..tr[8],tr[12],"point")
        button(p,"levelSwords",24,245,211,"Leveling   /   Strike",action("start level swords xp"))
        button(p,"levelDaggers",247,245,211,"Leveling   /   Dagger",action("start level dagger xp"))
        button(p,"more",470,245,211,"More setups","wizard")
        card(p,24,293,657,74,"02    /    "..tr[1],"Every action is yours. Playbook history, weapon tooltips and audio are optional.","blue")
        text(p,24,376,656,"Open /stempo maestro any time. Personal learning stays on this character.","muted",13,32)
        footer(p,{{"tryNow","Practice",function() ns.CloseStudio() ns.Command("practice") end},{"placeHUD",tr[7],"editor"},
            {"openBook",tr[1],"playbook"},{"finishSetup",tr[11],"maestro"}})
    end
end

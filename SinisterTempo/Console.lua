local _,ns=...
local ui=ns.ui
local text,rect,button=ui.text,ui.rect,ui.button
local fmt,min,max=string.format,math.min,math.max
local views={virtuoso="virtuosoView",trials="trialView",accuracy="accuracyView",timeline="timelineView",
    upgrades="arsenalView",chain="arsenalView",efficiency="areaView",recovery="recoveryView",encounters="bossView",
    theme="themeView",trends="trendView"}
ns.VirtuosoViews,ns.VirtuosoCommands=views,views
local function pct(a,b) return b>0 and fmt("%.0f%%",100*a/b) or "—" end
local function row(p,y,cols,vals,color)
    for i,x in ipairs(cols) do
        local w=(cols[i+1] or 682)-x-4
        text(p,x,y,w,tostring(vals[i] or "—"),type(color)=="table" and (color[i] or "white") or color or "white",13,24)
    end
end
local function top(p,name)
    text(p,24,112,518,name,"gold",17,32)
    button(p,"home",553,112,128,"Overview","virtuoso")
end
local function nav(p,t,y)
    local w=math.floor(664/#t)
    for j,b in ipairs(t) do
        button(p,b[1],24+(j-1)*w,y or 428,w-9,b[2],b[3],b[4],nil,b[5])
    end
end
local function opt(t,delta)
    return function() t.page=max(1,(t.page or 1)+delta) ns.RefreshStudio() end
end
local function accuracy()
    local v=ns.virtuoso
    local m,p,h=ns.CostStats()
    if m then print(fmt("Last %d updates   median %.3f ms   p95 %.3f ms   session high %.3f ms",#v.cpu,m,p,h))
    else print("Waiting for combat profiler samples.") end
    for _,key in ipairs(ns.VirtuosoMoves) do
        local r=v.scores[key]
        if r then
            print(fmt("%s   %d/%d next cues   %d repeated misses   %.0f predicted / %.0f measured (%d matches)   ~%.0f cap opportunity",
                ns.MoveTitle(key),r.ok,r.n,r.streak,r.estimate,r.actual,r.samples,r.lost))
        end
    end
    print(fmt("Pooling cues %d   Late capped casts %d   Rapid builder changes %d",v.pooled,v.delayed,v.flips))
end
function ns.VirtuosoCommand(cmd,arg)
    if InCombatLockdown() or not ns.virtuoso then return end
    local v=ns.virtuoso
    if cmd=="virtuoso" and arg=="help" then
        print("/stempo accuracy   timeline   upgrades help   chain 3   trials help   efficiency   recovery   encounters   trends")
        print("/stempo theme classic|frost|ember|accessible   /stempo virtuoso memory on|off")
        return
    elseif cmd=="virtuoso" and (arg=="memory on" or arg=="memory off") then
        ns.KeepTiming(arg=="memory on")
        print(ns.db.keepTiming and "Timing memory enabled for this character." or "Saved timing samples removed. Session timing continues.")
    elseif cmd=="accuracy" then
        accuracy()
        v.scorePage={page=1}
    elseif cmd=="upgrades" or cmd=="chain" then
        local fn=cmd=="chain" and ns.ChainLab or ns.Arsenal
        local data,err=fn(arg)
        if not data then if err then print(err) end return end
        v.compare=data
    elseif cmd=="theme" and arg~="" then
        if arg~="classic" and arg~="ember" and arg~="frost" and arg~="jade" and arg~="orchid" and arg~="dawn" and arg~="accessible" then
            return print("Choose classic, frost, ember, jade, orchid, dawn or accessible.")
        end
        ns.db.vTheme=arg
        ns.SettingsChanged("vTheme")
    elseif cmd=="timeline" then
        if arg~="" and not arg:match("^%d+$") then return print("Use /stempo timeline or a cue number.") end
        v.index,v.pair=tonumber(arg) or 1,1
    elseif cmd=="efficiency" then
        v.areaPage={page=1}
        local list=ns.AreaRates()
        for _,x in ipairs(list) do
            print(fmt("%s   level %s   %d pairs   ~%.0f XP/h   %.0f%% between pulls",x.area,x.level,x.n,x.rate,x.gap*100/(x.dt+x.gap)))
        end
        ns.ApexCommand("route","")
    elseif cmd=="encounters" then v.bossPage={page=1}
    elseif cmd=="virtuoso" and arg~="" then return print("/stempo virtuoso help") end
    ns.OpenStudio(cmd)
end
function ns.VirtuosoPages(pages,tile)
    function pages.virtuosoView(p)
        local a=ns.virtuoso
        local t=ns.TrialSummary()
        local r=ns.ScoreSnapshot()
        local m,_,h=ns.CostStats()
        tile(p,1,"Finisher trials",t.configured and fmt("%d vs %d CP",t.a,t.b) or "Off",fmt("%d matched pairs",t.pairs),min(8,t.pairs),8)
        tile(p,2,"Next cue",pct(r.agreed,r.tested),fmt("%d forecasts tested",r.tested),r.agreed,r.tested)
        tile(p,3,"Update cost",m and fmt("%.2f ms",m) or "—",h and fmt("Peak %.2f ms",h) or "Awaiting profiler")
        local title,tip=ns.VirtuosoAdvice()
        text(p,25,230,652,title,"gold",16,27)
        text(p,25,260,652,tip,"white",14,38)
        rect(p,25,303,654,1,"line")
        text(p,25,309,653,fmt("%d recent fights     %d late casts at full Energy     %d area samples",#a.fights,a.delayed,#a.zones),"muted",13)
        nav(p,{{"pairs","Personal trials","trials status"},{"accuracy","Accuracy","accuracy"},{"timeline","Timeline","timeline"},{"trends","Trends","trends"}},342)
        nav(p,{{"arsenal","Upgrades","upgrades"},{"chain","Pull planner","chain"},{"area","Efficiency","efficiency"},{"rest","Recovery","recovery"}},384)
        nav(p,{{"roster","Encounters","encounters"},{"styles","HUD themes","theme"},{"memory",ns.db.keepTiming and "Forget timing" or "Save timing",ns.db.keepTiming and "virtuoso memory off" or "virtuoso memory on"},{"lab","Combat Lab","lab"}})
    end
    function pages.trialView(p)
        local t=ns.TrialSummary()
        top(p,fmt("Personal trials    /    %d vs %d combo points",t.a,t.b))
        text(p,24,156,657,t.headline,"white",17,27)
        rect(p,24,190,655,5,"line")
        rect(p,24,190,math.floor(min(1,t.pairs/8)*655),5,"green")
        local lines={t.detail,t.uncertainty,t.energy,t.health,t.xp}
        for j,s in ipairs(lines) do text(p,25,178+j*25,654,s,j==2 and "muted" or "white",13) end
        text(p,25,332,654,t.nextStep,"gold",14,36)
        local note=t.configured and fmt("%d waiting    %d skipped    %s",t.waiting,t.rejected,t.lastReason or "Alternate pull order. Choose thresholds manually.")
            or "Start saves up to 32 pairs on this character. You change the threshold yourself."
        text(p,25,374,654,note,"muted",13,38)
        local arg=t.configured and (t.enabled and "pause" or "resume") or "start 2 3"
        nav(p,{{"toggle",t.configured and (t.enabled and "Pause" or "Resume") or "Start 2 vs 3",function() ns.TrialCommand(arg) ns.RefreshStudio() end,nil,ns.L.controlHelp.detail[arg=="pause" and "pauseTrial" or arg=="resume" and "resumeTrial" or "startTrial"]},
            {"instructions","Instructions","trials help"},{"legacy","Session report",ns.TrialReport},{"status","Refresh","trials status"}})
    end
    function pages.accuracyView(p)
        local v=ns.virtuoso
        local pager=v.scorePage or {page=1}
        v.scorePage=pager
        local list={}
        for _,k in ipairs(ns.VirtuosoMoves) do
            if v.scores[k] or ns.apex.responses[k] then list[#list+1]=k end
        end
        pager.page=min(pager.page,max(1,math.ceil(#list/5)))
        top(p,"Forecast accuracy    /    "..pager.page)
        local cols={24,191,290,384,478,563}
        row(p,154,cols,{"Ability","Next cue","Response","Dmg error","Cap loss","Status"},"muted")
        for j=1,5 do
            local k=list[(pager.page-1)*5+j]
            if not k then break end
            local r=v.scores[k] or {ok=0,n=0,err=0,actual=0,lost=0,streak=0}
            local a=ns.apex.responses[k]
            row(p,155+j*27,cols,{ns.MoveTitle(k),r.n>0 and r.ok.."/"..r.n or "—",a and fmt("%d ms",a.median*1000) or "—",
                pct(r.err,r.actual),fmt("~%.0f",r.lost),r.streak>=3 and "Rechecking" or r.n<5 and "Learning" or "Measured"},
                {"gold","white","white","white","white",r.streak>=3 and "red" or "green"})
        end
        if #list==0 then text(p,24,213,655,"Complete a fight with readable forecasts to begin.","white",15) end
        local m,q,h=ns.CostStats()
        text(p,24,327,655,m and fmt("CPU    median %.3f ms      p95 %.3f ms      peak %.3f ms",m,q,h) or "CPU timing unavailable.","gold",14)
        text(p,24,354,655,fmt("Tick deviation %s     %d pool cues     %d late casts     %d quick changes",v.ticks>0 and fmt("%.0f ms",v.drift*1000) or "—",v.pooled,v.delayed,v.flips),"white",13)
        text(p,24,382,655,"Error uses matched spell totals. Cap loss estimates damage opportunity at full Energy.","muted",13,32)
        nav(p,{{"prev","Previous",opt(pager,-1)},{"next","Next",opt(pager,1)},{"timeline","Timeline","timeline"},{"diagnostics","Diagnostics","diagnostics"}})
    end
    function pages.arsenalView(p)
        local d=ns.virtuoso.compare
        if not d then return pages.virtuosoView(p) end
        local chain,poisons=d.mode=="chain",d.mode=="poisons"
        top(p,(chain and "Pull planner" or "Upgrades").."    /    "..d.source)
        local cols={24,189,279,368,448,545,617}
        row(p,152,cols,{"Model","DPS","Change","Time",poisons and "Poison" or "Energy","Clear","Risk"},"muted")
        for j,b in ipairs(d.rows) do
            local r=b.data
            local delta=r.dps-d.rows[1].data.dps
            if math.abs(delta)<.05 then delta=0 end
            row(p,154+27*j,cols,{b.name,fmt("%.1f",r.dps),j==1 and "—" or fmt("%+.1f",delta),fmt("%.1fs",r.seconds),
                fmt("%.0f",poisons and r.poisonDamage or r.energy),pct(r.clear,1),r.riskKnown and pct(r.risk,1) or "Unknown"},{"gold","white",delta>.01 and "green" or delta<-.01 and "red" or "muted"})
        end
        text(p,24,347,654,fmt("Enemies %d    Pulls %d    %s",d.pack,d.pulls,chain and fmt("Gap %.1fs    Ending Energy shown",d.gap) or (poisons and "Poison shows estimated total damage" or "Selected comparison    "..d.mode)),"gold",14)
        text(p,24,374,654,chain and "Compare opening choices and cooldown timing. Inputs carry across pulls without healing." or "Use /stempo upgrades help for your own numbers. These estimates never change your gear.","muted",13,41)
        if chain then
            nav(p,{{"one","One pull","chain 1"},{"three","Three pulls","chain 3"},{"five","Five pulls","chain 5"},{"lab","Edit in Lab","lab"}})
        else
            nav(p,{{"gear","Gear","upgrades gear"},{"ench","Enchants","upgrades enchant"},{"poisons","Poisons","upgrades poisons"},{"ranks","Talents","upgrades talents"}})
        end
    end
    function pages.timelineView(p)
        local v=ns.virtuoso
        local fights=v.fights
        v.pair=max(1,min(v.pair or 1,#fights-1))
        local a,b=fights[#fights],fights[#fights-v.pair]
        top(p,"Fight timeline    /    "..#fights.." recorded")
        if not a then
            text(p,24,195,653,"Finish a fight to view cues. Two fights enable comparison.","white",15,36)
            return
        end
        local i=min(max(v.index or 1,1),#a.rows)
        local r=a.rows[i]
        local function jump(n) return function() v.index=n ns.RefreshStudio() end end
        local di=math.floor((i-1)/9)*9
        local function track(f,y,tag,accent)
            if not f then return end
            text(p,25,y,655,fmt("%s    %.1fs    %d/%d matched    %.1fs pooled    ~%.0f cap loss",tag,f.dt,f.matches,f.casts,f.pooled,f.lost),accent,13)
            rect(p,25,y+28,651,6,"line")
            for j,e in ipairs(f.rows) do
                local x=math.floor(e.at/max(.01,f.dt)*647)
                rect(p,25+x,y+25,4,12,e.actual and (e.actual==e.key and "green" or "amber") or "edge")
            end
        end
        track(a,151,"Latest","gold")
        track(b,197,"Earlier "..v.pair,"blue")
        if not b then text(p,25,204,655,"An earlier fight will appear here after your next pull.","muted",13) end
        for j=1,9 do
            local k=di+j
            local t=a.rows[k]
            if t then
                button(p,"cue"..j,25+73*(j-1),250,66,fmt("%.1fs",t.at),jump(k),k==i,nil,ns.MoveTitle(t.key))
            end
        end
        text(p,25,290,653,fmt("%d / %d     %s    ·    %s    →    %s",i,#a.rows,r.reason,ns.MoveTitle(r.key),r.actual and ns.MoveTitle(r.actual) or "No cast linked"),"white",16,30)
        text(p,25,326,651,fmt("Energy %s    CP %s    Response %s    %d builders at 5 CP",r.energy or "—",r.cp or "—",r.delay and fmt("%.2fs",r.delay) or "—",a.over),"muted",14)
        local e
        if b then
            for _,event in ipairs(b.rows) do
                if event.at>r.at then break end
                e=event
            end
        end
        local compare=b and r.at<=b.dt and e
        text(p,25,357,650,compare and fmt("Earlier fight at %.1fs    %s    ·    %s",r.at,ns.MoveTitle(e.key),e.actual and ns.MoveTitle(e.actual) or "No cast linked") or "Select a timestamp to compare decisions at the same elapsed time.","blue",14,34)
        text(p,25,392,650,"Ticks show each fight at its own scale. Green matches, amber differs, purple has no linked cast.","muted",12)
        nav(p,{{"previous","Previous cue",jump(i-1)},{"next","Next cue",jump(i+1)},
            {"pair","Compare older",function() v.pair=v.pair%max(1,#fights-1)+1 ns.RefreshStudio() end},{"accuracy","Accuracy","accuracy"}})
    end
    function pages.areaView(p)
        local v=ns.virtuoso
        local list,best,slow=ns.AreaRates()
        local pager=v.areaPage or {page=1}
        v.areaPage=pager
        pager.page=min(pager.page,max(1,math.ceil(#list/5)))
        top(p,"Leveling efficiency    /    "..pager.page)
        local cols={24,236,307,402,511,585}
        row(p,154,cols,{"Area","Level","Returns","XP/hour","Gap","Evidence"},"muted")
        for j=1,5 do
            local x=list[(pager.page-1)*5+j]
            if not x then break end
            row(p,157+j*27,cols,{x.area,x.level,x.n,fmt("~%.0f",x.rate),pct(x.gap,x.dt+x.gap),x.eligible and "Ready" or "Learning"},{"gold"})
        end
        if #list==0 then text(p,24,218,652,"Earn XP on repeated enemies in the same area to begin.","white",15) end
        text(p,24,320,654,slow and ("Retest "..best.area.." against "..slow.area.." at level "..best.level..".") or "Compare two areas at the same level. Each needs five returns over 45 seconds.","gold",14,41)
        text(p,24,370,654,"Nearby XP can include other rewards. Rates include time between similar pulls. Enemy details are in chat.","muted",13,40)
        nav(p,{{"prev","Previous",opt(pager,-1)},{"next","Next",opt(pager,1)},{"rest","Recovery","recovery"},{"compact","Compact HUD","hud compact"}})
    end
    function pages.recoveryView(p)
        local r,why=ns.Recovery()
        top(p,"Recovery    /    similar outdoor pulls")
        if r then
            text(p,24,169,656,r.tip,r.low and "amber" or "green",17,35)
            local cols={24,252,480}
            row(p,215,cols,{"Current health","High net health loss","After similar loss"},"muted")
            row(p,242,cols,{pct(r.hp,1),pct(r.loss,1),pct(max(0,r.hp-r.loss),1)},"white")
            row(p,283,cols,{"Matched fights","Food to full","Bandage to full"},"muted")
            row(p,310,cols,{r.n,r.food and fmt("~%.1fs",r.food) or "Learning",r.bandage and fmt("~%.1fs",r.bandage) or "Learning"})
        else text(p,24,200,652,why,"gold",16) end
        text(p,24,359,654,"High loss is the 80th percentile. Recovery estimates include other healing and need two observed breaks per item type. Check availability and cooldowns.","muted",13,51)
        nav(p,{{"death","Death review","death"},{"supplies","Supplies","supplies"},{"area","Efficiency","efficiency"},{"rest","Refresh","recovery"}})
    end
    function pages.bossView(p)
        local v=ns.virtuoso
        local pager=v.bossPage or {page=1}
        v.bossPage=pager
        local list={}
        for id,b in pairs(ns.roster) do list[#list+1]={id=id,b=b} end
        table.sort(list,function(a,b) return a.b.name<b.b.name end)
        pager.page=min(pager.page,math.ceil(#list/7))
        top(p,fmt("Encounter notes    /    %d profiles    ·    %d of %d",#list,pager.page,math.ceil(#list/7)))
        local cols={24,198,627}
        row(p,151,cols,{"Enemy","Reminder","Events"},"muted")
        for j=1,7 do
            local item=list[(pager.page-1)*7+j]
            if not item then break end
            local b=item.b
            row(p,155+26*j,cols,{b.name,b.hint,ns.apex.bosses[b.name] or "—"},{"gold","white","blue"})
        end
        text(p,24,370,655,"Events count recognized mechanics. These notes are general reminders. Check the live cast before spending Kick.","muted",13,42)
        nav(p,{{"prev","Previous",opt(pager,-1)},{"next","Next",opt(pager,1)},{"casts","Cast history",function()
            if #v.casts==0 then print("No observed priority casts this session.") end
            for _,k in ipairs(v.casts) do local r=v.casts[k] print(fmt("%s   %s #%d   %d casts",r.key,r.kind,r.id,r.n)) end
        end},{"practice","Practice","practice"}})
    end
    function pages.trendView(p)
        local a,b=ns.ScoreHistory()
        top(p,"Your trends    /    matched equipment and spell ranks")
        local cols={24,266,462}
        row(p,159,cols,{"Measure","Latest five","Previous five"},"muted")
        local function avg(x,n) return n>0 and fmt("%.2fs",x/n) or "—" end
        row(p,190,cols,{"Saved fights",a.fights,b.fights})
        row(p,217,cols,{"Time per kill",avg(a.killTime,a.kills),avg(b.killTime,b.kills)})
        row(p,244,cols,{"Ready response",avg(a.react,a.samples),avg(b.react,b.samples)})
        row(p,271,cols,{"Next cue agreement",pct(a.agreed,a.tested),pct(b.agreed,b.tested)})
        row(p,298,cols,{"Time capped per fight",avg(a.cap,a.fights),avg(b.cap,b.fights)})
        row(p,325,cols,{"Kick response",pct(a.kicks,a.ready),pct(b.kicks,b.ready)})
        text(p,24,365,654,ns.db.saveHistory and "Compare full blocks of five. Different encounters can affect these results." or "Fight history is off. Use /stempo history save on to keep summaries on this character.","muted",14,43)
        nav(p,{{"details","Scores","scores"},{"accuracy","Accuracy","accuracy"},{"timeline","Timeline","timeline"}})
    end
    function pages.themeView(p)
        top(p,"HUD themes    /    "..ns.db.vTheme)
        text(p,24,163,650,"Choose an accent palette. Labels stay visible with every palette.","white",15)
        nav(p,{{"classic","Classic","theme classic",ns.db.vTheme=="classic"},{"frost","Frost","theme frost",ns.db.vTheme=="frost"},
            {"ember","Ember","theme ember",ns.db.vTheme=="ember"},{"accessible","Accessible","theme accessible",ns.db.vTheme=="accessible"}},207)
        text(p,24,259,652,"Accessible mode adds text markers to reduce reliance on color.","gold",15)
        text(p,24,290,652,"[B] Build     [F] Finish     [!] Interrupt     [+] Defend     [>] Switch","white",14)
        text(p,24,330,652,"Compact fits beside a leveling guide. Use /stempo unlock, drag the HUD, then /stempo lock to save its position.","muted",14,44)
        nav(p,{{"small","Compact","hud compact"},{"apex","Apex","hud apex"},{"one","Minimal","hud minimal"},{"motion",ns.db.motion and "Reduce motion" or "Enable motion",function()
            ns.Command(ns.db.motion and "motion off" or "motion on") ns.RefreshStudio()
        end}})
    end
end

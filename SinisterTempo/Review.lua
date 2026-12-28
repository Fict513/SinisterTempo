local _,ns=...
local fmt,min,max=string.format,math.min,math.max
local function clamp(x,l,h)
    return max(l,min(x,h))
end
local function show(n,f) return n and fmt(f or "%.1f",n) or "—" end
local function pct(n) return n and fmt("%.0f%%",n*100) or "—" end
local function line(k)
    return ({strike="Sinister Strike",evis="Eviscerate",backstab="Backstab",shank="Shank",rush="Adrenaline Rush",
        cold="Cold Blood",blade="Blade Flurry",slice="Slice and Dice",kick="Kick",evasion="Evasion",sprint="Sprint"})[k] or k or "—"
end
function ns.ApexStatus()
    local a=ns.apex
    if not a then return end
    print(fmt("Apex   %s planning   %d reduced updates   %s ms recent mean   %d timing samples",
        ({"Full","Short","Immediate"})[a.depth+1],a.limited,show(a.checks>0 and a.cost or nil,"%.3f"),a.checks))
    print(fmt("Live samples   %d kills   %d XP pairs   %d deaths   %s recorded moves",
        #a.kills,#a.routes,a.deaths,a.last and #a.last.rows or 0))
end

-- Slash edits and buttons change the sandbox only. The comparison never
-- writes player preferences, profiles, spellbook values or the sampled fight.
local function copy(t)
    local c={}
    for k,v in pairs(t or {}) do c[k]=type(v)=="table" and copy(v) or v end
    return c
end
local function example()
    return {hp=1600,playerHP=1900,incoming=34,pack=1,pulls=2,gap=2,main=80,speed=2.5,off=26,offSpeed=1.6,
        poison="instant",poisonHit=30,crit=.15,cp=2,energy=85,
        known={slice=true,blade=true,rush=true,cold=true,evasion=true},threshold=3}
end
local function scenario()
    local a=ns.apex
    if not a.options then
        a.options=copy(a.sample or example())
        a.source=a.sample and "Recent sample" or "Practice data"
    end
    return a.options
end
function ns.LabSource()
    local i=copy(scenario())
    return i,ns.apex.source
end
ns.MoveTitle=line
local function describe(r)
    return r.id=="whatIf" and "What if" or r.id=="upgrade" and "Candidate" or
        r.strategy:sub(1,1):upper()..r.strategy:sub(2)
end
local function result(i)
    local r,err=ns.LabCompare(i)
    if not r then return nil,err end
    return r,r.upgradeError or r.whatIfError
end
local function setup(words)
    local a=ns.apex
    local action=words[1]
    if action=="help" then
        print("Lab   /stempo lab demo | live | pin | swap | reset | pack 1-4 | pulls 1-5 | first strike/evis/slice/backstab/auto")
        print("Scenario   /stempo lab set hp/playerhp/incoming/gap/energy/cp/avoid/bonus/crit/seconds/threshold/poisonhit NUMBER")
        print("Gear   /stempo lab gear MAIN SPEED OFF SPEED dagger|strike   (mean hits, seconds)")
        print("Compare   /stempo lab weapon MAIN SPEED OFF SPEED dagger|strike   or   /stempo lab talents EFFICIENT LETHALITY SLICE")
        print("Coatings   /stempo lab poison instant|deadly|none [off hand]   /stempo lab coat instant|deadly|none [off hand]   /stempo lab clear")
        return false
    end
    if action=="live" and not a.sample then print("No readable combat sample yet. Use /stempo lab demo.") return false end
    local i=copy(scenario())
    local label=a.source
    if action=="pin" or action=="swap" then
        local s=a.sample
        if not s or not s.pair then print("Finish a readable fight with a known weapon first.") return false end
        if action=="pin" then
            a.pin=copy(s)
            print("Pinned pair "..s.pair.." for this session. Try another pair and use /stempo lab swap.")
            return false
        end
        if not a.pin or a.pin.pair==s.pair then print("Pin a different weapon pair first with /stempo lab pin.") return false end
        i=copy(a.pin)
        i.upgrade={main=s.main,speed=s.speed,off=s.off or 0,offSpeed=s.offSpeed,crit=s.crit,
            dagger=s.hasDagger and s.known.backstab or false,known={backstab=s.known.backstab}}
        label="Weapon comparison"
        print("Pinned "..i.pair.."   Candidate "..s.pair.."   Same target, talents and resources.")
    elseif action=="demo" or action=="reset" or action=="live" then
        local use=action~="demo" and a.sample
        i=use and copy(a.sample) or example()
        label=use and "Recent sample" or "Practice data"
    elseif action=="first" and words[2] then
        i.first=words[2]
        if i.first=="auto" then i.first=nil end
    elseif action=="clear" then i.upgrade,i.first=nil,nil
    elseif action=="pack" or action=="pulls" then
        i[action]=tonumber(words[2]) or -1
    elseif action=="set" then
        local fields={hp="hp",playerhp="playerHP",incoming="incoming",gap="gap",energy="energy",cp="cp",seconds="seconds",
            avoid="avoid",crit="crit",bonus="bonus",threshold="threshold",poisonhit="poisonHit"}
        local key=fields[words[2]]
        local n=tonumber(words[3])
        if not key or not n then print("Use /stempo lab help for scenario fields.") return false end
        i[key]=n
    elseif action=="weapon" or action=="gear" then
        local g=action=="gear" and i or i.upgrade or {}
        if words[6]~="strike" and words[6]~="dagger" then print("Specify main hit, speed, off hit, speed and dagger or strike.") return false end
        g.main,g.speed,g.off,g.offSpeed=tonumber(words[2]) or -1,tonumber(words[3]) or -1,tonumber(words[4]) or -1,tonumber(words[5]) or -1
        g.dagger=words[6]=="dagger"
        g.known=g.known or {}
        g.known.backstab=true
        if action=="weapon" then i.upgrade=g
        else
            i.strike,i.backstab,i.upgrade=nil,nil,nil
            label="Custom gear"
        end
    elseif action=="talents" then
        i.upgrade=i.upgrade or {}
        i.upgrade.talents={efficient=tonumber(words[2]) or -1,lethality=tonumber(words[3]) or -1,sliceTalent=tonumber(words[4]) or -1}
    elseif (action=="poison" or action=="coat") and words[2] then
        local g=action=="poison" and i or i.upgrade or {}
        g.poison,g.offPoison=words[2],words[3] or words[2]
        if action=="coat" then i.upgrade=g end
    elseif action then print("Use /stempo lab help for comparisons.") return false end
    local r,err=result(i)
    if err then print("Lab   "..err) return false end
    a.options,a.source=i,label
    if r.upgrade then
        local u=r.upgrade
        print(fmt("Candidate   %+.1f model DPS   %+.2fs   %s   %.0f poison damage",
            u.deltaDps,u.deltaSeconds,u.riskKnown and fmt("%+.1f risk points",u.deltaRisk*100) or "Risk unavailable",u.poisonDamage))
        print(r.best==u and "Try the candidate on comparable pulls." or "No clear reason here to replace your setup.")
    end
    return true
end
local function review()
    local a=ns.apex
    local r=ns.ScoreSnapshot()
    return fmt("ST11 fights=%d kills=%d match=%d/%d next=%d/%d capped=%.1f cp5=%d late=%d delay_est=%.0f deaths=%d returns=%d food_s=%.1f bandage_s=%.1f",
        r.fights,r.kills,r.followed,r.casts,r.agreed,r.tested,r.cap,r.overcap,r.late,r.lost,a.deaths,#a.routes,a.food,a.bandage)
end
local function drill()
    local a,r=ns.apex,ns.ScoreSnapshot()
    if a.death and a.death.recent then
        return "Survival","Review /stempo death. Rehearse an escape before the next dangerous pull.","End three comparable pulls without another death."
    elseif r.ready>=2 and r.kicks<r.ready then
        return "Interrupts","Try /stempo practice. Look for the ready cue before spending Energy.","Respond to the next three ready Kick cues."
    elseif r.overcap>0 then
        return "Combo points","Review a builder at five points with /stempo ghost.","Finish five pulls without building at five."
    elseif r.late>0 or r.seen>10 and r.cap>.08*r.seen then
        return "Energy","Use Momentum to anticipate the tick. Spend before reaching full Energy.","Keep mid-fight capping below 8% on the next five pulls."
    end
    return "Consistency",ns.ScoreTip(r),"Record five comparable kills and compare your best time."
end
-- Goals begin at an explicit checkpoint. Session totals from earlier pulls
-- select the drill but cannot count as progress towards that drill.
local function program(arg)
    local a=ns.apex
    if arg=="off" then a.course=nil return print("Practice goal cleared.") end
    if arg=="start" then
        local title,task,goal=drill()
        a.course={title=title,task=task,goal=goal,count=0,needed=(title=="Interrupts" or title=="Survival") and 3 or 5}
    end
    local q=a.course
    if not q then
        local title,task,goal=drill()
        print(title.."   "..task.."   "..goal.."   /stempo program start")
    else
        print(fmt("%s   %d/%d   %s",q.title,q.count,q.needed,q.done and "Complete. Use /stempo program start for a new goal." or q.goal))
    end
end
function ns.PracticeProgress(f)
    local q=ns.apex.course
    if not q or q.done or f.mixed or f.fights==0 then return end
    if q.title=="Interrupts" then
        if f.ready>0 then q.count=f.kicks==f.ready and q.count+f.ready or 0 end
    elseif q.title=="Energy" then
        if f.seen>=1 then q.count=f.cap<=f.seen*.08 and q.count+1 or 0 end
    elseif q.title=="Combo points" then
        if f.builders>0 then q.count=f.overcap==0 and q.count+1 or 0 end
    elseif f.kills>0 then
        local b=ns.apex.record
        if b then
            if b.id~=q.id then q.count,q.id=0,b.id end
            q.count=q.count+1
        end
    end
    q.count=min(q.count,q.needed)
    q.done=q.count==q.needed
end
local function reviewText()
    local a=ns.apex
    ns.ApexStatus()
    for _,key in ipairs({"strike","backstab","shank","evis","kick","slice","blade","cold","rush"}) do
        local r=a.responses[key]
        if r then print(fmt("%s   %.2fs median   %d samples   %s",line(key),r.median,r.n,
            r.n>=(key=="kick" and 4 or 5) and "Measured" or "Learning")) end
    end
    local w=a.weights
    if w then print(fmt("Last enemy duration   %d samples   Short %d   Expected %d   Long %d",w.n,w[1]-1,w[2]-2,w[3]-1)) end
    for k,v in pairs(a.adjust) do
        if k~="enemy" then print(fmt("Enemy %s   %s %.0f%% of raw model   %d samples",a.adjust.enemy,line(k),100*v.factor,v.n)) end
    end
    local groups={}
    for _,v in ipairs(a.poisons) do
        local key=v.key:match("/(%a+)$")
        local t=groups[key] or {0,0,0}
        groups[key]=t
        t[1],t[2],t[3]=t[1]+v.poison,t[2]+v.total,t[3]+1
    end
    for k,t in pairs(groups) do print(fmt("%s   %.1f%% poison   %d matched meter fights",k,100*t[1]/t[2],t[3])) end
    for name,count in pairs(a.bosses) do print(fmt("%s   %d recognized casts",name,count)) end
    if a.boss then print(a.boss.name.."   "..a.boss.hint) end
    local b=a.record
    if b then print(fmt("%s   Last %.2fs   Best %.2fs   %d similar kills",b.key,b.last,b.seconds,b.count)) end
end
local function xpReview()
    local a=ns.apex
    ns.XPReport()
    local rows,best,slow=ns.ApexRoutes()
    for j=1,min(8,#rows) do
        local r=rows[j]
        print(fmt("%s   ~%.0f XP/h   %d pairs   %.1fs average kill   %.1fs return",r.key,r.rate,r.n,r.fight/r.n,r.gap/r.n))
    end
    if slow then print("Retest "..best.key.." before "..slow.key.." on this route.")
    else print("Compare two types at one level. Each needs four XP pairs over 30 seconds.") end
    print(fmt("Observed breaks   Food %.1fs   Bandage %.1fs   Other or travel %.1fs",a.food,a.bandage,a.other))
    print("XP near a kill can include other rewards. Break estimates end at full health or the next pull, capped at 30s per item.")
end
local function deathReview()
    local d=ns.apex.death
    if not d then return print("No death recorded this session.") end
    print("Last death   Last defense "..line(d.defense)..(d.extra and "   Multiple attackers visible" or ""))
    local r=d.recent
    if r then print(fmt("Last health trend   %.0f%%   ~%.0f health/s lost   ~%.1fs projected remaining",100*r.hp,r.dps,r.ttd))
    else print("No reliable recent health trend.") end
    print(d.defense and "Check the timing of your escape or reset." or "Check defensive cooldowns and potion availability sooner.")
end

ns.ApexCommands={apex=true,lab=true,ghost=true,whatif=true,route=true,death=true,program=true,reportcode=true,
    calibration=true,bandage=true,potion=true}
function ns.ApexCommand(cmd,arg)
    local a=ns.apex
    if cmd=="route" then return xpReview() end
    if cmd=="calibration" then return reviewText() end
    if cmd=="death" then return deathReview() end
    if cmd=="program" then return program(arg) end
    if cmd=="bandage" or cmd=="potion" then
        local id=tonumber(arg)
        local key=cmd=="potion" and "apexPotion" or "apexBandage"
        if arg=="reset" then ns.db[key]=nil
        elseif arg:match("^%d+$") and id and id>=1 and id<1e7 then ns.db[key]=id
        elseif arg~="" then print("Use an item ID or reset.") return end
        print(cmd.."   #"..(ns.db[key] or (cmd=="potion" and 13446 or 14530)))
        return
    end
    if cmd=="reportcode" then return ns.OpenStudio("reportcode",review()) end
    if cmd=="lab" then
        local words={}
        for word in arg:gmatch("%S+") do words[#words+1]=word end
        if setup(words) then ns.OpenStudio("lab") end
        return
    end
    if cmd=="ghost" or cmd=="whatif" then
        local rows=a.last and a.last.rows
        if not rows or #rows==0 then print("Finish a fight with readable suggestions first.") return end
        local idx,alternative=arg:match("^(%d+)%s*(%a*)$")
        if arg=="next" then idx=(a.index or 1)+1
        elseif arg=="back" then idx=(a.index or 1)-1
        elseif arg:match("^%a+$") then alternative=arg end
        a.index=clamp(tonumber(idx) or a.index or 1,1,#rows)
        a.alternate=cmd=="whatif" and alternative~="" and alternative or nil
        return ns.OpenStudio("ghost")
    end
    if arg=="help" then
        print("/stempo apex   hud apex   hud compact   calibration   route   death   program   lab help   ghost   whatif 1 strike   reportcode")
        return
    end
    ns.OpenStudio("apex")
end

function ns.ApexPages(pages,tile)
    local ui=ns.ui
    local rect,button,text=ui.rect,ui.button,ui.text
    local function nav(p,id,label,index,action)
        button(p,id,24+(index-1)*166,428,156,label,action)
    end
    function pages.apexView(p)
        local a=ns.apex
        local b=a.record
        local _,best,slow=ns.ApexRoutes()
        local title,task,goal=drill()
        local q=a.course
        if q then
            title,task,goal=fmt("%s    %d / %d",q.title,q.count,q.needed),q.task,q.done and "Complete. Start another goal when ready." or q.goal
        end
        local n=a.last and #a.last.rows or 0
        tile(p,1,"Personal best",b and fmt("%.2fs",b.seconds) or "—",b and (b.count.." comparable kills") or "Waiting for a full pull")
        tile(p,2,"Session XP per hour",show(ns.XPRate(),"%.0f"),best and "Best route #"..best.key:match("^%d+") or "Includes travel and quests")
        tile(p,3,"Ghost rotation",tostring(n),n>0 and "Last fight" or "Finish a fight to review")
        text(p,24,234,645,"Practice   /   "..title,"gold",16)
        text(p,24,261,655,task,"white",14,33)
        text(p,24,295,655,goal,"muted",14,28)
        if slow then text(p,24,326,655,"Retest "..best.key.." over "..slow.key.."   /stempo route","green",13)
        else text(p,24,326,655,"Review   /stempo route     /stempo calibration     /stempo death","muted",13) end
        button(p,"apexHUD",24,370,160,"Apex HUD","hud apex",ns.db.layoutMode=="apex")
        button(p,"compactHUD",194,370,160,"Compact HUD","hud compact",ns.db.layoutMode=="compact")
        button(p,"minHUD",364,370,160,"Minimal HUD","hud minimal",ns.db.layoutMode=="minimal")
        button(p,"goal",534,370,147,q and not q.done and "Stop goal" or "Start goal",function()
            program(q and not q.done and "off" or "start")
            ns.RefreshStudio()
        end)
        nav(p,"lab","Combat lab",1,"lab")
        nav(p,"ghost","Ghost rotation",2,"ghost")
        nav(p,"route","XP routes",3,"route")
        nav(p,"reportcode","Export report",4,"reportcode")
    end
    local function sub(p,title,back)
        text(p,24,114,534,title,"gold",16,27)
        button(p,"return",562,113,119,"Back",back)
    end
    function pages.labView(p)
        local a,i=ns.apex,scenario()
        local r,err=result(i)
        sub(p,"Combat lab   /   "..a.source,"apex")
        if not r then
            text(p,24,175,655,err or "No comparison available","white",14,45)
            nav(p,"demo","Practice data",1,"lab demo")
            return
        end
        text(p,24,149,657,fmt("Enemies %d    Pulls %d    %.0f HP each    %.0f Energy    %d CP    %.0f%% avoid",
            i.pack or 1,i.pulls or 1,i.hp,i.energy or 100,i.cp or 0,(i.avoid or .08)*100),"muted",13)
        local xs={32,151,304,393,492,588}
        local widths={113,145,81,90,90,84}
        local function row(y,items,color)
            for j,v in ipairs(items) do text(p,xs[j],y,widths[j],v,color,13,23,j>2 and "RIGHT" or "LEFT") end
        end
        row(177,{"Plan","First move","DPS","Time","Clear","Risk"},"gold")
        for j,v in ipairs(r.rows) do
            local y=201+26*(j-1)
            if j%2==1 then rect(p,24,y,657,25,"dark") end
            row(y,{describe(v),line(v.first),fmt("%.1f",v.dps),fmt("%.1fs",v.seconds),pct(v.clear),v.riskKnown and pct(v.risk) or "Unknown"},r.best==v and "green" or "white")
        end
        text(p,24,338,656,"Model pick   "..describe(r.best).."     ·     "..(r.best.riskKnown and fmt("%.0f poison damage    %.0f damage taken",r.best.poisonDamage,r.best.taken) or "Risk unavailable"),"gold",14)
        text(p,24,369,656,"Estimates only. Unknown values use assumptions. Use /stempo lab help for weapons, talents, poisons and opening moves.","muted",13,42)
        nav(p,"pack","Enemies  "..(i.pack or 1),1,"lab pack "..((i.pack or 1)%4+1))
        nav(p,"pulls","Pulls  "..(i.pulls or 1),2,"lab pulls "..((i.pulls or 1)%5+1))
        nav(p,"live","Recent sample",3,"lab live")
        nav(p,"demo","Practice data",4,"lab demo")
    end
    function pages.ghostView(p)
        local a=ns.apex
        local rows=a.last and a.last.rows
        if not rows then return pages.apexView(p) end
        local i=clamp(a.index or 1,1,#rows)
        local r=rows[i]
        sub(p,fmt("Ghost rotation    /    %d of %d    ·    +%.2fs",i,#rows,r.at),"apex")
        rect(p,24,164,657,5,"line")
        rect(p,24,164,math.floor(i/#rows*657),5,"amber")
        text(p,24,185,316,"Suggested","muted",13)
        text(p,359,185,318,"Observed cast","muted",13)
        text(p,24,211,316,line(r.key),"gold",20,32)
        text(p,359,211,318,line(r.actual),r.actual==r.key and "green" or "white",20,32)
        text(p,24,252,656,fmt("%s Energy     %s CP     %s     Next cue forecast   %s",show(r.energy,"%.0f"),show(r.cp,"%.0f"),r.reason,line(r.nextMove)),"muted",14)
        local alternative=a.alternate or (r.actual and r.actual~=r.key and r.actual) or (r.key=="strike" and "evis" or "strike")
        local note="No simulation for this cue. Interrupts, waits and missing data can prevent a comparison."
        if r.model and (r.reason=="BUILD" or r.reason=="SPEND" or r.reason=="HASTE" or r.reason=="BURST") then
            local input=copy(r.model)
            input.first=r.key
            local original=ns.LabRun(input)
            input.first=alternative
            local alt,why=ns.LabRun(input)
            if alt and original then
                note=fmt("Using %s first instead of %s gives %+.1f model DPS and %+.1fs elapsed. Clear chance %s vs %s. This changes only the simulated opening.",
                    line(alternative),line(r.key),alt.dps-original.dps,alt.seconds-original.seconds,pct(alt.clear),pct(original.clear))
            elseif why then note=why.."   Try /stempo whatif "..i.." strike" end
        end
        text(p,24,293,656,"What if    /    "..line(alternative),"gold",15)
        text(p,24,322,656,note,"white",14,75)
        nav(p,"prevCue","Previous",1,"ghost back")
        nav(p,"nextCue","Next",2,"ghost next")
        nav(p,"tryBuilder","Strike first",3,"whatif "..i.." strike")
        nav(p,"trySpend","Finish first",4,"whatif "..i.." evis")
    end
    function pages.reportView(p)
        sub(p,"Anonymous session report","apex")
        text(p,24,164,645,"Copy with Ctrl+C. Only aggregate counts, timing and model estimates are included. Nothing is sent automatically.","white",14,52)
        rect(p,24,236,657,46,"dark")
        p.box:Show()
        p.box:SetText(review())
        if p.box.SetFocus and p.box.HighlightText then p.box:SetFocus() p.box:HighlightText() end
        text(p,24,311,651,"Match compares your casts with suggestions. Next compares a forecast with a later cue. Delay estimates the damage opportunity at full Energy.","muted",14,64)
        nav(p,"review","Show details",1,"scores")
    end
end

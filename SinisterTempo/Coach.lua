local _, ns = ...
local fmt = string.format
local modeLabel = ns.ReportModeLabel

-- Thresholds are heuristics for reviewing visible advice. Timing changes
-- require the pattern on separate comparable pulls, including the latest.
local function enough(seen, duration)
    return seen >= 30 and seen >= duration * 0.8
end

local function timing(r)
    return r.prompted>=2 and enough(r.sliceSeen,r.duration) and r.sliceSeen-r.opening>=30
end
local function capping(r)
    return enough(r.energySeen,r.duration) and r.peakCap>=2 and r.capped>=r.energySeen*0.05
end
local function pooling(r)
    return enough(r.sliceSeen,r.duration) and r.peakPool>=3
end

local function lateOpening(r)
    return enough(r.sliceSeen,r.duration) and r.slice>0
        and r.opening>=math.max(5,r.sliceSeen*0.1)
end

local function pattern(sample,candidate)
    local occurrences,readable=0,0
    for _,v in ipairs(sample) do
        local seen=candidate==capping and v.energySeen or v.sliceSeen
        if enough(seen,v.duration) and (candidate~=timing or seen-v.opening>=30) then
            readable=readable+1
            if candidate(v) then occurrences=occurrences+1 end
        end
    end
    return occurrences,readable
end

local tuningSample
local function tip(fight)
    local r,p=fight.total,fight.setup
    if not p or fight.mixed or fight.partial then return end
    local sample,hits,eligible,test
    -- Prefer the problem seen on more matching pulls. Ties favor refresh
    -- timing, then capped Energy and then intentional pooling.
    for _,candidate in ipairs({timing,capping,pooling,lateOpening}) do
        if candidate(r) and (candidate~=timing or (not p.short and p.margin<0.6 and p.margin==ns.db.margin)) then
            sample=sample or ns.MatchingFights(fight,5)
            local occurrences,readable=pattern(sample,candidate)
            if (candidate~=lateOpening or occurrences>=2) and (not hits or occurrences>hits) then
                test,hits,eligible=candidate,occurrences,readable
            end
        end
    end
    if not test then return end
    local prefix=hits>=2 and fmt("Pattern in %d of %d comparable fights. ",hits,eligible) or ""
    if test==lateOpening then
        return prefix .. fmt("First Slice and Dice after %.1fs of readable time. Check the opener in /stempo timeline before spending on damage.",r.opening)
    end
    if test==timing then
        local action="Check /stempo timeline and repeat this setup before changing the margin."
        if hits>=2 and not p.held then
            local higher=(math.floor(p.margin*10+0.5)+1)/10
            local other=ns.TuningGroups(fight)[higher]
            if other and tuningSample(other,false).cap then
                action="Review your previous margin trials with /stempo tune."
            elseif other then
                action=fmt("Continue testing /stempo margin %.1f and check /stempo tune.",higher)
            else
                action=fmt("Try /stempo margin %.1f instead of %.1f and compare similar fights.",higher,p.margin)
            end
        end
        return prefix .. fmt("%d drops near refresh reminders. %s",r.prompted,action)
    elseif test==capping then
        return prefix .. fmt("Energy stayed capped for up to %.1fs. See /stempo waste for the suggestion at the start.",r.peakCap)
    end
    return prefix .. fmt("Pool Energy lasted up to %.1fs. Check the refresh timing in /stempo timeline.",r.peakPool)
end

function ns.PrintCoach()
    local fight = ns.LastFight()
    local advice = fight and tip(fight)
    if advice then print("Sinister Tempo   " .. advice) end
end

local function lastFight()
    local last = ns.LastFight()
    if not last then print("Sinister Tempo - No completed combat this session.") end
    return last
end

-- A highlight names the suggestion at the start of a streak or immediately
-- before an observed drop. A change of recommendation is never a cast.
local function moment(row)
    if not row then return end
    local at=fmt("+%.1fs",row.at)
    local shown=row.spell and (row.spell.." ("..(ns.L[row.reason] or row.reason)..")") or "unknown"
    if row.kind=="first" then
        print(fmt("%s   %s   First observed Slice and Dice",at,modeLabel(row.mode)))
    elseif row.kind=="drop" then
        print(fmt("%s   %s   Slice and Dice dropped   Previous suggestion   %s   /stempo replay drop %d",at,modeLabel(row.mode),shown,row.index))
    else
        local label=row.kind=="cap" and "Energy capped" or "Pool Energy"
        print(fmt("%s to +%.1fs   %s   %s   At start   %s",at,row.at+row.seconds,modeLabel(row.mode),label,shown))
    end
end

function ns.Timeline()
    local fight=lastFight()
    if not fight then return end
    local e,rows=fight.events,{}
    for _,key in ipairs({"first","cap","pool"}) do if e[key] then rows[#rows+1]=e[key] end end
    for _,drop in ipairs(e.drops) do rows[#rows+1]=drop end
    if #rows==0 then return print("Sinister Tempo - No readable highlights in the last fight.") end
    table.sort(rows,function(a,b)
        return a.at<b.at or (a.at==b.at and a.kind<b.kind)
    end)
    print(fmt("Sinister Tempo - Timeline   %s   %.1fs   Longest cap and pool   Drops shown %d/%d",
        fight.modes,fight.total.duration,#e.drops,fight.total.drops))
    for _,row in ipairs(rows) do moment(row) end
end

function ns.Waste()
    local fight=lastFight()
    if not fight then return end
    local r,e=fight.total,fight.events
    print(fmt("Sinister Tempo - Resource review   %s   %.1fs",fight.modes,r.duration))
    if r.energySeen>0 then
        print(fmt("Energy capped   %.1fs of %.1fs readable (%.1f%%)   Longest %.1fs",
            r.capped,r.energySeen,100*r.capped/r.energySeen,r.peakCap))
        moment(e.cap)
    else print("Energy capped   Unknown") end
    if r.sliceSeen>0 then
        print(fmt("Slice and Dice   Opening %.1fs   Later gaps %.1fs   Drops %d   Readable %.1fs",
            r.opening,math.max(0,r.sliceSeen-r.slice-r.opening),r.drops,r.sliceSeen))
        moment(e.drops[#e.drops])
    else print("Slice and Dice   No readable timing samples.") end
    if r.pool>0 then
        print(fmt("Pool Energy shown for %.1fs. This can be intentional.",r.pool))
        moment(e.pool)
    end
end

function ns.Review()
    local fight = lastFight()
    if not fight then return end
    local r = fight.total
    print(fmt("Sinister Tempo - Fight review   %s   %.1fs",fight.modes,r.duration))
    if fight.setup and not fight.mixed then print(ns.SetupLabel(fight.setup)) end
    if r.sliceSeen > 0 then
        print(fmt("Slice and Dice   %.1f%% uptime over %.1fs readable   Opening %.1fs   Later gaps %.1fs   Drops %d",
            100*r.slice/r.sliceSeen, r.sliceSeen, r.opening, math.max(0,r.sliceSeen-r.opening-r.slice), r.drops))
        local sustain = r.sliceSeen-r.opening
        if sustain > 0 and r.slice > 0 then
            print(fmt("After first observed buff   %.1f%% over %.1fs readable",100*r.slice/sustain,sustain))
        else
            print("No active buff observed in readable time.")
        end
    else
        print(fight.setup and fight.setup.short and not fight.mixed and "Slice and Dice   Not tracked in short fights."
            or "Slice and Dice   Unknown")
    end
    if r.energySeen > 0 then
        print(fmt("Energy capped   %.1fs of %.1fs readable   Longest %.1fs",r.capped,r.energySeen,r.peakCap))
    else print("Energy capped   Unknown") end
    local shown = r.rotation+r.client+r.guide
    if shown > 0 then
        print(fmt("Pool Energy shown   %.1fs of %.1fs   Longest %.1fs",r.pool,shown,r.peakPool))
    else print("No suggestions shown.") end
    moment(fight.events.cap)
    moment(fight.events.drops[#fight.events.drops])
    if fight.partial then
        print("Partial fight. Comparisons and coaching resume after a complete fight.")
    elseif fight.mixed then
        print("Setup changed during combat. Use /stempo compare for time by mode.")
    else
        local advice = tip(fight)
        if advice then print("Tip   " .. advice)
        elseif not enough(r.energySeen,r.duration) and not enough(r.sliceSeen,r.duration) then
            print("Limited readable time. Coaching needs at least 30 seconds and 80% coverage.")
        end
    end
end

function ns.Decisions()
    local entries, active = ns.RecentDecisions()
    if not entries or #entries == 0 then return print("Sinister Tempo - No recent combat suggestions.") end
    print("Sinister Tempo - Suggestions in " .. (active and "current" or "last") .. " combat   Seconds from start")
    for _, row in ipairs(entries) do
        print(fmt("+%.1fs   %s   %s   %s   %s", row.time,modeLabel(row.mode),row.spell,ns.L[row.reason] or row.reason,
            ns.DecisionText(row.key,row.reason,row.detail)))
    end
end

local function validName(name)
    return type(name)=="string" and #name<=24 and name:match("^[a-z0-9_-]+$")
end

function ns.SetupLabel(p)
    return fmt("%s   %s   %s%s",p.encounter or "Untagged",ns.L["strategy_"..(p.strategy or "balanced")],
        p.dagger and "Daggers" or "Standard",p.weapon and (" / "..p.weapon) or "") .. ns.HoldLabel(p)
end

function ns.FightLabel(key,arg)
    local label=key=="encounter" and "Encounter" or "Weapon setup"
    if arg~="" then
        if InCombatLockdown() then return print(ns.L.COMBAT) end
        if arg=="clear" then ns.db[key]=nil
        elseif validName(arg) then ns.db[key]=arg
        else return print("Use 1–24 letters (a-z), digits, hyphens or underscores.") end
    end
    print("Sinister Tempo - "..label.."   "..(ns.db[key] or "Untagged").."   /stempo "..key.." clear")
end

-- References contain only a small, fixed set of aggregates from a single
-- completed fight. Selecting a profile never overwrites these values.
local function reference(fight)
    local r,p = fight.total,fight.setup
    return {version=2,goal=p.goal,adaptive=p.adaptive or false,autoFinish=p.autoFinish or false,held=p.held or false,burstOnly=p.burstOnly or false,forecasting=p.forecasting or false,strategy=p.strategy,encounter=p.encounter,weapon=p.weapon,mode=fight.mode,threshold=p.threshold,blade=p.blade,rush=p.rush,
        cold=p.cold,kick=p.kick,heals=p.heals==true,survival=p.survival==true,assist=p.assist,short=p.short,dagger=p.dagger,cleave=p.cleave,burst=p.burst,margin=p.margin,
        duration=r.duration, sliceSeen=r.sliceSeen, slice=r.slice, opening=r.opening, drops=r.drops,
        energySeen=r.energySeen, capped=r.capped, shown=r.shown or (r.rotation+r.client+r.guide), pool=r.pool}
end

local modes={Normal=true,Leveling=true,Pack=true,Boss=true}
local function valid(r)
    if type(r)~="table" or (r.version~=1 and r.version~=2) then return false end
    if (r.encounter~=nil and not validName(r.encounter)) or (r.weapon~=nil and not validName(r.weapon)) then return false end
    if r.strategy~=nil and r.strategy~="balanced" and r.strategy~="cleave" and r.strategy~="finish" then return false end
    if r.held~=nil and type(r.held)~="boolean" then return false end
    if r.burstOnly~=nil and (type(r.burstOnly)~="boolean" or (r.burstOnly and not r.held)) then return false end
    if r.goal~=nil and r.goal~="xp" and r.goal~="safe" and r.goal~="dps" then return false end
    if r.autoFinish~=nil and type(r.autoFinish)~="boolean" then return false end
    if r.adaptive~=nil and type(r.adaptive)~="boolean" then return false end
    if r.forecasting~=nil and type(r.forecasting)~="boolean" then return false end
    if r.heals~=nil and type(r.heals)~="boolean" then return false end
    if r.survival~=nil and type(r.survival)~="boolean" then return false end
    if r.version==2 then
        if not modes[r.mode] then return false end
        if r.short then
            if r.threshold~=2 and r.threshold~=3 and r.threshold~=4 then return false end
        elseif r.threshold~=0 then return false end
        for _,key in ipairs({"blade","rush","cold","kick","assist"}) do
            if type(r[key])~="boolean" then return false end
        end
    end
    for _,key in ipairs({"short","dagger","cleave","burst"}) do
        if type(r[key])~="boolean" then return false end
    end
    for _,key in ipairs({"duration","margin","sliceSeen","slice","opening","drops","energySeen","capped","shown","pool"}) do
        local n = r[key]
        if type(n)~="number" or not (n>=0 and n<math.huge) then return false end
    end
    local limit = r.duration + 0.0001
    return r.duration>0 and r.margin>=0.1 and r.margin<=0.6 and r.drops==math.floor(r.drops)
       and r.sliceSeen<=limit and r.energySeen<=limit and r.shown<=limit
       and r.slice+r.opening<=r.sliceSeen+0.0001 and r.capped<=r.energySeen and r.pool<=r.shown+0.0001
end

-- Store a small allowlist of simple values. Rebuild each row on login,
-- even if the input table contains additional or self-referential keys.
local historyLimit=30
local function summary(r)
    if not valid(r) or r.version~=2 or not r.strategy or (r.energySeen==0 and r.sliceSeen==0) then return end
    for _,key in ipairs({"peakPool","peakCap","prompted"}) do
        local n=r[key]
        if type(n)~="number" or not (n>=0 and n<math.huge) then return end
    end
    if r.peakCap>r.capped+0.0001 or r.peakPool>r.pool+0.0001
       or r.prompted>r.drops or r.prompted~=math.floor(r.prompted) then return end
    if r.initialCap~=nil or r.midCap~=nil then
        if type(r.initialCap)~="number" or type(r.midCap)~="number"
           or not (r.initialCap>=0 and r.midCap>=0 and r.initialCap+r.midCap<=r.capped+0.0001) then return end
    end
    local copy=reference({setup=r,total=r,mode=r.mode})
    copy.initialCap,copy.midCap=r.initialCap,r.midCap
    copy.peakCap,copy.peakPool,copy.prompted=r.peakCap,r.peakPool,r.prompted
    return copy
end

function ns.InitReports()
    local db=ns.db
    for _,key in ipairs({"encounter","weapon"}) do
        if not validName(db[key]) or db[key]=="clear" then db[key]=nil end
    end
    ns.priorReports={}
    local saved=db.savedHistory
    db.savedHistory=nil
    if type(saved)~="table" then return end
    local cleaned={}
    for i=1,historyLimit do
        local r=summary(saved[i])
        if r then
            cleaned[#cleaned+1]=r
            local list=ns.priorReports[r.mode] or {}
            ns.priorReports[r.mode]=list
            if #list<24 then list[#list+1]={setup=r,total=r,mode=r.mode,restored=true} end
        end
    end
    if #cleaned>0 then db.savedHistory=cleaned end
end

function ns.SaveSummary(fight)
    local row,r=reference(fight),fight.total
    row.peakCap,row.peakPool,row.prompted=r.peakCap,r.peakPool,r.prompted
    row.initialCap,row.midCap=r.initialCap,r.midCap
    row=summary(row)
    if not row then return end
    local saved=ns.db.savedHistory or {}
    table.insert(saved,1,row)
    if #saved>historyLimit then
        local evicted=table.remove(saved)
        local prior=ns.priorReports[evicted.mode]
        if prior and #prior>0 and prior[#prior].total==evicted then table.remove(prior) end
    end
    ns.db.savedHistory=saved
end

function ns.HistoryCommand(arg)
    local db=ns.db
    if arg=="saved" then
        local list=db.savedHistory or {}
        print(fmt("Sinister Tempo - Saved summaries %d/%d   Saving %s   Newest first",#list,historyLimit,db.saveHistory and "on" or "off"))
        for i,r in ipairs(list) do
            local snd=r.sliceSeen>0 and fmt("%.1f%%",100*r.slice/r.sliceSeen) or "unknown"
            local cap=r.energySeen>0 and fmt("%.1f%%",100*r.capped/r.energySeen) or "unknown"
            print(fmt("#%d   %s   %s   %.1fs   SnD %s   Capped %s",i,modeLabel(r.mode),ns.SetupLabel(r),r.duration,snd,cap))
        end
        return
    end
    if InCombatLockdown() then return print(ns.L.COMBAT) end
    if arg=="clear" then
        db.savedHistory,ns.priorReports=nil,{}
        if ns.ClearScores then ns.ClearScores() end
        return print("Sinister Tempo - Cleared saved summaries. Session and baselines are unchanged.")
    end
    if arg=="save on" or arg=="save off" then
        ns.SetHistorySaving(arg=="save on")
        return print(db.saveHistory and "Sinister Tempo - Saving up to 30 eligible fight summaries on this character."
            or "Sinister Tempo - Saving off. Older summaries excluded. Use /stempo history clear to erase them.")
    end
    print(ns.L.archiveHelp)
end

local function comparable(report)
    local fight
    if report then
        fight=ns.ReportFight()
        if not fight then return print("Sinister Tempo - No completed combat matching this mode and labels.") end
    else fight=lastFight() end
    if not fight then return end
    if fight.partial then return print("Sinister Tempo - Partial fight. Finish a full fight before comparing.") end
    if fight.mixed then return print("Sinister Tempo - Finish a fight with one setup before comparing.") end
    if not fight.setup or fight.total.duration<=0 or (fight.total.energySeen==0 and fight.total.sliceSeen==0) then
        return print("Sinister Tempo - No readable combat metrics for that fight.")
    end
    return fight
end

-- Rates use each metric's own readable seconds. Exclude a low-coverage
-- metric independently, and keep counts and per-fight peaks unweighted.
local function uptime(r)
    if r.sliceSeen>=0.8*r.duration then return 100*r.slice/r.sliceSeen,r.sliceSeen end
end
local function sustained(r)
    local n=r.sliceSeen-r.opening
    if r.sliceSeen>=0.8*r.duration and n>0 then return 100*r.slice/n,n end
end
local function capTime(r)
    if r.energySeen>=0.8*r.duration then return 100*r.capped/r.energySeen,r.energySeen end
end

local function weightedRate(rows,metric)
    local sum,seconds=0,0
    for _,r in ipairs(rows) do
        local pct,weight=metric(r)
        if pct then
            seconds=seconds+weight
            sum=sum+pct*weight
        end
    end
    if seconds==0 then return "n/a" end
    return fmt("%.1f%% (%.0fs)",sum/seconds,seconds)
end

-- A player-requested review of the current setup. Unlike a post-pull
-- tip, a recurring pattern need not have happened on the latest pull.
local focusTopics={
    {test=timing,name="Slice and Dice refresh",replay="drop",
        action="Check whether you can refresh before the buff expires."},
    {test=capping,name="Capped Energy",replay="cap",
        action="Look for a chance to spend Energy before reaching the cap."},
    {test=lateOpening,name="Late Slice and Dice opener",
        action="Check when the first combo point can start Slice and Dice."},
    {test=pooling,name="Long Energy pool",replay="pool",
        action="Check whether the wait protected a refresh. Pooling can be intentional."},
}

-- Never bridge gaps between pulls. Count only observed intervals and
-- treat legacy summaries without a cap breakdown as unclassified.
local function batch(group,first,last,long)
    local b={n=0,seen=0,cap=0,initial=0,mid=0,peak=0,hits=0,split=0}
    for i=first,math.min(last,#group) do
        local r=group[i].total
        if r.energySeen>=0.8*r.duration and (not long or r.energySeen>=30) then
            b.n=b.n+1
            b.seen=b.seen+r.energySeen
            b.cap,b.peak=b.cap+r.capped,math.max(b.peak,r.peakCap)
            if r.midCap then
                b.split=b.split+1
                b.initial,b.mid=b.initial+r.initialCap,b.mid+r.midCap
                if r.midCap>=math.max(1,0.05*r.energySeen) then b.hits=b.hits+1 end
            end
        end
    end
    b.rate=b.seen>0 and 100*b.cap/b.seen or nil
    b.qualified=b.n>=5 and b.seen>=60
    return b
end

-- The two windows never overlap and rates use readable
-- seconds, so a brief pull cannot outweigh a longer comparable one.
local function color(hex,text) return "|cff"..hex..text.."|r" end
local function section(text) print(color("fff569",text)) end
local function field(name,value,hex)
    print(name.."   "..color(value and (hex or "ffffff") or "999999",value or "Unavailable"))
end
local function percent(n) return n and fmt("%.1f%%",n) end

local function insightSample(group,short,first,last)
    local b=batch(group,first,last,not short)
    b.time,b.buff,b.buffSeen,b.drops,b.pool=0,0,0,0,0
    b.count,b.all,b.read,b.lowBuilders,b.builderPulls=0,{},0,0,0
    local kicks={fights=0}
    b.interrupts=kicks
    for i=first,math.min(last,#group) do
        local r=group[i].total
        if group[i].interrupts then
            kicks.fights=kicks.fights+1
            for key,n in pairs(group[i].interrupts) do kicks[key]=(kicks[key] or 0)+n end
        end
        if group[i].lowBuilders then
            b.lowBuilders=b.lowBuilders+group[i].lowBuilders
            b.builderPulls=b.builderPulls+1
        end
        b.time,b.read=b.time+r.duration,b.read+r.energySeen
        b.count=b.count+1
        b.all[b.count]=r
        if not short and enough(r.sliceSeen,r.duration) then
            b.buffSeen,b.buff=b.buffSeen+r.sliceSeen,b.buff+r.slice
            b.drops,b.pool=b.drops+r.drops,b.pool+r.pool
        end
    end
    if not short then b.qualified=b.n>=2 and b.seen>=60 end
    return b
end

local L=ns.L
L.sessionFocus="Session focus · %s · %s in %d of %d eligible fights. %s"
L.sessionFinish="Builder after a Finish prompt"
L.sessionFinishAction="At 15% target health or less, check for Finish before adding another builder."
L.sessionKick="Unmatched Kick prompt"
L.sessionKickAction="Watch for Interrupt and Kick while the target is still casting."

-- Rank by distinct affected pulls. A tie keeps the existing Insights order.
local function opportunities(b,short,sessionGroup)
    local ranked={}
    local function add(topic,n,seen)
        if n>=2 then
            ranked[#ranked+1]={topic=topic,hits=n,eligible=seen,order=#ranked+1}
        end
    end
    for _,topic in ipairs(focusTopics) do
        local n,seen=0,0
        if topic.test==capping then
            if b.qualified then n,seen=b.hits,b.split end
        elseif not short then
            n,seen=pattern(b.all,topic.test)
        end
        add(topic,n,seen)
    end
    if sessionGroup then
        local fight=sessionGroup[1]
        if fight.mode=="Leveling" then
            add({name=L.sessionFinish,action=L.sessionFinishAction},b.builderPulls,b.count)
        end
        if fight.setup.kick then
            -- A prompt without a matched response cannot prove a failed interrupt.
            local unmatched,prompted=0,0
            for i=1,b.count do
                local k=sessionGroup[i].interrupts
                if k and k.ready>0 then
                    prompted=prompted+1
                    if k.ready>k.responses then unmatched=unmatched+1 end
                end
            end
            add({name=L.sessionKick,action=L.sessionKickAction},unmatched,prompted)
        end
    end
    table.sort(ranked,function(a,b)
        if a.hits==b.hits then return a.order<b.order end
        return a.hits>b.hits
    end)
    return ranked
end

function ns.SessionCoaching()
    local group,fight=ns.ReportGroup()
    -- ReportGroup appends older saved summaries after this session's pulls.
    local count=0
    for i=1,math.min(12,#group) do
        if group[i].restored then break end
        count=i
    end
    if count<2 then return end
    local short=fight.setup.short
    local ranked=opportunities(insightSample(group,short,1,count),short,group)
    for i=1,math.min(3,#ranked) do
        local row=ranked[i]
        print(fmt(L.sessionFocus,modeLabel(fight.mode),row.topic.name,row.hits,row.eligible,row.topic.action))
    end
end

local function reviewLink(fight,topic)
    if fight~=ns.LastFight() then return end
    local r=fight.total
    if topic.test==capping then
        local cap=fight.events.cap
        if not r.midCap or r.midCap<math.max(1,r.energySeen*0.05)
           or r.energySeen<0.8*r.duration or not cap or not cap.mid then return end
    elseif not topic.test(r) then return end
    if topic.test==lateOpening then return "/stempo timeline" end
    if ns.ReplayHighlight(topic.replay) then return "/stempo replay "..topic.replay end
end

local reportModes={boss="Boss",pack="Pack",level="Leveling"}
-- Shared by the chat report and the panel. Neither view changes the live setup.
function ns.InsightData(arg)
    local group,fight=ns.ReportGroup(reportModes[arg])
    if not fight then return end
    local p=fight.setup
    local b=insightSample(group,p.short,1,12)
    local old=insightSample(group,p.short,13,24)
    local best=opportunities(b,p.short)[1]
    local topic=best and best.topic
    local action
    if topic then
        action=topic.test==capping and "Reduce mid-combat Energy capping." or topic.action
    elseif not b.qualified and b.buffSeen<60 then
        action="Collect more readable fights before changing the rotation."
    elseif b.split<2 and p.short then
        action="More fights with a cap breakdown are needed."
    else
        action="No recurring issue in the readable fights."
    end
    local title=fmt("Combat Rogue · %s",modeLabel(fight.mode))
    local seconds=math.floor(b.time+0.5)
    local summary=fmt("%d comparable %s · %dm %02ds",b.count,b.count==1 and "fight" or "fights",
        math.floor(seconds/60),seconds%60)
    local evidence=topic and fmt("Observed in %d of %d eligible fights.",best.hits,best.eligible)
    if not topic and fight.mode=="Leveling" and b.builderPulls>=2 then
        action=L.sessionFinishAction
        evidence=fmt("A builder followed a ready Eviscerate prompt in %d pulls this session.",b.builderPulls)
    end
    local link=topic and reviewLink(fight,topic)
    local prior=b.qualified and old.qualified and old.rate or nil
    local delta=prior and prior-b.rate
    if delta and math.abs(delta)<0.05 then delta=0 end
    return {sample=b,prior=prior,delta=delta,setup=p,mode=fight.mode,title=title,
        summary=summary,action=action,evidence=evidence,link=link},fight
end

-- Compare the active setup with a single adjacent change. Use only
-- classified mid-combat caps. A full Energy bar at pull is normal.
tuningSample=function(rows,short)
    local b={count=0,energy=0,mid=0,hits=0,seen=0,buff=0,drops=0}
    for _,r in ipairs(rows or {}) do
        local after=r.sliceSeen-r.opening
        if r.midCap and r.energySeen>=0.8*r.duration and
           (short or (enough(r.sliceSeen,r.duration) and after>=30)) then
            b.count=b.count+1
            b.energy,b.mid=b.energy+r.energySeen,b.mid+r.midCap
            if short then
                if r.midCap>=math.max(1,0.05*r.energySeen) then b.hits=b.hits+1 end
            else
                b.seen,b.buff,b.drops=b.seen+after,b.buff+r.slice,b.drops+r.drops
                if timing(r) then b.hits=b.hits+1 end
            end
            if b.count==12 then break end
        end
    end
    if b.count>=(short and 5 or 3) and b.energy>=60 then
        b.cap=100*b.mid/b.energy
        if not short then
            b.uptime=100*b.buff/b.seen
            b.losses=b.drops/b.seen
        end
    end
    return b
end

local function tuningLine(short,value,b)
    local setting=short and fmt("%d CP",value) or fmt("%.1fs margin",value)
    local cap=fmt("%s   %d fights   %.0fs tracked   Mid-combat cap %.1f%%",setting,b.count,b.energy,b.cap)
    if short then return cap end
    return cap..fmt("   SnD after opener %.1f%%   %.1f drops/min",b.uptime,60*b.losses)
end

-- A comparison is a reason to try a setting, never a DPS estimate.
-- Require a three-point difference with no regression on the other
-- measured outcomes. Keep temporary cooldown holds out of tuning.
local function tuningAdvice(fight)
    if not fight then return nil,"No comparable fights for the active setup and labels." end
    local p=fight.setup
    if p.autoFinish then return nil,"Lock the threshold before comparing fixed finisher trials." end
    if p.held then return nil,"Tuning is paused during Hold." end
    local short=p.short
    local key=short and "threshold" or "margin"
    local known=ns.book and ns.book.known
    if not known or not known[short and "evis" or "slice"] then
        return nil,short and "Tuning needs Eviscerate." or "Tuning needs Slice and Dice."
    end
    local groups=ns.TuningGroups(fight)
    local value=p[key]
    local current=tuningSample(groups[value],short)
    if not current.cap then
        local need=short and "Each threshold needs 5 fights and 60 seconds of readable Energy data."
            or "Each margin needs 3 fights with 30 readable seconds each after the opener."
        return nil,fmt("%s Minimum coverage is 80%%. So far, %d qualifying fights and %.0fs of Energy data.",
            need,current.count,current.energy)
    end

    local best,choice,score,compared,tradeoff
    for _,direction in ipairs({-1,1}) do
        local nextValue=short and value+direction or (math.floor(value*10+0.5)+direction)/10
        if groups[nextValue] then
            local other=tuningSample(groups[nextValue],short)
            if other.cap then
                local saved=current.cap-other.cap
                local gain=short and 0 or other.uptime-current.uptime
                compared=true
                local stable=short and current.hits>=2 or (not short and other.losses<=current.losses+1e-9)
                local change=math.max(saved,gain)
                if not short and change>=3 and (not stable or saved< -1e-9 or gain< -1e-9) then
                    tradeoff=tuningLine(short,nextValue,other)
                end
                if stable and saved>=-1e-9 and gain>=-1e-9 and change>=3-1e-9 and (not score or change>score) then
                    best,choice,score=other,nextValue,change
                end
            end
        end
    end
    local evidence=tuningLine(short,value,current)
    local reason
    if best then
        reason=tuningLine(short,choice,best)
    elseif not short and not tradeoff and value<0.6 and current.hits>=2 then
        -- A first experiment is reasonable after repeated drops close to
        -- a refresh prompt. Do not contradict an existing comparison.
        local higher=(math.floor(value*10+0.5)+1)/10
        local other=tuningSample(groups[higher],false)
        if not other.cap then
            choice=higher
            local note=other.count==0 and "The higher margin is untested."
                or fmt("The higher margin needs %d more qualifying fights.",3-other.count)
            reason=fmt("At least two drops near refresh reminders in %d of %d fights. %s",current.hits,current.count,note)
        end
    end
    if not choice then
        if tradeoff then return nil,tradeoff.."   Keep your margin. Another metric got worse.",evidence end
        if compared then return nil,"Keep your current setting. No clear improvement across comparable pulls.",evidence end
        local hint=short and "A comparison needs 5 fights and 60 tracked seconds at a neighboring threshold."
            or "A comparison needs 3 qualifying fights at a neighboring margin."
        return nil,hint,evidence
    end
    local function command(v)
        return "/stempo "..key.." "..(short and tostring(v) or fmt("%.1f",v))
    end
    return "Try "..command(choice).."     Undo with "..command(value),reason,evidence
end

local function printTuning(fight,onlyTrial)
    local trial,reason,evidence=tuningAdvice(fight)
    if onlyTrial and not trial then return end
    if not fight then return print("Sinister Tempo   "..reason) end
    section("PERSONAL TUNING")
    print(modeLabel(fight.mode).."   "..ns.SetupLabel(fight.setup))
    if evidence then print(evidence) end
    print(reason)
    if trial then
        print(color("53e9ff",trial))
        if not fight.setup.encounter then print("Untagged pulls can differ. Use /stempo encounter NAME to group similar pulls.") end
        print(fight.setup.short and "No changes made. The threshold applies to short fights only."
            or "No changes made. The reaction margin applies across presets.")
    end
end

function ns.Tune()
    if ns.replayStep then return print("End replay with /stempo replay off before checking the active setup.") end
    local _,fight=ns.ReportGroup()
    printTuning(fight,false)
end

function ns.Insights(arg)
    local compact=arg=="short"
    if not reportModes[arg] and arg~="" and not compact then return print(ns.L.insightsHelp) end
    local d,fight=ns.InsightData(arg)
    if not d then return print("No complete fights for this setup and labels.") end
    local b,p,title,summary=d.sample,d.setup,d.title,d.summary
    local action,evidence,link=d.action,d.evidence,d.link
    print(color("ffd100","Sinister Tempo · Combat Insights"))
    if compact then
        print(title.." · "..summary)
        field("Energy capped",percent(b.rate))
        print(color("ffb347",action)..(evidence and " "..evidence or ""))
        if link then print(color("53e9ff",link)) end
        return
    end
    print(color("a08040","--------------------------------"))
    print(title)
    print(summary)
    section("ENERGY MANAGEMENT")
    field("Energy capped",percent(b.rate))
    local prior=d.prior
    field("Previous average",percent(prior))
    if prior then
        local delta=d.delta
        field(delta<0 and "Regression" or "Improvement",fmt("%+.1f pp",delta),
            delta<0 and "ff6961" or delta>0 and "66ef88" or "ffffff")
    else field("Improvement") end
    field("Longest cap",b.rate and fmt("%.1fs",b.peak))
    field("Opening / mid-combat",b.split>0 and fmt("%.1fs / %.1fs",b.initial,b.mid))
    local k=b.interrupts
    if p.kick and k.fights>0 then
        section("INTERRUPTS")
        field("Fights with session data",fmt("%d of %d",k.fights,b.count))
        field("Actionable Kick prompts",tostring(k.ready))
        if p.heals then
            field("Healing cast prompts",tostring(k.healing))
            if k.healMatches and k.healing+k.energy+k.cooldown>0 then
                field("Ready heals without a matched Kick",tostring(k.healing-k.healMatches))
                field("Heals limited by Energy",tostring(k.energy))
                field("Heals limited by cooldown",tostring(k.cooldown))
                print("Counts use visible target casts. A matched Kick does not confirm an interrupt.")
            end
            field("Switch warnings",tostring(k.switches))
        end
        if p.forecasting then field("Energy reservations",tostring(k.reserves)) end
        field("Kick casts observed",tostring(k.casts))
        field("Average response",k.responses>0 and fmt("%.2fs (%d matched)",k.seconds/k.responses,k.responses))
        if fight.mode=="Leveling" and k.responses>=5 and (k.timedPulls or 0)>=3 then
            field("Past reaction margin",fmt("%d of %d matched Kicks",k.late,k.responses))
            if k.late>k.responses/2 and p.margin<0.6 and p.margin==ns.db.margin
                and ns.db.preset=="normal" and ns.db.fight=="level" and not ns.replayStep then
                field("Optional timing trial",fmt("/stempo margin %.1f   Applies to all presets.",p.margin+0.1),"53e9ff")
            end
        end
        field("Energy recheck after Kick",k.rechecks>0 and fmt("%.2fs",k.recovery/k.rechecks))
        if fight==ns.LastFight() and ns.ReplayHighlight("heal") then field("Review heal","/stempo replay heal","53e9ff") end
    end
    section("ROTATION")
    field("Strategy",ns.L["strategy_"..(p.strategy or "balanced")]..ns.HoldLabel(p))
    field("Finisher threshold",p.autoFinish and "Adaptive" or p.short and fmt("%d CP",p.threshold) or "Builder dependent")
    field("Reaction margin",fmt("%.1fs",p.margin))
    if fight.mode=="Leveling" and b.lowBuilders>0 then
        field("Builders during low-health Finish",fmt("%d in %d pulls this session",b.lowBuilders,b.builderPulls))
    end
    if not p.short then
        field("Slice and Dice uptime",b.buffSeen>0 and percent(100*b.buff/b.buffSeen))
        field("Observed drops",b.buffSeen>0 and tostring(b.drops))
        field("Pool Energy",b.buffSeen>0 and fmt("%.1fs",b.pool))
    end
    section("PRIMARY OPPORTUNITY")
    print(color("ffb347",action))
    if evidence then print(evidence) end
    field("Energy data coverage",percent(100*b.read/b.time))
    if not p.short then field("Buff coverage used",percent(100*b.buffSeen/b.time)) end
    if link then section("REVIEW") print(color("53e9ff",link)) end
    if arg=="" and not ns.replayStep then printTuning(fight,true) end
    print(color("a08040","--------------------------------"))
end

function ns.LevelFocus()
    local group=ns.ReportGroup("Leveling",true)
    local b=batch(group,1,12)
    print(fmt("Leveling   %d comparable short pulls   %.1fs readable",b.n,b.seen))
    if not b.qualified then
        return print("Need five pulls and 60 readable seconds with at least 80% Energy coverage per pull.")
    end
    print(fmt("Energy capped %.1f%%   Opening %.1fs   Mid-combat %.1fs   Unclassified %.1fs",
        b.rate,b.initial,b.mid,math.max(0,b.cap-b.initial-b.mid)))
    if b.hits>=2 then
        print(fmt("Focus   Reduce mid-combat Energy capping. Observed in %d of %d classified pulls.",b.hits,b.split))
    elseif b.split<2 then print("Insufficient cap breakdown for coaching.")
    else print("No recurring mid-combat cap. Starting at full Energy is normal.") end
end

function ns.Focus()
    local fight=comparable(true)
    if not fight then return end
    local rows=ns.MatchingFights(fight,5,30,true)
    print(fmt("Sinister Tempo · Combat Focus   %s   %s",modeLabel(fight.mode),ns.SetupLabel(fight.setup)))
    print(fmt("%d matching %s within 20%% of %.1fs. Each metric needs 30s and 80%% readable time.",
        #rows,#rows==1 and "fight" or "fights",fight.total.duration))
    if not fight.setup.encounter then print("Use /stempo encounter NAME to group similar pulls.") end
    local best,hits,eligible,coverage=nil,1,0,0
    for _,topic in ipairs(focusTopics) do
        if not fight.setup.short or topic.test==capping then
            local n,seen=pattern(rows,topic.test)
            coverage=math.max(coverage,seen)
            if n>hits then best,hits,eligible=topic,n,seen end
        end
    end
    if coverage<2 then return print("Need at least two comparable fights with readable data.") end
    local function coveredRate(metric)
        return weightedRate(rows,function(r)
            local value,seen=metric(r)
            if seen and seen>=30 then return value,seen end
        end)
    end
    if not fight.setup.short then print("Slice and Dice uptime   "..coveredRate(uptime)) end
    local peak=0
    for _,r in ipairs(rows) do
        if enough(r.energySeen,r.duration) then peak=math.max(peak,r.peakCap) end
    end
    local capped=coveredRate(capTime)
    print("Energy capped   "..capped..(capped~="n/a" and fmt("   Longest %.1fs",peak) or ""))
    if not best then return print("No recurring issue in the readable fights.") end
    print(fmt("Focus   %s   %d of %d readable fights. %s",best.name,hits,eligible,best.action))
    -- Never link a saved aggregate or a different pull to the live replay.
    if fight==ns.LastFight() and best.test(fight.total) then
        if best.replay and ns.ReplayHighlight(best.replay) then
            print("Review the latest fight with /stempo replay "..best.replay)
        elseif best.test==lateOpening then print("Review the latest opener with /stempo timeline") end
    end
end

-- A trial compares both metrics on the SAME subset, unlike the display
-- rows above which can have different coverage for each measurement.
local function trialRates(rows)
    local n,buff,seen,cap,energy=0,0,0,0,0
    for _,r in ipairs(rows or {}) do
        if enough(r.sliceSeen,r.duration) and enough(r.energySeen,r.duration) then
            n=n+1
            buff,seen=buff+r.slice,seen+r.sliceSeen
            cap,energy=cap+r.capped,energy+r.energySeen
        end
    end
    if n>=3 then return 100*buff/seen,100*cap/energy,n end
end

local function suggestTrial(f,groups)
    local p=f.setup
    if not p.encounter or p.short or p.held or not enough(f.total.sliceSeen,f.total.duration)
       or not enough(f.total.energySeen,f.total.duration) then return end
    local up,cap,n=trialRates(groups[p.strategy])
    if not up then return end
    local best,score,choice
    for _,key in ipairs({"balanced","cleave","finish"}) do
        if key~=p.strategy and (key~="cleave" or p.blade) then
            local otherUp,otherCap,count=trialRates(groups[key])
            if otherUp then
                local gain,saved=otherUp-up,cap-otherCap
                -- Avoid tradeoffs. Three percentage points is a review
                -- threshold, not a statistical test or a claim about DPS.
                local delta=math.max(gain,saved)
                if gain>=0 and saved>=0 and delta>=3 and (not score or delta>score) then
                    score,choice=delta,key
                    best=fmt("Trial   %s vs %s (%d vs %d pulls). Slice and Dice %+.1f pp, capped Energy %+.1f pp.",
                        ns.L["strategy_"..key],ns.L["strategy_"..p.strategy],count,n,gain,otherCap-cap)
                end
            end
        end
    end
    if best then
        print(best)
        local mode=({Boss="boss ",Pack="pack ",Leveling="level "})[f.mode] or ""
        print("Try /stempo strategy "..mode..choice.." and repeat the comparison. Differences are percentage points, not DPS.")
    end
end

function ns.FightAnalysis()
    local f=lastFight()
    if not f then return end
    ns.Review()
    if f.samples then
        print(fmt("Prompt to matching cast success   %.2fs average   %d sample%s",f.seconds/f.samples,f.samples,f.samples==1 and "" or "s"))
        print("Includes cooldowns, deliberate waits and latency. No keypress times are measured.")
    else
        print("No matched cast timing available for this fight.")
    end
    if f.partial or f.mixed or not f.setup or f.total.duration<=0
        or (f.total.energySeen==0 and f.total.sliceSeen==0) then
        return print("Strategy comparison needs a complete, readable fight with one setup.")
    end
    local groups=ns.StrategyGroups(f)
    print(fmt("%s · %s   Same setup except strategy, within 20%% of %.1fs. Rates use readable time.",
        modeLabel(f.mode),f.setup.encounter or "Untagged",f.total.duration))
    if not f.setup.encounter then print("Untagged pulls may differ. Use /stempo encounter NAME to match encounters.") end
    for _,key in ipairs({"balanced","cleave","finish"}) do
        local rows=groups[key] or {}
        print(fmt("%s   %d pull%s   Slice and Dice %s   Energy capped %s",ns.L["strategy_"..key],
            #rows,#rows==1 and "" or "s",weightedRate(rows,uptime),weightedRate(rows,capTime)))
    end
    suggestTrial(f,groups)
end

local function trend(rows,label,unit,metric,weighted)
    local values,weights={},{}
    for _,r in ipairs(rows) do
        local v,w=metric(r)
        if v then
            values[#values+1]=v
            weights[#values]=w or 1
        end
    end
    local n=#values
    if n==0 then return print(label.."   Insufficient coverage") end
    local function mean(first,last,byTime)
        local sum,total=0,0
        for i=first,last do
            local w=byTime and weights[i] or 1
            sum,total=sum+values[i]*w,total+w
        end
        return sum/total,total
    end
    local per=mean(1,n,false)
    local timed,seconds=mean(1,n,true)
    local primary=weighted and timed or per
    local line=fmt("%s   %.2f%s   %d/%d fights",label,primary,unit,n,#rows)
    if unit=="%" then
        if weighted then line=line..fmt("   %.1fs readable   Per fight %.2f%%",seconds,per)
        else line=line..fmt("   Weighted %.2f%% over %.1fs",timed,seconds) end
    end
    if n>=4 then
        local half=math.floor(n/2)
        local delta=mean(1,half,weighted)-mean(n-half+1,n,weighted)
        line=line..fmt("   Change %+.2f%s",delta,unit=="%" and " percentage points" or unit)
    end
    print(line)
end

local function durationNote(low,high)
    if high>=2*low then
        print(fmt("Fight lengths vary   %.1fs to %.1fs. Short fights can skew per-fight averages.",low,high))
    end
end

local function record(rows,label,metric,lower)
    local best,seen,duration
    for _,r in ipairs(rows) do
        local v,n=metric(r)
        if v and (not best or (lower and v<best) or (not lower and v>best) or (v==best and n>seen)) then
            best,seen,duration=v,n,r.duration
        end
    end
    if not best then return print(label.."   Insufficient coverage") end
    print(fmt("%s   %.2f%%   %.1fs readable in a %.1fs fight",label,best,seen,duration))
end

function ns.Trends(limit,weighted,minimum,records)
    local fight=comparable(true)
    if not fight then return end
    local rows=ns.MatchingFights(fight,limit,minimum)
    if #rows==0 then return print("Sinister Tempo - No matching fights at this duration.") end
    local lo,hi=rows[1].duration,rows[1].duration
    for _,r in ipairs(rows) do lo,hi=math.min(lo,r.duration),math.max(hi,r.duration) end
    print(fmt("Sinister Tempo - %s   Matching fights %d/%d   Margin %.1fs%s",
        modeLabel(fight.mode),#rows,limit,fight.setup.margin,minimum and fmt("   Minimum %ds",minimum) or ""))
    print(ns.SetupLabel(fight.setup)..(fight.restored and "   Saved setup" or ""))
    durationNote(lo,hi)
    if records then
        print("Recent records   Best individual fights with at least 80% readable time")
        if not fight.setup.short then
            record(rows,"Best Slice and Dice uptime",uptime)
            record(rows,"Best after first buff",sustained)
        end
        return record(rows,"Lowest time capped",capTime,true)
    end
    print(weighted and "Time-weighted rates   Counts and peaks are per fight." or "Per-fight averages   Weighted rates use readable seconds.")
    if #rows>=4 then print("Change compares newer and older halves with at least four readings.") end
    if not fight.setup.short then
        trend(rows,"Slice and Dice uptime","%",uptime,weighted)
        trend(rows,"After first buff","%",sustained,weighted)
        trend(rows,"Average drops","",function(r)
            if r.sliceSeen>=0.8*r.duration then return r.drops end
        end)
        trend(rows,"Longest pool per fight","s",function(r)
            if r.sliceSeen>=0.8*r.duration then return r.peakPool end
        end)
    end
    trend(rows,"Time capped","%",capTime,weighted)
    if #rows<limit then print("Only matching setups from the last ten eligible fights in this mode are included.") end
end

function ns.AnalysisCommand(cmd,arg)
    local records=cmd=="records"
    local weighted,minimum
    if not records then
        if arg=="weighted" then weighted,arg=true,""
        elseif arg:match("^weighted%s") then weighted,arg=true,arg:match("^weighted%s+(.+)$") end
    end
    local base,seconds=(" "..arg):match("^(.-)%s+min%s+(%d+)$")
    if seconds then
        minimum=tonumber(seconds)
        if minimum<1 or minimum>3600 then return print(ns.L.trendHelp) end
        arg=base:match("^%s*(.-)%s*$")
    end
    if arg~="" and (records or (arg~="5" and arg~="10")) then return print(ns.L.trendHelp) end
    return ns.Trends(records and 10 or tonumber(arg) or 5,weighted,minimum,records)
end

local function named()
    local refs=ns.db.namedBaselines
    if type(refs)=="table" and refs~=ns.db and refs~=ns.db.baselines and refs~=ns.db.profiles then return refs end
end

local function listNames(refs)
    local names={}
    for name in pairs(refs or {}) do
        if validName(name) then names[#names+1]=name end
    end
    if #names==0 then return print("Sinister Tempo - No named baselines. Use /stempo baseline save NAME.") end
    table.sort(names)
    for i=1,#names,6 do
        local line={}
        for j=i,math.min(i+5,#names) do
            local name=names[j]
            local ref=refs[name]
            local mode=valid(ref) and ref.version==2 and ref.mode or "invalid"
            line[#line+1]=name.." ("..modeLabel(mode)..")"
        end
        print("Sinister Tempo   "..table.concat(line,", "))
    end
end

function ns.Baseline(arg)
    local action,name=arg:match("^(%S*)%s*(.-)$")
    local db,refs=ns.db,named()
    if action=="list" and name=="" then return listNames(refs) end
    if InCombatLockdown() then return print(ns.L.COMBAT) end
    if arg=="clear" then
        db.baselines=nil
        return print("Sinister Tempo - Cleared all saved mode baselines. Named baselines are unchanged.")
    end
    if arg~="" then
        if action~="save" and action~="overwrite" and action~="delete" then return print(ns.L.referenceHelp) end
        if not validName(name) then return print("Use 1–24 letters (a-z), digits, hyphens or underscores.") end
        local exists=refs and refs[name]~=nil
        if action=="save" and exists then return print("Already saved. Use /stempo baseline overwrite "..name.." to replace it.") end
        if action~="save" and not exists then return print("No baseline named "..name..".") end
        if action=="delete" then
            refs[name]=nil
            return print("Sinister Tempo - Deleted baseline "..name..".")
        end
    end
    local fight=comparable()
    if not fight then return end
    local ref=reference(fight)
    if not valid(ref) then return print("Sinister Tempo - Unable to save this fight.") end
    local id=name~="" and name or fight.mode
    if name=="" then
        if type(db.baselines)~="table" or db.baselines==db or db.baselines==db.profiles then db.baselines={} end
        refs=db.baselines
    elseif not refs then
        refs={}
        db.namedBaselines=refs
    end
    local prior=refs[id]~=nil
    refs[id]=ref
    -- Multiple names can refer to the same fight. Keep identity checks
    -- in session memory only and leave saved variables free of fight logs.
    fight.saved=fight.saved or {}
    fight.saved[name]=ref
    local suffix=name~="" and (" "..name) or ""
    print(fmt("Sinister Tempo - %s %s baseline   %.1fs   Use /stempo benchmark%s after another fight.",
        prior and "Replaced" or "Saved",name=="" and modeLabel(id) or id,ref.duration,suffix))
end

local function compare(label, before, n, after, m, first, last)
    if n<=0 or m<=0 or n<first*0.8 or m<last*0.8 then
        return print(fmt("%s   Insufficient coverage   %.1fs vs %.1fs readable",label,n,m))
    end
    local a,b = 100*before/n,100*after/m
    print(fmt("%s   %.1f%% to %.1f%%   %+.1f percentage points   %.1fs vs %.1fs measured",label,a,b,b-a,n,m))
end

local function showMetrics(saved,recent)
    durationNote(math.min(saved.duration,recent.duration),math.max(saved.duration,recent.duration))
    if not recent.short then
        compare("Slice and Dice uptime",saved.slice,saved.sliceSeen,recent.slice,recent.sliceSeen,saved.duration,recent.duration)
        if saved.sliceSeen>saved.opening and recent.sliceSeen>recent.opening
           and saved.sliceSeen>=0.8*saved.duration and recent.sliceSeen>=0.8*recent.duration then
            compare("After first observed buff",saved.slice,saved.sliceSeen-saved.opening,
                recent.slice,recent.sliceSeen-recent.opening,saved.duration-saved.opening,recent.duration-recent.opening)
            print(fmt("Opening %.1fs to %.1fs   Drops %d to %d",saved.opening,recent.opening,saved.drops,recent.drops))
        end
    end
    compare("Time capped",saved.capped,saved.energySeen,recent.capped,recent.energySeen,saved.duration,recent.duration)
    compare("Pool Energy while visible",saved.pool,saved.shown,recent.pool,recent.shown,saved.duration,recent.duration)
end

-- A deliberate trial may vary builder, weapon label and strategy. Keep
-- mode, encounter, margin, permissions and all other settings matched.
function ns.CompareSetups(arg)
    local a,b=arg:match("^(%S+)%s*(.-)$")
    if not validName(a) or (b~="" and not validName(b)) then return print(ns.L.tagHelp) end
    local refs=named() or {}
    local saved,recent=refs[a],refs[b]
    if not valid(saved) or saved.version~=2 then return print("No valid baseline named "..a..".") end
    if b=="" then
        local fight=comparable()
        if not fight then return end
        if fight.saved and fight.saved[a]==saved then
            return print("Sinister Tempo - Complete another fight to compare with this baseline.")
        end
        recent,b=reference(fight),"Latest"
    elseif not valid(recent) or recent.version~=2 then return print("No valid baseline named "..b..".")
    elseif a==b then return print("Choose two different named baselines.") end
    if saved.mode~=recent.mode or saved.margin~=recent.margin or not ns.SameSetup(saved,recent,true) then
        return print("Sinister Tempo - Match encounter, mode, phase, margin and cooldown preferences for a setup comparison.")
    end
    if ns.SameSetup(saved,recent) then
        return print("Sinister Tempo - Same setup. Use /stempo benchmark "..a.." after another fight.")
    end
    print(fmt("Sinister Tempo - %s setup comparison   Margin %.1fs",modeLabel(saved.mode),saved.margin))
    print(fmt("%s   %s   %.1fs",a,ns.SetupLabel(saved),saved.duration))
    print(fmt("%s   %s   %.1fs",b,ns.SetupLabel(recent),recent.duration))
    showMetrics(saved,recent)
end

function ns.Benchmark(name)
    if name~="" and not validName(name) then return print(ns.L.referenceHelp) end
    local fight = comparable()
    if not fight then return end
    local refs, id
    if name=="" then refs,id=ns.db.baselines,fight.mode else refs,id=named(),name end
    local saved = type(refs)=="table" and refs[id]
    if not valid(saved) or (name~="" and saved.version~=2) then
        return print("Sinister Tempo - No valid " .. (name=="" and modeLabel(id) or id) .. " baseline. Use /stempo baseline after a representative fight.")
    end
    if fight.saved and saved==fight.saved[name] then
        return print("Sinister Tempo - Complete another fight to compare with this baseline.")
    end
    local recent = reference(fight)
    if saved.version==2 and saved.mode~=recent.mode then
        return print(fmt("Sinister Tempo - Baseline mode %s differs from %s.",modeLabel(saved.mode),modeLabel(recent.mode)))
    end
    if saved.encounter~=recent.encounter then return print("Sinister Tempo - Baseline encounter differs.") end
    if not ns.SameSetup(saved,recent) then
        return print("Sinister Tempo - Baseline setup differs. Match rotation and cooldown preferences or save a new baseline.")
    end
    if saved.version==1 then print("Older baseline   Only fight type, builder, cleave and Burst were recorded.") end
    local title=modeLabel(fight.mode)..(name~="" and (" / "..name) or "")
    print(fmt("Sinister Tempo - %s   Baseline %.1fs to latest %.1fs   Margin %.1fs to %.1fs",
        title,saved.duration,recent.duration,saved.margin,recent.margin))
    print(ns.SetupLabel(recent))
    showMetrics(saved,recent)
end

-- Cadence prices one witnessed choice at a time. Only Playbook's bounded
-- set of comparable kills reaches this module. No spell or input handling.
local _,ns=...
local fmt,abs,min,max,floor,ceil=string.format,math.abs,math.min,math.max,math.floor,math.ceil
-- Persist separate measurement codes so an old time-only prediction
-- cannot satisfy the shadow gate for an XP or recovery recommendation.
local metrics={"cycle time proxy","personal DPS","health loss","health loss","cycle time proxy",
    "kill time","XP/h","XP/h","recovery time"}
ns.CadenceMetrics=metrics
local sources={
    "Time proxy only. Need 12 equal-reward cycles per choice to compare XP/h.",
    "Your matched damage meter only. Missing readings stay out of the comparison.",
    "Net health lost in percentage points. Return gaps check recovery when available.",
    "Net health lost in percentage points. Return gaps check recovery when available.",
    "Time proxy only. Need 12 equal-reward cycles per choice to compare XP/h.",
    "Single-pull kill time. No XP or downtime assumed.",
    "One XP gain near each kill, divided by kill plus return time. Other rewards may contribute.",
    "One XP gain near each kill, divided by kill plus return time. Other rewards may contribute.",
    "Time until the next matched pull is a recovery proxy and includes travel.",
}
local function number(v,lo,hi)
    return type(v)=="number" and v>=lo and v<=hi
end

-- One more bounded integer alongside each observation, below 14 digits
-- for exact Lua 5.1 serialization. Compare equal observed Energy prices,
-- swing speed (tenths), time in combat (3s bands) and burst availability.
local function price(v)
    if v==nil then return 0 end
    if number(v,1,127) and v%1==0 then return v end
end
function ns.CadenceContext(s,r,now)
    local m,c,k,ready=s.model,s.config,s.known,s.ready
    if not number(m.speed,.1,20) or not number(now-r.at,0,180) then return end
    if s.context~="dying" and (k.blade and ns.BladeAllowed(c) and ready.blade==nil
        or c.burst and (c.rush and k.rush and ready.rush==nil or c.cold and k.cold and ready.cold==nil)) then return end
    local mask=(ready.blade and 1 or 0)+(ready.rush and 2 or 0)+(ready.cold and 4 or 0)
    local first,second,third,last=price(m.strikeCost),price(m.backstabCost),price(m.evisCost),price(s.cost and s.cost.slice)
    if not first or not second or not third or not last then return end
    local key=(mask*61+floor((now-r.at+.00001)/3))*201+floor(m.speed*10+.5)
    return (((key*128+first)*128+second)*128+third)*128+last
end
function ns.CadenceValidContext(v)
    return number(v,1,8*61*201*128^4-1) and v%1==0 and floor(v/128^4)%201>0
end
function ns.CadenceMeasure(s,r,objective,hp)
    if objective=="Velocity" then return 1,"Compare the full kill and return cycle." end
    if objective=="Assassin" then return 2,"Compare damage per second on your own meter." end
    if objective=="Survivor" then return 3,"Save health first. Break close ties with recovery." end
    if hp<=.65 or s.config.goal=="safe" then return 4,"Protect health at low HP or with the Safe goal." end
    if r.hp-hp>=.199999 then return 4,"A large health drop shifts priority to survival." end
    if r.recentRisk and r.recentRisk.clean<12 and hp<.85 then
        return 4,"After a recent failed pull, protect health until 12 clean kills."
    end
    if s.chain then return 5,"Repeated pulls include the return gap." end
    return 6,"An isolated pull favors a shorter kill without extra health loss."
end

local function median(t)
    table.sort(t)
    local n=#t
    return (t[floor((n+1)/2)]+t[ceil((n+1)/2)])/2
end
local function recent(t)
    local n=#t
    return median({t[n-3],t[n-2],t[n-1],t[n]})
end
local function value(row,metric)
    if metric==1 or metric==5 then return row.gap and row.seconds+row.gap end
    if metric==7 or metric==8 then return row.xp and 3600*row.xp/(row.seconds+row.gap) end
    if metric==2 then return row.dps end
    if metric==3 or metric==4 then return row.loss end
    if metric==9 then return row.gap end
    return row.seconds
end

-- Never compare unequal rewards (e.g. rested vs normal XP). A reward
-- change or sparse coverage keeps time as an explicitly labelled proxy.
-- Survivor may favor a faster recovery only with comparable health loss.
local function selectMetric(rows,o,needed,decode)
    local metric=o.metric
    if metric~=1 and metric~=5 and metric~=3 then return metric end
    local xp,left,right,healthA,healthB,gapA,gapB=nil,0,0,{},{},{},{}
    for _,row in ipairs(rows) do
        local _,_,_,actual=decode(row[o.slot])
        local side=actual==o.base
        if metric==3 then
            local t=side and healthA or healthB
            t[#t+1]=row.loss
            if row.gap then
                local gaps=side and gapA or gapB
                gaps[#gaps+1]=row.gap
            end
        elseif row.xp then
            if xp and row.xp~=xp then return metric end
            xp=row.xp
        end
        if metric==3 and row.gap or metric~=3 and row.xp then
            if side then left=left+1 else right=right+1 end
        end
    end
    if min(left,right)>=needed then
        if metric==3 then
            if abs(median(healthA)-median(healthB))<=2 and abs(median(gapA)-median(gapB))>=.35 then return 9 end
        else return metric==1 and 7 or 8,xp end
    end
    return metric
end
local function outcome(x,a,b,lossA,lossB,gapA,gapB,switches,reward)
    local metric=x.metric
    if switches<2 then x.why="Need two switches to limit order bias." return end
    local lastA,lastB=recent(a),recent(b)
    local recentLoss=recent(lossB)-recent(lossA)
    local left,right=median(a),median(b)
    local xp=metric==7 or metric==8
    local sign=(metric==2 or xp) and 1 or -1
    local gain=(right-left)*sign
    x.lead=gain/max(1,abs(left),abs(right))
    local health=metric==3 or metric==4
    local unit=health and " pct points" or metric==2 and " DPS" or xp and " XP/h" or "s"
    x.evidence=x.evidence..fmt(" · %.1f vs %.1f%s",left,right,unit)
    local low,high=a,b
    if left>right then low,high=b,a end
    local difference=xp and abs(3600*reward/left-3600*reward/right) or abs(gain)
    if gain~=0 and (lastB-lastA)*sign*gain<=0 then
        x.stale,x.why=true,"Recent results no longer agree with the earlier lead."
    elseif low[ceil(#low*.75)]>=high[ceil(#high*.25)] or abs(x.lead)<.08
        or difference<(health and 5 or metric==2 and 0 or .35) then
        x.why="Small lead or overlapping middle ranges."
    elseif gain<0 then x.why="Matched results support the normal choice."
    elseif median(lossB)>median(lossA)+(metric==9 and 2 or 4)
        or lossB[ceil(#lossB*.75)]>lossA[ceil(#lossA*.75)]+5 then
        x.why="The alternative costs too much health."
    elseif recentLoss>4 then
        x.stale,x.why=true,"Recent pulls cost too much health. Keep the normal choice."
    elseif health and min(#gapA,#gapB)>=6 then
        local change=recent(gapB)-recent(gapA)
        if median(gapB)>median(gapA)+1 then
            x.why="The alternative needs longer recovery between pulls."
        elseif change>1 then
            x.stale,x.why=true,"Recent recovery slowed down. Keep the normal choice."
        end
    end
end
function ns.CadenceCompare(r,o,id,decode,labels,needed,checks)
    local rows={}
    local column="context"..o.slot
    for _,row in ipairs(r.peers) do
        local v=row[o.slot]
        if v and row[column]==o.context and row.cooldown==r.row.cooldown
            and (o.slot~="swingChoice" or row.swingCP==o.cp) then
            local band,_,_,actual=decode(v)
            if band==o.band and (actual==o.base or actual==id) then rows[#rows+1]=row end
        end
    end
    local metric,reward=selectMetric(rows,o,needed,decode)
    local a,b,lossA,lossB,gapA,gapB={},{},{},{},{},{}
    local previous,switches,seen=nil,0,0
    for _,row in ipairs(rows) do
        local n=value(row,metric)
        if n then
            local _,measureId,base,actual,shadow=decode(row[o.slot])
            local side=actual==o.base
            local t,loss,gap=side and a or b,side and lossA or lossB,side and gapA or gapB
            t[#t+1],loss[#loss+1]=n,row.loss
            if row.gap then gap[#gap+1]=row.gap end
            if previous and previous~=actual then switches=switches+1 end
            previous=actual
            if measureId==metric and base==o.base and shadow==id then seen=seen+1 end
        end
    end
    local x={id=id,n=min(#a,#b),seen=seen,confidence="Learning",lead=0,metric=metric,route=o.route}
    x.evidence=fmt("%s %d / %s %d · %s · %d CP",labels[o.base],#a,labels[id],#b,metrics[metric],o.cp)
    x.experiment=fmt("Need %d more %s and %d more %s on matched pulls.",max(0,needed-#a),labels[o.base],max(0,needed-#b),labels[id])
    if x.n<needed then
        if metric==2 then x.why="Need matched readings from your personal damage meter."
        elseif metric==1 or metric==5 then x.why="Cycle time requires a similar next pull within 30 seconds."
        else x.why="Need 12 recent pulls per action under the same conditions." end
        return x
    end
    x.confidence="Unclear"
    x.experiment="Alternate comparable choices on the same enemy when safe."
    outcome(x,a,b,lossA,lossB,gapA,gapB,switches,reward)
    if not x.why then
        x.strong,x.confidence=true,"Strong"
        x.experiment=seen<checks and "Complete three shadow checks before changing an icon."
            or "Keep checking these results on comparable pulls."
    end
    return x
end

function ns.CadenceDetail(t,metric,route)
    t.metric=metrics[metric] or "Awaiting comparison"
    t.source=sources[metric] or "Complete a clean solo pull and compare the same enemy again."
    t.route=route or "Normal priority stays in effect until the evidence and safety checks pass."
    return t
end
function ns.CadenceSummary()
    local t=ns.CrescendoSummary()
    if t.mode=="off" then
        t.headline="Cadence off · "..t.objective
        t.why="Use /stempo cadence shadow to compare choices without changing the icon."
    end
    return t
end
function ns.CadenceCommand(arg)
    return ns.CrescendoCommand(arg,"cadence")
end

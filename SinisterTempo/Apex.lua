-- Apex session measurements. Nothing in this table goes into SavedVariables.
local _,ns=...
local min,max,abs,fmt=math.min,math.max,math.abs,string.format
local state
local function push(t,v,limit)
    if #t==limit then table.remove(t,1) end
    t[#t+1]=v
end
local function finite(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi
end
local function public(x)
    return issecretvalue and not issecretvalue(x) and canaccessvalue and canaccessvalue(x)
end
local function itemSpell(id)
    if not id or not C_Item or not C_Item.GetItemSpell then return end
    local ok,_,spell=pcall(C_Item.GetItemSpell,id)
    if ok and public(spell) and finite(spell,1,1e8) then return spell end
end
local function potion()
    local c=C_Item
    if not c or not c.GetItemCount or not c.GetItemCooldown or not c.IsUsableItem then return end
    local id=ns.db.apexPotion or 13446
    local ok,n=pcall(c.GetItemCount,id)
    if not ok or not public(n) or not finite(n,1,1e6) then return end
    local okUse,use=pcall(c.IsUsableItem,id)
    if not okUse or not public(use) or use~=true then return end
    local okCD,start,duration,on=pcall(c.GetItemCooldown,id)
    return okCD and public(on) and on==true and public(start) and public(duration)
        and start==0 and duration==0
end
local function clean()
    return {responses={},adjust={},kills={},routes={},pairs={},windows={},bosses={},poisons={},best={},depth=0,slow=0,fast=0,
        limited=0,cost=0,checks=0,food=0,bandage=0,other=0,gaps=0,deaths=0}
end
function ns.ResetApex(reset)
    state=clean()
    ns.apex=state
    if ns.InitVirtuoso then ns.InitVirtuoso(reset) end
    for _,key in ipairs({"apexBandage","apexPotion"}) do
        local n=ns.db[key]
        if not finite(n,1,9999999) or n%1~=0 then ns.db[key]=nil end
    end
end

-- Use consecutive samples and a slower recovery to avoid alternating depth.
function ns.ApexBudget(ms)
    local a=state
    if not a or not finite(ms,0,60000) then return end
    a.checks=a.checks+1
    a.cost=a.cost+(ms-a.cost)/min(a.checks,8)
    a.slow=ms>1.25 and a.slow+1 or 0
    a.fast=ms<.55 and a.fast+1 or 0
    if a.slow>=3 then a.depth=min(2,a.depth+1) a.slow=0
    elseif a.fast>=24 then a.depth=max(0,a.depth-1) a.fast=0 end
end
function ns.ApexReaction(key,dt)
    if not state or not ns.db.adaptive or not finite(dt,.08,2) then return end
    local row=state.responses[key] or {times={}}
    state.responses[key]=row
    push(row.times,dt,15)
    local t={}
    for i,n in ipairs(row.times) do t[i]=n end
    table.sort(t)
    row.n=#t
    row.upper=row.n>=8 and t[math.ceil(row.n*.75)] or nil
    row.median=(t[math.floor((#t+1)/2)]+t[math.ceil((#t+1)/2)])/2
end
function ns.AdaptApex(s,m)
    local a=state
    if not a or not s.config.adaptive or not s.known then return end
    if a.depth>0 then
        m.depth,m.budget=a.depth==1 and 6 or 4,a.depth
        a.limited=a.limited+1
    end
    local active=ns.CurrentPull()
    if active and active.key and not active.mixed then
        local row=a.windows[active.key]
        if row and row.n>=6 then m.weights=row end
    end
    local move=s.cp>=ns.FinishAt(s) and "evis" or ns.Builder(s)
    local row=a.responses[move]
    if row and row.n>=5 then
        local before=m.margin
        -- Allow up to 80 ms extra for variable responses, without delaying
        -- interrupts or changing the player's chosen minimum.
        local jitter=row.upper and min(.08,max(0,row.upper-row.median)) or 0
        m.margin=max(before,min(.6,row.median+jitter))
        -- Preserve headroom to avoid capping while the player reacts.
        m.personalPool=-min(5,(m.margin-before)*s.regen)
        m.reactionSamples=row.n
    end
end
function ns.ApexCalibration(enemy,move,scale,count)
    if not state or not enemy then return end
    if state.adjust.enemy~=enemy then state.adjust={enemy=enemy} end
    state.adjust[move]={factor=scale,n=count}
end
function ns.ApexPoison(key,poison,total)
    if not state or not key or total<=0 then return end
    push(state.poisons,{key=key,poison=poison,total=total},48)
end

-- Match one XP increment close to a confirmed kill. Ambiguous windows
-- and overlapping kills are excluded. This is an association, not a source ID.
function ns.ApexXP(gain,now)
    local a=state
    if not a or not finite(gain,1,1e8) then return end
    local r=a.pending
    if r and now>=r.at and now-r.at<=1.2 then
        if r.xp then r.ambiguous=true end
        r.xp=gain
    else
        a.xp={value=gain,at=now,ambiguous=a.xp and now-a.xp.at<=.65 or false}
    end
end
local function closeGap(a,key,now,area)
    local r=a.pending
    if not r then return end
    a.pending=nil
    local gap=now-r.at
    if gap<0 or gap>90 then return end
    r.gap=gap
    a.gaps=a.gaps+gap
    local rest=r.rest and max(0,min(30,(r.restEnd or now)-r.rest)) or 0
    if r.kind then a[r.kind]=a[r.kind]+rest end
    a.other=a.other+gap-rest
    if ns.VirtuosoReturn then ns.VirtuosoReturn(r,key,gap,rest,area) end
    if key==r.key and r.xp and not r.ambiguous and gap<=30 then
        push(a.routes,{key=key,xp=r.xp,dt=r.dt,gap=gap,level=r.level},64)
    end
end
function ns.ApexStart(p,now)
    local a=state
    if not a then return end
    ns.PulseStart(p)
    ns.JourneyStart(p)
    if ns.VirtuosoStart then ns.VirtuosoStart(p,now) end
    if p.full and p.key and p.key:match("/field$") then closeGap(a,p.key,now,p.area)
    else a.pending=nil end
    a.xp=nil
    local prev=a.previous
    if prev and now-prev.at>=0 and now-prev.at<=10 and p.full and p.key and p.key:match("/party$") then
        p.beforePack=prev
    end
    a.previous=nil
end
function ns.ApexKill(p,now)
    local a=state
    if not a or not p.full or not p.key or p.mixed or not ns.db.enabled then return end
    local dt=now-p.time
    if a.active then
        a.active.kills=(a.active.kills or 0)+1
        if a.active.kills==1 and p.due and p.due>p.time and dt>0 and p.key:match("/field$") then
            a.active.verdict={predicted=p.due-p.time,actual=dt,segment=a.segment or 0}
        else a.active.verdict=nil end
    end
    -- At most 48 enemy groups. Weight only the three already tested
    -- horizons and keep a 1:2:1 prior to avoid overfitting short streaks.
    if p.due and p.due>p.time then
        local r=a.windows[p.key]
        if not r then
            local oldest,n=nil,0
            for k,v in pairs(a.windows) do
                n=n+1
                if not oldest or v.at<a.windows[oldest].at then oldest=k end
            end
            if n>=48 then a.windows[oldest]=nil end
            r={1,2,1,n=0,hist={}}
            a.windows[p.key]=r
        end
        local ratio=dt/(p.due-p.time)
        local bucket=ratio<.9 and 1 or ratio>1.1 and 3 or 2
        if #r.hist==20 then local old=table.remove(r.hist,1) r[old]=r[old]-1 end
        r.hist[#r.hist+1]=bucket
        r.at,r.n,r[bucket]=now,#r.hist,r[bucket]+1
        a.weights=r
    end
    ns.PulseKill(p,now)
    if ns.VirtuosoKill then ns.VirtuosoKill(p,now) end
    local row={key=p.key,area=p.area,at=now,dt=dt,level=p.key:match("/(%d+)/")}
    if p.key:match("/field$") then
        if a.xp and now-a.xp.at>=0 and now-a.xp.at<=.65 then
            row.xp,row.ambiguous=a.xp.value,a.xp.ambiguous
        end
        row.mobLevel,row.route=p.mobLevel,ns.db.maestro and ns.db.maestro.route
        if ns.journey and ns.journey.active then ns.journey.active.kills=ns.journey.active.kills+1 end
        a.pending=row
    elseif p.key:match("/party$") then
        if p.beforePack then
            local last=p.beforePack
            push(a.pairs,{from=last.key,to=p.key,hard=dt>=max(12,1.5*last.dt),gap=p.time-last.at},32)
        end
        a.previous=row
    end
    a.xp=nil
    push(a.kills,row,96)
    a.record=nil
    if p.setup and p.setup.weapon and p.setup.energy and p.setup.cp then
        local t=p.setup
        local id=table.concat({p.key,t.weapon,t.offhand or 0,t.energy,t.cp,t.strategy,t.fight,t.goal,
            t.threshold,tostring(t.autoFinish),tostring(t.dagger),tostring(t.levelDirect)},"/")
        local b
        for _,entry in ipairs(a.best) do if entry.id==id then b=entry break end end
        if not b then
            b={id=id,key=p.key,seconds=dt,count=0}
            push(a.best,b,48)
        end
        b.count=b.count+1
        b.last,b.improved=dt,b.count>1 and dt<b.seconds
        b.seconds=min(dt,b.seconds)
        a.record=b
    end
end
function ns.ApexRoutes()
    local groups,rows={},{}
    for _,r in ipairs(state.routes) do
        local row=groups[r.key]
        if not row then
            row={key=r.key,n=0,xp=0,fight=0,gap=0,level=r.level}
            groups[r.key]=row
            rows[#rows+1]=row
        end
        row.n,row.xp,row.fight,row.gap=row.n+1,row.xp+r.xp,row.fight+r.dt,row.gap+r.gap
        row.rate=row.xp*3600/(row.fight+row.gap)
    end
    table.sort(rows,function(x,y) return x.rate>y.rate or x.rate==y.rate and x.key<y.key end)
    local best,slow
    for _,r in ipairs(rows) do
        if r.n>=4 and r.fight+r.gap>=30 then
            if not best then best=r elseif r.level==best.level and r.rate<best.rate*.85 then slow=r end
        end
    end
    return rows,best,slow
end

-- Limit the hint to genuine consecutive dungeon pulls. Never enable burst.
function ns.PackReserve(cfg,env,seconds)
    if env~="party" or not seconds or seconds>12 or not state or not cfg.adaptive
        or not (cfg.burst or cfg.cleave) then return end
    local p=ns.CurrentPull()
    if not p or not p.full or p.mixed or not p.key then return end
    local to,n=nil,0
    for i=#state.pairs,1,-1 do
        local x=state.pairs[i]
        if x.from==p.key then
            if not x.hard or to and to~=x.to then return end
            to,n=x.to,n+1
            if n>=3 then return true end
        end
    end
end

-- Boss hints are keyed on public creature IDs and explicit spell evidence.
-- No timer is armed from a guessed spawn or an elapsed boss phase.
local bosses=ns.roster
function ns.ApexBoss(p)
    -- Compatibility for the historical encounter directory. Live target
    -- identification never infers identity from this key or its zone.
    if not p or not public(p.key) or type(p.key)~="string" then return end
    local id,env=p.key:match("^(%d+)/%d+/(%a+)$")
    if env=="party" or env=="raid" or env=="dungeonBoss" or env=="raidBoss" then
        return bosses[tonumber(id)]
    end
end
function ns.BossCast(s,id,name,ends)
    local b=s.boss
    if not b or not public(ends) or type(ends)~="number" or not (ends/1000>GetTime() and ends<math.huge) then return end
    if not public(id) or not finite(id,1,1e8) or id%1~=0 then id=nil end
    if not public(name) or type(name)~="string" or name=="" then name=nil end
    local row=id and b.spells and b.spells[id]
    if row then
        s.enemySpell,s.enemySource,s.enemyPhase=row,"cast",row.phase
        s.mechanicEnd=ends/1000
        if row.phase then s.mechanic=row.warning else s.bossObserved=row.warning end
        s.castPriority=row.priority
        if row.priority=="heal" then s.bossHeal=true end
    elseif b.heal and ns.IsHealingCast(name,id) then
        s.mechanic=b.name.." · heal"
        s.bossHeal=true
    elseif name and ns.IsHealingCast(name,id) then
        s.bossObserved=b.name.." · healing cast"
    elseif name and ns.ControlCast(name,id) then
        s.bossObserved=b.name.." · control cast"
    elseif id and ns.db.dangerIDs and ns.db.dangerIDs[id] then
        s.bossObserved=b.name.." · marked spell"
    else return end
    s.planExpiry=min(s.planExpiry or math.huge,ends/1000)
    if not state then return end
    if not state.bosses[b.name] then state.bosses[b.name]=0 end
    local p=ns.CurrentPull()
    if p and p.lastMechanic~=ends then
        state.bosses[b.name]=state.bosses[b.name]+1
        p.lastMechanic=ends
    end
end

local function health(now)
    local a=state
    local hp,raw=ns.ApexHealth("player")
    a.hp,a.raw=hp,raw
    a.ttd,a.dps,a.untilTime=nil,nil,nil
    if not hp or not raw then a.loss=nil return end
    local h=a.loss
    if not h or hp>h.last or now<h.start or now-h.start>4 then
        a.loss={start=now,hp=hp,last=hp,count=0}
        return
    end
    if hp<h.last then
        h.count=h.count+1
        h.largest=max(h.largest or 0,h.last-hp)
        h.last,h.time=hp,now
    end
    if h.count<2 or now-h.time>1.5 then return end
    local span=h.time-h.start
    if span<.45 or h.hp-hp<.1 or h.hp-hp-h.largest<.035 then return end
    local rate=(h.hp-hp)/span
    a.ttd,a.dps,a.untilTime=hp/rate,raw/hp*rate,h.time+1.5
    a.dangerSample={hp=hp,ttd=a.ttd,at=now,dps=a.dps,extra=a.extra}
end
local function invalidate()
    local a=state
    a.responses,a.adjust,a.pairs,a.poisons,a.best,a.routes={},{},{},{},{},{}
    a.record,a.previous,a.pending,a.xp,a.sample,a.compare=nil,nil,nil,nil,nil,nil
    a.last,a.active,a.preview,a.lastWeapon=nil,nil,nil,nil
    a.options,a.course,a.windows,a.weights=nil,nil,{},nil
    if ns.InitVirtuoso then ns.InitVirtuoso(true) end
    ns.ResetPace()
end
function ns.ApexBook(b)
    if not state or not b.weaponID then return end
    local stamp=b.weaponID.."/"..(b.offhandID or 0)
    if ns.db.apexWeapons and ns.db.apexWeapons~=stamp then invalidate() end
    ns.db.apexWeapons=stamp
end
local changed={PLAYER_EQUIPMENT_CHANGED=true,PLAYER_TALENT_UPDATE=true,TRAIT_CONFIG_UPDATED=true,
    PLAYER_SPECIALIZATION_CHANGED=true,PLAYER_LEVEL_UP=true}
function ns.ApexEvent(event,arg)
    local a=state
    if not a then return end
    if ns.VirtuosoEvent then ns.VirtuosoEvent(event) end
    if changed[event] then
        if event~="PLAYER_EQUIPMENT_CHANGED" then a.pin=nil end
        invalidate()
    end
    if event=="PLAYER_TARGET_CHANGED" then a.segment=(a.segment or 0)+1 a.preview=nil a.boss=nil a.extra=nil a.current=nil end
    if event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LEAVING_WORLD" then
        a.active,a.current,a.pending,a.previous,a.preview,a.xp,a.boss,a.extra=nil,nil,nil,nil,nil,nil,nil,nil
        a.loss,a.ttd,a.raw,a.hp,a.dps,a.dangerSample,a.untilTime=nil,nil,nil,nil,nil,nil,nil
        a.pairs={}
        if event=="ADDON_RESTRICTION_STATE_CHANGED" then a.sample,a.last,a.compare,a.pin,a.options=nil,nil,nil,nil,nil end
        return
    end
    if not ns.db.enabled then return end
    if event=="PLAYER_REGEN_DISABLED" then
        a.active={at=GetTime(),rows={}}
        a.current,a.dangerSample,a.loss,a.preview,a.lastDefense=nil,nil,nil,nil,nil
        health(GetTime())
    elseif event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_DEAD" then
        if a.active then
            a.index,a.alternate,a.last=1,nil,nil
            if #a.active.rows>0 then
                a.last=a.active
                a.last.elapsed=GetTime()-a.active.at
                if event=="PLAYER_DEAD" then a.last.verdict=nil end
                if ns.VirtuosoFight then ns.VirtuosoFight(a.last) end
            end
        end
        if event=="PLAYER_DEAD" then
            a.deaths=a.deaths+1
            if a.course and a.course.title=="Survival" and not a.course.done then a.course.count=0 end
            local d=a.dangerSample
            a.death={recent=d and GetTime()-d.at<=4 and d or nil,defense=a.lastDefense,extra=a.extra}
            a.previous,a.pending,a.xp=nil,nil,nil
            a.pairs={}
        end
        a.active,a.current,a.loss,a.preview,a.ttd,a.hp,a.raw,a.dps,a.untilTime,a.extra=nil,nil,nil,nil,nil,nil,nil,nil,nil,nil
    elseif (event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH") and ns.IsPlayerUnit(arg) then
        if a.active then
            if event=="UNIT_MAXHEALTH" then a.loss=nil end
            health(GetTime())
            return ns.db.survival and (ns.db.layoutMode=="apex" or ns.db.layoutMode=="compact")
        elseif a.pending and a.pending.rest and not a.pending.restEnd then
            local hp=ns.ApexHealth("player")
            if hp then
                a.pending.restHP=hp
                if hp>=.99 then a.pending.restEnd=GetTime() end
            end
        end
    end
end

-- Each ghost row is an actual on-screen change or a fresh cue after a
-- cast. Retain one fight, without GUIDs, names or serialized frame data.
local knownKeys={"strike","backstab","evis","slice","blade","rush","cold","evasion"}
local function snapshot(s)
    local m,b=s.model,ns.book
    if not (m and m.strike and m.strikeCost and m.evis and m.evisCost and m.mainSwing and m.speed
        and s.known.strike and s.known.evis and s.targetHP and s.cp and s.energy and s.maximum and s.regen) then return end
    local stats=b.weaponStats
    local k={}
    for _,move in ipairs(knownKeys) do k[move]=s.known[move]~=nil end
    for _,move in ipairs({"blade","rush","cold"}) do k[move]=k[move] and s.ready[move]==true and not s.holdBurst end
    k.evasion=s.defense=="evasion"
    k.rupture=s.known.rupture~=nil and b.rankTrusted and b.rankTrusted.rupture==true and not s.bleedBlocked or false
    k.riposte=s.known.riposte~=nil and s.ready.riposte==true and s.usable.riposte==true
    local off=stats and stats.offLow and stats.offHigh and m.offSpeed and (stats.offLow+stats.offHigh)*.5
    local a=state
    local fresh=a.untilTime and a.untilTime>=GetTime()
    return {ruptureID=k.rupture and s.known.rupture or nil,riposteReady=k.riposte,bleedBlocked=s.bleedBlocked,
        swingDelay=s.swingDelay,offDelay=s.offDelay,reaction=ns.ResponseBudget(s.snapshotBuilder or "strike"),
        level=b.level,enemy=ns.CurrentPull() and ns.CurrentPull().key,pair=b.weaponID and (b.weaponID.."/"..(b.offhandID or 0)),hasDagger=b.hasDagger,hp=s.targetHP,playerHP=a.raw,incoming=fresh and a.dps or nil,main=m.mainSwing,speed=m.speed,off=off,
        offSpeed=m.offSpeed,dagger=s.hasDagger==true and s.config.dagger==true,known=k,
        strike=m.strike,backstab=m.backstab,evis=m.evis,crit=m.crit,bonus=ns.BonusRate(s.known[ns.Builder(s)]),
        strikeCost=m.strikeCost,backstabCost=m.backstabCost,evisCost=m.evisCost,sliceCost=s.cost and s.cost.slice,
        bladeCost=m.bladeCost,energy=s.energy,maximum=s.maximum,cp=s.cp,regen=s.regen,
        tickDelay=m.tickDelay,tickPeriod=m.tickPeriod,tickGain=m.tickGain,threshold=ns.FinishAt(s),
        talents={efficient=b.efficient,lethality=b.lethality,sliceTalent=b.sliceTalent},
        gap=ns.PullGap(),cooldownDurations=s.cooldownDurations}
end
function ns.ApexCast(id,s,now)
    local a=state
    if not a or not id or not ns.db.enabled then return end
    if not a.active and a.pending and now-a.pending.at<=90 and not a.pending.rest then
        local r=a.pending
        if id==itemSpell(ns.db.foodID) then r.kind="food"
        elseif id==itemSpell(ns.db.apexBandage or 14530) then r.kind="bandage" end
        if r.kind then r.rest=now r.restStartHP=ns.ApexHealth('player') end
    end
    if not s or not s.known or not a.active then return end
    for move,spell in pairs(s.known) do
        if spell==id then
            if move=="sprint" or move=="evasion" or move=="gouge" then a.lastDefense=move end
            if a.current then a.current.actual=move a.current.delay=now-a.active.at-a.current.at end
            a.current=nil
            return
        end
    end
end
function ns.ApexDecision(s,key,reason,now)
    local a=state
    if not a then return end
    local p=ns.CurrentPull()
    a.boss=s.boss
    a.extra=s.cleaveWindow or s.extraRisk or nil
    if s.config.survival and a.untilTime and a.untilTime>now and a.ttd and a.ttd<=5 then
        s.riskTime=a.ttd
        if ns.VirtuosoSurvival then ns.VirtuosoSurvival(s) end
        if a.hp<=.35 and (ns.db.layoutMode=="apex" or ns.db.layoutMode=="compact") then s.potion=potion() end
    end
    local r=a.current
    if not a.active or not s.valid or not key or s.busy or s.confirmEnergy or not s.known then a.current=nil return end
    if not r or r.key~=key or r.reason~=reason or r.cp~=s.cp or r.actual or r.enemy~=(p and p.key) then
        local data=snapshot(s)
        r={at=now-a.active.at,key=key,reason=reason,enemy=p and p.key,cp=s.cp,energy=s.energy,model=data,segment=a.segment or 0,targetHP=s.targetHP,
            nextMove=s.previewPlan and s.previewPlan.steps[2],threat=s.threatWarning,cc=s.ccRisk}
        if ns.VirtuosoCue then ns.VirtuosoCue(s,r,a.current) end
        push(a.active.rows,r,96)
        a.current=r
        if data then a.sample=data end
    elseif not r.model and s.model then
        local data=snapshot(s)
        if data then r.model=data a.sample=data end
    end
end
function ns.ApexHide()
    if state then state.current,state.preview,state.boss=nil,nil,nil end
end
function ns.ApexLabel(s)
    local a=state
    if s.raidCue then return s.raidCue,true end
    if s.combination then return s.combination,true end
    if s.askKick and not s.defense and (s.extraRisk or s.cleaveWindow or s.riskTime) then return "Adds + cast · request backup Kick",true end
    if s.askKick and not s.defense then return "Kick unavailable · call for backup",true end
    if s.confidence=="Priority" then
        if s.repeatCast and s.interruptible and not s.defense and not s.bossHeal then
            return (s.healing and "Heal" or "Danger").." · seen "..s.repeatCast.." times",true
        end
        if s.defense and s.askKick then return "Defend · request backup Kick",true end
        if s.defense and s.potion and not s.interruptible then return "Defense · potion ready",true end
        return s.bossHeal and "Priority · stop the heal" or s.insight,true
    end
    if s.mechanic then return s.mechanic,true end
    if s.riskTime then
        if s.escapeNow then return s.potion and "Adds · potion ready · escape" or "Adds · check escape now",true end
        if s.potion then return "Potion ready · check escape",true end
        return fmt("%s ~%.1fs · check escape",a.extra and "Adds" or "Risk",s.riskTime),true
    end
    if s.threatWarning then return "Threat · check aggro",true end
    if s.crowded then return "Crowded · check cleave",true end
    if s.ccRisk then return "Control nearby · hold cleave",true end
    if s.pooling then return "Keep Energy for Kick",true end
    if s.packReserve or s.saveForNext then return "Save burst for next pull" end
    if s.bossObserved then return s.bossObserved,true end
    if s.boss then return s.boss.hint end
    if s.crescendoCue and not s.extraRisk then return s.crescendoCue end
    if s.playbookCue and not s.extraRisk then return s.playbookCue end
    if s.model and s.model.weights and ns.db.layoutMode=="apex" and s.pace=="closing" then
        return fmt("%s · %d pulls",s.confidence,s.model.weights.n)
    end
    if s.extraRisk then return "Multiple attackers" end
    if s.momentumWake then return "Recheck the next swing" end
    if ns.db.layoutMode=="compact" then
        local rate=ns.XPRate()
        return rate and fmt("%.0f XP/h",rate) or (s.cp and fmt("%d CP",s.cp))
    end
end

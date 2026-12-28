local _, ns = ...
local current, history, byMode, starts = nil, {}, {}, {}
local recent = {}
local modes = {"Boss", "Pack", "Leveling", "Normal"}

-- Keep historical mode keys stable for saved baselines and fight comparisons.
function ns.ReportModeLabel(mode)
    if mode=="Pack" then return ns.L and ns.L.pack or "Multiple enemies" end
    return mode
end

local function counters()
    return {duration=0, slice=0, sliceSeen=0, opening=0, initialCap=0, midCap=0, drops=0, prompted=0, capped=0, energySeen=0,
            pool=0, guide=0, client=0, rotation=0, peakPool=0, peakCap=0}
end
local session, fights = counters(), 0

local function add(total, part)
    for key, value in pairs(part) do
        if key=="peakPool" or key=="peakCap" then
            total[key] = math.max(total[key], value)
        else
            total[key] = total[key] + value
        end
    end
end

local function category(cfg, label)
    if cfg then
        if cfg.preset == "boss" then return "Boss" end
        if cfg.preset == "pack" then return "Pack" end
        if cfg.fight == "level" then return "Leveling" end
        return "Normal"
    end
    if label == "Boss" or label == "Pack" then return label end
    if label == ns.ReportModeLabel("Pack") then return "Pack" end
    return label:find("Leveling", 1, true) and "Leveling" or "Normal"
end

-- Session counters are separate from the optional saved Energy summaries.
local function kickTotals()
    return {ready=0,healing=0,switches=0,reserves=0,casts=0,responses=0,seconds=0,rechecks=0,recovery=0,
        healMatches=0,energy=0,cooldown=0,late=0,timedPulls=0}
end

function ns.RecapStart(partial)
    if current then return end
    local label = ns.ModeLabel()
    local mode = category(ns.db, label)
    local now = GetTime()
    current = {at=now, began=now, partial=partial, decisions={}, events={drops={}}, startLabel=label, mode=mode, startMode=mode, parts={}, pauses={}}
    current.interrupts=kickTotals()
end

-- Only fixed messages from the filtered snapshot and hide() reach here.
-- An unreadable target or cast is different from a confirmed ordinary pause.
local ordinary = {
    ["Your character is dead."]=true, ["Dismount to see combat advice."]=true,
    ["Waiting for your cast to finish."]=true, ["Waiting for your channel to finish."]=true,
    ["No learned ability is available for a reminder."]=true,
    ["Crowd control on target. Avoid damage."]=true,
    ["Gouge is active. Avoid breaking it with damage."]=true,
    ["No valid target."]=true, ["Out of melee range."]=true,
    ["Advice disabled."]=true, ["Preview active."]=true,
}
local function pauseLabel(s, reason, detail, cfg)
    if reason=="CONFIRM" then return "Waiting for Energy to update after Kick." end
    if reason=="CONTROL" and s and s.targetControl then return "Crowd control on target. Avoid damage." end
    if reason=="CONTROL" then return "Gouge is active. Avoid breaking it with damage." end
    if reason=="DISABLED" or (cfg and cfg.enabled==false) then return "Advice disabled." end
    if reason=="TEST" then return "Preview active." end
    if reason=="RANGE" or (s and s.melee==false) then return "Out of melee range." end
    local why = s and s.pause or (not s and detail)
    if why then return why end
    if reason=="NO_TARGET" then return "No valid target." end
    return "No observation."
end

-- r.observation is a reusable copy of the last public HUD reading.
-- Its resources can change without a new entry in the decision ring.
local function copyReading(reading,result)
    if not reading then return end
    if result then
        for k in pairs(result) do result[k]=nil end
    else
        result={}
    end
    for k,v in pairs(reading) do result[k]=v end
    return result
end

-- Flatten only public inputs used by the decision. Assign every field
-- on reuse so an unreadable value never inherits an earlier reading.
local function capture(row,s,now)
    row.insight,row.nextMove=s.insight,s.nextMove
    local cfg=s.config
    row.points,row.energy,row.maximum=s.cp,s.energy,s.maximum
    row.afterKick=s.afterKick
    row.strategy,row.margin=cfg.strategy,cfg.margin
    row.held,row.burstOnly=cfg.held,cfg.burstOnly
    row.threshold=s.known and s.known.evis and ns.FinishAt(s) or nil
    -- Seconds predicted at the time of the suggestion. Never store a live
    -- deadline or treat a recheck as a cast response.
    row.sliceLeft,row.waitNeeded,row.waitDelay=s.sliceLeft,s.waitNeeded,s.waitDelay
    row.cost=s.waitCost or (s.cost and s.cost[row.key])
    row.regen,row.evisCost=s.regen,s.cost and s.cost.evis
    row.projected,row.wait,row.secondCost=nil,nil,nil
    row.kickDelay,row.castLeft=nil,nil
    if row.detail=="SHORT_BUILD" or row.detail=="SHORT_TWO" then
        row.projected,row.wait,row.secondCost=ns.ShortEnergyAfter(s,row.key)
    elseif row.key=="kick" then
        row.kickDelay=s.kickDelay
        row.castLeft=s.castEnd and math.max(0,s.castEnd-now)
    end
end

local function observeReading(r,s,key)
    local entry=r.previous
    if not key or not entry then r.observation=nil return end
    local row=r.observation or {}
    row.key,row.reason,row.detail=entry.key,entry.reason,entry.detail
    row.id,row.texture,row.spell=entry.id,entry.texture,entry.spell
    row.time,row.mode=r.at-r.began,r.mode
    capture(row,s,r.at)
    r.observation=row
    if key=="kick" then
        -- Keep the latest visible suggestion, including a forecast.
        local kick=r.events.kick or {}
        kick.replay=copyReading(row,kick.replay)
        r.events.kick=kick
        if row.detail=="HEAL" or row.reason=="SWITCH" then
            local heal=r.events.heal or {}
            heal.replay=copyReading(row,heal.replay)
            r.events.heal=heal
        end
    end
end

-- Copy the advice at the start of a streak. The eight decision records are
-- recycled, so a highlight must never point at one of those mutable records.
local function span(r, kind, running, seconds, start)
    if seconds<=0 then return 0 end
    local row=r[running]
    if not row then
        local p=r.previous
        row={at=start, mid=r.belowCap, mode=r.mode, spell=p and p.spell, reason=p and p.reason, kind=kind,
             replay=copyReading(r.observation)}
        r[running]=row
    end
    row.seconds=seconds
    local best=r.events[kind]
    if not best or seconds>best.seconds then r.events[kind]=row end
    return seconds
end

-- Attribute the elapsed interval to the previous snapshot, even when
-- the mode just changed. Pauses never contribute to readable time.
local function advance(r, now)
    local dt = now - r.at
    if dt <= 0 then return end
    local start=r.at-r.began
    r.at = now
    local part = r.parts[r.mode] or counters()
    r.parts[r.mode] = part
    part.duration = part.duration + dt
    if r.left ~= nil then
        part.sliceSeen = part.sliceSeen + dt
        part.slice = part.slice + math.min(dt, r.left)
        if not r.startedBuff then part.opening = part.opening+dt end
        -- A back-to-back aura update at the same time (including combat
        -- exit) has no measured gap. Commit a drop only after time passed.
        if r.drop then
            part.drops = part.drops+1
            if r.drop.prompted then part.prompted = part.prompted+1 end
            local drops=r.events.drops
            if #drops==6 then table.remove(drops,1) end
            drops[#drops+1]=r.drop
            for i,d in ipairs(drops) do
                d.index=i
                if d.replay then d.replay.dropIndex,d.replay.dropTime=i,d.at end
            end
            r.drop = nil
        end
    end
    if r.full ~= nil then
        part.energySeen = part.energySeen + dt
        if r.full then
            part.capped=part.capped+dt
            if r.belowCap then
                part.midCap=part.midCap+dt
            elseif start==0 or (r.capSpan and r.capSpan.at==0) then
                part.initialCap=part.initialCap+dt
            end
        else
            r.belowCap=true
        end
    end
    if r.source then
        part[r.source] = part[r.source] + dt
    else
        local why = r.pause or "No observation."
        r.pauses[why] = (r.pauses[why] or 0) + dt
    end
    if r.pool then part.pool = part.pool + dt end
    -- A gap or a mode change ends a streak. Never bridge unavailable data.
    r.capRun = r.full and span(r,"cap","capSpan",(r.capRun or 0)+dt,start) or 0
    r.poolRun = r.pool and span(r,"pool","poolSpan",(r.poolRun or 0)+dt,start) or 0
    part.peakCap = math.max(part.peakCap, r.capRun)
    part.peakPool = math.max(part.peakPool, r.poolRun)
end

-- Stop matching the old Kick immediately, even if two casts have the same
-- end time and the HUD never gets an intervening frame. Keep the previous
-- reading for elapsed-time accounting until the queued snapshot arrives.
function ns.RecapTargetCastStarted()
    if current then current.counted,current.reserved,current.healLimit,current.matched=nil,nil,nil,nil end
    local row=current and current.previous
    if row and row.key=="kick" and row.reason~="SWITCH" then
        row.closed=true
        current.newKick=true
    end
end

-- The HUD can move directly between two viable healers. Count that
-- transition without writing a name, unit token or GUID into the recap.
function ns.RecapNewSwitch()
    if current then current.newKick=true end
end

-- A target heal can move from cooldown to low Energy to ready. Keep only
-- the last confirmed limit until a prompt is actually shown for this cast.
local function observeHeal(r,s,reason)
    if r.counted or not s.interruptible or not (s.healing or r.healLimit) then return end
    local limit=s.healLimit
    if not limit and reason~="INTERRUPT" then return end
    local old,k=r.healLimit,r.interrupts
    if old==limit then return end
    if old then k[old]=k[old]-1 end
    if limit then k[limit]=k[limit]+1 end
    r.healLimit=limit
end

-- Eight recent changes to visible advice. No targets or raw snapshots.
local function record(r, key, reason, detail, s)
    if not key then return end
    local name = ns.book.labels[key] or key
    local prev = r.previous
    if r.newKick then prev,r.newKick=nil,nil end
    local id=ns.book.known and ns.book.known[key]
    local texture=ns.book.icons and ns.book.icons[key]
    if prev and prev.id==id and prev.texture==texture and prev.spell == name and prev.reason == reason and prev.detail == detail
       and prev.mode == r.mode then return end
    local entries = r.decisions
    local totals=r.interrupts
    if reason=="SWITCH" then
        totals.switches=totals.switches+1
    elseif reason=="PREPARE" and not r.reserved then
        totals.reserves=totals.reserves+1
        r.reserved=true
    elseif reason=="INTERRUPT" then
        if not r.counted then
            r.counted=true
            totals.ready=totals.ready+1
        end
        -- A cast can become identifiable as a heal after its first prompt.
        if detail=="HEAL" and r.counted~="HEAL" then
            r.counted="HEAL"
            totals.healing=totals.healing+1
        end
    end
    if s.afterKick then
        totals.rechecks=totals.rechecks+1
        totals.recovery=totals.recovery+s.afterKick
    end
    local entry = #entries == 8 and table.remove(entries,1) or {}
    entry.time, entry.mode, entry.spell = r.at-r.began, r.mode, name
    entry.key, entry.reason, entry.detail = key, reason, detail
    -- Eight session-only rows. Only public values that were available
    -- at the start of a suggestion are eligible for the replay.
    entry.id,entry.texture,entry.delay,entry.actual=id,texture,nil,nil
    capture(entry,s,r.at)
    entry.closed=reason=="WAIT" or reason=="POOL" or reason=="GUIDE" or reason=="CLIENT" or reason=="PREPARE" or reason=="SWITCH"
    entries[#entries+1], r.previous = entry, entry
end

-- Changes that affect the choices shown are relevant to comparison.
-- A reaction margin can differ between benchmarks but stays fixed in trends.
local function observeSetup(r, cfg, short)
    if not cfg then return end
    local cleave = cfg.preset == "normal" and cfg.cleave or false
    local threshold=short and cfg.threshold or 0
    local adaptive=cfg.adaptive==true and cfg.preset=="normal" and cfg.fight~="short"
    local autoFinish=adaptive and cfg.autoFinish==true and short and cfg.strategy=="balanced" or false
    local forecasting=cfg.kick and cfg.kickPredict or false
    local survival=cfg.preset=="normal" and cfg.fight=="level" and cfg.survival==true
    local held,burstOnly=cfg.held==true,cfg.burstOnly==true
    local blade=cfg.preset~="boss" and (cfg.preset=="pack" or cleave or cfg.burst) and cfg.blade or false
    local rush=cfg.burst and cfg.rush or false
    local cold=cfg.burst and cfg.cold or false
    if not r.setup then
        r.setup = {goal=cfg.goal or "xp",adaptive=adaptive,autoFinish=autoFinish,forecasting=forecasting,held=held,burstOnly=burstOnly,strategy=cfg.strategy, encounter=cfg.encounter, weapon=cfg.weapon, short=short, dagger=cfg.dagger, cleave=cleave, burst=cfg.burst, margin=cfg.margin,
            threshold=threshold, blade=blade, rush=rush, cold=cold, kick=cfg.kick, assist=cfg.assist,heals=cfg.kickHeals==true,survival=survival}
    else
        local p = r.setup
        if p.goal~=(cfg.goal or "xp") or p.autoFinish~=autoFinish or p.adaptive~=adaptive or p.forecasting~=forecasting or p.held~=held or p.burstOnly~=burstOnly or p.encounter~=cfg.encounter or p.weapon~=cfg.weapon or p.strategy~=cfg.strategy or p.short ~= short or p.dagger ~= cfg.dagger or p.cleave ~= cleave
           or p.burst ~= cfg.burst or p.margin ~= cfg.margin or p.threshold~=threshold
           or p.survival~=survival or p.heals~=(cfg.kickHeals==true) or p.blade~=blade or p.rush~=rush or p.cold~=cold or p.kick~=cfg.kick or p.assist~=cfg.assist then
            r.mixed = true
        end
    end
end

function ns.RecapObserve(s, reason, key, detail)
    local r = current
    if not r then return end
    local now = GetTime()
    local before, prompt, elapsed = r.left, r.prompt, now - r.at
    advance(r, now)
    local cfg = s and s.config or ns.db
    local mode = category(cfg, not cfg and ns.ModeLabel())
    if r.mode ~= mode then
        r.capRun, r.poolRun, r.mixed = 0, 0, true
        r.capSpan,r.poolSpan=nil,nil
        r.drop = nil
        before = nil
    end
    r.mode = mode
    r.left, r.full, r.source, r.pool, r.prompt = nil, nil, nil, nil, nil
    if not s or (not s.valid and reason~="SWITCH") or s.busy or (s.melee == false and key~="kick" and key~="sprint") or not reason
        or reason == "RANGE" or reason == "HIDDEN" or reason == "TEST" or reason=="CONTROL" or reason=="CONFIRM"
        or reason == "DISABLED" or reason == "UNKNOWN" or reason == "NO_TARGET" then
        r.pause = pauseLabel(s, reason, detail, cfg)
        r.observation=nil
        r.previous, r.capRun, r.poolRun, r.drop = nil, 0, 0, nil
        r.capSpan,r.poolSpan=nil,nil
        return
    end
    r.pause = nil
    -- Crossing a health boundary is not a settings change.
    local configured=s.baseShort
    if configured==nil then configured=s.short end
    if not r.setup or cfg~=ns.db or configured~=r.lastShort or not r.defaultConfig or ns.settingsRevision~=r.revision then
        observeSetup(r, cfg, configured)
        r.lastShort,r.defaultConfig,r.revision=configured,cfg==ns.db,ns.settingsRevision
    end
    r.kickEnd=reason=="INTERRUPT" and s.castEnd or nil
    observeHeal(r,s,reason)
    local prior = r.observation
    record(r, key, reason, detail, s)
    r.source = reason == "CLIENT" and "client" or reason == "GUIDE" and "guide" or "rotation"
    r.pool = reason == "POOL"
    if not r.pool then r.poolRun,r.poolSpan = 0,nil end
    if s.stealth or s.switchOnly then r.capRun,r.drop,r.capSpan,r.observation=0,nil,nil,nil return end
    -- Snapshot already filters protected values. Never read from widgets.
    r.left = s.sliceLeft
    if r.left ~= 0 then r.drop = nil end
    if r.left and r.left > 0 then
        if not r.startedBuff then r.events.first={at=now-r.began, mode=mode, kind="first"} end
        r.startedBuff = true
        r.prompt = key == "slice" and (reason=="REFRESH" or reason=="WAIT" or reason=="POOL")
    elseif r.left == 0 and before and before > 0 then
        -- Count only consecutive readable up -> down observations.
        -- Estimated expiry by itself cannot establish a drop.
        r.drop = {at=now-r.began,mode=mode,kind="drop",spell=prior and prior.spell,
            replay=copyReading(prior),reason=prior and prior.reason, prompted=prompt and before<=2 and elapsed>=before-0.05 and elapsed<=before+1}
    end
    observeReading(r,s,key)
    if s.energy and s.maximum and s.maximum > 0 then r.full = s.energy >= s.maximum end
    if not r.full then r.capRun,r.capSpan = 0,nil end
end

-- Measure only the first confirmed success for the exact displayed rank.
-- Any intervening player success closes that observation, even if opaque.
function ns.ObserveSuccess(id)
    if current and id and ns.book and id==ns.book.known.kick then
        current.interrupts.casts=current.interrupts.casts+1
    end
    local row=current and current.previous
    if not row or row.closed then return end
    row.closed=true
    if id and ns.book and (row.reason=="BUILD" or row.reason=="SPEND" or row.reason=="ENERGY"
        or row.reason=="BURST" or row.reason=="HASTE" or row.reason=="REFRESH") then
        for key,spell in pairs(ns.book.known) do
            if id==spell then row.actual=ns.book.labels[key] or key break end
        end
    end
    if id and row.detail=="DYING" and row.reason=="SPEND" and row.key=="evis"
       and (id==ns.book.known.strike or id==ns.book.known.backstab) then
        current.lowBuilders=(current.lowBuilders or 0)+1
    end
    if not id or id~=row.id then return end
    local now=GetTime()
    if row.reason=="INTERRUPT" and (current.matched or (current.kickEnd and now>=current.kickEnd)) then return end
    local dt=now-current.began-row.time
    if dt<0 then return end
    row.delay=dt
    if row.reason=="INTERRUPT" then
        current.matched=true
        local k=current.interrupts
        k.responses,k.seconds=k.responses+1,k.seconds+dt
        k.timedPulls=1
        if row.margin and dt>row.margin+1e-6 then k.late=k.late+1 end
        if current.counted=="HEAL" then k.healMatches=k.healMatches+1 end
        local highlight=current.events.heal
        if row.detail=="HEAL" and highlight and highlight.replay then
            highlight.replay.delay=dt
            highlight.replay.time=row.time
        end
    end
    current.samples=(current.samples or 0)+1
    current.seconds=(current.seconds or 0)+dt
end

local cues,answers=0,0
function ns.SessionKicks() return cues,answers end
function ns.RecapEnd(partial)
    if not current then return end
    advance(current, GetTime())
    local total, labels = counters(), {}
    for _, mode in ipairs(modes) do
        local part = current.parts[mode]
        if part then
            byMode[mode] = byMode[mode] or counters()
            add(byMode[mode], part)
            add(total, part)
            labels[#labels+1] = ns.ReportModeLabel(mode)
        end
    end
    add(session, total)
    fights = fights + 1
    starts[current.startMode] = (starts[current.startMode] or 0) + 1
    if history[1] then
        history[1].decisions,history[1].events,history[1].saved,history[1].pauses = nil,nil,nil,nil
    end
    table.insert(history, 1, {total=total, startLabel=current.startLabel, mode=current.startMode,
        mixed=current.mixed, partial=partial or current.partial, setup=current.setup, decisions=current.decisions, events=current.events,
        modes=#labels > 0 and table.concat(labels, "/") or ns.ReportModeLabel(current.mode)})
    if #history > 10 then table.remove(history) end
    local last=history[1]
    last.interrupts=current.interrupts
    cues,answers=cues+last.interrupts.ready,answers+last.interrupts.responses
    last.lowBuilders=current.lowBuilders
    last.samples,last.seconds,last.pauses=current.samples,current.seconds,current.pauses
    if last.setup and not last.mixed and not last.partial and total.duration>0 and (total.energySeen>0 or total.sliceSeen>0) then
        local list=recent[last.mode] or {}
        recent[last.mode]=list
        table.insert(list,1,last)
        if #list>24 then table.remove(list) end
        if ns.db and ns.db.saveHistory then ns.SaveSummary(last) end
    end
    current = nil
    return true
end

-- Completed fights only. Keep the same clock and coverage rules as /stempo session.
function ns.SessionEnergy()
    return session.midCap,session.initialCap,session.energySeen
end

function ns.SessionHistory()
    return history,fights
end

function ns.LastFight()
    return history[1]
end

function ns.SameSetup(a,b,trial)
    return a.encounter==b.encounter and (a.held or false)==(b.held or false)
       and (a.burstOnly or false)==(b.burstOnly or false)
       and (a.adaptive or false)==(b.adaptive or false)
       and (a.goal or "xp")== (b.goal or "xp") and (a.autoFinish or false)==(b.autoFinish or false)
       and (a.forecasting or false)==(b.forecasting or false)
       and (a.heals or false)==(b.heals or false)
       and (a.survival or false)==(b.survival or false)
       and (trial or (a.weapon==b.weapon and a.dagger==b.dagger and (a.strategy or "balanced")== (b.strategy or "balanced")))
       and a.short==b.short and a.cleave==b.cleave and a.burst==b.burst
       and (a.version==1 or (a.threshold==b.threshold and a.blade==b.blade and a.rush==b.rush
       and a.cold==b.cold and a.kick==b.kick and a.assist==b.assist))
end

-- Restored summaries are separate from live recaps. Only the prior
-- session is appended, so saving a fight never counts it twice.
local function candidates(mode,limit)
    limit=limit or 10
    local rows={}
    for _,f in ipairs(recent[mode] or {}) do
        if #rows==limit then break end
        rows[#rows+1]=f
    end
    if ns.db.saveHistory and ns.priorReports then
        for _,f in ipairs(ns.priorReports[mode] or {}) do
            if #rows==limit then break end
            rows[#rows+1]=f
        end
    end
    return rows
end

-- Explicit mode reports use the latest complete setup for that mode
-- and the selected labels, without changing the live preset.
function ns.ReportGroup(mode,shortOnly)
    local db=ns.RotationConfig()
    local base
    if not mode then
        mode=category(db)
        local snapshot={}
        observeSetup(snapshot,db,ns.ShortFight(db,ns.book))
        base=snapshot.setup
    end
    local group,ref={}
    for _,fight in ipairs(candidates(mode,24)) do
        local p,r=fight.setup,fight.total
        if p.encounter==db.encounter and p.weapon==db.weapon and (not shortOnly or p.short) then
            base=base or p
            if ns.SameSetup(p,base) and p.margin==base.margin then
                local duration=ref and ref.total.duration or r.duration
                if r.duration>=0.8*duration and r.duration<=1.2*duration then
                    ref=ref or fight
                    group[#group+1]=fight
                end
            end
        end
    end
    return group,ref
end

function ns.ReportFight()
    local last,db=history[1],ns.RotationConfig()
    if last and (last.mixed or last.partial or not last.setup) then return last end
    local mode=category(db)
    if last and last.total.energySeen==0 and last.total.sliceSeen==0 then return last end
    local snapshot={}
    observeSetup(snapshot,db,ns.ShortFight(db,ns.book))
    for _,f in ipairs(candidates(mode)) do
        if f.setup.margin==db.margin and ns.SameSetup(f.setup,snapshot.setup) then return f end
    end
end

function ns.MatchingFights(last, limit, minimum, matchDuration)
    local out={}
    for _,f in ipairs(candidates(last.mode)) do
        if f.setup.margin==last.setup.margin and ns.SameSetup(f.setup,last.setup)
           and f.total.duration>=(minimum or 0)
           and (not matchDuration or (f.total.duration>=last.total.duration*0.8
                and f.total.duration<=last.total.duration*1.2)) then
            out[#out+1]=f.total
            if #out==limit then break end
        end
    end
    return out
end

-- Compare one setting at a time without mutating the live or saved
-- setup. Keep the same duration window as Combat Insights.
local function comparisonGroups(last,key,limit)
    local groups={}
    local ref=last.setup
    local test={}
    for k,v in pairs(ref) do test[k]=v end
    for _,fight in ipairs(candidates(last.mode,limit)) do
        local p,t=fight.setup,fight.total
        local value=p[key] or (key=="strategy" and "balanced")
        test[key]=value
        if value and p.margin==test.margin and ns.SameSetup(test,p) and
            t.duration>=0.8*last.total.duration and t.duration<=1.2*last.total.duration then
            local list=groups[value] or {}
            groups[value]=list
            list[#list+1]=t
        end
    end
    return groups
end

function ns.StrategyGroups(last)
    return comparisonGroups(last,"strategy",10)
end

function ns.TuningGroups(last)
    return comparisonGroups(last,last.setup.short and "threshold" or "margin",24)
end

function ns.ReplayHighlight(kind)
    local events=not current and history[1] and history[1].events
    if not events then return end
    local event=events[kind]
    local slot=kind:match("^drop ([1-6])$")
    if slot or kind=="drop" then event=events.drops[tonumber(slot) or #events.drops] end
    return event and event.replay
end

function ns.RecentDecisions()
    local fight = current or history[1]
    return fight and fight.decisions, current ~= nil
end

function ns.ClearSession()
    cues,answers=0,0
    if ns.ResetScores then ns.ResetScores() end
    if ns.ResetApex then ns.ResetApex() end
    recent={}
    if ns.InitReports then ns.InitReports() end
    history, byMode, starts, session, fights = {}, {}, {}, counters(), 0
    if ns.RefreshControls then ns.RefreshControls() end
    if current then
        local now = GetTime()
        -- Preserve the displayed state without restarting the buff timer.
        if current.left then current.left = math.max(0, current.left - (now - current.at)) end
        current.at, current.parts, current.startLabel = now, {}, ns.ModeLabel()
        current.pauses = {}
        current.startMode, current.capRun, current.poolRun = current.mode, 0, 0
        current.samples,current.seconds=nil,nil
        current.interrupts,current.counted,current.reserved=kickTotals(),nil,nil
        current.lowBuilders,current.healLimit,current.matched,current.kickEnd=nil,nil,nil,nil
        current.belowCap=nil
        current.observation=nil
        current.began, current.decisions, current.previous = now, {}, nil
        current.events,current.capSpan,current.poolSpan={drops={}},nil,nil
        current.setup,current.partial=nil,true
        if ns.db and ns.book then
            local cfg=ns.RotationConfig()
            observeSetup(current,cfg,ns.ShortFight(cfg,ns.book))
        end
        current.mixed, current.prompt, current.drop = nil, nil, nil
        current.startedBuff = current.left and current.left > 0
        print("Sinister Tempo - Session cleared. Current combat tracked from now.")
    else
        print("Sinister Tempo - Session cleared.")
    end
end

local function completed()
    if fights > 0 then return true end
    print("Sinister Tempo - No completed combat this session.")
end

local format = string.format
function ns.PrintSummary()
    local last = history[1]
    if not last then return end
    local r = last.total
    local slice = r.sliceSeen>0 and format("%.0f%% of %.1fs",100*r.slice/r.sliceSeen,r.sliceSeen) or "unknown"
    local cap = r.energySeen>0 and format("%.1fs of %.1fs",r.capped,r.energySeen) or "unknown"
    print(format("Sinister Tempo   %s   %.1fs   SnD %s   Capped %s   /stempo recap",last.modes,r.duration,slice,cap))
end

local function source(label, seconds, shown)
    return format("%s %.1fs (%.0f%%)", label, seconds, 100 * seconds / shown)
end

function ns.Availability()
    if not completed() then return end
    local last = history[1]
    local r = last.total
    print(format("Sinister Tempo - Last combat availability   %.1fs%s", r.duration, last.partial and " (partial)" or ""))
    if r.duration <= 0 then return print("No elapsed combat time.") end
    local unavailable, labels = 0, {}
    for why, seconds in pairs(last.pauses) do
        unavailable = unavailable + seconds
        labels[#labels+1] = why
    end
    print(source("Local", r.rotation, r.duration) .. "   " .. source("WoW", r.client, r.duration)
        .. "   " .. source("Guide", r.guide, r.duration) .. "   " .. source("Unavailable", unavailable, r.duration))
    table.sort(labels, function(a,b)
        if ordinary[a] ~= ordinary[b] then return ordinary[a] == true end
        return a < b
    end)
    for _, why in ipairs(labels) do
        print(format("%s   %.1fs   %s", ordinary[why] and "Ordinary" or "Unknown", last.pauses[why], why))
    end
end

local function report(r)
    local slice, energy = "unknown", "unknown"
    if r.sliceSeen > 0 then
        slice = format("%.0f%% uptime over %.1fs readable   Opening %.1fs   Later gaps %.1fs   Drops %d",
            100*r.slice/r.sliceSeen, r.sliceSeen, r.opening, math.max(0,r.sliceSeen-r.slice-r.opening), r.drops)
    end
    if r.energySeen > 0 then
        energy = format("%.1fs over %.1fs readable (%.1f%%, longest %.1fs)",
            r.capped, r.energySeen, 100*r.capped/r.energySeen, r.peakCap)
    end
    print("Estimated Slice and Dice   " .. slice .. "    Energy capped   " .. energy)
    local shown = r.rotation + r.client + r.guide
    local sources = "No suggestions shown"
    if shown > 0 then
        sources = source("Local", r.rotation, shown) .. "   " .. source("WoW", r.client, shown)
            .. "   " .. source("Guide", r.guide, shown)
    end
    print(format("Time shown   %s   Pool Energy %.1fs (longest %.1fs)", sources, r.pool, r.peakPool))
end

function ns.RecapPrint()
    if not completed() then return end
    local last = history[1]
    print(format("Sinister Tempo - Last combat %.1fs   Starting mode %s", last.total.duration, ns.ReportModeLabel(last.startLabel)))
    report(last.total)
end

function ns.SessionPrint()
    if not completed() then return end
    print(format("Sinister Tempo - Session   Completed fights %d   %.1fs", fights, session.duration))
    print(format("Fights by starting mode   Boss %d   %s %d   Leveling %d   Normal %d",
        starts.Boss or 0, ns.ReportModeLabel("Pack"), starts.Pack or 0, starts.Leveling or 0, starts.Normal or 0))
    report(session)
    if ns.SessionCoaching then ns.SessionCoaching() end
end

function ns.HistoryPrint()
    if not completed() then return end
    print("Sinister Tempo - Recent fights, newest first. Estimated uptime uses readable time.")
    for i, fight in ipairs(history) do
        local r = fight.total
        local slice = r.sliceSeen > 0 and format("%.0f%% of %.1fs", 100*r.slice/r.sliceSeen, r.sliceSeen) or "unknown"
        local cap = r.energySeen > 0 and format("%.1fs of %.1fs", r.capped, r.energySeen) or "unknown"
        print(format("#%d   %s   %.1fs   SnD %s   Capped %s   Pool %.1fs",
            fights-i+1, fight.modes, r.duration, slice, cap, r.pool)
            .. (ns.SetupLabel and fight.setup and ("   "..ns.SetupLabel(fight.setup)) or ""))
    end
end

function ns.ComparePrint()
    if not completed() then return end
    print("Sinister Tempo - Time by mode in completed fights")
    for _, mode in ipairs(modes) do
        local r = byMode[mode]
        if r then
            print(format("%s   %.1fs   Fights started %d", ns.ReportModeLabel(mode), r.duration, starts[mode] or 0))
            report(r)
        end
    end
end

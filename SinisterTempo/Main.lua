local addonName, ns = ...
local L = ns.L
local events = CreateFrame("Frame")
local started, queued, refreshBook, outside = false, false, true, false
local lastValid, lastReason, lastKey, lastDetail = false, "HIDDEN", nil, nil
local knownCP, knownEnergy, knownSlice
-- Retain only the current filtered decision, never a history of snapshots.
local displayed, pauseReason
local timer, scheduled, timerKind, energyOnly, powerBurst
local generation=0
local freshChoice=true
local sounded=false
local activeCast,pendingBar,lastKickBar
local switchWake
local recoverUntil,preKickEnergy,newTargetCast,spentCast
local recentDebit
local verifySpend
local dirtyHints=true
local queue

local function cancelTimer()
    if timer then
        timer:Cancel()
        timer, scheduled, timerKind = nil, nil, nil
    end
end

local function wake(id)
    -- A callback already dispatched when the target changed must not
    -- consume the replacement timer or queue stale work.
    if not timer or generation~=id then return end
    local checking=(timerKind=="energy" or timerKind=="kickEnergy") and timerKind
    if timerKind=="kickEnergy" and displayed then displayed.kickWake=0 end
    if checking=="energy" and displayed then displayed.waitAt=0 end
    timer, scheduled, timerKind = nil, nil, nil
    queue(checking)
end

-- Carry the absolute deadline across repeat observations. Once elapsed,
-- leave it spent until the underlying shortage changes. The wake only
-- queues a normal snapshot, never a simulated power gain or a cast.
local energyGrace=ns.energyGrace

-- Keep the player's absolute Energy check through a manual switch and
-- its target START notification, even when the cast identity is opaque.
-- The receiver validates this short-lived record against a new snapshot.
local function carrySwitchWake()
    local s=displayed
    if s and (lastReason=="SWITCH" or s.switchForecast) and timerKind=="kickEnergy" and scheduled>GetTime() then
        switchWake={known=s.known,energy=s.energy,maximum=s.maximum,kickCost=s.kickCost,
            kickDelay=s.kickDelay,kickWake=s.kickWake,kickEarly=s.kickEarly,switchForecast=true}
    end
end

local function energyDeadline(s,key,now)
    if not s.waitDelay or s.usable[key]~=false or s.waitAt==0 then return end
    local previous=displayed
    if not (s.model and s.model.tickDelay) and lastReason=="WAIT" and lastKey==key and previous and previous.waitAt
       and previous.known==s.known and previous.energy==s.energy and previous.cp==s.cp
       and previous.waitCost==s.waitCost and previous.maximum==s.maximum then
        -- Scale only the unelapsed part if regeneration changes. Keep
        -- the grace period fixed and never revive an elapsed check.
        s.waitAt=ns.RescaleWake(previous.waitAt,previous.waitDelay,s.waitDelay,now)
    else
        s.waitAt=now+s.waitDelay+energyGrace
    end
    if s.waitAt>now then return s.waitAt end
end

-- Only freshly observed state can promote a forecast to a recommendation.
local function schedule(s, key, reason, detail)
    local now=GetTime()
    local delay,kind=nil,"kick"
    if reason=="RECOVER" then
        delay,kind=math.max(0.001,recoverUntil-now),"recover"
    elseif reason=="CONFIRM" and s.actionDeadline then
        delay,kind=math.max(0.001,s.actionDeadline-now),"points"
    elseif reason=="CONFIRM" then
        -- One last catch-up read at 0.55s, anchored to the original Kick.
        -- Events still win immediately, even with prediction disabled.
        delay,kind=recoverUntil+0.35-now,"confirm"
        if delay<=0.0001 then return cancelTimer() end
    elseif reason=="CONTROL" then
        local expiry=s.controlEnd or s.gougeEnd
        if not expiry then return cancelTimer() end
        delay,kind=math.max(0.001,expiry-now),"gouge"
    elseif reason=="INTERRUPT" then
        if not s.castEnd then return cancelTimer() end
        -- Re-read the current target even if STOP is late or never arrives.
        delay=math.max(0.001,s.castEnd-now)
    elseif reason=="SWITCH" or reason=="PREPARE" then
        local change=reason=="SWITCH" and ns.switchTime or 0
        local latest=s.castLeft-(s.kickMargin or s.config.margin)-change
        if s.kickWake and s.kickWake>now then
            -- The readiness check already includes the Energy wait. Drop
            -- the optional grace when it would cross the reaction cutoff.
            delay,kind=s.kickWake-now,"kickEnergy"
            if delay>=latest or s.kickEarly then
                s.kickEarly=true
                delay=math.max(0.001,delay-energyGrace)
            end
        else
            delay=math.max(0.001,latest-(s.kickDelay or 0))
        end
    else
        local boundary = ns.NextBoundary(s, key, reason, detail)
        if boundary and s.sliceLeft>boundary then
            delay,kind=s.sliceLeft-boundary+0.03,"slice"
        end
        -- The earlier check reads both resources and auras again. The
        -- original wait deadline survives an earlier Slice boundary.
        if reason=="WAIT" then
            local due=energyDeadline(s,key,now)
            if due and (not delay or due<=now+delay) then delay,kind=due-now,"energy" end
        end
        if reason=="SAVE" and s.momentumWake and s.momentumWake>0 and (not delay or s.momentumWake<delay) then
            delay,kind=s.momentumWake,"encounter"
        end
        -- Retire an old estimate even when there are no more health events.
        if s.planExpiry and s.planExpiry>now and (not delay or s.planExpiry<now+delay) then
            delay,kind=s.planExpiry-now,"encounter"
        end
        if s.pressure and s.pressure>now and (not delay or s.pressure<now+delay) then
            delay,kind=s.pressure-now,"encounter"
        end
    end
    if not delay then return cancelTimer() end
    local deadline=now+delay
    if scheduled and kind==timerKind then
        -- A replaced shortage must not inherit a previous Energy timer.
        if kind=="energy" or kind=="kickEnergy" then
            -- Absorb tiny rate changes within half the grace period.
            if math.abs(scheduled-deadline)<energyGrace/2 then return end
        elseif scheduled<=deadline+(kind=="slice" and 0.01 or 0) then return end
    end
    cancelTimer()
    scheduled,timerKind=deadline,kind
    generation=generation+1
    local id=generation
    timer=C_Timer.NewTimer(delay,function() wake(id) end)
end

local function hide(reason, why)
    ns.RememberScene(nil)
    ns.ApexHide()
    ns.ResetCue()
    ns.InvalidateScore()
    pauseReason=why
    cancelTimer()
    displayed = nil
    ns.RecapObserve(nil,reason,nil,why)
    lastKey, lastReason, lastDetail = nil, reason, nil
    knownCP, knownEnergy, knownSlice = nil, nil, nil
    ns.Hide()
end

local function stopReplay()
    if ns.replayStep then
        ns.replayStep=nil
        if ns.panel and ns.panel:IsShown() and not InCombatLockdown() then
            ns.panel.reviewing=nil
            ns.RefreshPanel()
        end
        displayed,lastKey,lastReason,lastDetail=nil,nil,"HIDDEN",nil
        knownCP,knownEnergy,knownSlice=nil,nil,nil
        ns.Layout()
        ns.Hide()
    end
end

local function stopPractice()
    if ns.practice and ns.practice.timed then ns.Hide() end
    ns.practice=nil
end

-- One practice control. Its meaning is fixed by the visible prompt. It
-- never issues a game action or accepts real combat events as answers.
local function practiceStep(respond)
    local r=ns.practice
    if not r or not r.timed then return end
    if InCombatLockdown() or outside then stopPractice() return end
    local now=GetTime()
    if r.phase=="start" then
        if not respond then return end
        r=ns.StartTimedPractice(r.mode,ns.db.margin,now)
        r.timed,r.maximum=true,100
        ns.practice=r
    else
        if not respond and r.phase=="feedback" and now<r.nextAt then return end
        if not respond and r.nextDraw and now<r.nextDraw and now<r.deadline and
            (r.phase~="wait" or now<r.energyAt) then return end
        local action
        if respond and r.phase=="switch" then action="switch"
        elseif respond and r.phase=="kick" then action="kick" end
        ns.UpdateTimedPractice(r,now,action)
    end
    if r.phase=="done" then
        stopPractice()
        ns.PrintTimedPractice(r)
        return queue()
    end
    r.nextDraw=now+(ns.db.motion and 0.025 or 0.09)
    ns.RenderTimedPractice(r,now)
end

function ns.PracticeTick() practiceStep(false) end
function ns.PracticeResponse() practiceStep(true) end

function ns.PracticeCommand(arg)
    if InCombatLockdown() then return print(L.COMBAT) end
    if arg=="off" then stopPractice() queue() return end
    if arg=="respond" then return ns.PracticeResponse() end
    if not ns.db.enabled or ns.db.unlocked then return print("Enable and lock the HUD first with /stempo on and /stempo lock.") end
    if not ns.book or refreshBook then return print("Spell data is updating. Try /stempo practice again.") end
    if arg=="reset" and ns.practice and ns.practice.timed then arg=ns.practice.mode end
    if L.practiceModes[arg] then
        if not ns.book.known.kick or not ns.book.icons.kick or not ns.book.rankTrusted.kick then return print(L.practiceLearn) end
        stopReplay()
        stopPractice()
        ns.practice={timed=true,mode=arg,phase="start",points=0,energy=0,maximum=100,lesson=L.practiceStatus}
        print(L.practiceHelp)
        return queue()
    end
    local example,message=ns.PracticeExample(arg,ns.practice)
    if not example then return print(message) end
    stopReplay()
    stopPractice()
    ns.practice=example
    print("Practice · "..example.lesson.."   /stempo practice next or /stempo practice off")
    queue()
end

local function replayRow(rows,index)
    if type(index)=="string" then return ns.ReplayHighlight(index) end
    return rows and rows[index]
end

local function replayHeading(row,index,count)
    if row.dropIndex then
        return string.format("Replay · Before drop %d   Advice +%.1fs   Drop +%.1fs   %s   %s   %s",
            row.dropIndex,row.time,row.dropTime,row.mode,row.spell,L[row.reason] or L.UNKNOWN)
    end
    if type(index)=="string" then
        return string.format("Replay · %s   +%.1fs   %s   %s   %s",L.highlightsReplay[index],
            row.time,ns.ReportModeLabel(row.mode),row.spell,L[row.reason] or L.UNKNOWN)
    end
    return string.format("%s %d/%d   +%.1fs   %s   %s   %s",L.REPLAY,index,count,
        row.time,ns.ReportModeLabel(row.mode),row.spell,L[row.reason] or L.UNKNOWN)
end

function ns.ReplayCommand(arg)
    if InCombatLockdown() then return print(L.COMBAT) end
    if arg=="off" then stopReplay() queue() return end
    if not ns.db.enabled or ns.db.unlocked then return print("Enable and lock the HUD first with /stempo on and /stempo lock.") end
    local rows,active=ns.RecentDecisions()
    if active or not rows or #rows==0 then return print("No completed fight with suggestions to replay.") end
    local index=type(ns.replayStep)=="number" and ns.replayStep or 0
    if arg=="drop next" or arg=="drop prev" then
        local count=#ns.LastFight().events.drops
        if count==0 then return print("No observed drops to replay.") end
        local slot=type(ns.replayStep)=="string" and ns.replayStep:match("^drop (%d)$")
        local position=tonumber(slot) or (ns.replayStep=="drop" and count or 0)
        if arg=="drop next" then position=position%count+1
        else position=((position==0 and 1 or position)-2)%count+1 end
        index="drop "..position
    elseif arg:match("^drop [1-6]$") or L.highlightsReplay[arg] then index=arg
    elseif arg:match("^[1-8]$") then index=tonumber(arg)
    elseif arg=="" then index=1
    elseif arg=="next" then index=index%#rows+1
    elseif arg=="prev" then index=((index==0 and 1 or index)-2)%#rows+1
    else return print(L.replayHelp) end
    local row=replayRow(rows,index)
    if not row or not row.texture then
        return print("No replay for this highlight in the last fight.")
    end
    stopPractice()
    ns.replayStep=index
    if ns.panel and ns.panel:IsShown() then ns.RefreshPanel() end
    queue()
    print(replayHeading(row,index,#rows).."   "..ns.DecisionText(row.key,row.reason,row.detail))
    if arg=="" then print(L.replayHelp) end
end

-- Only compare filtered snapshots. The same aura can tick down normally,
-- but an actual refresh, changed price or availability ends the comparison.
local planKeys={"strike","backstab","evis","slice","blade","riposte","rush","cold","shank"}
local function sameLongPlan(s,old)
    if s.short or not s.sliceExpires or s.sliceExpires~=old.sliceExpires
       or (s.sliceLeft<=2)~=(old.sliceLeft<=2)
       or not s.cp or s.melee~=old.melee or s.maximum~=old.maximum
       or not s.regen or s.regen<=0 or not old.regen or old.regen<=0
       or not s.cost or not old.cost or not s.cost.slice or s.boot~=old.boot
       or s.shankGain~=old.shankGain or s.shankMinGain~=old.shankMinGain then return false end
    for i=1,#planKeys do
        local k=planKeys[i]
        if s.cost[k]~=old.cost[k] or s.usable[k]~=old.usable[k]
           or s.low[k]~=old.low[k] or s.ready[k]~=old.ready[k] then return false end
    end
    return true
end

local function update()
    local checking=energyOnly
    local powerUpdate=powerBurst and not refreshBook and not freshChoice and displayed
    powerBurst=nil
    local transferred=switchWake
    switchWake=nil
    queued,energyOnly=false,nil
    if not started or outside then return end
    if refreshBook then
        ns.RefreshBook()
        ns.TrainingRefresh()
        dirtyHints=true
        refreshBook = false
        if ns.panel and ns.panel:IsShown() then ns.RefreshControls() end
    end
    local cfg = ns.db
    if dirtyHints then
        dirtyHints=false
        ns.RefreshKeyHints()
    end
    pauseReason=nil
    if ns.practice and not InCombatLockdown() then
        cancelTimer()
        displayed,lastKey,lastReason,lastDetail=nil,nil,"TEST",nil
        knownCP,knownEnergy,knownSlice=nil,nil,nil
        if ns.practice.timed then return ns.RenderTimedPractice(ns.practice,GetTime()) end
        return ns.RenderPractice(ns.practice)
    end
    if ns.replayStep then
        local rows,active=ns.RecentDecisions()
        local row=replayRow(rows,ns.replayStep)
        if not active and not InCombatLockdown() and row and row.texture then
            cancelTimer()
            displayed,lastKey,lastReason,lastDetail=row,nil,"REPLAY",nil
            knownCP,knownEnergy,knownSlice=nil,nil,nil
            return ns.RenderReplay(row,ns.replayStep,#rows)
        end
        stopReplay()
    end
    if cfg.unlocked and not InCombatLockdown() then
        cancelTimer()
        displayed = nil
        ns.RecapObserve(nil)
        lastKey, lastReason, lastDetail = nil, "TEST", nil
        knownCP, knownEnergy, knownSlice = nil, nil, nil
        return ns.Preview()
    end
    ns.SelectPreview("off")
    if not cfg.enabled then return hide("DISABLED") end
    local previousSwitch=lastReason=="SWITCH" and displayed and displayed.switchUnit
    local previousKick=transferred or (not freshChoice and lastKey=="kick" and displayed)
    local s=ns.Snapshot(previousSwitch,previousKick,powerUpdate)
    ns.ObservePoints(s,GetTime())
    -- Sometimes the debit reaches the HUD one frame before cast success.
    -- Only pair an exact public price change with a recent matching Kick.
    if recentDebit and (recentDebit.expires<GetTime() or recentDebit.after~=s.energy) then recentDebit=nil end
    if lastReason=="INTERRUPT" and displayed and displayed.energy and displayed.kickCost
        and displayed.kickCost>0 and s.energy and s.energy>=0 and displayed.known==s.known
        and displayed.maximum==s.maximum and displayed.energy-s.energy==displayed.kickCost then
        recentDebit={before=displayed.energy,after=s.energy,expires=GetTime()+0.20}
    end
    lastValid = s.valid
    if ns.ObserveBestiary then ns.ObserveBestiary(s,GetTime()) end
    if s.castIdentity then
        ns.RecordEnemyCast(s,GetTime())
        s.castIdentity.bar=s.castIdentity.bar or pendingBar or (activeCast and activeCast.bar)
        activeCast=s.castIdentity
        s.castIdentity=nil
    end
    pendingBar=nil
    newTargetCast=false
    if spentCast then
        if not s.interruptible then spentCast=nil end
        s.interruptible=nil
    end
    -- Success can precede the enemy STOP, our cooldown and power update.
    -- Never debit an estimated cost or revive the just-used Kick prompt.
    if recoverUntil and not s.targetControl and (s.valid or s.switchOnly) then
        local expired=GetTime()>=recoverUntil
        if s.stealth or s.busy then
            recoverUntil,preKickEnergy=nil,nil
        elseif preKickEnergy and (not s.energy or s.energy==preKickEnergy
                or (not expired and s.energy>preKickEnergy)) then
            if not expired then
                hide("HIDDEN","Waiting for Energy to update after Kick.")
                return schedule(s,nil,"RECOVER")
            end
            -- Make a late reading visible without presenting an action.
            -- A separate confirmed interrupt or control can still win.
            s.confirmEnergy=true
        else
            s.interruptible=nil
            if not s.switchOnly then s.switchLeft=nil end
            s.afterKick=GetTime()-(recoverUntil-0.20)
            verifySpend=true
            recoverUntil,preKickEnergy=nil,nil
            freshChoice=true
        end
    end
    if s.valid and not (s.busy or s.stealth or s.melee == false) then
        knownCP, knownEnergy = s.cp ~= nil, s.energy ~= nil
        knownSlice = s.known.slice and not s.short and s.sliceLeft ~= nil
    else
        knownCP, knownEnergy, knownSlice = nil, nil, nil
    end
    -- A small re-entry gap prevents the same Energy observation alternating
    -- between two icons when the reported regeneration rate jitters.
    if displayed and lastKey and not freshChoice and displayed.known==s.known
       and s.energy and s.energy==displayed.energy and s.cp==displayed.cp then
        -- Re-enter a marginal short plan only after the forecast has
        -- recovered by 40 ms. Never extend an unaffordable plan.
        if (s.short or not s.known.slice)
           and lastKey~="kick" and s.maximum==displayed.maximum and s.cost and displayed.cost
           and s.cost.evis and s.cost.evis==displayed.cost.evis
           and s.cost.strike==displayed.cost.strike and s.cost.backstab==displayed.cost.backstab
           and s.usable.evis==displayed.usable.evis and s.usable.strike==displayed.usable.strike
           and s.usable.backstab==displayed.usable.backstab and s.ready.blade==displayed.ready.blade
           and s.ready.riposte==displayed.ready.riposte and s.ready.shank==displayed.ready.shank
           and s.ready.rush==displayed.ready.rush and s.low.evis==displayed.low.evis
           and s.regen and displayed.regen and displayed.regen>0 then
            -- With daggers the cheaper builder may remain viable while
            -- the preferred one fluctuates at the cutoff.
            if lastKey~="evis" then s.waitBuffer=0.04 end
            s.finishBuffer=0.04
            if lastDetail=="SHORT_BUILD" or lastDetail=="SHORT_TWO" then s.previousBuilder=lastKey end
        elseif sameLongPlan(s,displayed) then
            -- A single small upward fluctuation can open either of two
            -- dagger routes. Confirm gains up to 2.5% on the next reading.
            -- Losses, larger gains and changed costs apply immediately.
            if s.config.dagger and s.cp<ns.FinishAt(s) and ns.Builder(s)=="backstab"
               and s.cost.backstab and s.cost.strike and s.cost.strike<s.cost.backstab
               and (s.usable.strike or s.low.strike)
               and s.regen>displayed.regen and s.regen<=displayed.regen*1.025 then
                s.routeRegen=displayed.regen
            end
            -- The active path keeps its ordinary cutoff. Only the competing
            -- path needs extra headroom to regain priority.
            if lastKey=="blade" or lastKey=="riposte" or lastKey=="slice" then
                s.waitBuffer,s.spendBuffer=0.04,ns.renewalSlack
                if lastKey=="slice" or s.cp==0 then s.renewBuffer=s.spendBuffer end
                s.previousRegen=displayed.regen
            elseif lastKey=="evis" or lastKey=="strike" or lastKey=="backstab" then
                s.cooldownBuffer=ns.renewalSlack
            end
        end
        if lastReason~="PREPARE" and s.kickDelay and displayed.kickDelay
           and s.castEnd==displayed.castEnd then s.kickBuffer=0.04 end
    end
    -- The spellbook, energy flags and weapon do not change during one
    -- synchronous decision. Reuse this builder and one timestamp throughout.
    local decidedAt=GetTime()
    if not s.snapshotBuilder and s.valid and s.known and s.usable and s.low then s.snapshotBuilder=ns.Builder(s) end
    ns.PrepareOptimizer(s,not freshChoice and displayed,not freshChoice and lastKey,decidedAt)
    if s.model or s.targetHP or s.holdBurst then ns.MomentumContext(s,decidedAt) end
    if s.swingDelay then ns.PulseSwing(s) end
    if s.swingDelay or s.offDelay then ns.JointClock(s) end
    if s.model then ns.PrecisionWindow(s,decidedAt) end
    if not s.short and s.known.slice and not s.model then s.memoPlan,s.planThreshold=true,ns.FinishAt(s) end
    local key, reason, detail = ns.Choose(s)
    if s.model then key,reason,detail=ns.RefineChoice(s,key,reason,detail) end
    if s.config.preset=="normal" then key,reason,detail=ns.Coordinate(s,key,reason,detail,decidedAt) end
    if s.model then
        s.encounterSeconds=s.lifetime or s.typical
        key,reason,detail=ns.EvaluateRoutes(s,key,reason,detail,decidedAt)
    end
    if s.autoScene and ns.HuntChoice then key,reason,detail=ns.HuntChoice(s,key,reason,detail,decidedAt) end
    if s.autoScene and ns.OutlookChoice then key,reason,detail=ns.OutlookChoice(s,key,reason,detail,decidedAt) end
    if s.autoScene then key,reason,detail=ns.ForesightChoice(s,key,reason,detail) end
    if s.switchOnly and s.confirmEnergy then
        hide("HIDDEN","Waiting for Energy to update after Kick.")
        return schedule(s,nil,"CONFIRM")
    end
    if s.confirmEnergy and key~="kick" and reason~="CONTROL" and reason~="RANGE"
        and not (reason=="DEFEND" and key~="gouge") then
        key,reason,detail=ns.Guide(s),"CONFIRM",nil
    end
    key,reason,detail=ns.ConfirmAction(s,key,reason,detail,decidedAt)
    if ns.db.playbook and ns.db.playbook.encore and ns.EncoreChoice then key,reason,detail=ns.EncoreChoice(s,key,reason,detail,decidedAt) end
    if ns.CrescendoChoice and s.model then key,reason,detail=ns.CrescendoChoice(s,key,reason,detail,decidedAt) end
    if reason=="SWITCH" then
        if lastReason=="SWITCH" and previousSwitch~=s.switchUnit then ns.RecapNewSwitch() end
        s.castEnd,s.castLeft=s.switchEnd,s.switchLeft
    else
        s.switchName,s.switchUnit=nil,nil
    end
    if checking=="kickEnergy" then
        -- Partial gains at this single recheck must not start a polling loop.
        s.kickWake=0
    end
    freshChoice=false
    local threshold
    if reason == "UNKNOWN" then
        key = ns.ClientChoice(s)
        if key then
            reason = "CLIENT"
        else
            key, threshold = ns.Guide(s)
            reason = "GUIDE"
        end
    elseif reason == "RANGE" then
        key = ns.Builder(s)
    end
    if not key then
        hide(reason,s.pause or (reason=="GUIDE" and "No learned ability is available for a reminder." or nil))
        if s.rearBlocked then schedule(s,nil,reason) end
        return
    end
    if not ns.book.icons[key] then return hide("UNKNOWN","Waiting for spell icon data.") end
    if s.quoteBuilder and key~=s.quoteBuilder and s.cost and s.cost[key] then
        ns.RecheckQuote(s,key)
    end
    if verifySpend and key~="kick" and reason~="CONTROL" and reason~="GUIDE" and reason~="RANGE" then
        -- Usability can lag the power event too. A conflicting public
        -- minimum can veto a bright icon, never promote a dim one.
        if s.usable[key] and ns.BelowMinimum(s,key) then
            reason,detail="WAIT",nil
        else
            verifySpend=nil
        end
    end
    if s.model or s.cost or s.interruptible or s.environment then
        key,reason,detail=ns.MeterReview(s,key,reason,detail,decidedAt)
        if s.veto then
            s.plan,s.encounterPlan,s.nextMove,s.follow,s.crescendoCue,s.crescendoReason=nil,nil,nil,nil,nil,nil
            if not key then return hide(reason,s.veto) end
        end
    end
    if reason=="WAIT" then
        s.waitNeeded,s.waitCost=ns.EnergyNeeded(s,key)
        s.waitDelay=ns.EnergyDelay(s,s.waitCost)
        -- A partial gain at the deadline must not set up a polling loop.
        if checking=="energy" then s.waitAt=0 end
    end
    -- Re-entry margins decide a close choice once. Schedule the selected
    -- action and explain its timing using the observed costs and rate.
    if not s.short and s.known.slice then
        if s.spendBuffer or s.renewBuffer or s.cooldownBuffer or s.previousRegen or s.waitBuffer or s.routeRegen then
            s.memoPlan=nil
            s.spendBuffer,s.renewBuffer,s.cooldownBuffer=nil,nil,nil
            s.previousRegen,s.waitBuffer,s.routeRegen=nil,nil,nil
        end
    end
    if cfg.utility and (reason~="WAIT" or key=="strike" or key=="backstab") then
        s.utility=ns.UtilityAdvice(s,reason)
    end
    if s.autoScene and ns.OutlookObserve then ns.OutlookObserve(s,key,reason,decidedAt) end
    ns.ReadDecision(s,key,reason,detail,decidedAt)
    schedule(s, key, reason, detail)
    s.memoPlan,s.planThreshold=nil,nil
    if powerUpdate and reason=="BUILD" and lastReason==reason and lastKey==key
        and not s.stealth and not s.utility and not s.rearBlocked and not powerUpdate.rearBlocked
        and s.short==powerUpdate.short and s.autoScene==powerUpdate.autoScene then
        if s.autoScene=="autoSingle" and s.enemyID==powerUpdate.enemyID
            and not (s.model or s.fleeRisk or s.enemySpell or s.focusRisk or s.pressureHold or s.kickReserved
                or s.castActive or s.askKick or s.threatWarning or s.danger and s.danger>0) then
            s.sameBuilder=true
        elseif not s.environment and not s.enemyID and not s.autoScene
            and s.config==powerUpdate.config and s.config.preset~="normal" then s.sameBuilder=true end
    end
    lastKey, lastReason, lastDetail = key, reason, detail
    displayed = s
    if reason=="INTERRUPT" and s.healing and not sounded then
        sounded=true
        if cfg.healSound and PlaySound then
            pcall(PlaySound,SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959,"SFX",true)
        end
    end
    if s.encounterPlan or s.swingDelay then ns.MomentumResult(s) end
    ns.ApexDecision(s,key,reason,decidedAt)
    if s.groupCast or s.threatWarning or s.mechanic or s.extraRisk then ns.CommanderCue(s,decidedAt) end
    ns.ScoreDecision(s,key,reason,decidedAt)
    if ns.TrialDecision then ns.TrialDecision(s,key,reason,decidedAt) end
    if ns.PlaybookDecision then ns.PlaybookDecision(s,key,reason,decidedAt) end
    ns.MaestroDecision(s,key,reason,decidedAt)
    ns.CountForecast(s)
    if s.plan or s.pooling then ns.WatchDecision(s,key,reason,decidedAt) end
    ns.ObserveCue(s,reason,key,decidedAt)
    ns.RecapObserve(s, reason, key, detail)
    ns.Render(s, key, reason, threshold)
    ns.RememberScene(s)
end

local function measuredUpdate()
    local t=ns.Clock()
    update()
    if t then ns.EndClock(t) end
end

queue = function(checking)
    powerBurst=nil
    if not started or outside then return end
    if queued then
        -- A real game event takes precedence over a simultaneous wake.
        energyOnly=energyOnly and checking
        return
    end
    queued,energyOnly=true,checking
    C_Timer.After(0, measuredUpdate)
end

function ns.SettingsChanged(key)
    if not key or key=="enabled" or key=="flank" then ns.ClearFlank() end
    ns.settingsRevision=(ns.settingsRevision or 0)+1
    ns.InvalidateScore()
    ns.ApexHide()
    if key=="enabled" then ns.JourneySelect() end
    if ns.ShowField and (ns.db.fieldHUD or ns.fieldHUD) then ns.ShowField() end
    if key=="enabled" and not ns.db.enabled then ns.ResetApex() end
    if not key or key=="autoMode" or key=="enabled" or key=="goal" or key=="threshold" or key=="dagger" or key=="adaptive" then
        ns.ResetShadow()
        if key=="enabled" then ns.MeasureXP() end
    end
    ns.ResetAction()
    ns.ResetTicks()
    ns.ResetPair()
    ns.ResetCue()
    if not key or key=="autoMode" or key=="adaptive" or key=="fight" or key=="levelDirect" or key=="enabled" or key=="preset" then
        ns.ResetPressure()
        ns.ResetEncounter(false)
    end
    switchWake=nil
    if not key or key=="keyhints" then dirtyHints=true end
    freshChoice=true
    stopPractice()
    if ns.RotationConfig().kickHeals then ns.RecheckPlates() end
    if not started then return end
    stopReplay()
    if ns.RefreshControls then ns.RefreshControls() end
    if not key or key=="enabled" or key=="unlocked" or key=="size" or key=="resources"
       or key=="stage" or key=="style" or key=="scale" or key=="motion" or key=="smooth" or key=="highlights" then
        ns.Layout()
    elseif ns.RefreshCoatings and (key=="poisonButtons" or key=="idleopacity") then
        ns.RefreshCoatings()
    end
    if not ns.db.enabled and not ns.db.unlocked then hide("DISABLED") end
    queue()
end

-- Describe the recorded decision only. A later settings change, skill
-- rank or target must never rewrite what the player saw during combat.
local function replayDetails(row)
    local fmt=string.format
    if row.actual then print("Suggested   "..row.spell.."   First recorded cast   "..row.actual) end
    if row.insight then print("Instinct   "..row.insight..(row.nextMove and "   Next estimate   "..row.nextMove or "")) end
    local strategy=L["strategy_"..(row.strategy or "balanced")]
    local limit=row.threshold and fmt("   Finish at %d CP",row.threshold) or ""
    print(fmt("Recorded   %s%s%s   Reaction margin %.1fs",strategy,ns.HoldLabel(row),limit,row.margin))
    if row.afterKick then print(fmt("Energy rechecked %.2fs after Kick.",row.afterKick)) end
    if row.projected and row.secondCost then
        print(fmt("Builder costs %.0f + %.0f   Regen %.1f/s   After two builders %.1f Energy   Eviscerate %.0f   Extra wait %.2fs",
            row.cost,row.secondCost,row.regen,row.projected,row.evisCost,row.wait))
    elseif row.projected then
        print(fmt("Builder cost %.0f   Regen %.1f/s   After one second %.1f Energy   Eviscerate %.0f   Extra wait %.2fs",
            row.cost,row.regen,row.projected,row.evisCost,row.wait))
    elseif row.reason=="WAIT" then
        print(row.waitNeeded and fmt("Cost %.0f   Save %d more Energy.",row.cost,row.waitNeeded)
            or "The exact Energy shortfall was unavailable.")
        if row.waitDelay then print(fmt("Estimated Energy wait %.2fs",row.waitDelay)) end
    elseif row.key=="kick" then
        local cast=row.castLeft and fmt("Cast remaining %.2fs",row.castLeft) or "Cast time unknown"
        print(cast..(row.kickDelay and fmt("   Estimated Energy wait %.2fs",row.kickDelay) or ""))
    elseif row.cost then
        print(fmt("Recorded cost %.0f Energy",row.cost))
    end
    if row.sliceLeft then print(fmt("Slice and Dice remaining %.1fs",row.sliceLeft)) end
end
local function replayReport(command)
    local rows,active=ns.RecentDecisions()
    local row=replayRow(rows,ns.replayStep)
    if active or not row or row~=displayed then return print("Sinister Tempo".."   Updating replay.") end
    print(replayHeading(row,ns.replayStep,#rows))
    if command=="check" then
        if row.id and row.texture then print(string.format(L.iconCheck,row.spell,row.id,row.texture)) end
        return
    end
    if command=="why" or command=="explain" then
        print(ns.DecisionText(row.key,row.reason,row.detail))
        if command=="explain" then replayDetails(row) end
    end
    if command~="why" then
        print(L.CP.."   "..(row.points or L.UNKNOWN).."    "..L.ENERGY.."   "..(row.energy or L.UNKNOWN))
    end
end

-- Reuse the last filtered reading. Opening a window must never cause a
-- second combat snapshot or infer why a value could not be read.
function ns.PanelReadings()
    if ns.practice then return "Practice active" end
    if ns.replayStep then return "Replay active" end
    if ns.db.unlocked then return "Preview active" end
    if not ns.db.enabled then return "Advice disabled" end
    if queued or refreshBook or knownCP==nil then return "No current target reading" end
    local function state(value) return value and "readable" or "unknown" end
    return "Last reading    CP "..state(knownCP).."    Energy "..state(knownEnergy)
end

function ns.Restrictions()
    if ns.practice then return print("Practice active. Use /stempo practice off for live readings.") end
    ns.PrintHealthBuild()
    if ns.replayStep then
        print("Replay active. Use /stempo replay off for live readings.")
        return replayReport("status")
    end
    if ns.db.unlocked then return print("Preview active. Use /stempo lock for live readings.") end
    if not ns.db.enabled then return print("Advice disabled. Use /stempo on for live readings.") end
    if queued or refreshBook then return print("Updating combat data. Try /stempo restrictions again.") end
    ns.PrintRestrictions(displayed,lastReason,pauseReason or ns.DecisionText(lastKey,lastReason,lastDetail))
end

function ns.HealthCheck()
    if ns.replayStep then
        ns.PrintHealthBuild()
        return replayReport("check")
    end
    ns.PrintHealth(displayed, queued or refreshBook, lastKey)
end

local explanations = {
    CONFIRM="Waiting for a fresh Energy reading after Kick. Check Energy before spending.",
    CONTROL="Gouge is active. Avoid breaking it with damage.",
    PREPARE="Save Energy for Kick. Wait for Interrupt before pressing it.",
    INTERRUPT="The target is casting an interruptible spell. Kick is available in range.",
    BUILD="Earn combo points for the next finisher.",
    REFRESH="Use your points to start or renew Slice and Dice.",
    SPEND="You have enough points to spend on damage.",
    ENERGY="Shank has room to restore Energy before the next action.",
    PARRY="Riposte is currently usable.",
    HASTE="Your settings allow Blade Flurry. Check nearby enemies before using it.",
    OPENER="Your stealth opener is available.",
    WAIT="You need more Energy for this move.",
    POOL="Save Energy for Slice and Dice while the current buff runs down.",
    CLIENT="WoW provided this suggestion because the local rotation was uncertain.",
    GUIDE="This is a conditional reminder. Check your points and buffs before acting.",
    RANGE="Move into melee range.", TEST="The icon is in preview mode.",
    DISABLED="Rotation suggestions are turned off.", NO_TARGET="Select a living enemy.",
    HIDDEN="No recommendation is active.", UNKNOWN="No usable recommendation is available.",
}

function ns.DecisionText(lastKey, lastReason, lastDetail)
    if lastDetail=="DAMAGE_IMMUNE" then return "Pause attacks until the target becomes vulnerable." end
    if lastReason=="CONTROL" and lastKey=="control" then return L.controlWhy end
    if lastReason=="OPENER" then
        local why=lastKey=="ambush" and L.openAmbush or (lastKey=="cheap" and L.openCheap or L.openGarrote)
        return lastDetail=="OPEN_FALLBACK" and L.openFallback.." "..why or why
    end
    if ns.OptimizerText and ns.OptimizerText[lastDetail] then return ns.OptimizerText[lastDetail] end
    if lastDetail=="POINT_SYNC" then return L.pointSyncWhy end
    if lastDetail=="CONTROL_CAST" then return lastReason=="PREPARE" and L.controlWait or L.controlNow end
    if lastDetail=="PROJECTED_EVASION" then return L.projectedDefense end
    if lastDetail=="RAPID_EVASION" then return L.rapidDefense end
    if lastDetail=="CHAIN_RESERVE" then return L.predictReserve end
    if lastDetail=="ECONOMICAL" then return L.economical end
    if lastDetail=="HORIZON_GAIN" then return L.planGain end
    if lastDetail=="HORIZON_BUILD" then return L.planBuild end
    if lastDetail=="HORIZON_CHEAP" then return L.predictedChoice end
    if lastDetail=="CROWD_EVASION" then return L.crowdWhy end
    if lastDetail=="SAVE_ENERGY" then return L.saveWhy end
    if lastDetail=="LAST_STRIKE" then return L.lastStrike end
    if lastDetail=="FINAL_WAIT" then return L.finalWait end
    if lastDetail=="ADAPT_CLOSE" then return L.adaptClose end
    if lastDetail=="ADAPT_QUICK" then return L.adaptQuick end
    if lastDetail=="ADAPT_RUSH" then return L.adaptRush end
    if lastDetail=="ADAPT_COLD" then return L.adaptCold end
    if lastDetail=="ADAPT_FLASH" then return L.adaptFlash end
    local why = explanations[lastReason]
    if lastReason=="DEFEND" then
        if lastKey=="sprint" then return "At 15% health or less, use Sprint to escape if you have a clear path." end
        if lastKey=="gouge" then return "At 25% health or less, Gouge can buy time if the enemy faces you. Damage breaks it." end
        return "At 35% health or less, Evasion helps you dodge melee attacks from the enemy targeting you."
    end
    if lastDetail=="DYING" then return "Target at 15% health or less. Favor direct damage and save major cooldowns." end
    if lastDetail=="DYING_PARRY" then return "Riposte is ready in melee range. Your builder needs more than one action and your reaction margin to recover Energy." end
    if lastReason=="SWITCH" then return "Switch to the nearby healer. Check for Interrupt before pressing Kick." end
    if lastDetail=="HEAL" then
        return lastReason=="PREPARE" and "Save Energy for Kick. This heal should still be casting when Kick is ready."
            or "Interrupt this heal now. Kick is ready and in range."
    end
    if lastDetail=="SHORT_TWO" then
        why="Finisher First can fund two builders and Eviscerate. Keep the Energy for this sequence and confirm each point."
    elseif lastDetail == "SHORT_BUILD" then
        why = "Finisher First favors the last point. Eviscerate should fit within your reaction margin after this builder."
    elseif lastDetail == "SHORT_WAIT" then
        why = "Eviscerate will be affordable within your reaction margin. Wait briefly for Energy."
    elseif lastDetail == "TWO_BLADE" then
        why = "Build two points before spending. Blade Flurry first would close the window for a finisher and refresh."
    elseif lastDetail == "TWO_RIPOSTE" then
        why = "Build two points before spending. Riposte first would close the window for a finisher and refresh."
    elseif lastDetail == "DAGGER_PLAN" then
        why = "Sinister Strike leaves time for Eviscerate, another point and a refresh."
    elseif lastDetail == "SPARE" then
        why = "You can pay for this builder and still renew Slice and Dice in time."
    elseif lastDetail == "LAST_BLADE" then
        why = "Build the last point now. Blade Flurry first would leave too little time to finish and refresh."
    elseif lastDetail == "LAST_RIPOSTE" then
        why = "Build the last point now. Riposte first would leave too little time to finish and refresh."
    elseif lastDetail == "WAIT_BUILD" then
        why = "Wait briefly for the next builder to keep a finisher and refresh in reach."
    elseif lastDetail == "HOLD_COLD" then
        why = "Finish now to preserve the reaction margin for Slice and Dice before adding Cold Blood."
    elseif lastDetail == "COLD_FIRST" then
        why = "Use Cold Blood for the funded finisher. Blade Flurry would delay Eviscerate."
    elseif lastDetail == "CARRY_SHANK" then
        why = "Shank leaves enough time for your preferred builder and a Slice and Dice refresh."
    elseif lastDetail == "CARRY_WAIT" then
        why = "Wait briefly for the first point on this target so you can renew Slice and Dice."
    elseif lastDetail == "WAIT_FINISH" then
        why = "Wait briefly for Eviscerate. There is time to earn a point and renew Slice and Dice."
    elseif lastDetail == "SHORT_CLEAVE" then
        why = "Cleave First favors Blade Flurry before the next builder. Check for nearby enemies."
    elseif lastDetail == "CLEAVE_FIRST" then
        why = "Cleave First favors permitted Blade Flurry while reserving time for Slice and Dice."
    elseif lastDetail == "FINISH_FIRST" then
        why = "Finisher First favors the next Eviscerate while keeping time to rebuild and refresh."
    elseif lastDetail == "SHANK_WINDOW" then
        why = "Shank can fund an extra Eviscerate before you rebuild and refresh Slice and Dice."
    elseif lastDetail == "BOOT_WINDOW" then
        why = "Boot Knife may supply the remaining points. Check your actual points after Shank."
    elseif lastDetail == "SHANK_PLAN" then
        why = "Shank can fund the finisher and refresh sooner than waiting for Energy."
    elseif lastDetail == "HOLD_BLADE" then
        why = "Save Blade Flurry so you can finish and still rebuild for Slice and Dice."
    elseif lastDetail == "CHEAP_REBUILD" then
        why = "You can finish now and rebuild with Sinister Strike before Slice and Dice expires."
    elseif lastDetail == "CHEAP_BUILD" then
        why = "Sinister Strike saves enough Energy to refresh Slice and Dice after building."
    elseif lastDetail == "CARRY" then
        why = "Build a point on this target in time to renew Slice and Dice."
    elseif lastReason == "BURST" then
        why = lastKey == "cold" and "Use Cold Blood before a funded five-point Eviscerate."
            or "Burst is on and Energy is at or below 45%. Use Adrenaline Rush."
    end
    return why or L.UNKNOWN
end

function ns.TacticsReport()
    local live=not (queued or refreshBook or ns.practice or ns.replayStep or ns.db.unlocked)
    if live and displayed and displayed.threatWarning then print(L.aggro) end
    if live and displayed and displayed.boss then print(displayed.boss.name.."   "..(displayed.mechanic or displayed.boss.hint)) end
    if live and displayed and displayed.packReserve then print("Save burst if the next dungeon pull is longer again.") end
    if live and displayed and displayed.saveForNext then print(ns.L.longerNext) end
    ns.PrintTactics(live and displayed or nil)
    ns.PrintBuild(live and displayed or nil)
    if not InCombatLockdown() then ns.CheckPoisons(true) end
end

function ns.OptimizerReport()
    if not (queued or refreshBook or ns.practice or ns.replayStep or ns.db.unlocked) then
        ns.PrintOptimizer(displayed)
        if displayed then ns.PrintRoutes(displayed) end
    end
    ns.PrecisionReport()
    ns.ShadowReport()
    ns.OutcomeReport()
end

function ns.PlanReport(diagnostics)
    if diagnostics then
        ns.PerformanceReport()
        ns.ApexStatus()
        ns.PrintHealthBuild()
        local function status(ok) return ok and "available" or "unavailable" end
        print(("Momentum   Swing %s   Threat %s   Cooldown access checks %s   Damage meter %s"):format(
            status(Enum.PlayerSwingType and C_SwingTimer and C_SwingTimer.IsTargetWithinSwingRange),
            status(UnitThreatSituation and C_Secrets and C_Secrets.ShouldUnitThreatStateBeSecret),
            status(C_Secrets and C_Secrets.ShouldSpellCooldownBeSecret),status(C_DamageMeter)))
    end
    if not ns.db.enabled then return print(L.forecastReasons.disabled) end
    if queued or refreshBook then return print(L.forecastReasons.pending) end
    if ns.db.unlocked or ns.practice or ns.replayStep then return print(L.forecastReasons.preview) end
    if diagnostics then return ns.ForecastDiagnostics(displayed,lastReason) end
    return ns.PrintForecast(displayed,lastReason)
end

function ns.Why()
    if ns.practice then return print("Practice · "..ns.practice.lesson) end
    if ns.replayStep then return replayReport("why") end
    if queued then return print("Sinister Tempo   Updating the recommendation.") end
    local why = pauseReason or ns.DecisionText(lastKey, lastReason, lastDetail)
    local s=displayed
    if s then
        if lastReason=="DEFEND" and s.pressureHold and (s.attackers or 0)>1 then
            if lastKey=="sprint" then why="Very low health with multiple attackers. Sprint if the escape path is clear."
            elseif lastKey=="evasion" then why="Several enemies are targeting you in melee. Evasion can reduce incoming damage." end
        end
        if s.rearBlocked then why=why.." "..L.flankWhy:format(math.max(0,s.rearBlocked-GetTime())) end
        if s.utility then why=why.." "..L[s.utility.."Why"] end
        if s.pace and not s.short and (lastReason=="REFRESH" or lastReason=="BUILD" or lastReason=="POOL") then
            local text=({chain=L.adaptChain,party=L.adaptParty,raid=L.adaptRaid,cap=L.adaptCap})[s.pace]
            if text then why=why.." "..text end
        elseif s.context=="long" and not s.short and lastReason=="REFRESH" then
            why=why.." Leveling Auto favors Slice and Dice against healthy elites."
        elseif s.context=="short" and (lastReason=="BUILD" or lastReason=="SPEND") then
            why=why.." Leveling Auto favors direct damage at 35% health or less."
        end
        if s.lifetime and (lastReason=="SAVE" or lastReason=="BUILD" or lastReason=="SPEND" or lastReason=="REFRESH") then
            why=why..string.format(L.adaptTime,s.lifetime)
        end
        if s.holdBurst and not s.enemySpell and (lastReason=="BUILD" or lastReason=="SPEND" or lastReason=="WAIT") then why=why..(s.saveForNext and (' '..L.longerNext) or s.personalHold and L.learnedHold or L.burstHold) end
        if s.packReserve then why=why.." The next pull has repeatedly taken longer." end
        if s.mechanic and not s.enemySpell then why=why.." "..s.mechanic end
        if ns.HuntWhy then why=why..ns.HuntWhy(s,lastKey,lastReason) end
        if s.autoScene then why=why..ns.ForesightWhy(s) end
        if s.autoScene and ns.OutlookWhy then why=why..ns.OutlookWhy(s,lastKey,lastReason) end
        if s.crescendoReason then why=why.." "..s.crescendoReason
        elseif s.playbookReason then why=why.." "..s.playbookReason end
        if s.prepull then why=why.." "..L.tacticsOpen end
        if s.ccRisk then why=why.." "..L.tacticsCC end
        if s.threatWarning then why=why.." "..L.aggro end
        if lastReason=="OPENER" and lastKey=="cheap" and s.earlyThreat and s.earlyThreat<=4 then
            why=why.." "..L.tacticsControl
        end
        if s.afterKick then why=why..string.format(" Rechecked %.2fs after Kick.",s.afterKick) end
        if lastReason=="WAIT" and s.waitNeeded then
            why=why..string.format(" Save %d more Energy.",s.waitNeeded)
        elseif lastReason=="POOL" and s.sliceLeft then
            why=why..string.format(" The last reading showed %.1fs remaining.",s.sliceLeft)
        elseif (lastReason=="SPEND" or lastReason=="BUILD") and s.cp and s.known.evis then
            why=why..string.format(" %d CP. Finish at %d.",s.cp,ns.FinishAt(s))
        end
    end
    local spell = lastKey and ns.book and ns.book.labels[lastKey]
    print("Sinister Tempo" .. "   " .. ns.ModeLabel(s and s.short) .. "   " .. (spell or "") .. "   " .. (why or L.UNKNOWN))
end

local function alternative(s, key, reason, detail)
    local fmt = string.format
    if detail=="DYING_PARRY" then
        return fmt("Builder wait %.1fs. Riposte costs %.0f Energy and is usable now.",s.builderDelay,s.cost.riposte)
    end
    if reason=="DEFEND" then return "An enemy is targeting you. A ready Kick or a feasible healing interrupt still takes priority." end
    if detail=="SHORT_TWO" then
        local after,wait,second=ns.ShortEnergyAfter(s,key)
        return fmt("Two builders cost %.0f + %.0f. Expect about %.0f Energy, then %.2fs to afford Eviscerate. Build before spending Energy elsewhere.",
            s.cost[key],second,after,wait)
    elseif detail=="SHORT_BUILD" then
        local after,wait=ns.ShortEnergyAfter(s,key)
        local pause=wait>0 and fmt(" Allow about %.2fs for Energy.",wait) or ""
        return fmt("After one builder, expect about %.0f Energy. Eviscerate costs %.0f.%s Check that the last point landed.",
            after,s.cost.evis,pause)
    elseif detail=="SHORT_CLEAVE" then
        return "This rotation skips Slice and Dice. A ready Eviscerate still takes priority at the finisher threshold."
    end
    if reason=="PREPARE" then
        return fmt("Kick needs about %.1fs of regeneration. The cast had %.1fs left at the last update.",s.kickDelay,s.castLeft)
    end
    if reason=="SWITCH" then
        return fmt("A nearby heal had %.2fs left. Allow %.2fs to switch and %.2fs to react. Wait for a fresh range check.",s.switchLeft,ns.switchTime,s.kickMargin or s.config.margin)
    end
    if key=="kick" and s.healing then return "This heal takes priority over damage. Kick is available without waiting for Energy." end
    if key == "kick" then return "The interrupt reminder temporarily takes priority over damage." end
    if reason == "GUIDE" and key == "slice" and s.cp == 5 and s.sliceLeft == nil then
        return "Slice and Dice timing was unavailable. You have five combo points. Check the buff before spending."
    end
    if reason == "CLIENT" or reason == "GUIDE" then
        if s.cp == nil and not s.stealth then
            return "Combo points were unavailable, so the rotation could not verify a finisher."
        end
        if not s.short and s.known.slice and s.sliceLeft == nil and not s.stealth then
            return "Slice and Dice timing was unavailable. An early refresh could waste the buff."
        end
        return "No local move passed all required checks. Check the target, ability and Energy."
    end
    if s.stealth then
        local preferred=ns.OpenerOrder(s)[1]
        if not preferred then return L.builderTip end
        if key~=preferred then return L.openFallback end
        return L[s.config.opener.."Tip"]
    end
    if ns.HeldCooldown[detail] then
        local first, later = ns.BuildTimes(s, ns.HeldCooldown[detail])
        if first and later then
            return fmt("Time to refresh   Builder first %.1fs   Cooldown first %.1fs   Buff left %.1fs",
                first, later, s.sliceLeft)
        end
    end
    if detail=="WAIT_BUILD" then
        local needed=ns.BuildTimes(s,nil,true)
        if needed then
            return fmt("Energy wait %.1fs   Finisher and refresh %.1fs   Buff left %.1fs",
                (s.cost[key]-s.energy)/s.regen,needed,s.sliceLeft)
        end
    elseif detail=="HOLD_COLD" then
        local direct=ns.PlanTimes(s)
        if direct then
            return fmt("Refresh budget   Eviscerate first %.1fs   Cold Blood first %.1fs   Buff left %.1fs",
                direct,direct+s.config.margin,s.sliceLeft)
        end
    end
    if detail == "DAGGER_PLAN" then
        local direct, _, _, preferred = ns.BuildTimes(s)
        if direct and preferred then
            return fmt("Finisher and refresh   Sinister Strike first %.1fs   Backstab first %.1fs   Buff left %.1fs",
                direct, preferred, s.sliceLeft)
        end
    elseif detail == "SPARE" then
        return fmt("After the builder   %.0f Energy left   Refresh cost %.0f   Buff left %.1fs",
            s.energy-s.cost[key], s.cost.slice, s.sliceLeft)
    end
    if detail=="SHANK_WINDOW" or detail=="BOOT_WINDOW" then
        local via, _, bonus, direct = ns.ShankWindow(s)
        if via and bonus then
            return fmt("If the bonus lands   Shank first %.1fs   Buff left %.1fs", via,s.sliceLeft)
        elseif via then
            return fmt("Refresh budget   Shank first %.1fs   Direct %.1fs   Buff left %.1fs", via,direct,s.sliceLeft)
        end
    end
    local direct, preferred, blade = ns.PlanTimes(s)
    if detail == "WAIT_FINISH" or detail == "SHANK_PLAN" or detail == "SHORT_WAIT" then
        return fmt("Eviscerate needs %d more Energy. Reaction margin %.1fs.",
            math.ceil(s.cost.evis-s.energy),s.config.margin)
    end
    if detail == "HOLD_BLADE" and direct and blade then
        return fmt("Refresh budget   Eviscerate first %.1fs   Blade Flurry first %.1fs   Buff left %.1fs",
            direct, blade, s.sliceLeft)
    end
    if (detail == "CHEAP_REBUILD" or detail == "CHEAP_BUILD" or detail == "CARRY")
       and direct and preferred and direct < preferred and s.sliceLeft <= preferred then
        return fmt("Refresh budget   Sinister Strike %.1fs   Backstab %.1fs   Buff left %.1fs",
            direct, preferred, s.sliceLeft)
    end
    if key == "blade" and blade and direct and s.cp >= ns.FinishAt(s) and s.usable.evis
       and s.sliceLeft > blade then
        return fmt("Blade Flurry leaves room for Eviscerate and a refresh in %.1fs. Buff left %.1fs.", blade, s.sliceLeft)
    end
    if reason == "POOL" or reason == "REFRESH" then
        if s.sliceLeft == 0 then return "Slice and Dice is down. Restore the buff before spending on damage." end
        if s.sliceLeft and s.sliceLeft <= 2 then return "There is no confirmed spare builder before the refresh." end
        if direct and s.sliceLeft <= direct then
            local move = s.known.evis and s.cp >= ns.FinishAt(s) and "Eviscerate" or "Another builder"
            return fmt("%s needs about %.1fs to allow a refresh. Buff left %.1fs.", move, direct, s.sliceLeft)
        end
        return "The available data does not confirm enough time to spend and refresh safely."
    end
    if key == "shank" then return "Shank fits under the Energy cap and passes the combo point check." end
    if key == "riposte" then return "A usable Riposte takes priority over the regular builder." end
    if key == "blade" then return "Blade Flurry has priority while available and no urgent refresh was confirmed." end
    if key == "rush" then return "Energy is low enough to use the regeneration cooldown before the next attack." end
    if key == "cold" then return "Eviscerate is affordable. Cold Blood is available before spending the five points." end
    if detail == "CARRY_WAIT" then return "Waiting preserves the Energy needed for the builder and refresh." end
    if reason=="WAIT" then
        if s.waitNeeded then
            return fmt("Energy at the last update   %.0f available   %.0f needed for this ability.",s.energy,s.waitCost)
        end
        return "The ability needs Energy. The exact shortfall is unavailable."
    end
    if s.known.evis and s.cp then
        local threshold = ns.FinishAt(s)
        if key == "evis" then
            return fmt("You have %d points and the finisher threshold is %d. Another builder can wait.",s.cp,threshold)
        elseif s.cp < threshold then
            return fmt("Eviscerate is held until %d combo points. You have %d.",threshold,s.cp)
        end
    end
    if not s.known.evis then return "Eviscerate has not been learned." end
end

function ns.Explain()
    if ns.practice then
        ns.Why()
        if ns.practice.timed then return end
        return print(string.format("Practice   %d CP   %d Energy   %s",ns.practice.points,ns.practice.energy,
            ns.DecisionText(ns.practice.key,ns.practice.reason,ns.practice.detail)))
    end
    if ns.replayStep then return replayReport("explain") end
    ns.Why()
    if queued or not displayed or lastReason=="RANGE" or lastReason=="CONTROL" or lastReason=="CONFIRM" then return end
    if lastReason=="GUIDE" then
        local labels=ns.book.labels
        if lastKey=="slice" and labels.evis then
            print(ns.FinishAt(displayed).."+ "..L.CP.."   "..labels.evis)
        elseif lastKey=="evis" and labels[ns.Builder(displayed)] then
            print(L.BUILD.."   "..labels[ns.Builder(displayed)])
        end
    end
    local note = alternative(displayed, lastKey, lastReason, lastDetail)
    if note then print(note) end
    local cfg = displayed.config
    local function permission(enabled)
        if cfg.held then return "held" end
        if not enabled then return "disabled" end
        return cfg.burst and "allowed" or "Burst off"
    end
    local blade = cfg.held and not cfg.burstOnly and "held" or ns.BladeAllowed(cfg) and "allowed" or
        (cfg.preset == "boss" and "Boss preset" or (not cfg.blade and "disabled" or "single target"))
    print("Permissions   Blade Flurry " .. blade .. "   Adrenaline Rush " .. permission(cfg.rush)
        .. "   Cold Blood " .. permission(cfg.cold))
end

function ns.AutoReading()
    if queued or refreshBook or ns.practice or ns.replayStep or not displayed or not displayed.autoScene then return end
    return L[displayed.autoScene].."   "..L["strategy_"..displayed.config.strategy]
end

function ns.Status()
    local version, build, _, interface = GetBuildInfo()
    local release = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
    print("|cffd1adff" .. "Sinister Tempo" .. (release and " " .. release or "") .. "|r   " .. L.BUILD_ID .. " " .. version .. "." .. build .. " / " .. interface)
    if ns.replayStep then return replayReport("status") end
    if ns.practice then return ns.Why() end
    local label = L[lastReason] or L.UNKNOWN
    local active=ns.AutoReading()
    local cfg=active and displayed.config or ns.RotationConfig()
    local source = lastReason == "CLIENT" and L.CLIENT or (lastReason == "GUIDE" and L.GUIDE or "Sinister Tempo")
    local spell = lastKey and ns.book and ns.book.labels[lastKey]
    local short=displayed and displayed.short
    if short==nil and ns.book then short=ns.ShortFight(cfg,ns.book) end
    print(L.MODE .. "   " .. (active and L[displayed.autoScene] or ns.ModeLabel(short)) .. "    " .. L.SOURCE .. "   " .. source
        .. "    " .. L["strategy_"..cfg.strategy] .. ns.HoldLabel(cfg)
        .. "    Kick   " .. ns.KickMode(cfg) .. "    " .. L.BURST .. "   " .. (ns.db.burst and L.ON or L.OFF)
        .. (short and ("    Finish at " .. (displayed and ns.FinishAt(displayed) or ns.db.threshold) .. " CP") or ""))
    local immunity=displayed and displayed.valid and ns.Immunity("target")
    if immunity and immunity.count>0 then print(L.immuneSeen) end
    print(label .. (spell and "   " .. spell or "") ..
        (displayed and displayed.valid and ("    "..ns.PlanText(displayed)) or ""))
    if knownCP ~= nil then
        local data = L.CP .. "  " .. (knownCP and L.READABLE or L.UNKNOWN)
            .. "    " .. L.ENERGY .. "  " .. (knownEnergy and L.READABLE or L.UNKNOWN)
        if ns.book.labels.slice and not short then
            data = data .. "    " .. ns.book.labels.slice .. "  " .. (knownSlice and L.READABLE or L.UNKNOWN)
        end
        print(data)
    end
end

local bookEvents = {
    PLAYER_ENTERING_WORLD=true, PLAYER_LEVEL_UP=true, SPELLS_CHANGED=true,
    PLAYER_TALENT_UPDATE=true, PLAYER_SPECIALIZATION_CHANGED=true,
    PLAYER_EQUIPMENT_CHANGED=true, TRAIT_CONFIG_UPDATED=true,
}
local bindingEvents={
    UPDATE_BINDINGS=true, BINDINGS_LOADED=true, ACTIONBAR_SLOT_CHANGED=true, ACTIONBAR_PAGE_CHANGED=true,
    UPDATE_BONUS_ACTIONBAR=true, UPDATE_OVERRIDE_ACTIONBAR=true, UPDATE_VEHICLE_ACTIONBAR=true,
    UPDATE_POSSESS_BAR=true, UPDATE_SHAPESHIFT_FORM=true, ACTIONBAR_SHOW_BOTTOMLEFT=true,
}
local common = {
    "NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","GROUP_ROSTER_UPDATE",
    "WEAPON_ENCHANT_CHANGED","WEAPON_SLOT_CHANGED",
    "PLAYER_TARGET_CHANGED", "COMBO_TARGET_CHANGED", "UPDATE_STEALTH",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LEAVING_WORLD",
    "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "SPELL_RANGE_CHECK_UPDATE", "SPELL_DATA_LOAD_RESULT",
    "ADDON_RESTRICTION_STATE_CHANGED", "UI_SCALE_CHANGED", "COMBAT_RATING_UPDATE",
}
local player = {
    "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_DAMAGE", "UNIT_ATTACK_SPEED", "UNIT_ATTACK_POWER",
    "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED_QUIET",
}
local casts = {
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_UPDATE",
}
local castEvents = {}
for _,event in ipairs(casts) do castEvents[event] = true end

local function start()
    if started then return end
    -- An early ADDON_LOADED may precede the player's class being available.
    if not ns.db then
        if not ns.IsRogue() then events:UnregisterEvent("ADDON_LOADED") return end
        ns.InitSettings()
    end
    ns.CreateDisplay()
    if ns.InitHunt then ns.InitHunt() end
    if ns.InitMinimap then ns.InitMinimap() end
    started = true
    for event in pairs(bookEvents) do events:RegisterEvent(event) end
    for _,event in ipairs({"PLAYER_STARTED_MOVING","PLAYER_STOPPED_MOVING","PLAYER_LOGOUT"}) do pcall(events.RegisterEvent,events,event) end
    for event in pairs(bindingEvents) do events:RegisterEvent(event) end
    for _, event in ipairs(common) do events:RegisterEvent(event) end
    if UnitXP and UnitXPMax then events:RegisterEvent("PLAYER_XP_UPDATE") end
    pcall(events.RegisterEvent,events,"UI_ERROR_MESSAGE")
    pcall(events.RegisterEvent,events,"CHAT_MSG_MONSTER_EMOTE")
    pcall(events.RegisterEvent,events,"BAG_UPDATE_DELAYED")
    if Enum.PlayerSwingType then pcall(events.RegisterEvent,events,"PLAYER_SWING") end
    if UnitThreatSituation then pcall(events.RegisterUnitEvent,events,"UNIT_THREAT_SITUATION_UPDATE","player","target") end
    for _, event in ipairs(player) do events:RegisterUnitEvent(event, "player") end
    for _, event in ipairs(casts) do events:RegisterEvent(event) end
    events:RegisterUnitEvent("UNIT_COMBAT","target")
    events:RegisterUnitEvent("UNIT_HEALTH", "target", "player")
    events:RegisterEvent("UNIT_TARGET")
    events:RegisterEvent("UNIT_AURA")
    events:RegisterUnitEvent("UNIT_MAXHEALTH", "target", "player")
    events:RegisterUnitEvent("UNIT_FLAGS", "target", "player")
    ns.RegisterOptions()
    queue()
end

events:RegisterEvent("ADDON_LOADED")
local coatingEvents={
    PLAYER_ENTERING_WORLD=true,PLAYER_REGEN_ENABLED=true,PLAYER_EQUIPMENT_CHANGED=true,
    PLAYER_ALIVE=true,PLAYER_UNGHOST=true,PLAYER_DEAD=true,PLAYER_LEVEL_UP=true,SPELLS_CHANGED=true,
    WEAPON_ENCHANT_CHANGED=true,WEAPON_SLOT_CHANGED=true,BAG_UPDATE_DELAYED=true,
}
events:SetScript("OnEvent", function(self, event, arg, second, third, fourth, _5,_6,_7,_8,_9,_10,_11,guid)
    if event~="UNIT_POWER_UPDATE" then
        powerBurst=nil
        if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_LEAVING_WORLD"
            or event=="PLAYER_DEAD" or event=="ADDON_RESTRICTION_STATE_CHANGED" then ns.RememberScene(nil) end
    end
    if started and coatingEvents[event] and ns.RefreshCoatings then ns.RefreshCoatings() end
    if event=="BAG_UPDATE_DELAYED" then return end
    if event=="CHAT_MSG_MONSTER_EMOTE" then
        if started and ns.db.enabled and ns.db.adaptive and ns.NoteFlee then
            ns.NoteFlee(arg,guid,GetTime())
        end
        return
    end
    if event == "ADDON_LOADED" then
        if arg == addonName then
            local rogue = ns.IsRogue()
            if rogue == false then
                self:UnregisterEvent("ADDON_LOADED")
                return
            end
            if rogue then ns.InitSettings() end
            if IsLoggedIn() then start() else self:RegisterEvent("PLAYER_LOGIN") end
        elseif started and (arg == "Blizzard_Settings_Shared" or arg == "Blizzard_Settings") then
            ns.RegisterOptions()
        end
        return
    end
    if event=="UI_ERROR_MESSAGE" then
        -- A failed cast can invalidate plan reuse just before this event.
        -- A target swap, by contrast, clears the displayed move immediately.
        if started and not outside and ns.db.enabled and not ns.practice and not ns.replayStep
            and (lastReason=="BUILD" or lastReason=="OPENER" or lastReason=="CLIENT" or lastReason=="WAIT")
            and ns.FlankMiss(displayed,lastKey,second) then
            freshChoice=true
            ns.ResetCue()
            queue()
        end
        return
    end
    -- A power notification is only a request for a fresh snapshot. The
    -- frame already filters it to the player. No history consumes this event.
    if event=="GROUP_ROSTER_UPDATE" then
        if started and ns.db.enabled and displayed and (ns.db.utility or ns.db.autoMode and displayed.watchCleave) then queue() end
        return
    end
    if event=="UNIT_POWER_UPDATE" then
        if queued then energyOnly=nil
        elseif started and (refreshBook or ns.db.enabled or ns.db.unlocked) then queue() powerBurst=true end
        return
    end
    if event=="PLAYER_XP_UPDATE" then
        if started and ns.IsPlayerUnit(arg) then ns.MeasureXP() if ns.db.fieldHUD then ns.ShowField() end end
        return
    end
    if started then
        if ns.db.enabled then ns.MeterEvent(event,GetTime()) end
        ns.JourneyEvent(event)
        if ns.db.fieldHUD and (event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_DEAD"
            or event=="PLAYER_UNGHOST" or event=="PLAYER_ALIVE" or event=="PLAYER_LEVEL_UP" or event=="PLAYER_LEAVING_WORLD"
            or event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_LOGOUT") then ns.ShowField() end
        if event=="PLAYER_STARTED_MOVING" or event=="PLAYER_STOPPED_MOVING" or event=="PLAYER_LOGOUT" then return end
        ns.PulseEvent(event)
        if ns.MomentumEvent(event,arg,second) and displayed and displayed.model then queue() end
        if event=="PLAYER_SWING" then return end
        if event=="UNIT_THREAT_SITUATION_UPDATE" then
            if ns.db.enabled and displayed and (displayed.environment or ns.db.utility) then queue() end
            return
        end
        if ns.ApexEvent(event,arg) then queue() end
        ns.ScoreEvent(event)
        if ns.TrialEvent then ns.TrialEvent(event,arg) end
        if ns.PlaybookEvent then ns.PlaybookEvent(event,arg) end
        ns.MaestroEvent(event)
        ns.OutcomeEvent(event)
    end
    if event=="UNIT_COMBAT" then
        ns.NoteImmune(arg,second)
        if ns.db.enabled and ns.db.adaptive and displayed and displayed.model and ns.MissedAttack(arg,second) then
            ns.Disruption(second,GetTime())
            queue()
        end
        return
    end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_LEAVING_WORLD" or event=="PLAYER_DEAD"
        or event=="ADDON_RESTRICTION_STATE_CHANGED" then ns.ResetImmuneTarget() ns.ClearOpening() end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_LEAVING_WORLD" or event=="PLAYER_DEAD"
        or event=="PLAYER_ENTERING_WORLD" or event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_EQUIPMENT_CHANGED" then
        ns.ClearFlank()
    end
    if event=="ADDON_RESTRICTION_STATE_CHANGED" and ns.book then ns.book.weaponStats=nil end
    if event=="UNIT_ATTACK_SPEED" or event=="UNIT_ATTACK_POWER" or event=="COMBAT_RATING_UPDATE" then
        if ns.book then ns.book.weaponStats=nil end
        if ns.db.enabled and displayed and displayed.model then queue() end
        return
    end
    if event=="WEAPON_ENCHANT_CHANGED" or event=="WEAPON_SLOT_CHANGED" or event=="UNIT_DAMAGE" then
        if event~="UNIT_DAMAGE" then ns.CheckPoisons() end
        if ns.book then ns.RefreshWeapon(ns.book) end
        if ns.db.enabled then queue() end
        return
    end
    if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_REGEN_ENABLED" then ns.CheckPoisons() ns.RemindSupplies() end
    if bindingEvents[event] or event=="UPDATE_STEALTH" or event=="PLAYER_REGEN_ENABLED" then
        if ns.db.keyhints then
            ns.InvalidateKeyHints()
            ns.HideKeyHint()
            dirtyHints=not InCombatLockdown()
        end
        -- Slot events may arrive in bursts. Combat never scans action bars.
        if bindingEvents[event] then
            if dirtyHints and ns.db.keyhints then queue() end
            return
        end
    end
    if event=="NAME_PLATE_UNIT_ADDED" or event=="NAME_PLATE_UNIT_REMOVED" or (castEvents[event] and not ns.IsTargetUnit(arg) and not ns.IsPlayerUnit(arg)) then
        if not ns.PlateEvent(event,arg) or not ns.db.enabled then return end
        if not ns.RotationConfig().kickHeals then
            if displayed and (displayed.autoScene or (not castEvents[event] and (displayed.crowdCheck or displayed.watchCleave))) then queue() end
            return
        end
        if event=="NAME_PLATE_UNIT_REMOVED" and displayed and displayed.switchUnit==arg then
            displayed.switchUnit=nil
        end
        return queue()
    end
    if event=="UNIT_AURA" and not ns.IsPlayerUnit(arg) then
        if ns.IsTargetUnit(arg) then
            if not ns.db.ccguard and not ns.WatchGouge() and not (displayed and (displayed.boss or displayed.autoScene and displayed.watchCleave)) then return end
        elseif not (displayed and displayed.watchCleave and ns.IsTrackedPlate(arg)) then return end
    end
    if event=="UNIT_TARGET" then
        if not ns.IsTargetUnit(arg) then
            if displayed and (displayed.crowdCheck or displayed.watchCleave) and ns.IsTrackedPlate(arg) then queue() end
            return
        end
        if displayed and (displayed.threatRank~=nil or ns.db.utility) then return queue() end
        if not ns.db.survival or ns.db.preset~="normal" or ns.db.fight~="level" then return end
    end
    if event=="PLAYER_LEAVING_WORLD" then ns.PlateEvent(event) end
    if event=="PLAYER_REGEN_ENABLED" then ns.ObserveDefeat() end
    if event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_DEAD" or event=="PLAYER_LEAVING_WORLD"
        or event=="ADDON_RESTRICTION_STATE_CHANGED" or (event=="UNIT_MAXHEALTH" and ns.IsPlayerUnit(arg)) then
        ns.ResetPressure()
    end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED" then
        ns.ClearOpening()
        ns.ResetEncounter(true)
    elseif event=="PLAYER_DEAD" or event=="PLAYER_LEAVING_WORLD" or event=="PLAYER_ENTERING_WORLD"
        or event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="UPDATE_STEALTH" then
        ns.ResetEncounter(false)
    elseif (event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH") and ns.IsTargetUnit(arg) then
        ns.ObserveDefeat()
        if event=="UNIT_MAXHEALTH" then ns.ResetEncounter(true) end
    end
    if ns.practice and (event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_TARGET_CHANGED"
        or event=="PLAYER_DEAD" or event=="PLAYER_LEAVING_WORLD" or bookEvents[event]) then
        stopPractice()
    end
    if event=="PLAYER_TARGET_CHANGED" then
        ns.RecapTargetCastStarted()
        carrySwitchWake()
    elseif event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_DEAD" or event=="PLAYER_LEAVING_WORLD"
        or event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="UNIT_SPELLCAST_SUCCEEDED" then
        switchWake=nil
    end
    if event=="PLAYER_REGEN_DISABLED" or event=="ADDON_RESTRICTION_STATE_CHANGED" then ns.RecheckPlates() end
    local repeated
    if castEvents[event] and ns.IsTargetUnit(arg) then
        if not ns.RotationConfig().kick then
            if displayed and displayed.boss then queue() end
            return
        end
        if event=="UNIT_SPELLCAST_START" or event=="UNIT_SPELLCAST_CHANNEL_START" then
            pendingBar=ns.CastBar(fourth)
            repeated=ns.SameStart(activeCast,event=="UNIT_SPELLCAST_CHANNEL_START",pendingBar)
            if not repeated then
                ns.ResetCue()
                carrySwitchWake()
                ns.RecapTargetCastStarted()
                newTargetCast=true
                activeCast,spentCast,sounded=nil,nil,false
            end
        elseif event=="UNIT_SPELLCAST_STOP" or event=="UNIT_SPELLCAST_CHANNEL_STOP"
            or event=="UNIT_SPELLCAST_INTERRUPTED" or event=="UNIT_SPELLCAST_FAILED" then
            activeCast,pendingBar=nil,nil
        end
    end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_LEAVING_WORLD"
        or event=="PLAYER_DEAD" or event=="ADDON_RESTRICTION_STATE_CHANGED" then
        ns.ResetAction()
        ns.ResetPair()
        ns.ResetCue()
        recentDebit=nil
        -- Only the cast belongs to the old target. A pending player debit
        -- still matters when the next enemy is selected immediately.
        if event~="PLAYER_TARGET_CHANGED" or (recoverUntil and GetTime()>=recoverUntil+0.35) then
            recoverUntil,preKickEnergy,verifySpend=nil,nil,nil
        end
        if event~="ADDON_RESTRICTION_STATE_CHANGED" then
            ns.ResetDefense(event=="PLAYER_TARGET_CHANGED")
            sounded,activeCast,pendingBar,spentCast=false,nil,nil,nil
            if event~="PLAYER_TARGET_CHANGED" then lastKickBar=nil end
        end
    end
    -- A replacement may share the previous end time. Do not carry its
    -- Energy jitter buffer into a different cast or channel.
    if event=="UNIT_SPELLCAST_START" or event=="UNIT_SPELLCAST_CHANNEL_START"
        or event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_FAILED_QUIET"
        or event=="UNIT_SPELLCAST_INTERRUPTED" or event=="PLAYER_TARGET_CHANGED"
        or event=="ADDON_RESTRICTION_STATE_CHANGED" or bookEvents[event] then
        if not repeated then freshChoice=true end
    end
    if event=="UNIT_SPELLCAST_SUCCEEDED" then
        local success=ns.PlayerSuccess(arg,third)
        ns.FlankSuccess(success)
        ns.ApexCast(success,displayed,GetTime())
        if ns.TrialCast then ns.TrialCast(success,displayed,GetTime()) end
        if ns.PlaybookCast then ns.PlaybookCast(success,displayed,GetTime()) end
        ns.DefenseSuccess(success)
        if success and ns.book and success==ns.book.known.kick then
            local bar=ns.CastBar(fourth)
            if bar and bar==lastKickBar then return end
            lastKickBar=bar
        end
        if success and ns.db.enabled and displayed and not ns.replayStep and not ns.practice then
            ns.ScoreCast(success,displayed,lastKey,lastReason,GetTime())
            ns.TrackMove(success,displayed,GetTime())
            ns.NoteCast(success,displayed,GetTime())
            ns.NoteCooldown(success,displayed,GetTime())
            ns.ObserveChoice(success,displayed,GetTime())
            ns.ActionSucceeded(success,displayed,lastKey,GetTime())
        end
        ns.LearnSuccess(success,GetTime(),displayed and displayed.cp)
        ns.ObserveSuccess(success)
        if success and ns.book and success==ns.book.known.kick and not newTargetCast
           and ns.db.enabled and ns.RotationConfig().kick and displayed and not ns.replayStep then
            spentCast=lastReason=="INTERRUPT"
            local now=GetTime()
            local early=recentDebit and now<=recentDebit.expires and displayed.energy==recentDebit.after
            recoverUntil,preKickEnergy=now+0.20,early and recentDebit.before or displayed.energy
            freshChoice=true
        end
        recentDebit=nil
    end
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        return start()
    elseif event == "PLAYER_LEAVING_WORLD" then
        if ns.CloseControls then ns.CloseControls() end
        stopReplay()
        outside = true
        ns.RecapEnd(true)
        return hide("HIDDEN")
    elseif event == "PLAYER_ENTERING_WORLD" then
        outside = false
        ns.MeasureXP()
        ns.Welcome()
        ns.CheckBuild()
        if InCombatLockdown() then ns.RecapStart(true) end
    elseif event == "SPELL_DATA_LOAD_RESULT" then
        if not ns.SpellLoaded(arg, second) then return end
        refreshBook = true
    elseif event == "PLAYER_LEVEL_UP" then
        ns.TrainingLevelUp(arg)
    elseif event == "PLAYER_REGEN_DISABLED" then
        if ns.CloseControls then ns.CloseControls() end
        stopReplay()
        ns.RecapStart()
        ns.LockForCombat()
        hide("HIDDEN")
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.TrainingPending() then refreshBook=true end
        local finished = ns.RecapEnd()
        if finished then ns.MeterEnd(ns.LastFight()) ns.ScoreEnd(ns.LastFight()) end
        if ns.TrialEnd then ns.TrialEnd(finished and ns.LastFight() or nil) end
        if ns.PlaybookEnd then ns.PlaybookEnd(finished and ns.LastFight() or nil) end
        if finished and ns.db.enabled and not outside then
            if ns.db.summary then ns.PrintSummary() end
            if ns.db.coach then ns.PrintCoach() end
        end
        ns.Welcome()
        ns.CheckBuild()
        if ns.book and (ns.book.talentsPending or ns.book.known.shank and not ns.book.flash) then ns.RefreshTalents() end
        ns.RegisterOptions()
    elseif event == "UI_SCALE_CHANGED" then
        ns.RefreshStudio()
        ns.Layout()
        if ns.InitMinimap and not InCombatLockdown() then ns.InitMinimap() ns.RefreshControls() end
    elseif event=="UNIT_HEALTH" or event=="UNIT_MAXHEALTH" then
        if queued or not ns.db.enabled then return end
        if lastValid==ns.ValidTarget() then
            if not lastValid or not displayed or displayed.stealth then return end
            if ns.IsTargetUnit(arg) then
                if displayed.autoScene or ns.db.utility and displayed.known.kidney or displayed.poolCost or displayed.huntRoute then return queue() end
                local context,read,pace,expiry,seconds,typical,environment,chain,hold,health,personal=ns.LevelContext(ns.RotationConfig())
                if context==displayed.context and read==displayed.targetHealthRead and pace==displayed.pace
                    and (not expiry)==(not displayed.planExpiry)
                    and hold==displayed.holdBurst and personal==displayed.personalHold and chain==displayed.chain and environment==displayed.environment
                    and (not displayed.model or health==displayed.targetHP)
                    and typical==displayed.typical and ((not displayed.model and not displayed.playerLife and pace~="closing") or seconds==displayed.lifetime) then
                    displayed.targetHP=health
                    -- Existing deadlines may wake earlier than the updated
                    -- estimate, never later. Only refresh the diagnostic here.
                    displayed.lifetime=seconds
                    return
                end
            elseif ns.IsPlayerUnit(arg) then
                if displayed.autoScene and ns.db.survival then return queue() end
                local danger,pressure,life=ns.Danger(ns.db,displayed.lifetime)
                if danger==displayed.danger and pressure==displayed.pressure and life==displayed.playerLife then return end
            else return end
        end
    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_DEAD"
        or event == "ADDON_RESTRICTION_STATE_CHANGED" then
        if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_DEAD" then stopReplay() end
        if not ns.db.unlocked then hide("HIDDEN") end
    end
    if bookEvents[event] then refreshBook = true end
    if refreshBook or ns.db.enabled or ns.db.unlocked then queue() end
end)

-- One current-target clock. UNIT_COMBAT identifies a target outcome, not
-- whose attack it was. Never count those events as the player's misses.
local _,ns=...
local min,max,floor=math.min,math.max,math.floor
local reset={PLAYER_TARGET_CHANGED=true,PLAYER_REGEN_DISABLED=true,PLAYER_REGEN_ENABLED=true,
    UNIT_ATTACK_SPEED=true,PLAYER_EQUIPMENT_CHANGED=true,PLAYER_LEAVING_WORLD=true,
    PLAYER_DEAD=true,ADDON_RESTRICTION_STATE_CHANGED=true,PLAYER_ENTERING_WORLD=true}
local last,flipped,untilTime
function ns.ClockReset(event)
    if not reset[event] then return end
    local d=ns.monitor
    last,flipped,untilTime=nil,nil,nil
    d.disruption,d.window,d.joint=nil,nil,nil
    if ns.maestro and event~="PLAYER_REGEN_ENABLED" then ns.maestro.encounter=nil end
end
function ns.Disruption(kind,now)
    if kind~="MISS" and kind~="DODGE" and kind~="PARRY" and kind~="IMMUNE" then return end
    local d=ns.monitor
    d.disruption={kind=kind,at=now,expires=now+min(.65,.25+(ns.ResponseBudget("strike") or 0))}
    d.joint,d.window=nil,nil
end
local function count(at,delay,speed)
    if delay and speed and speed>0 and delay>=0 and delay<=at then return 1+floor((at-delay)/speed) end
    return 0
end
function ns.PrecisionWindow(s,now)
    local d,m=ns.monitor,s.model
    s.capRisk,s.recheck=nil,nil
    d.window=nil
    if not m or not s.config.adaptive then return end
    local e=d.disruption
    if e and (now>=e.expires or now<e.at) then d.disruption,e=nil,nil end
    if e then
        s.recheck,s.tickUncertain=e.kind,true
        s.planExpiry=min(s.planExpiry or math.huge,e.expires)
        s.swingDelay,s.offDelay,s.tickFirst,s.jointClose,d.joint=nil,nil,nil,nil,nil
    end
    -- Observed response already includes link time. Cover both without adding twice.
    local reaction=ns.ResponseBudget(s.snapshotBuilder or "strike")
    local horizon=max(reaction or 0,s.networkDelay or 0)
    local t=m.tickDelay
    local ticks=count(horizon,t,m.tickPeriod)
    local gain=ticks*(m.tickGain or 0)
    local cap=s.maximum and s.energy and max(0,s.energy+gain-s.maximum)
    local uncertain=s.tickUncertain or (s.swingError or 0)>.1 or (s.networkDelay or 0)>.45
    d.window={at=now,main=s.swingDelay,off=s.offDelay,tick=t,horizon=horizon,link=s.networkDelay,
        reaction=reaction,mh=count(horizon,s.swingDelay,m.speed),oh=count(horizon,s.offDelay,m.offSpeed),
        ticks=ticks,gain=gain,cap=not uncertain and cap or nil,signal=s.recheck,uncertain=uncertain}
    if not uncertain and cap and cap>0 then s.capRisk=cap end
end
-- Dampen only speculative follow-ups, never the current action. Recheck a
-- rapid A-B-A reversal once, even if no new event arrives before expiry.
function ns.SettlePreview(s,now)
    local p=s.previewPlan
    if not p or not p.steps or not p.steps[2] then last,flipped,untilTime=nil,nil,nil return end
    local k=p.steps[2]
    if last~=k then
        if flipped and flipped.key==k and now>=flipped.at and now-flipped.at<.18 then untilTime=now+.18 end
        flipped,last={key=last,at=now},k
    end
    if untilTime and now<untilTime then
        s.previewPlan,s.nextMove,s.confidence=nil,nil,"Rechecking"
        s.planExpiry=min(s.planExpiry or math.huge,untilTime)
    else untilTime=nil end
end
function ns.ContextCue(s)
    if s.defense or s.confidence=="Priority" or s.interruptible or s.switchLeft or s.mechanic
        or s.riskTime or s.threatWarning or s.controlled or s.pooling or s.confirmEnergy or s.ccRisk then return end
    if s.recheck then return "Target · "..s.recheck.." · rechecking",true end
    if s.capRisk then return ("Next tick · %.0f Energy at risk"):format(s.capRisk),true end
    if s.boss and s.boss.role and not s.busy and not InCombatLockdown() then return s.boss.hint,false end
end
-- Automatic layouts grow toward the wider side. Preserve a manual side or
-- vertical arrangement. Count only tiles which fit in the available width.
function ns.FitQueue(width,x,size,factor,v,preference)
    local side=preference=="left" and -1 or preference=="right" and 1 or x>0 and -1 or 1
    if not width or width<1 then return side,4 end
    local tile=max(24,floor(size*(v.compact and .47 or .58)))*factor
    local room=width/2-side*x-size*factor/2-37*factor-side*(v.queueX or 0)-8
    if room<tile then return side,0 end
    local stride=max((v.compact and 70 or 84)*factor,tile+12)
    return side,v.vertical and 4 or min(4,1+floor((room-tile)/stride))
end

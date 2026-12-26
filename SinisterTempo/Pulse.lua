-- Combat telemetry. Never infer a hidden field or use keypress timing.
local _,ns=...
local min,max,abs,fmt=math.min,math.max,math.abs,string.format
local pulse
local function number(x,lo,hi)
    if issecretvalue and not issecretvalue(x) and canaccessvalue and canaccessvalue(x)
        and type(x)=="number" and x>=lo and x<=hi then return x end
end
function ns.ResetPulse()
    pulse={seen=0,followed=0,correct=0,forecasts=0,kills=0,error=0,early=0,late=0,breaks=0,attempts=0,flips=0,
        tickN=0,tickError=0,swingN=0,swingError=0,streak=0,observed={},blocked=0}
    ns.pulse=pulse
end
ns.ResetPulse()
local function sampleNetwork()
    pulse.network=nil
    if not GetNetStats then return end
    local ok,_,_,home,world=pcall(GetNetStats)
    if not ok then return end
    local ms=number(world,0,5000)
    if ms then
        pulse.network=ms*.001
        pulse.sampleAt=GetTime()
    end
end
function ns.PulseMemory()
    if InCombatLockdown() or not GetAddOnMemoryUsage then return end
    if UpdateAddOnMemoryUsage then pcall(UpdateAddOnMemoryUsage) end
    local ok,kb=pcall(GetAddOnMemoryUsage,"SinisterTempo")
    if ok then
        kb=number(kb,0,1e8)
        if kb then
            pulse.firstKB=pulse.firstKB or kb
            pulse.kb,pulse.peakKB=kb,max(kb,pulse.peakKB or 0)
            return kb
        end
    end
end
-- The observed cast response already includes network delay. Only guard
-- against the slower of the two, never add a second round trip.
function ns.ResponseBudget(move)
    local r=ns.apex and ns.apex.responses[move]
    local response=r and r.n>=5 and r.median+min(.08,max(0,(r.upper or 0)-r.median)) or nil
    local link=pulse.network
    if link and GetTime()-pulse.sampleAt<=45 then response=max(response or 0,min(.45,link)) end
    return response and min(.60,response) or nil
end
function ns.PulsePrepare(s,m,move)
    if not s.config.adaptive then return end
    local now=GetTime()
    if pulse.network and now-pulse.sampleAt<=45 then
        s.networkDelay=pulse.network
        local before=m.margin
        m.margin=max(before,min(.45,s.networkDelay))
        if m.margin>before and s.regen then
            m.personalPool=max(-5,(m.personalPool or 0)-(m.margin-before)*s.regen)
        end
    end
    if m.tickDelay and pulse.tickN>=4 and pulse.tickError>.045 then
        -- An uncertain tick at the edge must not authorize an earlier spend.
        m.tickDelay=min(m.tickPeriod,m.tickDelay+min(.07,pulse.tickError))
        s.tickUncertain=true
    end
    pulse.lastMove,pulse.lastWindow=move,ns.ResponseBudget(move)
    if s.swingDelay then ns.PulseSwing(s) end
end
function ns.PulseSwing(s)
    if s.config.adaptive and s.swingDelay and pulse.swingN>=3 then
        s.swingError=pulse.swingError
        if pulse.swingError>.10 then s.swingDelay,s.tickFirst=nil,nil end
    end
end
function ns.PulseClock(hand,delta)
    if not delta or abs(delta)>1 then return end
    if hand=="tick" and ns.monitor then ns.monitor.tickSeen=true end
    local n=hand=="tick" and "tickN" or "swingN"
    local err=hand=="tick" and "tickError" or "swingError"
    pulse[n]=min(20,pulse[n]+1)
    pulse[err]=pulse[err]+(abs(delta)-pulse[err])/pulse[n]
end
function ns.PulseForecast(predicted,actual)
    pulse.forecasts=pulse.forecasts+1
    if predicted==actual then pulse.correct=pulse.correct+1 end
end
function ns.PulseCast(match)
    pulse.seen=pulse.seen+1
    if match then pulse.followed=pulse.followed+1 end
end
function ns.PulseStart(p)
    if not p or not p.full or not p.key then return end
    pulse.attempts=pulse.attempts+1
end
function ns.PulseKill(p,now)
    if not p or p.mixed or not p.full or not p.due or p.due<=p.time or now<=p.time then return end
    local err=now-p.due
    pulse.kills=pulse.kills+1
    pulse.error=pulse.error+(abs(err)-pulse.error)/pulse.kills
    if err>.5 then pulse.late=pulse.late+1 elseif err<-.5 then pulse.early=pulse.early+1 end
end
function ns.PulseEvent(event)
    if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_ENTERING_WORLD" then
        sampleNetwork()
    elseif event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_LEAVING_WORLD" then
        pulse.network,pulse.lastWindow,pulse.peakKB,pulse.kb=nil,nil,nil,nil
        pulse.breaks=pulse.breaks+1
    end
    if event=="UNIT_ATTACK_SPEED" or event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_REGEN_DISABLED"
       or event=="ADDON_RESTRICTION_STATE_CHANGED" then
        pulse.tickN,pulse.tickError,pulse.swingN,pulse.swingError=0,0,0,0
    end
end
function ns.PulseStatus()
    local p=pulse
    local med,p95,peak=ns.CostStats()
    local t=ns.maestro
    local function rate(y,n)
        return n>0 and fmt("%d/%d   %.0f%%",y,n,100*y/n) or "No samples"
    end
    return {
        forecast=rate(p.correct,p.forecasts),followed=rate(p.followed,p.seen),
        error=p.kills>0 and fmt("%.2fs   /   %d kills",p.error,p.kills) or "No estimates",
        median=med and fmt("%.1f us",med*1000) or "Unavailable",
        p95=p95 and fmt("%.1f us",p95*1000) or "Unavailable",
        peak=peak and fmt("%.1f us",peak*1000) or "Unavailable",
        flips=fmt("%d changes   /   %d reversals",t.changes,t.repeats),
        linked=p.network and GetTime()-p.sampleAt<=45 and fmt("%.0f ms",p.network*1000) or "Unavailable",
        memory=p.kb and fmt("%.0f KB   /   %+.0f",p.kb,p.kb-p.firstKB) or "Unavailable",
        tick=p.tickN>0 and fmt("%.0f ms",1000*p.tickError) or "Learning",
        swing=p.swingN>0 and fmt("%.0f ms",1000*p.swingError) or "Learning",
        samples=p.seen, complete=p.kills, forecastCount=p.forecasts}
end

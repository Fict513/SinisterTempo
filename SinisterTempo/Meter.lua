-- Decision validation uses the same ordinary fields as the icon. A mismatch
-- is a reason to investigate. A different manual cast is not an error.
local _,ns=...
local min,max,abs,floor=math.min,math.max,math.abs,math.floor
local offensive={BUILD=true,SPEND=true,REFRESH=true,ENERGY=true,HASTE=true,BURST=true}
local function clear()
    ns.monitor={checked=0,veto=0,locked=0,price=0,missing=0,late=0,unanswered=0,kicks=0,opportunities=0,
        offN=0,offError=0,clockPairs=0,swaps=0,travel=0,capped=0,over=0,models=0,first=0,fights=0,
        gates={},overruns=0,frames=0}
end
ns.ClearMonitor=clear
clear()
function ns.MeterReview(s,key,why,detail,now)
    local d=ns.monitor
    if not s.valid or s.busy or s.confirmEnergy or s.stealth or s.melee==false then return key,why,detail end
    if why=="INTERRUPT" and s.castEnd and s.castEnd>now then
        if d.cast~=s.castEnd then
            d.cast=s.castEnd
            local limit=ns.ResponseBudget("kick") or s.kickMargin or s.config.margin or .3
            if s.castEnd-now<=limit then d.late=d.late+1 end
        end
        d.gates.kick=true
    end
    if not offensive[why] or not key or not s.usable or not s.known then return key,why,detail end
    d.checked=d.checked+1
    local cost=(s.model and s.model[key.."Cost"]) or (s.cost and s.cost[key])
    if not s.known[key] or s.usable[key]==false or s.ready and s.ready[key]==false then
        d.locked=d.locked+1
        d.veto=d.veto+1
        s.veto="Unavailable action"
        return nil,"HIDDEN"
    end
    if s.energy and cost and cost>=0 and cost<math.huge then
        d.price=d.price+1
        if cost>s.energy then
            d.veto=d.veto+1
            s.veto="Energy shortfall"
            return key,"WAIT"
        end
    else d.missing=d.missing+1 end
    return key,why,detail
end
function ns.MeterEnd(last)
    local d=ns.monitor
    local r=last and last.interrupts
    if not r or last.partial or not ns.db.enabled then return end
    d.fights=d.fights+1
    d.opportunities=d.opportunities+r.ready
    d.kicks=d.kicks+r.responses
    d.unanswered=d.unanswered+max(0,r.ready-r.responses)
end
function ns.MeterEvent(event,now)
    ns.ClockReset(event)
    local d=ns.monitor
    if event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_LEAVING_WORLD" or event=="PLAYER_DEAD"
        or event=="PLAYER_EQUIPMENT_CHANGED" then
        d.cast,d.joint,d.endAt,d.moving,d.start,d.clock,d.response=nil,nil,nil,nil,nil,nil,nil
        d.offN,d.offError,d.swaps,d.travel=0,0,0,0
        if ns.maestro then ns.maestro.encounter=nil end
    elseif event=="PLAYER_TARGET_CHANGED" then d.cast,d.joint=nil,nil
    elseif event=="PLAYER_REGEN_ENABLED" then d.endAt,d.moving=now,0
    elseif event=="PLAYER_STARTED_MOVING" and d.endAt then d.start=d.start or now
    elseif event=="PLAYER_STOPPED_MOVING" and d.start then
        d.moving=d.moving+max(0,now-d.start)
        d.start=nil
    elseif event=="PLAYER_REGEN_DISABLED" then
        if d.endAt and now>=d.endAt and now-d.endAt<=12 then
            local t=min(now-d.endAt,d.moving+(d.start and now-d.start or 0))
            d.swaps=min(d.swaps+1,12)
            d.travel=d.travel+(t-d.travel)/d.swaps
        end
        d.endAt,d.start,d.joint,d.offN,d.offError=nil,nil,nil,0,0
    end
end
function ns.OffClock(dt)
    local d=ns.monitor
    d.offN=min(20,d.offN+1)
    d.offError=d.offError+(min(1,abs(dt))-d.offError)/d.offN
end
local function count(t,start,period)
    return start and period and period>0 and t>=start and 1+floor((t-start)/period) or 0
end
function ns.FundingAt(s,spent,at)
    local m=s.model
    if m.tickDelay and m.tickPeriod and m.tickGain then
        return count(at,m.tickDelay,m.tickPeriod)*m.tickGain
    end
    return at*(m.forecastRate or s.regen or 0)
end
-- Movement and the observed return gap overlap. Never add them together.
function ns.ReturnGap(observed)
    local d=ns.monitor
    if d.swaps>=4 and observed then return max(observed,min(8,d.travel)) end
    return observed
end
function ns.JointClock(s)
    local m,d=s.model,ns.monitor
    if not m or not s.config.adaptive then return end
    if s.offDelay and d.offN>=3 and d.offError>.1 then s.offDelay=nil end
    if not s.swingDelay and not s.offDelay then return end
    if s.melee~=true or s.ccRisk or s.controlled then return end
    local a,b=s.swingDelay,s.offDelay
    if a and b then d.clockPairs=d.clockPairs+1 end
    d.joint={main=a,off=b,tick=m.tickDelay,at=GetTime(),period=m.tickPeriod}
    -- A swing can save an ability only if a confirmed low roll covers
    -- remaining health by itself. Combined estimates are informational.
    if s.targetHP and m.calibration and s.lifetime and s.lifetime>0 then
        local stop=min(.9,s.lifetime)
        local main=count(stop,a,m.speed)*(m.mainSwingLow or 0)
        local off=count(stop,b,m.offSpeed)*(m.offSwingLow or 0)
        d.joint.low=floor((main+off)*m.calibration)
        if main>0 and off>0 and d.joint.low>=s.targetHP and s.lifetime<=2.5 then
            s.jointClose=true
        end
    end
end
function ns.FundingTrace(s,p)
    if not p or not p.times or not p.steps or not s.model or not s.maximum or not s.energy then return end
    local m=s.model
    local balance,before,limit=s.energy,0,min(p.timedCount or 1,p.safeCount or 1,5)
    local a={}
    for i=1,limit do
        local key,t=p.steps[i],p.times[i]
        if not key or not t or t<before or key=="rush" or key=="shank" then break end
        local price=m[key.."Cost"] or s.cost and s.cost[key]
        if not price or price<0 then break end
        balance=min(s.maximum,balance+ns.FundingAt(s,0,t)-ns.FundingAt(s,0,before))
        if balance+.001<price then break end
        balance,before=balance-price,t
        a[i]={energy=floor(balance),main=count(t,s.swingDelay,m.speed),off=count(t,s.offDelay,m.offSpeed)}
    end
    p.funding=a
    return a
end
function ns.MeterStatus()
    local t,d,a=ns.PulseStatus(),ns.monitor,ns.maestro
    local c=ns.apex
    local gates={c and c.last~=nil,a.checks.cast==true,t.forecastCount>0,d.price>0,d.gates.kick==true,
        ns.pulse.tickN>0 or d.tickSeen==true,d.clockPairs>0,a.checks.gear==true,a.checks.boss==true,a.checks.xp==true,
        a.checks.item==true,d.frames>0}
    local n=0
    for _,ok in ipairs(gates) do if ok then n=n+1 end end
    return d,t,gates,n
end

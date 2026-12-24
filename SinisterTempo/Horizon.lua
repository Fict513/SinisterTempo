-- The forecast starts over from the observed snapshot on every decision.
-- No spell queries, timers, simulated inputs or remembered combo points.
local _, ns = ...
local min, huge = math.min, math.huge

local function positive(x)
    return type(x)=="number" and x>0 and x<huge
end

local function within(x,limit)
    return type(x)=="number" and x>=0 and x<=limit
end

local function available(s,key,cost)
    if not s.known[key] or (s.ready and s.ready[key]==false)
       or not positive(cost) or cost>s.maximum then return false end
    -- At zero points the client can report the finisher as locked. Only
    -- forecast it after earning points, never as the current action.
    if key=="evis" and s.cp==0 and s.usable.evis==false and not s.low.evis then return true end
    if cost>s.energy then return s.usable[key]==false and s.low[key]==true end
    return s.usable[key]==true and not s.low[key]
end

function ns.PlanHorizon(s,forced,limited,reviewMove)
    if type(s)~="table" or type(s.model)~="table" or type(s.config)~="table"
       or type(s.known)~="table" or type(s.usable)~="table" or type(s.low)~="table"
       or (s.ready~=nil and type(s.ready)~="table") then return end
    local m,cap,rate=s.model,s.maximum,s.routeRegen or s.regen
    if not positive(cap) or not within(s.energy,cap) or not positive(rate)
       or not within(s.cp,5) or s.cp%1~=0 or not positive(m.window)
       or not within(m.margin,m.window) or (m.reserve~=nil and not within(m.reserve,cap))
       or (s.lifetime~=nil and not positive(s.lifetime)) then return end
    local depthLimit=limited and 5 or m.depth or 5
    local gcd=m.secondsPerAction or 1
    if not within(depthLimit,15) or depthLimit<1 or depthLimit%1~=0
        or not within(gcd,2) or gcd<1 then return end
    local pulse,period,amount=m.tickDelay,m.tickPeriod,m.tickGain
    if pulse or period or amount then
        if not positive(pulse) or not positive(period) or period<.2 or period>4 or pulse>period+.001
            or not positive(amount) or amount>cap then return end
    end
    local function pulses(t)
        return t<pulse and 0 or math.floor((t-pulse)/period+1e-7)+1
    end
    local calibration=within(m.calibration,0.60) and m.calibration>=0.25 and m.calibration or 0.60
    local deadline=min(m.window,s.lifetime or m.window)-m.margin
    if deadline<=0 then return end
    local finish,builder=forced or ns.FinishAt(s),ns.Builder(s)
    if not within(finish,5) or finish<1 or finish%1~=0 or not builder
       or type(m.evis)~="table" or not available(s,"evis",m.evisCost) then return end
    for cp=finish,5 do
        if not positive(m.evis[cp]) then return end
    end
    local cost=m.strikeCost
    if builder=="backstab" then cost=m.backstabCost end
    if not positive(m[builder]) or not available(s,builder,cost) then return end
    local cheap=builder=="backstab" and positive(m.strike)
        and available(s,"strike",m.strikeCost) and m.strikeCost<cost
    -- A successful cast may differ from the configured point threshold.
    -- Replay just that opening for the after-action comparison, then use
    -- normal priorities. This is never used to select a live action.
    local review
    if reviewMove then
        if not s.short or not m.strictFinish or not s.usable[reviewMove] then return end
        if reviewMove=="evis" and s.cp>0 and positive(m.evis[s.cp]) then review=1
        elseif reviewMove==builder and s.cp<5 then review=2
        elseif reviewMove=="strike" and cheap and s.cp<5 then review=3
        else return end
    end
    local reserve=m.reserve or 0
    -- Charge the observed off-hand attack at most once. Its minimum gain
    -- funds later steps. The maximum gain protects against Energy waste.
    local shank=s.known.shank and s.usable.shank and s.ready and s.ready.shank==true
        and positive(m.shankDamage) and positive(m.shankGain) and positive(m.shankMax)
        and m.shankMax>=m.shankGain and positive(m.shankCost)
    local path,best={},{}
    local count,damage,seconds,evaluated=0,0,0,0
    local ending,finishLine,truncated,winningScore
    local byFirst=m.depth and {} or nil
    local compare=positive(m.hp) and type(m.minimum)=="table" and m.minimum

    -- Price each feasible prefix once, using a single stack for all paths.
    -- On exact ties keep the earlier branch: finish before banking another
    -- point, preferred builder before a cheaper alternative.
    local function search(depth,cp,energy,time,total,canGain,lower)
        local spend=cp==5 or (m.strictFinish and cp>=finish)
        -- At the threshold only fill a real idle gap. Never delay a
        -- nearly funded spend or rely on bonus points from Boot Knife.
        local income=canGain and (pulse and (pulses(time+gcd+m.margin)-pulses(time))*amount or rate*(gcd+m.margin))
        local fund=canGain and spend and m.strictFinish and s.boot==false and m.depth
            and energy+income<m.evisCost
        local gain=canGain and (cp<finish or fund) and (s.boot==false or cp<=3)
            and energy>=m.shankCost and energy+m.shankMax+income<=cap
        local last=spend and 1 or cheap and 3 or 2
        local override=depth==1 and review
        if override then last=3 end
        for choice=override or (cp>=finish and 1 or 2),override or (gain and last+1 or last) do
            if evaluated>=512 then truncated=true return end
            local key,price,hit,points
            if choice==1 then
                key,price,hit,points="evis",m.evisCost,m.evis[cp],0
            elseif choice>last then
                key,price,hit,points="shank",-m.shankGain,m.shankDamage,cp
            elseif choice==2 then
                key,price,hit,points=builder,cost,m[builder],cp+1
            else
                key,price,hit,points="strike",m.strikeCost,m.strike,cp+1
            end
            local at,left=time,energy-price
            if left<0 then
                if pulse then
                    local n=math.ceil(-left/amount)
                    at=pulse+(pulses(time)+n-1)*period
                    left=min(cap,energy+n*amount)-price
                else at,left=time-left/rate,0 end
            end
            local funded=left+(pulse and (pulses(deadline)-pulses(at))*amount or (deadline-at)*rate)>=reserve
            local nextGain=canGain and key~="shank"
            if at<deadline and (funded or nextGain) then
                evaluated=evaluated+1
                path[depth]=key
                local score=total+hit
                -- Retain a 40% safety margin on low rolls. This is a
                -- planning heuristic, not a measurement of enemy armor.
                local sum=lower
                if compare then
                    local amount=compare[key]
                    if key=="evis" then amount=type(amount)=="table" and amount[cp] end
                    if positive(amount) and amount<=hit then sum=sum+amount end
                end
                local lethal=compare and sum*calibration>=m.hp
                local opening=path[1]
                if byFirst and funded and (not byFirst[opening] or score>byFirst[opening]) then byFirst[opening]=score end
                -- Retain the existing recommendation on close damage ties.
                -- A new lethal result or an invalid move always wins.
                local weighted=opening==m.preferredKey and score*1.025 or score
                local after=min(cap,left)
                -- Stop at the first likely kill. Prefer the earliest finish,
                -- then the larger unspent reserve for an equally fast kill.
                local better=lethal and (not finishLine or at<seconds or (at==seconds and after>ending))
                if better or (not lethal and not finishLine and funded and weighted>(winningScore or 0)) then
                    winningScore=weighted
                    for i=1,depth do best[i]=path[i] end
                    for i=depth+1,count do best[i]=nil end
                    damage,seconds,count=score,at,depth
                    ending,finishLine=after,lethal or nil
                end
                if not lethal and depth<depthLimit and at+gcd<deadline then
                    local nextEnergy=left+(pulse and (pulses(at+gcd)-pulses(at))*amount or rate*gcd)
                    search(depth+1,points,min(cap,nextEnergy),at+gcd,score,nextGain,sum)
                    if truncated then return end
                end
            end
        end
    end
    search(1,s.cp,s.energy,0,0,shank,0)
    -- Never present a partially explored branch as the best line.
    if truncated then
        if limited or review then return end
        local small=ns.PlanHorizon(s,forced,true)
        if small then small.limited=true end
        return small
    end
    if count==0 or damage==huge then return end
    local first=best[1]
    local detail=first=="shank" and "HORIZON_GAIN" or first=="evis" and "HORIZON_FINISH"
        or first~=builder and "HORIZON_CHEAP" or "HORIZON_BUILD"
    return {first=first,steps=best,damage=damage,seconds=seconds,
        detail=detail,count=count,evaluated=evaluated,energy=ending,finish=finishLine,byFirst=byFirst,threshold=finish}
end

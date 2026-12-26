-- Counterfactual routes. The real snapshot remains the only source of
-- permission for the first action. No future resource is applied to it.
local _,ns=...
local L=ns.L
local min,max,ceil,floor=math.min,math.max,math.ceil,math.floor
local cooldown={blade=true,rush=true,cold=true}
local attack={strike=true,backstab=true,shank=true,evis=true}
local function positive(v) return type(v)=="number" and v>0 and v<math.huge end
local function ready(s,k)
    return s.known[k] and s.ready[k]~=false and s.usable[k]==true and not s.low[k]
end
local function available(s,k)
    return s.known[k] and s.ready[k]~=false and (s.usable[k] or s.low[k])
end
local function ticks(m,t)
    return t+1e-7<m.tickDelay and 0 or 1+floor((t-m.tickDelay)/m.tickPeriod+1e-7)
end
-- Evaluate one path under a single opening outcome. Regen, haste and
-- cross-target effects start at the simulated activation time. A missed
-- opening is a downside scenario only, with no assumed resource refund.
local function score(s,p,r,window,event,trace)
    local m=s.model
    local rate,cap,energy,points=s.regen,s.maximum,s.energy,s.cp
    local now,damage,idx=0,0,1
    local blade,rush,cold,spent,opened=false,false,false,false,false
    local maintain=not s.short and s.known.slice
    local expires=maintain and s.sliceLeft
    local crit=m.crit or 0
    local swing=(m.swing or 0)*(1+crit)
    local trigger=ns.FinishAt(s)
    local builder=ns.Builder(s)
    local deadline=window-m.margin
    local function advance(t)
        local dt=t-now
        local regen=m.tickPeriod and (ticks(m,t)-ticks(m,now))*m.tickGain or dt*rate
        energy=min(cap,energy+regen*(rush and 2 or 1))
        -- The observed weapon speeds already include an active Slice.
        local seconds=dt
        if expires and s.known.slice==6774 then seconds=seconds-max(0,t-max(now,expires))*.30/1.30 end
        damage=damage+swing*seconds*(blade and 1.2 or 1)*(blade and s.cleaveWindow and 2 or 1)
        now=t
    end
    for slot=1,12 do
        if now>=deadline then break end
        local k=r[slot]
        if not k and expires and points>0 and expires-now<=2+m.margin then
            k="slice"
        elseif not k then
            k=p.steps[idx]
            if k then idx=idx+1 end
            if k=="shank" and spent then k=nil end
            if k=="evis" and points<trigger then k=builder end
            if points>=trigger and (s.short or points==5) then k="evis" end
            if not k then k=points>=trigger and "evis" or builder end
        end
        local earned=k=="evis" and points>0 and s.cp==0 and s.ready.evis~=false and s.known.evis
        if not k or not (earned or available(s,k)) then break end
        local cost=m[k.."Cost"]
        if k=="rush" or k=="cold" then cost=0 end
        if k=="slice" then cost=s.cost and s.cost.slice end
        if not cost or cost<0 or cost>cap then break end
        if k=="shank" and (spent or not m.shankGain or not m.shankMax or energy<cost
            or energy+m.shankMax+rate*(rush and 2 or 1)*(1+m.margin)>cap
            or (s.boot~=false and points>3)) then break end
        if cost>energy then
            local need=cost-energy
            local t=now+need/(rate*(rush and 2 or 1))
            if m.tickPeriod then
                t=m.tickDelay+(ticks(m,now)+ceil(need/(m.tickGain*(rush and 2 or 1)))-1)*m.tickPeriod
            end
            if t>=deadline then break end
            advance(t)
        end
        if expires and now>=expires and k~="slice" then break end
        if (k=="slice" or k=="evis") and points<1 then break end
        if k=="strike" or k=="backstab" then
            if points>=5 then break end
        end
        if k=="shank" then energy=min(cap,energy+m.shankGain)
        else energy=max(0,energy-cost) end
        if k=="blade" then blade=true
        elseif k=="rush" then rush=true
        elseif k=="cold" then cold=true
        elseif k=="slice" then
            expires=now+(6+points*3)*(m.sliceScale or 1)
            points=0
            idx=p.count+1
        else
            local hit=k=="evis" and m.evis[points] or (k=="shank" and m.shankDamage or m[k])
            if not positive(hit) then break end
            local boost=cold and k~="shank"
            local missed=not opened and event=="avoid"
            if not missed then
                local extra=(k=="strike" or k=="backstab") and m.critBonus or 0
                local multiplier=1+(boost and 1 or crit)*(1+extra)
                damage=damage+hit*multiplier
                if k=="evis" then points=0
                elseif not opened and event=="bonus" then points=min(5,points+2)
                elseif k~="shank" then points=min(5,points+1) end
            end
            if boost then cold=false end
            if k=="shank" then spent=true end
            opened=true
        end
        if trace then trace[#trace+1]=k end
        advance(min(window,now+((k=="rush" or k=="cold") and m.margin or 1)))
    end
    if now<window then advance(window) end
    local reserve=m.reserve or 0
    if expires and expires>window and expires-window>2 then reserve=0 end
    local value=damage
    if reserve>energy then value=value-(reserve-energy)*(m.strike or m.backstab or 0)/(m.strikeCost or m.backstabCost or 40) end
    if s.goal=="safe" then
        value=value+min(energy,40)*.35
    elseif s.goal=="xp" and s.chain and s.recovery and m.strikeCost then
        local wait=max(0,(m.strikeCost-energy)/s.regen-s.recovery)
        value=value/(1+wait/window)
    end
    return value,damage,energy
end

local function evaluate(s,p,r,window,bonus)
    local score0,damage=score(s,p,r,window)
    if bonus and bonus>0 then
        local score1,d1=score(s,p,r,window,"bonus")
        score0,damage=score0+(score1-score0)*bonus,damage+(d1-damage)*bonus
    end
    return score0,damage
end

-- A second, bounded comparison extends beyond the next spend. It only
-- receives the same public snapshot as the short search. Each policy
-- starts from scratch for each outcome, including the opening miss.
local bosses={boss=true,dungeonBoss=true,raidBoss=true}
local builders={strike=true,backstab=true}
-- Recast only a cooldown admitted by the real snapshot and already used
-- on this route. A duration alone cannot grant a new cooldown or cleave.
local function cooldownLengths(s)
    local d,cfg=s.cooldownDurations,s.config
    if type(d)~="table" or s.ccRisk or s.holdBurst or s.protectSlice then return end
    local lengths={}
    for k in pairs(cooldown) do
        local seconds=d[k]
        local allowed=k=="blade" and ns.BladeAllowed(cfg) or k~="blade" and cfg.burst and cfg[k]
        if allowed and s.ready[k] and ready(s,k) and positive(seconds)
            and seconds>=(k=="cold" and 10 or 15) and seconds<=1800 then lengths[k]=seconds end
    end
    return lengths
end

-- A two-pull leg has its own remaining health and local clock. Energy
-- ticks and cooldowns stay on the original timeline across both legs.
local function project(c,r,window,event,trace,leg)
    local s,m=c.s,c.s.model
    local origin=leg and leg.origin or 0
    local at,energy,cp,damage=0,leg and leg.energy or s.energy,leg and leg.cp or s.cp,0
    local rush,blade,expires=leg and leg.rush or 0,leg and leg.blade or 0,c.expires
    local pending=leg and leg.pending or c.lengths and {}
    local reuses,lock=0,leg and leg.lock or 0
    local crit,rate,cap=m.crit or 0,c.rate,s.maximum
    local cold,opened,used=false,false,false
    local due=c.due
    local health=leg and leg.health
    local function pulses(t) return ticks(m,t+origin) end
    local count,renewals,responses,loss=0,0,0,0
    local deadline=window-m.margin
    local function income(a,b)
        if b<=a then return 0 end
        local extra=min(b,rush)
        if m.tickPeriod then
            local from=pulses(a)
            return (pulses(b)-from+(extra>a and pulses(extra)-from or 0))*m.tickGain
        end
        return (b-a+max(0,extra-a))*rate
    end
    -- Time to pay across the end of Rush, respecting the *observed*
    -- pulse phase. No accelerated income after the effect expires.
    local function waitUntil(cost)
        local need=cost-energy
        if need<=0 then return at end
        local boosted=max(at,rush)
        if m.tickPeriod then
            local n=pulses(at)
            local double=pulses(boosted)-n
            local units=ceil(need/m.tickGain)
            return m.tickDelay+(n+max(ceil(units/2),units-double)-1)*m.tickPeriod-origin
        end
        return at+max(need/(2*rate),need/rate-(boosted-at))
    end
    local function advance(t)
        -- Field legs have no Slice maintenance or cleave. Stop exactly at
        -- the modeled kill, even if it falls mid-GCD or before a tick.
        if health then
            if damage>=health then return true end
            if leg.swing then
                if t>=leg.swing then t=leg.swing end
            elseif c.swing>0 then
                local need=(health-damage)/c.swing
                local boosted=max(0,blade-at)
                t=min(t,at+max(need/1.2,need-boosted*.2))
            end
        end
        -- A GCD or a wait for Energy can cross a deadline. Check the
        -- balance at that instant, before applying any later regeneration.
        while due and due<=t do
            if min(cap,energy+income(at,due))<c.threat then return false end
            responses=responses+1
            due=c.period and due+c.period or nil
        end
        energy=min(cap,energy+income(at,t))
        local elapsed=t-at
        -- The observed swing already includes the active Slice. Only
        -- apply the incremental Blade effect during its own interval.
        local extra=max(0,min(t,blade)-at)
        if expires and t>expires then
            local lapse=t-max(at,expires)
            loss=loss+lapse
            elapsed=elapsed-lapse*(.30/1.30)
            extra=extra-max(0,min(t,blade)-max(at,expires))*(.30/1.30)
        end
        if leg and leg.swing then
            if t>=leg.swing then
                damage=damage+leg.hit
                leg.swing=nil
            end
        else
            damage=damage+c.swing*(elapsed+extra*(s.cleaveWindow and 1.4 or .2))
        end
        if health and damage+1e-6>=health then damage=health end
        at=t
        return true
    end
    if lock>0 and not advance(min(window,lock)) then return end
    while at<deadline and (not health or damage<health) do
        if count>=c.limit then return end
        local k=r[count+1]
        if not k then
            local spend=cp>=c.threshold
            local builder=r.builder
            local nextCost=spend and m.evisCost or m[builder.."Cost"]
            local refresh=expires and cp>0 and expires<window+m.margin and
                (expires-at<=(r.early and 3 or 2)+m.margin or
                 max(spend and 2 or 1,(nextCost+c.slice+(spend and m[builder.."Cost"] or 0)-energy)/rate)
                    +at+m.margin+(r.early and c.gcd or 0)>=expires)
            if refresh then k="slice"
            elseif pending and pending.cold and not cold and pending.cold<=origin+at and cp==5
                and energy>=m.evisCost and at+m.margin<deadline and (not expires or
                    expires>max(at+2*c.gcd,waitUntil(m.evisCost+c.slice+m[builder.."Cost"]))+2*m.margin) then k="cold"
            elseif spend then k="evis"
            elseif pending and deadline-at>=6 and pending.rush and pending.rush<=origin+at
                and (not expires or expires>max(at+4,waitUntil(m[builder.."Cost"]+c.slice))+2*m.margin)
                and energy<=cap*.45 and energy+2*income(at,at+c.gcd+m.margin)<cap then k="rush"
            elseif pending and pending.blade and pending.blade<=origin+at
                and (not expires or expires>max(at+6,waitUntil(m.bladeCost+m[builder.."Cost"]+c.slice)+c.gcd)+m.margin)
                and deadline-waitUntil(m.bladeCost)>=6 then k="blade"
            elseif c.shank and not (leg and leg.second) and not used and cp<=3 and energy>=m.shankCost
                and energy+m.shankMax+income(at,at+c.gcd+m.margin)<=cap then k="shank"
            else k=builder end
        end
        local price=c.cost[k]
        if not price or price>cap then return end
        local t=waitUntil(price)
        if count==0 and not (leg and leg.second) and (t>0 or due==0 and energy-price<c.threat) then return end
        if t>=deadline then break end
        -- Compare leaving the final unfunded builder for the next pull.
        -- This variant never tells the player to wait on a ready spend.
        if r.hold and count>0 and builders[k] and not health and energy-price+income(at,window)<c.reserve then break end
        if health and leg.save and builders[k] and (leg.swing or
            count>0 and damage+c.swing*(t-at+c.gcd)>=health) then break end
        -- A reservation is a floor at the predicted time, never an
        -- automatic Kick or an assumed debit. Roll it forward only if
        -- there is an observed recurrence interval.
        if not advance(t) then return end
        if health and damage>=health then break end
        while due and due<=window and energy-price+income(t,due)<c.threat do
            if count==0 then return end
            t=min(window,due+.15)
            if not advance(t) then return end
        end
        if t>=deadline then break end
        if energy+.00001<price then return end
        if k=="shank" and (used or (s.boot~=false and cp>3)
            or energy+m.shankMax+income(t,t+c.gcd+m.margin)>cap) then return end
        if k=="evis" and cp<c.threshold or k=="slice" and cp==0 or builders[k] and cp>=c.threshold then return end
        count=count+1
        if trace then trace.steps[count],trace.times[count]=k,t end
        -- A branch comparison can stop as soon as every still-common
        -- step was reached. Never truncate a scored route or a field leg.
        if trace and trace.stop==count then return true end
        if pending and c.lengths[k] then
            if pending[k] then reuses=reuses+1 end
            pending[k]=origin+t+c.lengths[k]
        end
        local affected=trace and trace.testSlot and count==trace.testSlot or
            not opened and not (trace and trace.testSlot)
        local missed=affected and event=="avoid"
        if k=="shank" and not missed then energy=energy+m.shankGain
        else energy=max(0,energy-price) end
        if k=="rush" then rush=t+15
        elseif k=="blade" then blade=t+15
        elseif k=="cold" then cold=true
        elseif k=="slice" then
            expires,cp,renewals=t+(6+cp*3)*(m.sliceScale or 1),0,renewals+1
        else
            local hit=k=="evis" and m.evis[cp] or k=="shank" and m.shankDamage or m[k]
            if not positive(hit) then return end
            if not opened and trace then trace.opening=k end
            if not missed then
                local extra=(k=="strike" or k=="backstab") and m.critBonus or 0
                damage=damage+hit*(1+(cold and 1 or crit)*(1+extra))
                if k=="evis" then cp=0
                elseif affected and event=="bonus" then cp=min(5,cp+2)
                elseif builders[k] then cp=cp+1 end
            end
            if k=="shank" then used=true end
            opened,cold=true,false
        end
        lock=t+((k=="rush" or k=="cold") and m.margin or c.gcd)
        if not advance(min(window,lock)) then return end
    end
    if not advance(window) or count==0 and not health or damage>=math.huge then return end
    if health then
        if damage<health then return end
        leg.elapsed,leg.left,leg.used=at,energy,count
        local t=at+(leg.gap or 0)
        leg.after=min(cap,energy+income(at,t))
        leg.rush,leg.blade,leg.lock=max(0,rush-t),max(0,blade-t),max(0,lock-t)
        leg.pending=pending
    end
    if trace then
        trace.reuses=reuses
        trace.energy,trace.renewals,trace.responses,trace.downtime=energy,renewals,responses,loss
    end
    local value=damage-max(0,c.reserve-energy)*c.efficiency
    if s.goal=="safe" then value=value+.35*min(energy,40) end
    return value,damage
end

-- Keep the successful-hit trace for review, but publish only its common
-- prefix. A missing step is a disagreement. The separately timed prefix
-- lets an icon survive an uncertain wait without claiming an exact time.
local function consensus(c,r,p)
    local n=min(#p.steps,c.s.model.budget==1 and 3 or 12)
    local early,late={},{}
    for i=1,n do early[i],late[i]=p.times[i],p.times[i] end
    local branches=1
    local sample={steps={},times={}}
    local function compare(window,event,slot)
        if n<=1 then return end
        branches=branches+1
        sample.testSlot,sample.stop=slot,n
        local value=project(c,r,window,event,sample)
        if not value then n=1 return end
        for i=2,n do
            if p.steps[i]~=sample.steps[i] then n=i-1 break end
            early[i],late[i]=min(early[i],sample.times[i]),max(late[i],sample.times[i])
        end
        for i=1,#sample.steps do sample.steps[i]=nil end
    end
    local spans={p.seconds,p.short}
    if p.long~=p.seconds then spans[3]=p.long end
    for _,span in ipairs(spans) do
        if span~=p.seconds then compare(span) end
    end
    -- Perturb each attack in turn, not just the first. For instance, a
    -- point-neutral Shank does not make the builder after it a sure hit.
    -- Keep one uncertain attack per branch and bound the checked prefix.
    for i=1,n-1 do
        if i>=n then break end
        local k=p.steps[i]
        if attack[k] then
            local bonus=k~="evis" and (positive(ns.BonusRate(c.s.known[k])) or k=="shank" and c.s.boot~=false)
            for _,span in ipairs(spans) do
                compare(span,"avoid",i)
                if bonus then compare(span,"bonus",i) end
            end
        end
    end
    local timed=n
    for i=2,n do
        if late[i]-early[i]>c.s.model.margin then timed=i-1 break end
    end
    p.safeCount,p.timedCount,p.branches,p.earliest,p.latest=n,timed,branches,early,late
end

-- Compare elapsed time, not the sum of damage totals. Stop on each
-- estimated kill, allow no attacks in the measured gap and reset points
-- before the second opponent. No Shank reset or free GCD at the swap.
local function pair(c,route,variant,nextBuilder,work,scale,event,swing)
    local s=c.s
    local prior=s.nextPull
    local leg={health=s.targetHP*scale,gap=prior.gap,save=variant=="save" or variant=="reserve",
        swing=swing,hit=swing and s.model.mainSwingLow*s.model.calibration}
    local first={steps={},times={}}
    if not project(c,route,min(90,2*s.lifetime+4),event,first,leg) then return end
    local origin=leg.elapsed+prior.gap
    local second={second=true,origin=origin,energy=leg.after,cp=0,health=work*scale,
        rush=leg.rush,blade=leg.blade,lock=leg.lock,pending=leg.pending}
    local result={steps={},times={},cooldowns={}}
    if second.pending then
        for k,at in pairs(second.pending) do result.cooldowns[k]=max(0,at-origin) end
    end
    if not project(c,{builder=nextBuilder},min(90,2*prior.life+4),nil,result,second) then return end
    result.current,result.gap,result.next,result.total=leg.elapsed,prior.gap,second.elapsed,origin+second.elapsed
    result.currentSteps,result.currentTimes,result.left=first.steps,first.times,leg.left
    result.energy,result.ending,result.lock=leg.after,second.left,leg.lock
    result.blade,result.rush,result.choice=leg.blade,leg.rush,variant
    result.life,result.count,result.hp=prior.life,prior.count,prior.hp
    return result
end

local function momentum(c,primary,choices,builder,other,reason)
    local s,m=c.s,c.s.model
    local q=s.nextPull
    if type(q)~="table" or s.goal~="xp" or not s.short or s.environment~="field"
        or s.config.fight~="level" or not positive(s.lifetime) or s.lifetime>90 or not positive(s.targetHP)
        or not positive(q.life) or q.life>90 or not positive(q.count) or q.count<3 or q.count%1~=0
        or type(q.gap)~="number" or not (q.gap>=0 and q.gap<=8) or q.hp~=nil and not positive(q.hp)
        or s.ccRisk or s.cleaveWindow or s.protectSlice or s.escapeCost or s.poolCost or c.due
        or s.pressure or s.playerLife or s.danger and s.danger>0 or c.swing<=0 then return end
    local work=q.hp
    if not work then
        -- When no comparable full health was read, use the amount of work
        -- in a reference pull lasting the observed time. Review only.
        local _,nominal=project(c,{builder=builder},q.life,nil,nil,{second=true,cp=0,energy=s.maximum})
        if not positive(nominal) then return end
        work=nominal
    end
    local swing
    if reason=="BUILD" and builders[primary[1]] and s.cp<c.threshold and s.lifetime<=2.5
        and positive(s.swingDelay) and s.swingDelay<=min(1,s.lifetime*.8)
        and positive(m.speed) and s.swingDelay<=m.speed and positive(m.mainSwingLow)
        and positive(m.mainSwing) and m.mainSwingLow<=m.mainSwing
        and positive(m.calibration) and m.calibration<=.6 and m.mainSwingLow*m.calibration>=s.targetHP*1.2 then
        swing=s.swingDelay
    end
    local base=pair(c,primary,"current",builder,work,1,nil,swing)
    if not base then return end
    local best,policy,routes=base,primary,1
    local function compare(r,variant)
        local x=pair(c,r,variant,builder,work,1,nil,swing)
        if not x then return end
        routes=routes+1
        if x.total<best.total-1e-6 then best,policy=x,r end
    end
    compare(primary,swing and "save" or "reserve")
    if other and primary[1]=="backstab" then
        for _,r in ipairs(choices) do
            if r.value and r[1]==other then compare(r,"builder") end
        end
    end
    best.baseline,best.baselineEnergy,best.saved=base.total,base.energy,base.total-best.total
    best.baselineSteps,best.baselineTimes=base.currentSteps,base.currentTimes
    best.routes,best.branches,best.stable=routes,1,false
    if best==base or not q.hp or best.saved<max(.35,m.margin,.03*base.total)
        or best.next<q.life*.5 or best.next>q.life*2
        or best.current>base.current+c.gcd or best.choice=="reserve" then return best end
    -- Test the same pair of policies against smaller and larger workloads
    -- and a failed special. A missed white swing still requires a fresh
    -- observation. Limit both the hold and its worst recheck delay.
    local function wins(scale,event)
        best.branches=best.branches+1
        local x=pair(c,policy,best.choice,builder,work,scale,event,swing)
        local y=pair(c,primary,"current",builder,work,scale,event,swing)
        return x and y and x.total+m.margin<y.total and x.current<=y.current+c.gcd
    end
    if not wins(.8) or not wins(1.2) or not wins(1,"avoid") then return best end
    if (positive(primary.trace.bonus) or positive(policy.trace.bonus)) and not wins(1,"bonus") then return best end
    if swing and best.choice=="save" then
        local wake=swing+.05
        local income=m.tickPeriod and ticks(m,wake+m.margin)*m.tickGain or (wake+m.margin)*c.rate
        if s.energy+income>=s.maximum or best.saved<=wake+m.margin then return best end
        best.wake=wake
    end
    best.stable=true
    return best,policy
end

local function encounter(s,key,reason,detail,p,now)
    local m,cfg=s.model,s.config
    local builder=ns.Builder(s)
    if not builder or not positive(m[builder]) or not available(s,builder)
        or not positive(m[builder.."Cost"]) or not positive(m.evisCost)
        or not cfg.adaptive or cfg.preset~="normal" or cfg.fight=="short"
        or s.busy or s.switchOnly or s.actionDeadline then return key,reason,detail end
    local life=s.encounterSeconds or s.lifetime or s.typical
    if life~=nil and not positive(life) then return key,reason,detail end
    local boss=bosses[s.environment]
    local horizon=m.budget==1 and 30 or boss and 360 or 90
    local window=min(horizon,life or m.window)
    -- Don't optimize past the observed pressure deadline. Actual defensive
    -- recommendations still bypass the route planner entirely.
    local survival=cfg.survival and positive(s.playerLife) and s.playerLife<window
    if survival then window=math.max(0,s.playerLife-m.margin) end
    local c={s=s,threshold=ns.FinishAt(s),rate=m.forecastRate or s.regen,gcd=m.secondsPerAction or 1,
        swing=(m.swing or 0)*(1+(m.crit or 0)),reserve=0,efficiency=m[builder]/m[builder.."Cost"],
        lengths=cooldownLengths(s),limit=boss and 384 or 96,
        cost={strike=m.strikeCost,backstab=m.backstabCost,shank=m.shankCost,evis=m.evisCost,
            cold=0,rush=0,blade=m.bladeCost}}
    if not positive(c.rate) or window<=m.margin+.1 then return key,reason,detail end
    if not s.short and s.known.slice then
        c.slice=s.cost and s.cost.slice
        if s.known.slice~=6774 or not positive(s.sliceLeft) or not positive(c.slice)
            or not (available(s,"slice") or s.cp==0 and s.usable.slice==false and s.ready.slice~=false)
            then return key,reason,detail end
        c.expires,c.cost.slice=s.sliceLeft,c.slice
    end
    c.shank=s.short and s.ready.shank and ready(s,"shank") and positive(m.shankDamage)
        and positive(m.shankGain) and positive(m.shankMax) and m.shankMax>=m.shankGain and positive(m.shankCost)
    if key=="shank" and not c.shank then return key,reason,detail end
    if s.chain and s.goal~="dps" and positive(m.strikeCost) then
        local recovery=s.recovery or ns.PullGap()
        if recovery then c.reserve=max(0,m.strikeCost-recovery*c.rate) end
    end
    if s.short then c.reserve=max(c.reserve,s.escapeCost or 0,s.poolCost and 0 or m.reserve or 0) end
    if cfg.kick and cfg.kickPredict and s.known.kick and not s.kickBlocked then
        if s.poolCost and s.poolAt and now then
            c.due,c.threat=max(0,s.poolAt-now),s.poolCost
        elseif positive(s.threatCost) and type(s.threatDelay)=="number" and s.threatDelay>=0 then
            c.due,c.threat=s.threatDelay,s.threatCost
        end
        if c.due and positive(s.threatPeriod) and s.threatPeriod>=c.gcd+1 then c.period=s.threatPeriod end
    end
    -- Compare only permitted starts. Cooldown order comes from Coordinate,
    -- never from an unverified ready flag. Delaying or holding one is a
    -- counterfactual, not permission to introduce a new cooldown.
    local choices={}
    local function add(b,...)
        local r={...}
        r.builder=b
        choices[#choices+1]=r
    end
    local other=builder=="backstab" and positive(m.strike) and positive(m.strikeCost)
        and m.strikeCost<m.backstabCost and available(s,"strike") and "strike"
    add(builder,key,s.follow)
    if other then add(other,key,s.follow) end
    if c.expires and c.expires<window then
        add(builder,key,s.follow)
        choices[#choices].early=true
    elseif c.reserve>0 then
        add(builder,key,s.follow)
        choices[#choices].hold=true
    end
    if key=="cold" then
        if s.cp==5 and ready(s,"evis") then add(builder,"evis") end
    elseif key=="blade" or key=="rush" then
        if s.follow=="blade" or s.follow=="rush" then
            add(builder,s.follow,key)
        end
        local first=p.first
        if ready(s,first) and positive(c.cost[first]) and c.cost[first]<=s.energy then
            add(builder,first)
            if builders[first] then add(builder,first,key,s.follow) end
        end
    elseif s.cp<c.threshold then
        if other and key~=other and ready(s,other) and c.cost[other]<=s.energy then
            add(other,other)
            add(builder,other)
        end
        if key~=builder and ready(s,builder) and c.cost[builder]<=s.energy then add(builder,builder) end
        if c.shank and key~="shank" then add(builder,"shank") end
    end
    local short,long=window*.8,survival and window or min(horizon,window*1.2)
    local primary,best,fast,slow,avoid,alternative
    local n=0
    for _,r in ipairs(choices) do
        local trace={steps={},times={}}
        local base,damage=project(c,r,window,nil,trace)
        if base then
            local low=project(c,r,short)
            local high=long==window and base or project(c,r,long)
            local down,miss=project(c,r,window,"avoid")
            local bonus=trace.opening and trace.opening~="evis" and ns.BonusRate(s.known[trace.opening])
            local up,gain
            if bonus and bonus>0 then up,gain=project(c,r,window,"bonus") end
            if low and high and down then
                n=n+1
                local mean=up and base+(up-base)*bonus or base
                local weights=m.weights
                local expected=weights and (low*weights[1]+mean*weights[2]+high*weights[3])/(weights.n+4)
                    or (low+2*mean+high)/4
                r.value,r.base,r.fast,r.slow,r.down=expected,base,low,high,down
                r.trace=trace
                trace.damage,trace.avoided,trace.bonus,trace.bonusDamage=damage,miss,bonus,gain
                if r[1]==key and (not primary or r.value>primary.value) then primary=r end
                if cooldown[key] and r[1]~=key and (not alternative or r.value>alternative.value) then alternative=r end
                if not best or r.value>best.value then best=r end
                if not fast or low>fast.fast then fast=r end
                if not slow or high>slow.slow then slow=r end
                if not avoid or down>avoid.down then avoid=r end
            end
        end
    end
    if not primary then return key,reason,detail end
    local complete=life~=nil and life<=horizon and not survival
    local stable=best[1]==fast[1] and best[1]==slow[1] and best[1]==avoid[1]
    local chain,preferred
    if complete and s.nextPull then chain,preferred=momentum(c,primary,choices,builder,other,reason) end
    -- A robust and material improvement can save Energy on a funded
    -- builder. Preserve urgent, locked spend and protected setup choices.
    -- Rebuild the short explanation for the exact permitted replacement.
    if not chain and complete and stable and s.lifetime and s.short and reason=="BUILD" and key=="backstab"
        and best[1]=="strike" and other and ready(s,"strike") and m.strikeCost<=s.energy
        and s.cp<c.threshold and not s.protectSlice and not s.ccRisk and not s.cleaveWindow
        and not s.poolCost and not s.pooling and not s.escapeCost and not m.hp and not s.follow
        and s.context~="dying" and s.pace~="closing" and detail~="CARRY"
        and best.value>primary.value*1.05 and best.base>primary.base and best.down>=primary.down
        and best.fast>=primary.fast and best.slow>=primary.slow then
        local replacement=ns.PlanHorizon(s,c.threshold,false,"strike")
        if replacement and not replacement.limited and not replacement.finish and replacement.first=="strike" then
            -- Keep a short explanation for /plan, but do not reuse a
            -- forced opening as an unbiased shadow threshold comparison.
            s.plan,s.planSuperseded,s.routes=replacement,true,nil
            key,reason,detail="strike","BUILD","ENCOUNTER_BUILD"
            primary=best
        end
    end
    if chain and preferred and chain.stable and reason=="BUILD" and s.cp<c.threshold
        and not s.follow and not s.pooling and detail~="CARRY" and detail~="LAST_STRIKE" then
        if chain.choice=="save" and chain.wake and builders[key] then
            s.plan,s.planSuperseded,s.routes,s.momentumWake=nil,true,nil,chain.wake
            reason,detail,chain.applied="SAVE","MOMENTUM_SAVE",true
        elseif chain.choice=="builder" and key=="backstab" and preferred[1]=="strike" and not m.hp
            and s.context~="dying" and s.pace~="closing" and ready(s,"strike") and m.strikeCost<=s.energy then
            local replacement=ns.PlanHorizon(s,c.threshold,false,"strike")
            if replacement and not replacement.limited and not replacement.finish and replacement.first=="strike" then
                s.plan,s.planSuperseded,s.routes=replacement,true,nil
                key,detail,primary,chain.applied="strike","MOMENTUM_BUILD",preferred,true
            end
        end
    end
    local plan=primary.trace
    plan.chain=chain
    plan.pressure=survival or nil
    plan.seconds,plan.complete,plan.stable=window,complete,stable and best[1]==key
    plan.count,plan.short,plan.long,plan.reserve=n,short,long,c.reserve
    plan.threatCost,plan.threatDelay,plan.threatPeriod=c.threat,c.due,c.period
    consensus(c,primary,plan)
    if p.finish or reason=="SAVE" then
        plan.safeCount,plan.timedCount=1,1
    elseif chain then
        local steps=chain.applied and chain.currentSteps or chain.baselineSteps
        plan.safeCount=min(plan.safeCount,max(1,#steps))
        plan.timedCount=min(plan.timedCount,plan.safeCount)
    end
    if alternative then
        plan.deferred,plan.cdDelta=alternative[1],primary.trace.damage-alternative.trace.damage
    end
    s.encounterPlan=plan
    return key,reason,detail
end

function ns.EvaluateRoutes(s,key,reason,detail,now)
    s.encounterPlan,s.momentumWake,s.routes=nil,nil,nil
    local m=s.model
    if not m or m.budget==2 or not s.valid or not s.melee or s.confirmEnergy or s.pooling or s.stealth or s.controlled
        or s.busy or s.switchOnly or s.actionDeadline or not s.config.adaptive
        or s.interruptible or s.switchLeft or s.defense or s.config.held or s.config.strategy~="balanced"
        or not (attack[key] or cooldown[key]) or not (reason=="BURST" or reason=="HASTE" or reason=="BUILD"
        or reason=="ENERGY" or reason=="SPEND") or not positive(s.regen) or not s.energy or not positive(s.maximum)
        or not s.cp or s.cp<0 or s.cp>5 or not ready(s,key) then return key,reason,detail end
    local p=s.plan or s.selectedPlan
    if not p and (cooldown[key] or key=="shank") then p=ns.PlanHorizon(s) end
    if not p or p.limited or (p.finish and not s.nextPull) or not p.steps or not p.first or not m.evis or not m.evisCost
        or (attack[key] and p.first~=key and key~="shank") then return key,reason,detail end
    if (key=="blade" or s.follow=="blade") and (not (m.swing and m.bladeCost) or s.ccRisk
        or not ns.BladeAllowed(s.config) or not ready(s,"blade")) then return key,reason,detail end
    if cooldown[key] and s.holdBurst then return key,reason,detail end
    local limit=m.window
    if not s.short and s.known.slice==6774 and s.cost and s.cost.slice and available(s,"slice") then
        limit=ns.ForecastWindow(s.environment)
    end
    local window=min(limit,s.lifetime or s.typical or limit)
    if window<=m.margin+.1 then return key,reason,detail end
    s.goal=ns.Goal(s)
    if p.finish or s.poolCost or (key=="shank" and p.first~=key) then return encounter(s,key,reason,detail,p,now) end
    local short=max(m.margin+.05,window*.8)
    local long=min(limit,window*1.2)
    local direct={}
    local options={direct}
    if cooldown[key] then
        options[1]={key}
        options[2]=direct
        if s.follow=="rush" or s.follow=="blade" then
            options[3]={key,s.follow}
            options[4]={s.follow,key}
        end
    end
    local bonus=p.first~="evis" and ns.BonusRate(s.known[p.first]) or nil
    local best,fast,slow,primary
    for _,r in ipairs(options) do
        r.value,r.damage=evaluate(s,p,r,window,bonus)
        if #options>1 then
            r.fast=evaluate(s,p,r,short,bonus)
            r.slow=long==window and r.value or evaluate(s,p,r,long,bonus)
            r.value=(r.fast+2*r.value+r.slow)/4
            if not fast or r.fast>fast.fast then fast=r end
            if not slow or r.slow>slow.slow then slow=r end
        end
        if r[1]==key and (not primary or r.value>primary.value) then primary=r end
        if not best or r.value>best.value then best=r end
    end
    if primary and primary.value>=best.value*.975 then best=primary end
    local first=best[1] or p.first
    local stable=fast and (fast[1] or p.first)==(slow[1] or p.first)
    -- Never promote a cooldown that the existing planner has not funded.
    -- A late, single-target haste investment can yield to a funded attack.
    if primary and first~=key and stable and not s.protectSlice and not s.cleaveWindow and detail~="COLD_FIRST"
        and s.cp<ns.FinishAt(s) and not s.holdBurst and not s.ccRisk and not s.low[key]
        and (key=="rush" or key=="blade") then
        if best[1] and s.follow==first and ready(s,first) and ns.CanPairRush(s)
            and m.bladeCost and m.bladeCost<=s.energy and s.energy+2*s.regen*(1+m.margin)<s.maximum then
            key,reason,detail=first,first=="rush" and "BURST" or "HASTE","ROUTE_PAIR"
            s.follow=best[2]
        elseif best==direct and s.lifetime and s.lifetime<=8 and best.value>primary.value*1.08
            and (first=="strike" or first=="backstab") and ready(s,first) and m[first.."Cost"]<=s.energy
            and (s.short or (s.sliceLeft and s.sliceLeft>ns.RefreshWindow(s)+2)) then
            key,reason,detail=first,"BUILD","ROUTE_DAMAGE"
            s.plan,s.planSuperseded,s.follow=p,nil,nil
        end
    end
    -- Keep diagnostics tied to the permitted opening even when the winner
    -- is too speculative to change the current recommendation.
    if first~=key and primary then best=primary end
    local trace={}
    score(s,p,best,window,nil,trace)
    if trace[1]==key then
        s.routes={trace=trace,count=#options,damage=best.damage,window=window,short=short,long=long,
            stable=stable,bonus=bonus,plan=p,route=best}
    end
    return encounter(s,key,reason,detail,p,now)
end

ns.OptimizerText.ROUTE_PAIR="This cooldown order preserves the refresh window and improves both shorter and longer projections."
ns.OptimizerText.ROUTE_DAMAGE="A funded attack has more time to pay off before this enemy falls."
ns.OptimizerText.ENCOUNTER_BUILD="Sinister Strike leaves Energy for more damage across shorter and longer fights, even with an avoided opener."
ns.OptimizerText.MOMENTUM_BUILD="Sinister Strike costs less Energy and shortens the combined time in the two-pull estimate."
ns.OptimizerText.MOMENTUM_SAVE="A main-hand swing may finish this enemy. Saving Energy could shorten the next fight. Recheck after the swing."
local function printEncounter(p)
    local names={}
    for i=1,min(5,#p.steps) do
        names[i]=("%.1fs %s"):format(p.times[i],ns.book.labels[p.steps[i]] or p.steps[i])
    end
    print(("%s   %.1fs   %d routes   ~%.0f damage   %.0f Energy left"):format(
        p.complete and "Encounter estimate" or "Limited encounter preview",p.seconds,p.count,p.damage,p.energy))
    local chain=p.chain
    local label=chain and chain.applied and chain.choice=="save" and "Attack now for comparison" or "Conditional on successful hits"
    print(label.."   "..table.concat(names," > ")..(#p.steps>5 and " ..." or ""))
    print(("Common opening   %d steps   %d with similar timing   %d outcomes checked"):format(
        p.safeCount,p.timedCount,p.branches))
    if chain then
        local action=({current="Current route",save="Wait for swing",reserve="Skip late builder",builder="Cheaper builder"})[chain.choice]
        local status=chain.applied and "Current advice" or "Comparison only"
        print(("Two pulls   %s   %s   %d returns   %d routes"):format(action,status,chain.count,chain.routes))
        print(("Now %.2fs + gap %.2fs + next %.2fs = %.2fs   Baseline %.2fs   Next pull %.0f Energy"):format(
            chain.current,chain.gap,chain.next,chain.total,chain.baseline,chain.energy))
        local steps={}
        for i=1,min(5,#chain.steps) do
            steps[i]=("%.1fs %s"):format(chain.times[i],ns.book.labels[chain.steps[i]] or chain.steps[i])
        end
        if #steps>0 then print("Next target from zero points   "..table.concat(steps," > ")) end
    end
    if p.count>1 then
        print(("Lifetime %.1f to %.1fs and one avoided attack   %s"):format(p.short,p.long,
            p.stable and "Same opening." or "Opening uncertain. Follow the current icon."))
    end
    local bonus=p.bonusDamage and ("   Bonus points (%.0f%% of confirmed gains) ~%.0f"):format(p.bonus*100,p.bonusDamage) or ""
    print(("Avoided first attack   ~%.0f projected damage"):format(p.avoided)..bonus)
    if p.pressure then print("Health pressure limits this preview. Check defenses before spending.") end
    if p.deferred then
        print(("Cooldown now vs %s first   %+.0f projected damage"):format(
            ns.book.labels[p.deferred] or p.deferred,p.cdDelta))
    end
    if p.reuses>0 then print(("Observed cooldown lengths   %d projected repeat uses"):format(p.reuses)) end
    if p.renewals>0 then print(("Slice and Dice   %d renewals   %.1fs projected downtime"):format(p.renewals,p.downtime)) end
    if p.responses>0 then
        print(("Possible casts   %d windows   %.0f Energy reserved for Kick. Wait for a confirmed cast."):format(p.responses,p.threatCost))
    end
end

function ns.PrintRoutes(s)
    if s and s.encounterPlan and not s.actionDeadline then printEncounter(s.encounterPlan) end
    local r=s and s.routes
    if not r or s.actionDeadline then return end
    local names={}
    for i,key in ipairs(r.trace) do names[i]=ns.book.labels[key] or key end
    print(L.tacticsPlan:format(r.count,table.concat(names," > "),r.damage,r.window))
    if r.count>1 then print(L.tacticsUncertain:format(r.short,r.long,r.stable and L.tacticsSteady or L.tacticsVaries)) end
    local _,miss=score(s,r.plan,r.route,r.window,"avoid")
    print(L.tacticsRisk:format(max(0,r.damage-miss)))
    print(L.tacticsStress:format(.90*r.damage+.10*miss))
    if r.bonus and s.model.crit then print(L.tacticsChance:format(s.model.crit*100,r.bonus*100)) end
end

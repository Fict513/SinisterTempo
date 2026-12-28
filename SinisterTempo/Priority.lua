-- A snapshot contains only ordinary values. nil means unknown, not zero.
-- This file has no frame, WoW API, time source or saved variable dependency.
local _, ns = ...

-- Reserve the final two seconds for the refresh unless both the last
-- builder and the renewal are funded and there is time to use them.
local actionTime = 1
local max,min=math.max,math.min
local function margin(s) return s.config.margin or 0.3 end
ns.poolUntil = actionTime
ns.renewalSlack = 0.10

-- Both recommendation sources and the client snapshot use the same policy.
-- Normal mode keeps the existing single-target Burst preference.
function ns.BladeAllowed(cfg)
    if cfg.preset == "boss" or cfg.blade == false then return false end
    return cfg.preset == "pack" or cfg.cleave or cfg.burst
end

function ns.Builder(s)
    if s.rearBlocked then return s.known.strike and "strike" or nil end
    if s.snapshotBuilder then return s.snapshotBuilder end
    if s.hasDagger~=false and s.config.dagger and s.known.backstab and (s.usable.backstab or s.low.backstab) then
        return "backstab"
    end
    if s.known.strike then return "strike" end
    if s.hasDagger~=false and s.known.backstab then return "backstab" end
end

function ns.FinishAt(s)
    if s.planThreshold then return s.planThreshold end
    -- Short and Leveling default to the saved threshold. Normal / Long
    -- uses an early two-point spend in place of its usual four or five.
    if s.pace=="closing" and s.config.fight=="long" then return 2 end
    if s.short then return s.dynamicFinish or s.config.threshold or 3 end
    if not s.known.slice then return 3 end
    return ns.Builder(s) == "backstab" and 4 or 5
end

-- Compare a builder and refresh with the same sequence after Eviscerate
-- and/or a cooldown. Only observed costs can authorize a different path.
local function forecast(s, builder, spend, lead, first, second, beforeShank, allowWait)
    local c, rate, energy = s.cost, s.routeRegen or s.regen, s.energy
    if not builder or not c or not c[builder] or not c.slice or not rate or rate <= 0
       or not energy or (spend and not c.evis) or (lead and lead ~= "shank" and not c[lead])
       or not (s.usable[builder] or s.low[builder]) then return end
    -- Most renewals have just a builder and Slice. Their two deadlines
    -- are the end of the builder's action and funding the combined cost.
    if not (lead or first or spend) then
        local cost=c[builder]
        local ends=max(0,(cost-energy)/rate)+actionTime
        return max(s.cp==0 and 0 or 2,max(ends,(cost+c.slice-energy)/rate)+(s.config.margin or .3)+(s.renewBuffer or 0))
    end
    local elapsed, paid = 0, 0
    if lead == "shank" then
        if not s.shankGain then return end
        -- Use the lower bound to fund a sequence and the upper bound
        -- in shankFits to prevent overflow when a talent is unreadable.
        paid, elapsed = -(s.shankMinGain or s.shankGain), actionTime
        if beforeShank then
            if not c[beforeShank] then return end
            paid, elapsed = paid + c[beforeShank], elapsed + actionTime
        end
    elseif lead then
        paid = c[lead]
        elapsed = max(0, (paid-energy)/rate) + actionTime
    end
    if first then
        -- Count one guaranteed point per builder. No bonus points or
        -- successful attacks are carried into the next observation.
        if not c[first] then return end
        if not s.usable[first] then
            if not allowWait or not s.low[first] then return end
            local wait = (c[first] - energy) / rate
            if wait<=0 or wait+(s.waitBuffer or 0)>margin(s)+1e-9 then return end
        end
        paid = paid + c[first]
        elapsed = max(elapsed, (paid-energy)/rate) + actionTime
        if second then
            if not c[second] or not (s.usable[second] or s.low[second]) then return end
            paid = paid + c[second]
            elapsed = max(elapsed, (paid-energy)/rate) + actionTime
        end
    end
    if spend then
        paid = paid + c.evis
        elapsed = max(elapsed, (paid-energy)/rate) + actionTime
    end
    paid = paid + c[builder]
    elapsed = max(elapsed, (paid-energy)/rate) + actionTime
    -- Extra headroom applies to the competing Energy forecast, never to
    -- the fixed action floor. A lead spends time before the finisher.
    local reentry
    if not lead then reentry=spend and s.spendBuffer or s.renewBuffer
    elseif lead=="blade" or lead=="riposte" then reentry=s.cooldownBuffer end
    -- A waiting first builder also relies on a longer renewal forecast.
    -- Limit the influence of a single faster reading near that boundary.
    -- A clear recovery (more than a reaction margin) still wins immediately.
    local needed=paid+c.slice-energy
    local funded=needed/rate
    if allowWait and first and not s.usable[first] and s.previousRegen and s.previousRegen<rate then
        funded=min(funded+margin(s),needed/s.previousRegen)
    end
    return max(spend and (second and 5 or first and 4 or 3) or (s.cp == 0 and 0 or 2),
        max(elapsed, funded) + margin(s) + (reentry or 0))
end

-- Prefer Backstab whenever both paths fit. Keep the dagger finisher
-- threshold even if the cheaper attack is needed after the finisher.
local function calculateRoute(s, spend, lead, beforeShank)
    local builder = ns.Builder(s)
    local normal = forecast(s, builder, spend, lead, nil, nil, beforeShank)
    if normal and builder == "backstab" and s.known.strike and s.cost.strike
       and s.cost.strike < s.cost.backstab then
        local cheap = forecast(s, "strike", spend, lead, nil, nil, beforeShank)
        if cheap and cheap < normal then
            if s.sliceLeft and s.sliceLeft <= normal and s.sliceLeft > cheap then
                return cheap, "strike", normal
            end
            return cheap, builder, normal
        end
    end
    return normal, builder, normal
end

-- Share only the unmodified renewal within a single observed snapshot.
-- No action, cost or cooldown is reused across updates.
local function route(s,spend,lead,beforeShank)
    if lead or spend or not s.memoPlan then return calculateRoute(s,spend,lead,beforeShank) end
    if not s.directTime then
        local c=s.cost
        local k=s.snapshotBuilder
        local rate=s.routeRegen or s.regen
        if k and c and c[k] and c.slice and rate and rate>0 and s.energy and s.usable[k] then
            local price=c[k]
            local energy=s.energy
            local pad=margin(s)+(s.renewBuffer or 0)
            local floor=s.cp==0 and 0 or 2
            local preferred=max(floor,max(max(0,(price-energy)/rate)+1,(price+c.slice-energy)/rate)+pad)
            local t,nextKey=preferred,k
            if k=="backstab" and s.known.strike and (s.usable.strike or s.low.strike) and c.strike and c.strike<price then
                t=max(floor,max(max(0,(c.strike-energy)/rate)+1,(c.strike+c.slice-energy)/rate)+pad)
                if s.sliceLeft and s.sliceLeft<=preferred and s.sliceLeft>t then nextKey="strike" end
            end
            s.directTime,s.directKey,s.preferredTime=t,nextKey,preferred
        else s.directTime,s.directKey,s.preferredTime=calculateRoute(s,spend) end
    end
    return s.directTime,s.directKey,s.preferredTime
end

-- Run only on /stempo explain, against the same public inputs used by the icon.
function ns.PlanTimes(s)
    if s.short or not s.cp or not s.sliceLeft or s.sliceLeft <= 0 then return end
    local spend = s.known.evis and s.cp >= ns.FinishAt(s)
    local direct, _, preferred = route(s, spend)
    local withBlade = route(s, spend, "blade")
    return direct, preferred, withBlade
end

-- Model one action per second plus a single reaction margin. Energy regenerates
-- during actions. A finisher also needs time to earn the next point. Nothing
-- here advances the player's state or assumes that a suggested cast landed.
function ns.RefreshWindow(s)
    if s.short or not s.known.slice or not s.cp or s.cp < 1 then return 2 end
    local spending = s.known.evis and s.cp >= ns.FinishAt(s)
    local planned = route(s, spending)
    if planned then return planned end
    local energy, rate = s.energy, s.regen
    if not energy or not rate or rate <= 0 then return spending and 8 or 2 end
    local builder = ns.Builder(s)
    local cost = s.cost or {}
    if not spending and (not cost[builder] or not cost.slice) then return 2 end
    -- Keep the existing conservative cost estimates for incomplete finisher data.
    local spend = spending and (cost.evis or 35) or 0
    local build = cost[builder] or (builder == "backstab" and 60 or 45)
    local afterSpend = spending and (max(0, (spend - energy) / rate) + actionTime) or 0
    local buildAt = max(afterSpend, (spend + build - energy) / rate)
    local fundedAt = (spend + build + (cost.slice or 25) - energy) / rate
    return max(spending and 3 or 2, max(buildAt + actionTime, fundedAt) + margin(s))
end

local function ready(s, key)
    return s.known[key] and s.usable[key] == true and s.ready[key] == true
end

-- Allow one extra reaction margin for the player's Cold Blood input.
-- Never assume a GCD or credit extra Energy during this time.
local function coldWindow(s, withBlade)
    if not s.short and s.known.slice and s.sliceLeft and s.cp == 5 and s.usable.evis
       and s.known.evis and s.config.burst and s.config.cold ~= false then
        local direct = route(s, true, withBlade and "blade" or nil)
        if direct then return direct + margin(s) end
    end
end

local function reserveCold(s)
    if s.config.strategy=="cleave" or not ready(s,"cold") then return end
    local both = coldWindow(s, true)
    return both and s.sliceLeft <= both and s.sliceLeft > coldWindow(s)
end

-- Reserve an extra input only when a ready builder and a renewal
-- already fit. Never predict a new regeneration rate from Rush.
local function rushWindow(s)
    if s.short or not s.known.slice or not s.sliceLeft or not s.cp
       or s.cp >= ns.FinishAt(s) or not s.usable[ns.Builder(s)] then return end
    local direct = route(s, false)
    if direct and s.sliceLeft > direct then return direct + margin(s) end
end

local function rushFits(s)
    -- In raids establish the buff before investing in regeneration.
    if s.pace=="raid" and s.known.slice and (not s.sliceLeft or s.sliceLeft<=4) then return false end
    if not s.energy or not s.maximum then return true end
    if s.energy > 0.45 * s.maximum then return false end
    local setup = rushWindow(s)
    if setup and s.sliceLeft <= setup then return false end
    return not s.regen or s.regen <= 0 or s.energy + s.regen * (actionTime + margin(s)) < s.maximum
end

-- False is a known conflict, nil means we cannot verify room for the gain.
local function shankFits(s)
    if s.boot ~= false and s.cp and s.cp > 3 then return false end
    if not s.energy or not s.maximum or not s.shankGain then return nil end
    local after = s.energy + s.shankGain
    if after > s.maximum then return false end
    -- Save room for natural regeneration until the next action when readable.
    if s.regen and s.regen > 0 and after + s.regen * (actionTime + margin(s)) > s.maximum then return false end
    if s.boot ~= false and not s.cp then return nil end
    return true
end

local function shank(s)
    return ready(s, "shank") and shankFits(s) == true
end

local function nextMove(s, key, reason)
    if not key or not s.known[key] then return nil, "UNKNOWN" end
    if s.usable[key] then return key, reason end
    if s.low[key] then
        if shank(s) then return "shank", "ENERGY" end
        return key, "WAIT"
    end
    return nil, "UNKNOWN"
end

-- Only spend during the refresh reserve if we can pay both costs up
-- front. Preserve a full action and the player's reaction margin.
local function spareBuilder(s)
    if s.sliceLeft <= actionTime + margin(s) or s.sliceLeft>2 or not s.cp or s.cp >= ns.FinishAt(s)
       or not s.cost or not s.cost.slice or not s.regen or s.regen <= 0 or not s.usable.slice
       or not s.energy or not s.maximum then return end
    -- After choosing to pool, require the cap to be slightly closer
    -- before spending. Never relax the time or up-front cost checks.
    if s.energy+(2*actionTime-(s.renewBuffer or 0))*s.regen<s.maximum then return end
    local key = ns.Builder(s)
    if not key or not s.cost[key] then return end
    local spare = s.energy - s.cost.slice
    if s.usable[key] and s.cost[key] <= spare then return key end
    if key=="backstab" and s.known.strike and s.usable.strike and s.cost.strike
       and s.cost.strike <= spare then return "strike" end
end

local function refresh(s)
    local builder = spareBuilder(s)
    if builder then return builder, "BUILD", "SPARE" end
    -- When natural regeneration will fund a last-second refresh in time,
    -- avoid inserting an extra attack that would delay it past expiry.
    if s.low.slice and s.sliceLeft <= (actionTime + margin(s)) and s.cost and s.cost.slice
       and s.energy and s.regen and s.regen > 0
       and (s.cost.slice - s.energy) / s.regen + margin(s) <= s.sliceLeft then
        return "slice", "WAIT"
    end
    -- A short pool needs less headroom than a full action. Include the
    -- player's reaction margin and recheck on the next real power event.
    local pause = min(actionTime, max(0,s.sliceLeft-ns.poolUntil))
    local income = s.regen and s.regen>0 and s.regen*(pause+margin(s)) or 10
    if pause>0 and s.energy and s.maximum and s.usable.slice and s.energy+income<=s.maximum then
        -- Fill an otherwise idle action only if the refresh can still fit.
        if s.sliceLeft > (actionTime + margin(s)) and shank(s) and s.regen and s.regen > 0 then
            return "shank", "ENERGY"
        end
        return "slice", "POOL"
    end
    return nextMove(s, "slice", "REFRESH")
end

-- Latest safe interval for spending Energy before an existing buff expires.
local function reserve(s, key)
    local c = s.cost
    if not s.short and s.known.slice and s.cp and s.cp > 0 and s.sliceLeft
       and c and c[key] and c.slice and s.energy and s.regen and s.regen > 0 then
        return max(2, (c[key] + c.slice - s.energy) / s.regen + margin(s) + (s.renewBuffer or 0))
    end
end

-- Hold a cooldown only if the current finisher or first point can be
-- saved and inserting the cooldown would lose that opportunity.
local function waitForFinisher(s)
    if not s.low.evis or not s.cost or not s.cost.evis or not s.energy
       or not s.regen or s.regen <= 0 then return end
    local wait = (s.cost.evis-s.energy)/s.regen
    if wait>0 and wait+(s.waitBuffer or 0)<=actionTime+1e-9 then return wait end
end

-- Price up to two builders, a finisher, a new point and a refresh. Use
-- the cheaper possible future builder to test feasibility. Prefer Backstab
-- now whenever it leaves a viable path. Recheck after every action.
function ns.BuildTimes(s, key, allowWait)
    if not key and s.memoPlan and s.buildTime then
        return s.buildTime,nil,s.buildKey,s.preferredBuild,s.buildPoints
    end
    local c, left = s.cost, s.sliceLeft
    if s.short or not s.known.slice or not s.known.evis or not left or not s.cp
       or not (s.usable.evis or s.low.evis) or not c or not c.evis or (key and not c[key]) then return end
    local steps = ns.FinishAt(s)-s.cp
    if steps~=1 and steps~=2 then return end
    local first = ns.Builder(s)
    if not first or not c[first] or not (s.usable[first] or s.low[first]) then return end
    local cheap = first
    if first=="backstab" and s.known.strike and (s.usable.strike or (allowWait and s.low.strike))
       and c.strike and c.strike<c.backstab then
        cheap = "strike"
    end
    local second = steps==2 and cheap or nil
    -- When each later move costs at least one second of regeneration,
    -- the final funding deadline covers every earlier Energy wait. The
    -- remaining lower bound is the uninterrupted action count. Keep the
    -- event-by-event calculation for cooldowns, uncertain costs and waits.
    local rate=s.routeRegen or s.regen
    if s.memoPlan and not key and not allowWait and s.usable[first] and s.usable[cheap]
       and rate and rate>0 and s.energy and c.slice and c.slice>=rate and c.evis>=rate and c[cheap]>=rate then
        local cost=c[cheap]
        local paid=steps==2 and cost+cost or cost
        local pad=margin(s)+(s.spendBuffer or 0)
        local direct=max(3+steps,max(2+steps,(paid+c.evis+cost+c.slice-s.energy)/rate)+pad)
        if left<=direct then return end
        local preferred=direct
        if first~=cheap then
            paid=steps==2 and c[first]+cost or c[first]
            preferred=max(3+steps,max(2+steps,(paid+c.evis+cost+c.slice-s.energy)/rate)+pad)
        end
        local nextKey=left>preferred and first or cheap
        s.buildTime,s.buildKey,s.preferredBuild,s.buildPoints=direct,nextKey,preferred,steps
        return direct,nil,nextKey,preferred,steps
    end
    local direct = forecast(s, cheap, true, nil, cheap, second, nil, allowWait)
    if not direct or left <= direct then return end
    local preferred = direct
    if cheap ~= first then preferred = forecast(s, cheap, true, nil, first, second) end
    local nextKey = preferred and left > preferred and first or cheap
    local delayed = key and forecast(s, cheap, true, key, cheap, second)
    if s.memoPlan and not key and s.usable[first] and (first~="backstab" or s.usable.strike) then
        s.buildTime,s.buildKey,s.preferredBuild,s.buildPoints=direct,nextKey,preferred,steps
    end
    return direct, delayed, nextKey, preferred, steps
end

-- Both sides of the last builder use the same Energy budget. Only
-- measured points and usability can promote a prediction to a spend.
local function shortDelay(s,energy,buffer)
    local cost=s.cost and s.cost.evis
    if not cost or not energy or not s.regen or s.regen<=0
       or (s.maximum and cost>s.maximum) then return end
    local wait=max(0,(cost-energy)/s.regen)
    if wait+(buffer or 0)<=margin(s)+1e-9 then return wait end
end

local function shortFinish(s)
    if (s.short or not s.known.slice) and s.known.evis and s.cp and s.cp >= ns.FinishAt(s) then
        if s.usable.evis then return "SPEND" end
        local wait=s.low.evis and shortDelay(s,s.energy,s.waitBuffer)
        if wait and wait>0 then
            return "WAIT"
        end
    end
end

local function delayedWindow(s, key)
    if s.short or not s.known.slice or not s.sliceLeft or not s.cp or not s.cost or not s.cost[key] then return end
    local spend = s.known.evis and s.cp >= ns.FinishAt(s) and (s.usable.evis or waitForFinisher(s))
    if s.cp ~= 0 and not spend then
        local direct, delayed = ns.BuildTimes(s, key)
        return delayed, direct
    end
    local direct = route(s, spend)
    if direct and s.sliceLeft > direct then
        local delayed = route(s, spend, key)
        return delayed, direct
    end
end

-- A Shank window matters only when the ordinary attack sequence misses.
-- Boot Knife is a possible shortcut. Never grant points to the snapshot.
-- Price the optional cooldown before Shank as another action and expense.
function ns.ShankWindow(s, key)
    local left = s.sliceLeft
    if s.short or not s.known.slice or not s.known.evis or not s.cp or not left or left<=2
       or not (s.usable.evis or s.low.evis) or not shank(s) then return end
    local need = ns.FinishAt(s)-s.cp
    if need>0 and (not s.boot or need>2) then return end
    local direct
    if need>0 then
        if ns.BuildTimes(s) then return end
    else
        direct = route(s,true)
        if not direct or left>direct then return end
    end
    local via = route(s,true,"shank")
    if not via or left<=via then return end
    local delayed = key and route(s,true,"shank",key)
    return via, delayed, need>0, direct
end

local function preferShank(s,key)
    local via, delayed = ns.ShankWindow(s,key)
    return via and (not delayed or s.sliceLeft<=delayed or s.config.strategy=="finish")
end

-- Price a second builder only if both attacks are funded on time.
-- This projection never increments the live point count.
function ns.ShortEnergyAfter(s,key)
    local cost=s.cost and s.cost[key]
    if not cost or not s.cost.evis or not s.usable[key] or not (s.usable.evis or s.low.evis)
       or not s.regen or s.regen<=0 or not s.energy or not s.maximum
       or cost<0 or s.cost.evis<0 or s.energy<cost then return false end
    local after=min(s.maximum,s.energy-cost+actionTime*s.regen)
    local second
    if s.cp and s.cp==ns.FinishAt(s)-2 then
        second=cost
        if key=="backstab" and s.known.strike and s.usable.strike and s.cost.strike
            and s.cost.strike>=0 and s.cost.strike<second then second=s.cost.strike end
        if after<second then return false end
        after=min(s.maximum,after-second+actionTime*s.regen)
    end
    local buffer=s.previousBuilder==key and 0 or s.finishBuffer
    local wait=shortDelay(s,after,buffer)
    if wait then return after,wait,second end
end

local function finishPlan(s)
    if s.config.strategy~="finish" or not s.known.evis or not s.cp then return end
    if s.short or not s.known.slice then
        local need=ns.FinishAt(s)-s.cp
        if need~=1 and need~=2 then return end
        local preferred=ns.Builder(s)
        if preferred and ns.ShortEnergyAfter(s,preferred) then return preferred,"BUILD" end
        if preferred=="backstab" and s.known.strike and ns.ShortEnergyAfter(s,"strike") then
            return "strike","BUILD"
        end
        return
    end
    if not s.sliceLeft or s.sliceLeft<=2 then return end
    if s.cp<ns.FinishAt(s) then
        local direct, _, builder = ns.BuildTimes(s, nil, true)
        if direct then return builder,s.usable[builder] and "BUILD" or "WAIT",direct end
    elseif s.usable.evis or waitForFinisher(s) then
        local direct = route(s,true)
        if direct and s.sliceLeft>direct then return "evis",s.usable.evis and "SPEND" or "WAIT",direct end
    end
end

local function fits(s, key)
    if shortFinish(s) then return false end
    if not s.short and s.known.slice and s.cp and s.cp>0 and s.sliceLeft and s.sliceLeft<=2 then return false end
    local window = reserve(s, key)
    if window and s.sliceLeft <= window then return false end
    if key=="blade" and s.config.strategy=="cleave" and s.cp and s.cp>0 then
        return s.short or not s.known.slice or (window and s.sliceLeft>window) or false
    end
    if key=="blade" and reserveCold(s) then return false end
    if finishPlan(s) or preferShank(s,key) then return false end
    local delayed = delayedWindow(s, key)
    return not delayed or s.sliceLeft > delayed
end

-- At zero points, protect the last chance to earn a point before refreshing.
local function canRenew(s, key)
    local c = s.cost
    if not key or not s.known[key] or not c or not c[key] or not c.slice
       or not s.energy or not s.regen or s.regen <= 0 then return end
    local rate=s.routeRegen or s.regen
    local wait = max(0, (c[key]-s.energy)/rate)
    if not s.usable[key] and not (s.low[key] and wait > 0 and wait+(s.waitBuffer or 0)<=margin(s)+1e-9) then return end
    local needed=max(wait+actionTime, (c[key]+c.slice-s.energy)/rate)+margin(s)
    return needed+(s.renewBuffer or 0)<=s.sliceLeft
end

local opportunities = {"riposte", "blade"}
local function urgentBuilder(s)
    if s.short or s.cp ~= 0 or not s.sliceLeft or s.sliceLeft <= 0
       or not s.known.slice then return end
    local key, c = ns.Builder(s), s.cost
    -- A buff can carry over to a fresh target, but its points cannot.
    if not canRenew(s,key) then
        if key == "backstab" and canRenew(s,"strike") and c.backstab then
            local back = forecast(s, key, false)
            if back and back > s.sliceLeft then return "strike" end
        end
        return
    end
    if s.sliceLeft <= 2 * actionTime + margin(s) then return key end
    for _, ability in ipairs(opportunities) do
        if ready(s,ability) and c[ability] and (ability ~= "blade" or ns.BladeAllowed(s.config))
           and (c[ability]+c[key]+c.slice-s.energy)/(s.routeRegen or s.regen)+margin(s)+(s.cooldownBuffer or 0)>s.sliceLeft then
            return key
        end
    end
end

-- Recheck the next time-based decision even if no power event occurs.
local function nearer(left, window, t)
    if t and t < left and t > window then return t end
    return window
end

local holds = {LAST_BLADE="blade", LAST_RIPOSTE="riposte", TWO_BLADE="blade", TWO_RIPOSTE="riposte"}
ns.HeldCooldown = holds

function ns.NextBoundary(s, key, reason, detail)
    local left = s.sliceLeft
    if not left or left <= 0 then return end
    if s.memoPlan and s.buildBoundary and reason=="BUILD" then return s.buildBoundary end
    if reason == "POOL" then return ns.poolUntil end
    if left > 2 then
        local cached=s.memoPlan and s.planThreshold and s.cp and s.cp>0 and s.cp<s.planThreshold and s.directTime
        local window = nearer(left, 2, cached or ns.RefreshWindow(s))
        if s.pace=="raid" and key=="rush" then window=nearer(left,window,4) end
        if detail=="ADAPT_RUSH" or detail=="ADAPT_FLASH" then window=nearer(left,window,6) end
        if key == "blade" or key == "riposte" then
            window = nearer(left, window, reserve(s, key))
            window = nearer(left, window, delayedWindow(s, key))
            if key=="blade" and s.config.strategy~="cleave" and ready(s,"cold") then
                window = nearer(left, window, coldWindow(s,true))
            end
            local via, delayed = ns.ShankWindow(s,key)
            window = nearer(left, nearer(left,window,via), delayed)
        elseif detail=="SHANK_WINDOW" or detail=="BOOT_WINDOW" then
            window = nearer(left,window,ns.ShankWindow(s))
        elseif detail=="FINISH_FIRST" or detail=="WAIT_BUILD" then
            local _,_,direct = finishPlan(s)
            window = nearer(left,window,direct)
        elseif key=="rush" then
            window = nearer(left,window,rushWindow(s))
        elseif holds[detail] or detail=="DAGGER_PLAN" or (key=="backstab" and s.cost and s.cost.evis) then
            local direct,preferred
            if s.memoPlan and s.buildTime and not holds[detail] then direct,preferred=s.buildTime,s.preferredBuild
            else
                local d,_,_,p=ns.BuildTimes(s, holds[detail])
                direct,preferred=d,p
            end
            window = nearer(left, window, direct)
            window = nearer(left, window, preferred)
        end
        if key=="cold" then window = nearer(left, window, coldWindow(s)) end
        if s.cp == 0 then window = nearer(left, window, 2 * actionTime + margin(s)) end
        if key == "backstab" then
            local direct=s.memoPlan and s.snapshotBuilder==key and s.preferredTime
            window = nearer(left, window, direct or forecast(s, key, false))
        end
        return window
    end
    if (key == "shank" or detail=="SPARE") and left > (actionTime + margin(s)) then return (actionTime + margin(s)) end
end

-- Talent choices for sustained PvE. Never open a cleave window, change
-- the weapon choice or take precedence over an urgent renewal.
local function sustained(s, cold, setup)
    if s.pace~="cap" and s.pace~="party" and s.pace~="raid" then return end
    if not s.cp or not s.melee or s.short or not s.sliceLeft or not s.energy or not s.maximum
       or s.maximum<=0 or s.energy<0 or s.energy>s.maximum then return end
    if s.config.strategy~="balanced" then return end
    if cold and setup and s.sliceLeft>setup and s.usable.evis and s.cost and s.cost.evis
        and s.energy>=s.cost.evis then return "cold","BURST","ADAPT_COLD" end
    if s.cp>=ns.FinishAt(s) or s.sliceLeft<=6 or not s.regen or s.regen<=0
       or s.sliceLeft<=ns.RefreshWindow(s) then return end
    local key=ns.Builder(s)
    local cost=key and s.cost and s.cost[key]
    if not cost or not s.low[key] or s.usable[key]~=false or cost<=s.energy then return end
    -- When just one natural tick will do, do not preempt Riposte or Blade.
    if (cost-s.energy)/s.regen<=actionTime+margin(s) then return end
    if s.flash and s.flash>0 and s.shankMinGain and s.energy+s.shankMinGain>=cost
       and shank(s) then return "shank","ENERGY","ADAPT_FLASH" end
    if s.pace~="party" and s.config.burst and s.config.rush and s.energy<=s.maximum*0.30
       and ready(s,"rush") and rushFits(s) then return "rush","BURST","ADAPT_RUSH" end
end

-- Compare one action and its follow-up only with an observed closing
-- window. Never spend below the configured Leveling threshold or count
-- future combo points as though they had already landed.
local function closingMove(s)
    if s.pace~="closing" or not s.lifetime or s.melee~=true or not s.cp
       or not s.energy or not s.maximum or s.energy<0 or s.energy>s.maximum
       or not s.regen or not (s.regen>0 and s.regen<math.huge) then return end
    local cp,finish=s.cp,ns.FinishAt(s)
    local spend=cp>=finish and s.known.evis
    local key=spend and "evis" or ns.Builder(s)
    local price=spend and s.closeSpend or (not spend and s.closeCost)
    if not key or not price or not (price>0 and price<=s.maximum) then return end
    local wait=(ns.TickWait and ns.TickWait(s.model,price-s.energy)) or max(0,(price-s.energy)/s.regen)
    local buffer=margin(s)
    if spend then
        if s.usable.evis and wait==0 then return "evis","SPEND","ADAPT_CLOSE" end
        if not s.low.evis or wait<=0 then return end
        -- Do not consume an extra action to avoid a shorter natural wait.
        if wait<=actionTime and wait+buffer<s.lifetime then return "evis","WAIT","FINAL_WAIT" end
    elseif key=="backstab" and s.directCost and s.directCost>0 and s.directCost<price
        and s.usable.strike and s.energy>=s.directCost and s.known.strike and s.lifetime>buffer then
        -- Prefer the cheaper builder only when it unlocks a finish or when
        -- the preferred strike cannot be paid for before the estimated kill.
        local function fitsAfter(cost)
            return max(actionTime,(cost+s.closeSpend-s.energy)/s.regen)+buffer<s.lifetime
        end
        if (s.low.backstab and wait+buffer>=s.lifetime)
           or (finish-cp==1 and s.closeSpend and s.closeSpend>0 and s.closeSpend<=s.maximum
               and fitsAfter(s.directCost) and not fitsAfter(price)) then
            return "strike","BUILD","LAST_STRIKE"
        end
    end
    -- No wait when capping is likely. Never withhold a funded finisher.
    if s.lifetime<=0.75 and s.energy+actionTime*s.regen<s.maximum
       and (not spend or wait+buffer>=s.lifetime)
       and (s.usable[key] or s.low[key]) then
        return key,"SAVE","SAVE_ENERGY"
    end
end

-- Shared order for the client snapshot, the recommendation and fallback.
local stealthOrders={
    cheap={"cheap","garrote"}, garrote={"garrote","cheap"},
    ambushShort={"ambush","cheap","garrote"}, ambushLong={"ambush","garrote","cheap"},
    builder={},
}
function ns.OpenerOrder(s)
    local choice=s.openTactic or s.config.opener or "auto"
    if choice=="ambush" or (choice=="auto" and s.config.dagger) then
        return s.short and stealthOrders.ambushShort or stealthOrders.ambushLong
    end
    return stealthOrders[choice] or (s.short and stealthOrders.cheap or stealthOrders.garrote)
end

function ns.OpenerAllowed(s,key)
    if s.rearBlocked and (key=="ambush" or key=="garrote") then return false end
    if key=="ambush" and s.hasDagger==false then return false end
    if key=="cheap" and (s.stunBlocked or s.bossTarget) then return false end
    if key=="garrote" and s.bleedBlocked then return false end
    return s.known[key]~=nil
end

ns.switchTime=0.30
-- Use the winning path only to choose between funded attacks. The HUD
-- never queues later steps. Ready finishers, interrupts, maintenance,
-- explicit strategies and support actions always have the final say.
function ns.RefineChoice(s,key,reason,detail)
    local gain=key=="shank" and reason=="ENERGY" and s.short and s.model and s.model.shankDamage
    if not s.model or s.confirmEnergy or (not gain and reason~="BUILD" and reason~="WAIT" and reason~="SPEND")
        or (not gain and key~="strike" and key~="backstab" and key~="evis") then return key,reason,detail end
    local plan=s.selectedPlan or ns.PlanHorizon(s)
    if plan and plan.first==key then s.plan=plan end
    if plan and plan.finish and plan.count==1 and plan.first~=key and s.cp<ns.FinishAt(s)
       and (key=="strike" or key=="backstab") and s.usable[plan.first]
       and s.model[plan.first.."Cost"] and s.energy>=s.model[plan.first.."Cost"]
       and s.model[key.."Cost"] and s.model[plan.first.."Cost"]<s.model[key.."Cost"]
       and (plan.first~="shank" or shank(s)) then
        s.plan=plan
        return plan.first,plan.first=="shank" and "ENERGY" or "BUILD","ECONOMICAL"
    end
    if plan and s.short and plan.first~=key and s.model.shankDamage
        and (s.cp<ns.FinishAt(s) or (key=="evis" and reason=="WAIT" and s.boot==false)) then
        local first=plan.first
        if first=="shank" and shank(s) and s.energy>=s.model.shankCost then
            s.plan=plan
            return first,"ENERGY","HORIZON_GAIN"
        end
        if gain and (first=="strike" or first=="backstab") and s.usable[first]
            and s.energy>=s.model[first.."Cost"] then
            s.plan=plan
            return first,"BUILD","HORIZON_BUILD"
        end
    end
    if plan and plan.first=="strike" and key=="backstab" and s.cp<ns.FinishAt(s)
        and s.usable.strike and s.energy>=s.model.strikeCost
        and (s.short or not s.known.slice or (s.sliceLeft and s.sliceLeft>4)) then
        s.plan=plan
        return "strike","BUILD","HORIZON_CHEAP"
    end
    if plan and not s.plan then s.planSuperseded=true end
    return key,reason,detail
end

function ns.CanPairRush(s)
    return ready(s,"rush") and rushFits(s) and ready(s,"blade") and fits(s,"blade")
end

-- In a funded two-builder choice both renewals may already fit. Fold
-- renewal, spend and the next timer into one comparison. Preserve the
-- slower planner for waits, control, alternate strategies and cooldowns.
local function funded(s,left,steps)
    local c,u,e,r=s.cost,s.usable,s.energy,s.routeRegen or s.regen
    if not c or not r or r<=0 or not e or not c.backstab or not c.strike or c.strike>=c.backstab
        or not u.strike or not u.backstab or not (u.evis or s.low.evis) or not s.known.evis
        or not s.known.strike or e<c.backstab or not c.slice or c.slice<r or c.strike<r
        or not c.evis or c.evis<r or (steps~=1 and steps~=2) then return end
    local pad=margin(s)
    local renew=pad+(s.renewBuffer or 0)
    if renew>1 then return end
    local preferred=max(2,(c.backstab+c.slice-e)/r+renew)
    if left<=preferred then return end
    local extra=steps==2 and c.strike or 0
    local spend=pad+(s.spendBuffer or 0)
    local normal=max(3+steps,(c.backstab+extra+c.evis+c.strike+c.slice-e)/r+spend)
    if spend>1 then return end
    if left>normal then
        s.buildBoundary=max(preferred,normal)
        return "backstab"
    end
    local cheap=max(3+steps,(c.strike+extra+c.evis+c.strike+c.slice-e)/r+spend)
    if left>cheap then
        s.buildBoundary=max(cheap,2,(c.strike+c.slice-e)/r+renew)
        return "strike"
    end
    s.buildBoundary=preferred
    return "backstab"
end

local function regularBuild(s,cp,maintain,left)
    if shank(s) then return "shank", "ENERGY" end
    if cp == nil and (maintain or s.known.evis) then return nil, "UNKNOWN" end
    if maintain and cp > 0 and left == nil then return nil, "UNKNOWN" end
    if maintain and cp > 0 and left <= ns.RefreshWindow(s) then return refresh(s) end
    if maintain and left and left > 0 and cp and ns.Builder(s) == "backstab" then
        local _, _, first = ns.BuildTimes(s)
        if first == "strike" then return first, "BUILD", "DAGGER_PLAN" end
        local _, builder = route(s, false)
        if builder == "strike" then
            local key, why = nextMove(s, builder, "BUILD")
            return key, why, "CHEAP_BUILD"
        end
    end
    return nextMove(s, ns.Builder(s), "BUILD")
end

function ns.Choose(s)
    if not s.valid and not s.switchOnly then return nil, "NO_TARGET" end
    if s.busy then return nil, "HIDDEN" end
    local cfg, cp, left = s.config, s.cp, s.sliceLeft
    if cfg.kick and (s.interruptible or s.switchLeft) and not s.stealth then
        local immediate=ready(s,"kick")
        local delay=immediate and 0 or (cfg.kickPredict and s.ready.kick and s.low.kick
            and s.usable.kick==false and (s.kickRemaining or s.kickDelay))
        local budget=delay and (delay+(s.kickMargin or margin(s))+(s.kickBuffer or 0)+1e-6)
        if s.interruptible and s.dangerCast then
            if immediate then return "kick","INTERRUPT","CONTROL_CAST" end
            if budget and s.castLeft and budget<s.castLeft then return "kick","PREPARE","CONTROL_CAST" end
        end
        if s.interruptible and s.healing then
            if immediate then return "kick","INTERRUPT","HEAL" end
            if budget and s.castLeft and budget<s.castLeft then return "kick","PREPARE","HEAL" end
        end
        if cfg.kickHeals and s.switchLeft and budget and budget+ns.switchTime<s.switchLeft then
            return "kick","SWITCH","NEARBY"
        end
        if s.interruptible and not s.kickReserved then
            if immediate then return "kick","INTERRUPT" end
            if not cfg.kickHeals and budget and s.castLeft and budget<s.castLeft then return "kick","PREPARE" end
        end
    end
    if not s.valid then return nil, "NO_TARGET" end
    if s.controlled then return s.targetControl and "control" or "gouge","CONTROL" end
    if s.defense and not s.stealth and cfg.survival and ready(s,s.defense) then
        if s.danger==2.5 or s.danger==3.5 then
            return s.defense,"DEFEND",s.defense=="sprint" and "EARLY_ESCAPE" or s.defense=="gouge" and "EARLY_GOUGE" or "PROJECTED_EVASION"
        end
        return s.defense,"DEFEND",s.danger==0.85 and "PROJECTED_EVASION" or s.pressure and "RAPID_EVASION" or s.crowdCheck and "CROWD_EVASION" or nil
    end
    if s.damageImmune then return "control","CONTROL","DAMAGE_IMMUNE" end
    if s.melee == false then return nil, "RANGE" end
    if s.stealth then
        for index,open in ipairs(ns.OpenerOrder(s)) do
            if ns.OpenerAllowed(s,open) and s.ready[open] and (s.usable[open] or s.low[open]) then
                return open, s.usable[open] and "OPENER" or "WAIT", index>1 and "OPEN_FALLBACK" or nil
            end
        end
        -- Never suggest spending a burst cooldown to break stealth.
        return nextMove(s, ns.Builder(s), "BUILD")
    end

    if s.pace=="closing" then
        local key,why,detail=closingMove(s)
        if key then return key,why,detail end
        if s.config.goal~="dps" and s.chain and s.lifetime and s.lifetime<=1.1 and s.melee==true and cp and cp<ns.FinishAt(s)
            and s.closeCost and s.energy and s.maximum and s.regen and s.regen>0
            and s.energy+s.regen*1.2<s.maximum and s.energy>=s.closeCost
            and s.energy-s.closeCost+s.regen<25 then
            local builder=ns.Builder(s)
            if builder and s.usable[builder] then return builder,"SAVE","CHAIN_RESERVE" end
        end
    end
    -- A nearly funded finisher keeps its wait when health crosses 15%.
    -- Ready finishers still use the direct path below, without burst.
    local finish = shortFinish(s)
    if finish=="WAIT" then return "evis", "WAIT", "SHORT_WAIT" end
    -- A dying leveling target needs no new setup. Keep the player's
    -- finisher threshold, even at one point or with burst permitted.
    if s.context=="dying" and not cp and s.known.evis then return nil,"UNKNOWN" end
    if s.context=="dying" and cp then
        local spend=s.known.evis and cp>=ns.FinishAt(s)
        local key,why=nextMove(s,spend and "evis" or ns.Builder(s),spend and "SPEND" or "BUILD")
        -- Only fill a genuine idle gap. A ready builder, useful Shank or
        -- any finisher at the configured threshold keeps its priority.
        if not spend and why=="WAIT" and ready(s,"riposte") and s.builderDelay
            and s.builderDelay>actionTime+margin(s)+1e-6 and s.cost and s.cost.riposte
            and s.cost.riposte>=0 and s.energy and s.cost.riposte<=s.energy then
            return "riposte","PARRY","DYING_PARRY"
        end
        if why=="SPEND" or why=="BUILD" then
            if s.pace=="closing" and spend then return key,why,"ADAPT_CLOSE" end
            if s.pace=="quick" or s.pace=="closing" then return key,why,"ADAPT_QUICK" end
            return key,why,"DYING"
        end
        return key,why
    end
    local maintain = not s.short and s.known.slice
    if finish then
        if cfg.burst and cfg.cold ~= false and cp==5 and ready(s,"cold") then return "cold", "BURST" end
        return "evis", "SPEND"
    end
    if maintain and cp and cp > 0 and left and left <= 2 then
        return refresh(s)
    end
    local urgent = urgentBuilder(s)
    if urgent then
        if s.boot == true and shank(s) then return "shank", "ENERGY" end
        if not s.usable[urgent] then
            local via = shank(s) and forecast(s, ns.Builder(s), false, "shank")
            if via and via < left then return "shank", "ENERGY", "CARRY_SHANK" end
            return urgent, "WAIT", "CARRY_WAIT"
        end
        return urgent, "BUILD", "CARRY"
    end
    -- No competing cooldown, spend or haste strategy. Both paths still
    -- use the exact same refresh checks, action prices and dagger deadlines.
    if s.memoPlan and s.planThreshold and cp and cp>0 and cp<s.planThreshold and not s.pace and cfg.strategy=="balanced"
        and not (s.ready.riposte or s.ready.blade or s.ready.shank or s.ready.rush or s.ready.cold) then
        if maintain and left and s.snapshotBuilder=="backstab" then
            local k=funded(s,left,s.planThreshold-cp)
            if k then return k,"BUILD",k=="strike" and "DAGGER_PLAN" or nil end
        end
        return regularBuild(s,cp,maintain,left)
    end
    local parry = ready(s, "riposte")
    local blade = ns.BladeAllowed(cfg) and s.melee and ready(s, "blade")
    local cold = cfg.burst and cfg.cold ~= false and cp == 5 and ready(s, "cold")
    local setup = cold and coldWindow(s)
    local holdCold = setup and left <= setup
    if holdCold then cold = false end
    if maintain then
        local action,why,detail=sustained(s,cold,setup)
        if action then return action,why,detail end
    end
    if blade and cfg.strategy=="cleave" and fits(s,"blade") then
        return "blade","HASTE",maintain and "CLEAVE_FIRST" or "SHORT_CLEAVE"
    end
    local first,why = finishPlan(s)
    if first then
        if not maintain then return first,why,cp==ns.FinishAt(s)-2 and "SHORT_TWO" or "SHORT_BUILD" end
        if cold and why=="SPEND" then return "cold","BURST","FINISH_FIRST" end
        if holdCold and why=="SPEND" then return first,why,"HOLD_COLD" end
        if why=="WAIT" and first~="evis" then return first,why,"WAIT_BUILD" end
        return first,why,"FINISH_FIRST"
    end
    if parry and fits(s, "riposte") then return "riposte", "PARRY" end
    local funded = cp and cp >= ns.FinishAt(s) and s.known.evis and s.usable.evis
        and (not maintain or (left and left > ns.RefreshWindow(s)))
    if blade and cold and funded and (reserveCold(s) or (s.cost and s.cost.blade and s.cost.evis and s.energy and s.regen
       and s.energy + s.regen * actionTime < s.cost.blade + s.cost.evis)) then
        return "cold", "BURST", "COLD_FIRST"
    end
    if blade and fits(s, "blade") then
        return "blade", "HASTE"
    end
    -- Do not assume Adrenaline Rush will change the observed regen rate.
    local via, bonus
    if s.ready.shank then
        local window,_,extra=ns.ShankWindow(s)
        via,bonus=window,extra
    end
    if via then return "shank","ENERGY",bonus and "BOOT_WINDOW" or "SHANK_WINDOW" end
    if (blade or parry) and cp and cp < ns.FinishAt(s) then
        for _, key in ipairs(opportunities) do
            if (key=="blade" and blade) or (key=="riposte" and parry) then
                local direct, delayed, builder, _, steps = ns.BuildTimes(s, key)
                if direct and delayed and left <= delayed then
                    if steps==2 then return builder, "BUILD", key=="blade" and "TWO_BLADE" or "TWO_RIPOSTE" end
                    return builder, "BUILD", key=="blade" and "LAST_BLADE" or "LAST_RIPOSTE"
                end
            end
        end
    end
    -- An almost funded finisher can beat a ready cooldown. Do not insert
    -- Shank unless it genuinely shortens the route back to Slice and Dice.
    if maintain and cp and cp >= ns.FinishAt(s) and s.known.evis and left then
        local wait = waitForFinisher(s)
        local direct = wait and route(s,true)
        if direct and left > direct then
            local via = shank(s) and route(s,true,"shank")
            if via and via + margin(s) < direct and not (blade and wait <= margin(s)) then
                return "shank", "ENERGY", "SHANK_PLAN"
            end
            return "evis", "WAIT", blade and "HOLD_BLADE" or "WAIT_FINISH"
        end
    end
    local spendDetail
    if maintain and cp and cp >= ns.FinishAt(s) and s.known.evis and s.usable.evis and left then
        local window, builder = route(s, true)
        if window and left > window then
            if blade then spendDetail = "HOLD_BLADE"
            elseif builder == "strike" and ns.Builder(s) == "backstab" then spendDetail = "CHEAP_REBUILD" end
        end
    end
    -- Take a funded Cold Blood finisher before starting a regeneration cooldown.
    if cfg.burst and funded and (cp == 5 or (cfg.rush ~= false and ready(s,"rush")
       and s.energy and s.maximum and s.energy <= 0.45 * s.maximum)) then
        if cold then return "cold", "BURST", spendDetail end
        return "evis", "SPEND", holdCold and "HOLD_COLD" or spendDetail
    end
    if spendDetail then return "evis", "SPEND", spendDetail end
    if cfg.burst and cfg.rush ~= false and s.melee and ready(s, "rush") and s.energy and s.maximum
       and rushFits(s) and (not maintain or (left and left > 2)) then
        return "rush", "BURST"
    end

    if cp and cp >= ns.FinishAt(s) and s.known.evis then
        if maintain and left == nil then
            if shank(s) then return "shank", "ENERGY" end
            return nil, "UNKNOWN"
        end
        if maintain and left <= ns.RefreshWindow(s) then
            if shank(s) then return "shank", "ENERGY" end
            return refresh(s)
        end
        return nextMove(s, "evis", "SPEND")
    end

    return regularBuild(s,cp,maintain,left)
end

-- A client suggestion can fill a gap in our data, but cannot override an
-- observed resource conflict, cooldown, or player preference.
function ns.AcceptClient(s, key)
    if s.controlled or key=="feint" or key=="kidney" then return false end
    if s.rearBlocked and (key=="backstab" or key=="ambush" or key=="garrote") then return false end
    if s.hasDagger==false and key=="backstab" then return false end
    if s.crowded and key=="blade" then return false end
    if s.holdBurst and (key=="blade" or key=="rush" or key=="cold") then return false end
    if s.context=="dying" and (key=="riposte" or key=="shank") then return false end
    if s.context=="dying" and (key=="blade" or key=="rush" or key=="cold" or key=="slice") then return false end
    -- Interrupt advice requires our own explicit cast and range checks.
    if key=="kick" or key=="gouge" or key=="evasion" or key=="sprint" then return false end
    if (key=="strike" or key=="backstab") and s.cp then
        if s.cp>=5 and (s.known.evis or s.known.slice) then return false end
        if s.short and s.known.evis and s.cp>=ns.FinishAt(s) then return false end
    end
    if not s.known[key] or s.ready[key] == false or s.low[key] or s.usable[key] == false then return false end
    if s.stealth then
        if key~="strike" and key~="backstab" then
            return key==ns.OpenerOrder(s)[1] and ns.OpenerAllowed(s,key) and ready(s,key) or false
        end
    elseif key=="cheap" or key=="garrote" or key=="ambush" then return false end
    if key == "blade" then return ns.BladeAllowed(s.config) and fits(s, key) end
    if key == "riposte" then return fits(s, key) end
    if key == "rush" then
        if not rushFits(s) then return false end
        return s.config.burst and s.config.rush ~= false and (not s.sliceLeft or s.sliceLeft > 2)
            and not finishPlan(s) and not ns.ShankWindow(s)
    end
    if key == "cold" and (not s.config.burst or s.config.cold == false or not s.known.evis or (s.cp and s.cp ~= 5)
       or s.usable.evis == false or s.low.evis) then return false end
    if key == "shank" then return shankFits(s) ~= false end
    if key == "slice" then return not s.short and s.cp ~= 0 end
    if key == "backstab" and not s.config.dagger and s.known.strike then return false end
    if key == "evis" or key == "cold" then
        if s.cp and s.cp < ns.FinishAt(s) then return false end
        local setup = key=="cold" and coldWindow(s)
        if setup and s.sliceLeft <= setup then return false end
        if not s.short and s.known.slice and s.sliceLeft and s.sliceLeft <= ns.RefreshWindow(s) then return false end
    end
    return true
end

-- A conditional reminder for the player, never presented as a live decision.
function ns.Guide(s)
    if s.stealth then return ns.Builder(s) end
    if s.short and s.cp and s.cp<ns.FinishAt(s) then return ns.Builder(s) end
    if not s.short and s.known.slice and (not s.sliceLeft or s.sliceLeft <= 2) then
        return "slice", 1
    end
    if s.known.evis then return "evis", ns.FinishAt(s) end
    return ns.Builder(s)
end

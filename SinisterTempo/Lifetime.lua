local _, ns = ...

-- One target, with public fractions supplied by the caller. Keep the baseline
-- and at most eight drops. Reuse both arrays across target changes.
local times, health = {}, {}
local count, seen, estimate, expiry
local minSpacing, stale = 0.2, 2.5

function ns.ResetLifetime()
    count, seen, estimate, expiry = 0, nil, nil, nil
end
ns.ResetLifetime()

local function remaining()
    if count < 4 or (count == 4 and times[4] - times[3] < minSpacing) then return nil end
    local span, loss = times[count] - times[1], health[1] - health[count]
    if span < 1 or loss < 0.02 then return nil end

    -- Take the slowest rate supported after omitting any one interval.
    -- This discounts even a large hit followed by a faster, tiny tick.
    local rate = loss / span
    for i = 2, count do
        local dt, damage = times[i] - times[i-1], health[i-1] - health[i]
        if loss - damage < 0.01 then return nil end
        rate = math.min(rate, (loss - damage) / (span - dt))
    end
    return health[count] / rate
end

-- Returns seconds remaining, an absolute expiry and the last drop time.
-- No countdown between observed losses. Duplicate snapshots cannot renew it.
function ns.SampleLifetime(now, fraction)
    if type(now) ~= "number" or not (now >= 0 and now < math.huge)
        or type(fraction) ~= "number" or not (fraction > 0 and fraction <= 1) then
        ns.ResetLifetime()
        return nil
    end
    if count == 0 or now < seen or now >= times[count] + stale or fraction > health[count] then
        count, seen, times[1], health[1] = 1, now, now, fraction
        estimate, expiry = nil, nil
        return nil
    end
    seen = now
    if fraction == health[count] then return estimate, expiry, times[count] end

    -- Merge same-frame changes and closely spaced hits into one drop.
    if now > times[count] and (count == 1 or times[count] - times[count-1] >= minSpacing) then
        if count == 9 then
            for i = 1, 8 do times[i], health[i] = times[i+1], health[i+1] end
        else
            count = count + 1
        end
    end
    times[count], health[count] = now, fraction
    estimate = remaining()
    expiry = estimate and now + stale
    return estimate, expiry, now
end

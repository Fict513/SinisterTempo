local _, ns = ...
local L=ns.L

-- Synthetic casts, in seconds. Energy regenerates at 10/s toward a 25 Energy Kick.
-- Pack alternates between a nearby healer, a direct heal and damage alone.
local trials={
    -- time, Energy, damage, heal, Pack goal
    {2.5, 40, "Fireball",    "Heal",          "switch"},
    {2.0, 18, "Frostbolt",   "Healing Wave",  "heal"},
    {1.5, 30, "Smite",       "Flash Heal",    "damage"},
    {3.0, 12, "Shadow Bolt", "Greater Heal",  "switch"},
    {1.5, 21, "Fireball",    "Flash Heal",    "heal"},
    {2.0, 45, "Frostbolt",   "Heal",          "switch"},
    {2.5, 14, "Shadow Bolt", "Healing Wave",  "damage"},
    {1.5, 35, "Smite",       "Flash Heal",    "switch"},
    {2.5, 16, "Fireball",    "Heal",          "switch"},
    {1.5, 19, "Frostbolt",   "Flash Heal",    "heal"},
}

-- Ask the production priority at each new prompt. The assigned target stays
-- fixed for the trial, even if the player takes too long to switch.
local function prompt(r,now)
    local ready=now>=r.energyAt
    r.key,r.reason,r.detail=ns.Choose({
        valid=true, melee=true, interruptible=true, healing=r.healing and not r.nearby,
        castLeft=r.left, switchLeft=r.nearby and r.left, kickDelay=math.max(0,r.energyAt-now),
        known={kick=true}, ready={kick=true}, usable={kick=ready}, low={kick=not ready},
        config={kick=true, kickPredict=true, kickHeals=r.healing, margin=r.margin},
    })
    if r.reason=="SWITCH" then
        r.phase="switch"
    elseif r.reason=="PREPARE" then
        r.phase="wait"
    else
        r.phase="kick"
    end
end

local function begin(r,now)
    r.index=r.index+1
    local duration,energy,damage,heal,pack=unpack(trials[r.index])
    r.healing=r.mode=="healer" or (r.mode=="pack" and pack~="damage")
    if r.healing then r.heals=r.heals+1 end
    r.nearby=r.mode=="pack" and pack=="switch" and heal or nil
    r.cast=r.healing and not r.nearby and heal or damage
    r.started,r.duration,r.left,r.deadline=now,duration,duration,now+duration
    r.points,r.energy,r.energyAt=r.index%3,energy,now+math.max(0,25-energy)/10
    r.readyAt,r.switchedAt,r.feedback,r.nextAt=r.energyAt,nil,nil,nil
    prompt(r,now)
end

local function validTime(now)
    return type(now)=="number" and now>=0 and now<math.huge
end

function ns.StartTimedPractice(mode,margin,now)
    if mode~="timing" and mode~="healer" and mode~="pack" then return end
    if not validTime(now) or type(margin)~="number" or not (margin>=0.1 and margin<=0.6) then return end
    local r={mode=mode,margin=margin,last=now,total=#trials,index=0,heals=0,
        onTime=0,late=0,matched=0,slower=0,elapsed=0}
    begin(r,now)
    return r
end

local function score(r,now,feedback)
    if feedback then
        r.late=r.late+1
        r.feedback=feedback
    else
        local reaction=now-r.readyAt
        r.onTime,r.matched=r.onTime+1,r.matched+1
        r.elapsed=r.elapsed+reaction
        r.average=r.elapsed/r.matched
        if reaction>r.margin+1e-6 then r.slower=r.slower+1 end
        r.feedback=string.format(L.practiceScore,reaction)
    end
    if r.index==r.total then
        r.phase="done"
        if r.matched>=5 and 2*r.slower>r.matched and r.margin<0.6 then
            r.suggestion=math.min(0.6,r.margin+0.1)
        end
    else
        r.phase,r.nextAt="feedback",now+0.8
    end
end

-- A delayed frame can expire one cast. Start the next only when it can
-- actually be shown, and never apply an old button press to the new prompt.
function ns.UpdateTimedPractice(r,now,action)
    if not r or r.phase=="done" or not validTime(now) or now<r.last or now==r.started then return r end
    r.last=now
    if r.phase=="feedback" then
        if now>=r.nextAt then begin(r,now) end
        return r
    end
    r.left=math.max(0,r.deadline-now)
    r.energy=trials[r.index][2]+math.floor((r.duration-r.left)*10+1e-6)
    if now>=r.deadline then
        score(r,now,action and L.practiceLate or L.practiceTimeout)
    elseif action=="switch" and r.phase=="switch" then
        r.cast,r.nearby=r.nearby,nil
        r.switchedAt,r.readyAt=now,math.max(now,r.energyAt)
        prompt(r,now)
    else
        if r.phase=="wait" and now>=r.energyAt then
            -- Time the prompt the player could see. A slow frame or an
            -- early click must not count as a reaction to an unseen Kick.
            prompt(r,now)
            r.readyAt=now
            return r
        end
        if action=="kick" and r.phase=="kick" and (not r.switchedAt or now>=r.switchedAt+0.12) then
            score(r,now)
        end
    end
    return r
end

function ns.PrintTimedPractice(r)
    print(L.practiceResult)
    print(L.practiceCounts:format(L.practiceModes[r.mode],r.total,r.heals,r.onTime,r.late))
    print(L.practiceResponse:format(r.average and string.format("%.2fs",r.average) or "Unavailable",r.matched,r.margin))
    if r.suggestion then print(L.practiceTrial:format(r.suggestion)) end
    print(L.practiceManual)
end

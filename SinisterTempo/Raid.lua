-- Use only ordinary values already observed in this target snapshot.
local _,ns=...
local max,min=math.max,math.min
local function context(s)
    local x=s.environment
    if x=="raid" or x=="raidBoss" then return "Raid" end
    if x=="party" or x=="dungeonBoss" then return "Dungeon" end
    return s.groupCast and "Group" or s.boss and not s.boss.ordinary and "Boss" or "Field"
end
local function hold(s)
    s.holdBurst=true
    for _,k in ipairs({"blade","cold","rush"}) do s.ready[k],s.usable[k]=false,false end
end
function ns.RaidPlan(s,now)
    if not s.config.adaptive then return end
    local group=context(s)
    local hot=s.interruptible and s.castEnd and s.castEnd>now and (s.healing or s.dangerCast)
    local adds=s.extraRisk or s.cleaveWindow or s.crowded
    local a=ns.apex
    local life=a and a.untilTime and a.untilTime>now and a.ttd
    local hurry=s.config.survival and life and life>0 and life<=(adds and 4 or 2.5)
    local priority,advice
    if hot then
        local left=s.castEnd-now
        local margin=max(s.kickMargin or .3,ns.ResponseBudget("kick") or 0)
        local wait=s.kickRemaining or s.kickDelay
        local ready=s.ready.kick and s.usable.kick
        local slack=left-margin-(ready and 0 or wait or 0)
        local missing=not ready and (s.kickCooldown or not wait or not s.low or not s.low.kick)
        local late=missing or slack<=0
        s.interruptWindow={left=left,margin=margin,wait=not ready and wait or 0,
            slack=not missing and slack or nil,available=ready or false,deadline=s.castEnd-margin}
        priority=(s.castPriority=="danger" or s.castPriority=="control") and 4 or s.healing and 3 or 2
        if late and group~="Field" then
            s.askKick=true
            advice=ready and "Kick now · request backup" or "Cast ending · request backup"
        elseif ready and (s.castPriority or s.repeatCast) then
            advice=s.healing and "Kick · stop heal" or "Kick · priority cast"
        end
        -- Reserve an already observed price only. Never delay a ready Kick.
        if s.config.kickPredict and s.low and s.low.kick and wait and wait>0 and wait+margin<left
            and s.kickCost and s.kickCost>0 and s.maximum and s.kickCost<=s.maximum then
            s.poolCost=max(s.poolCost or 0,s.kickCost)
            s.poolAt=min(s.poolAt or math.huge,s.castEnd-margin)
            s.planExpiry=min(s.planExpiry or math.huge,s.castEnd-margin)
        end
    end
    if s.ccRisk or s.crowded or s.controlled then s.ready.blade,s.usable.blade=false,false end
    if (hurry and (adds or s.threatWarning)) or (s.threatWarning and group=="Raid")
        or (s.boss and s.mechanic and not s.safeAdds and s.enemyPhase~="burst") then hold(s) end
    if s.defense then advice=nil
    elseif not hot and not s.askKick and not s.interruptible then
        if hurry and (adds or s.threatWarning) then
            advice=group=="Field" and "Pressure · check escape" or "Pressure · check defense and tank"
        elseif s.ccRisk and adds then advice="Control nearby · hold cleave"
        elseif s.threatWarning and not s.mechanic then advice=group=="Raid" and "Raid aggro · hold burst" or "Threat · check aggro"
        end
    end
    s.raidCue=advice
    if ns.maestro and (priority or advice or s.mechanic) then
        ns.maestro.encounter={kind=group,name=s.boss and s.boss.name,rank=priority or 1,
            message=advice or s.mechanic or (s.healing and "Healing cast" or "Dangerous cast"),
            at=now,window=s.interruptWindow,backup=s.askKick,hold=s.holdBurst,protect=s.ccRisk or s.crowded,life=life}
    end
end

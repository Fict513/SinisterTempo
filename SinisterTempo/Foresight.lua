-- Snapshot-only advice. Never store a GUID, combat log, player name or target token on disk.
local _,ns=...
local min,abs=math.min,math.abs
local last
function ns.RememberScene(s)
    last=s and s.autoScene and s or nil
end
function ns.ForesightReport(quiet)
    if last and last.valid and ns.db.autoMode and ns.db.enabled then
        local summary=ns.ForesightWhy(last)
        if last.fightCount then
            summary=(" %d engaged in reach, %d targeting you."):format(last.fightCount,last.attackers)..summary
        end
        if summary~="" then print("Foresight ·"..summary) end
    elseif not quiet then print("Foresight · No active Auto encounter.") end
end

-- Low priority must be an explicitly listed filler on this particular NPC.
-- Ordinary unknown spells, lethal pressure and marked casts always keep Kick.
local filler={[9532]=true}
function ns.ReserveKick(s,now)
    local c=s.enemySpell
    if not s.autoScene or not s.config.kickPredict or not s.interruptible or s.dangerCast or s.healing
        or not c or not filler[c.id] or c.phase or c.priority or s.enemySource~="cast"
        or not s.castEnd or not s.castIdentity or s.castIdentity.id~=c.id or s.castIdentity.channel
        or s.context=="dying" or s.pace=="closing" or s.defense or s.pressureHold or s.focusRisk
        or not s.ready.kick or not s.usable.kick or not s.kickCost or s.kickCost<=0
        or not s.energy or s.energy<s.kickCost or (s.danger or 0)>0 then return end
    local t=ns.BestiaryThreat(now,s)
    if not t or t.count<2 or t.id==c.id or t.due>now+2.5 or t.due<s.castEnd-.05
        or t.due<=now or (s.lifetime and s.lifetime<t.due-now+.35) then return end
    local row=s.enemy.spells[t.id]
    if not row or not row.priority or row.priority~=t.kind then return end
    s.kickReserved,s.reserveKind,s.reserveEnd=t.id,t.kind,t.due
    s.planExpiry=min(s.planExpiry or math.huge,t.expires,s.castEnd)
end

-- Only a repeated, actually observed start establishes a phase forecast.
-- Session timing belongs to this pull, never to a later spawn of the same ID.
function ns.ReadPhase(s,now)
    if s.autoScene~="autoBoss" then return end
    local aura=s.phaseAura
    if aura and aura.phase=="burst" and not s.mechanic and not s.holdBurst then
        s.phaseBurst=s.phaseExpires
    end
    local pull=ns.CurrentPull()
    if not pull or not s.enemyID or pull.mixed then return end
    local phase=aura and aura.phase or s.enemyPhase
    local untilTime=aura and s.phaseExpires or s.mechanicEnd
    local p=pull.phaseHistory
    if p and p.npc~=s.enemyID then pull.phaseHistory=nil return end
    if untilTime and (phase=="downtime" or phase=="adds" or phase=="burst") then
        local id=(aura or s.enemySpell).id
        if not p then p={npc=s.enemyID,windows={}} pull.phaseHistory=p end
        local q=p.windows[id]
        if not q then q={kind=phase} p.windows[id]=q end
        if not q.ends or now>=q.ends then
            local gap=q.start and now-q.start
            if gap and gap>=4 and gap<=150 then
                q.period=q.gap and abs(gap-q.gap)<=.45 and (gap+q.gap)/2 or nil
                q.gap=gap
            else q.period,q.gap=nil,nil end
            q.start=now
        end
        q.ends=untilTime
    end
    if not p or s.mechanic or aura or s.castActive or s.context=="dying" then return end
    for id,q in pairs(p.windows) do
        if q.period then
            local due=q.start+q.period
            if q.kind=="downtime" and due>now and due-now<=10 then
                s.phaseDeadline=min(s.phaseDeadline or math.huge,due)
            end
            if now>due+.15 then q.period,q.gap=nil,nil
            elseif now<due-1.5 then s.planExpiry=min(s.planExpiry or math.huge,due-1.5)
            elseif not s.phaseDue or due<s.phaseDue then
                s.phaseDue,s.phaseHold,s.phaseID=due,q.kind,id
                s.planExpiry=min(s.planExpiry or math.huge,due+.15)
            end
        end
    end
    if s.phaseHold then
        if s.phaseHold=="downtime" then s.phaseDeadline=s.phaseDue end
        s.holdBurst=true
    end
end

function ns.ForesightChoice(s,key,reason,detail)
    if s.kickReserved and not s.switchLeft and not s.confirmEnergy and key
        and (reason=="BUILD" or reason=="SPEND" or reason=="PARRY" or reason=="REFRESH") then
        local cost=s.cost and s.cost[key]
        if not cost or s.energy-cost<s.kickCost then
            s.pooling,s.poolCost,s.poolAt,s.poolLabel=true,s.kickCost,s.reserveEnd,s.reserveKind
            s.plan,s.routes,s.encounterPlan,s.planSuperseded=nil,nil,nil,true
            return key,"SAVE","KICK_RESERVE"
        end
    end
    return key,reason,detail
end

local actionable={BUILD=true,SPEND=true,WAIT=true,REFRESH=true,HASTE=true,BURST=true,ENERGY=true,PARRY=true,SAVE=true,POOL=true}
function ns.ForesightCue(s,reason)
    if not actionable[reason] then return end
    if s.kickReserved then return s.reserveKind=="heal" and "Save Kick · heal expected" or "Save Kick · priority cast expected" end
    if s.castLocked and (s.castPriority or s.enemyPhase=="danger") then return end
    if s.focusRisk then return s.focusName.." · "..s.focusKind end
    if s.pressureHold then return "Under pressure · hold burst" end
    if s.phaseHold then return "Hold burst · "..s.phaseHold.." likely" end
    if s.phaseBurst then return "Vulnerable · check burst" end
end
function ns.ForesightWhy(s)
    local why=""
    if s.kickReserved and s.reserveEnd>GetTime() then why=why.." Save Kick for a likely "..s.reserveKind.." cast. Confirm the next cast bar." end
    if s.pressureHold then why=why.." Multiple attackers or rapid health loss. Save major cooldowns." end
    if s.focusName and (not s.focusEnd or s.focusEnd>GetTime()) then why=why.." Watch "..s.focusName.." ("..s.focusKind..")." end
    if s.phaseHold and s.phaseDue+.15>GetTime() then why=why.." Two recent intervals suggest "..s.phaseHold.." soon. Hold burst briefly." end
    if s.phaseBurst and s.phaseBurst>GetTime() then why=why..(" Vulnerable for another %.1fs."):format(s.phaseBurst-GetTime()) end
    return why
end

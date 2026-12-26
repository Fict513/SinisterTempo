-- Optional first-builder tie-break. The normal priority, funding,
-- confirmation and route checks have already run. No action is executed.
local _,ns=...
local fmt,min,max=string.format,math.min,math.max
local names={strike="Sinister Strike",backstab="Backstab"}
local measures={xp="cycle time",dps="personal DPS",safe="health loss"}
local last,why,changes,active,blockedUntil
function ns.ResetEncore()
    last,why,changes,active,blockedUntil=nil,nil,0,nil,nil
end
local function enabled()
    local b=ns.db and ns.db.playbook
    return b and b.enabled==true and b.encore==true
end
local function positive(v)
    return type(v)=="number" and v>0 and v<math.huge
end
local function public(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end
-- The normal builder snapshot checks usability, but it need not have
-- checked either spell's individual range and cooldown. Require both.
local function ready(s,k)
    local id=s.known[k]
    local price=k=="slice" and s.cost and s.cost.slice or s.model[k.."Cost"]
    if not id or not ns.book.icons[k] or not ns.book.rankTrusted or ns.book.rankTrusted[k]~=true
        or s.usable[k]~=true or s.low[k] or s.ready[k]==false
        or not positive(price) or price>s.energy or ns.MarkerCost(s,k,"BUILD")~=price
        or not C_Spell or not C_Spell.GetSpellCooldown or not C_Spell.IsSpellInRange then return end
    local ok,cd=pcall(C_Spell.GetSpellCooldown,id)
    if not ok or not public(cd) or type(cd)~="table" or not canaccesstable or not canaccesstable(cd)
        or not public(cd.isEnabled) or cd.isEnabled~=true or not public(cd.isActive) or cd.isActive~=false then return end
    -- Slice is a self buff. Confirm melee range on the hostile builder.
    local success,inRange=pcall(C_Spell.IsSpellInRange,k=="slice" and s.known.strike or id,"target")
    return success and public(inRange) and inRange==true
end
ns.PersonalReady=ready
local function safe(s,key,reason,detail)
    local c=s.config
    if reason~="BUILD" or not names[key] or (detail and detail~="HORIZON_BUILD" and detail~="HORIZON_CHEAP")
        or not c or not c.enabled or not c.adaptive or c.preset~="normal" or c.fight~="level" or c.strategy~="balanced"
        or not c.dagger or c.held or s.hasDagger~=true or not ns.book or ns.book.hasDagger~=true or s.known~=ns.book.known
        or not s.valid or s.melee~=true or s.stealth~=false or not s.short or s.environment~="field"
        or s.context=="dying" or s.pace=="closing" or s.busy or s.confirmEnergy or s.actionDeadline
        or s.controlled or s.switchOnly or s.switchLeft or s.interruptible or s.askKick or s.castEnd
        or s.groupCast or s.dangerCast or s.poolAt or s.personalHold or s.bossHeal or s.danger and s.danger~=0
        or s.poolCost or s.pooling or s.threatCost or s.threatWarning or s.escapeCost or s.defense or s.pressure
        or s.mechanic or s.ccRisk or s.crowded or s.cleaveWindow or s.extraRisk or s.riskTime
        or s.protectSlice or s.follow or s.holdBurst or s.saveForNext or s.packReserve or s.momentumWake
        or s.tickUncertain or (s.networkDelay and s.networkDelay>.45)
        or not s.ready or not s.usable or not s.low or not positive(s.energy) or not positive(s.maximum)
        or s.energy>s.maximum or not positive(s.regen) or s.cp~=0 or s.cp>=ns.FinishAt(s) then return end
    local plan,m,e=s.plan,s.model,s.encounterPlan
    if not m or (m.budget and m.budget>0) or m.hp or not m.strictFinish or s.planSuperseded
        or not plan or not plan.byFirst or plan.first~=key or plan.finish or plan.limited
        or plan.threshold~=ns.FinishAt(s) or (e and (e.pressure or e.chain or e.threatCost or e.limited)) then return end
    local a,b=plan.byFirst.strike,plan.byFirst.backstab
    if not positive(a) or not positive(b) then return end
    return 1-min(a,b)/max(a,b)
end
local function choose(s,key,reason,detail,now)
    local gap=safe(s,key,reason,detail)
    if not gap then return nil,"Keep the engine choice. Need a safe, fully priced opening." end
    if gap>.025000001 then return nil,"The two opening projections differ by more than 2.5%." end
    if blockedUntil and now<blockedUntil then return nil,"Waiting for the opening to settle." end
    local pair,conflict=ns.PlaybookCandidate(s,now)
    if conflict then return nil,"Matched groups disagree. Keep the engine choice." end
    if not pair then return nil,"Need 12 recent matched pulls per builder for this goal." end
    local pick=pair.winner
    if pick==key then return nil,"The engine already favors your stronger builder." end
    if ns.MaestroTrust and not ns.MaestroTrust() or ns.VirtuosoTrust and not ns.VirtuosoTrust(pick) then
        return nil,"Recent forecasts are unreliable. Keep the engine choice."
    end
    if not ready(s,key) or not ready(s,pick) then return nil,"Both builders must be ready, in range and funded." end
    -- Re-price the exact opening under the same threshold. Don't reuse
    -- follow-ups, timing or validation scores from the displaced route.
    local alt=ns.PlanHorizon(s,s.plan.threshold,false,pick)
    if not alt or alt.first~=pick or alt.limited or alt.finish or alt.damage~=s.plan.byFirst[pick] then
        return nil,"The second route could not be confirmed."
    end
    s.plan,s.planSuperseded,s.routes,s.encounterPlan=alt,true,nil,nil
    s.encoreKey=pick
    s.encoreCue=fmt("Encore · %s · %d/%d",names[pick],pair.goalA,pair.goalB)
    local a,b=pair.medianA,pair.medianB
    local effect=pair.metric=="dps" and fmt("%.0f%% higher personal DPS",(max(a,b)/min(a,b)-1)*100)
        or pair.metric=="loss" and fmt("%.1f points less health lost",math.abs(a-b))
        or fmt("%.0f%% shorter cycle time",pair.lead*100)
    s.encoreReason=fmt("Encore · %s · %s. %d Backstab and %d Strike pulls this week. Projections differ by %.1f%%.",
        names[pick],effect,pair.goalA,pair.goalB,gap*100)
    return pick,s.encoreReason
end
function ns.EncoreChoice(s,key,reason,detail,now)
    if not enabled() then return key,reason,detail end
    s.encoreKey,s.encoreCue,s.encoreReason=nil,nil,nil
    local pick,explanation=choose(s,key,reason,detail,now)
    if pick then
        if active~=s.trialPull then changes=changes+1 end
        active,last,why=s.trialPull,explanation,explanation
        return pick,"BUILD",nil
    end
    -- A safety veto takes effect immediately. Don't keep flipping the
    -- icon back if usability or the forecast jitters on the next event.
    if active then blockedUntil,active=now+1.25,nil end
    if reason=="BUILD" and s.cp==0 then why=explanation end
    return key,reason,detail
end
function ns.EncoreSummary()
    local t=ns.PlaybookSummary()
    local c=ns.RotationConfig()
    local goal=measures[ns.Goal({config=c})]
    local setup
    if not c.enabled or not c.adaptive or c.preset~="normal" or c.fight~="level" or c.strategy~="balanced" or c.held then
        setup="Requires Adaptive, Leveling, Balanced and no hold."
    elseif not c.dagger or not ns.book or ns.book.hasDagger~=true or not ns.book.known.backstab then
        setup="Requires Dagger mode, a main-hand dagger and Backstab."
    end
    return {enabled=t.encore,learning=t.enabled,goal=goal,changes=changes or 0,
        headline=t.encore and "Personal tie-breaks on" or "Personal tie-breaks off",
        detail=fmt("%d clean kills · %d this week · %s",t.kills,t.recent,goal),
        why=t.encore and (setup or why or "Only close, safe first builders with strong evidence can change.")
            or "Use /stempo encore on to record pulls and enable personal tie-breaks.",
        last=last or "No changed opening this session.",
        experiment=setup or t.builderExperiment or t.experiment,
        deficit=t.builderDeficit or "Need 12 recent matched pulls per builder.",
        skips=t.skips,storage=t.storage}
end
function ns.EncoreCommand(arg)
    if InCombatLockdown() then return print("Wait until combat ends.") end
    arg=(arg or ""):lower():match("^%s*(.-)%s*$")
    if arg=="reset" then return ns.PlaybookCommand("reset") end
    if arg=="on" or arg=="off" then
        if arg=="on" and not (ns.db.playbook and ns.db.playbook.enabled) then ns.PlaybookCommand("on") end
        if ns.db.playbook then ns.db.playbook.encore=arg=="on" end
        ns.ResetEncore()
    elseif arg=="list" then ns.PlaybookCommand("list")
    elseif arg~="" and arg~="status" then
        print("/stempo encore on, off, status, list or reset")
        print("On also enables the playbook. Off keeps recording. Reset clears both.")
        return
    end
    local t=ns.EncoreSummary()
    print(t.headline.." · "..t.detail)
    print(t.storage.." · "..t.skips)
    print(t.deficit)
    print(t.experiment)
    print(t.why)
    if t.last~=t.why then print(t.last) end
    return t
end

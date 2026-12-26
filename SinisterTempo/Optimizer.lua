local _,ns=...
local L=ns.L
local max,min=math.max,math.min
local function positive(n) return type(n)=="number" and n>0 and n<math.huge end
local function atLeast(p,other,ratio)
    if not p then return false end
    if not other then return true end
    if p.finish or other.finish then
        if not (p.finish and other.finish) then return p.finish end
        if p.seconds~=other.seconds then return p.seconds<other.seconds end
        return p.energy>=other.energy
    end
    return p.damage>=other.damage*ratio
end

-- A local result is valid for this snapshot only. The saved threshold
-- remains the fallback and is never rewritten by the optimizer.
function ns.SelectFinisher(s,prior,plans)
    local preferred=s.config.threshold
    local best,preferredLine,priorLine
    local limited=false
    for cp=2,5 do
        local p
        if plans then p=plans[cp] else p=ns.PlanHorizon(s,cp) end
        if p then
            if p.limited then limited=true end
            if not best or atLeast(p,best,1.000001) then best=p end
            if cp==preferred then preferredLine=p end
            if cp==prior then priorLine=p end
        end
    end
    if limited or not best then return end
    s.fixedPlan=preferredLine
    if atLeast(preferredLine,best,.975) then best=preferredLine end
    if atLeast(priorLine,best,.975) then best=priorLine end
    if s.config.autoFinish and s.config.goal=="xp" and s.chain and ns.BestCycle and not priorLine then
        local a=ns.CurrentPull()
        if a and a.key and not a.mixed then
            if not a.cycleChecked then
                a.cycleCP=ns.BestCycle(a.key,s)
                a.cycleChecked=true
            end
            if a.cycleCP and a.cycleCP~=best.threshold then
                local alt=plans and plans[a.cycleCP] or ns.PlanHorizon(s,a.cycleCP)
                if alt and not alt.limited and atLeast(alt,best,.975) then best=alt end
            end
        end
    end
    -- Do not postpone an affordable finisher on a dying target just to
    -- spend spare points on a speculative hit.
    if s.context=="dying" and s.cp>=preferred and best.threshold>s.cp and s.usable.evis then
        best=preferredLine
    end
    if best then
        s.selectedPlan=best
        s.dynamicFinish=best.threshold
    end
end

function ns.PrepareOptimizer(s,previous,lastKey,now)
    local m=s.model
    if not m or s.confirmEnergy then ns.TrackEnergy(nil,now) return end
    if not positive(s.regen) or not positive(s.maximum)
        or not s.energy or s.energy<0 or s.energy>s.maximum or not s.cp then return end
    if ns.AdaptApex then ns.AdaptApex(s,m) end
    ns.TrackEnergy(s,now)
    if ns.PulsePrepare then ns.PulsePrepare(s,m,s.cp>=ns.FinishAt(s) and "evis" or s.snapshotBuilder) end
    m.forecastRate=s.routeRegen or s.regen
    if not positive(m.forecastRate) then return end
    if s.chain and s.lifetime and s.lifetime<4 and positive(m.strikeCost) then
        local gap=ns.Goal(s)=="xp" and ((ns.ChainGap and ns.ChainGap(s)) or ns.PullGap())
        s.recovery=(ns.ReturnGap and ns.ReturnGap(gap)) or gap or 1
        local hold=ns.Goal(s)=="dps" and 0 or min(s.maximum,max(0,m.strikeCost-m.forecastRate*s.recovery))
        m.reserve=max(min(s.maximum,hold+(hold>0 and m.personalPool or 0)),s.poolCost or 0,s.escapeCost or 0)
    end
    local same=previous and not previous.crescendoKey and not previous.encoreKey and previous.model and previous.known==s.known and previous.cp==s.cp
        and previous.config==s.config and previous.short==s.short and previous.environment==s.environment
        and previous.pace==s.pace and previous.hasDagger==s.hasDagger and previous.plan
        and previous.planAt and now-previous.planAt<=.5 and previous.energy and math.abs(previous.energy-s.energy)<=math.min(4,m.forecastRate*.3)
        and previous.model.strikeCost==m.strikeCost and previous.model.backstabCost==m.backstabCost
        and previous.model.evisCost==m.evisCost and previous.model.reserve==m.reserve
    if same and (lastKey=="strike" or lastKey=="backstab" or lastKey=="shank") then
        m.preferredKey=lastKey
    end
    if s.config.autoFinish and s.short and s.config.fight=="level" and s.config.preset=="normal"
        and s.config.adaptive and s.config.strategy=="balanced" and not s.config.held then
        s.priorFinish=same and previous.dynamicFinish or nil
        ns.SelectFinisher(s,s.priorFinish)
    end
end

-- The next cooldown is still verified separately by the real snapshot.
-- Anticipated haste and Energy are never credited to the current action.
local cold
function ns.ResetPair() cold=nil end
function ns.NoteCooldown(id,s,now)
    if not s or not s.known or not id then return end
    local k=s.known
    if id==k.cold and s.cp==5 and s.valid and s.config.adaptive then
        cold={book=k,expires=now+1.5}
    elseif id==k.evis or id==k.strike or id==k.backstab or id==k.ambush or id==k.slice then
        cold=nil
    end
end

local function change(s,key,reason,detail)
    s.plan=nil
    s.planSuperseded=true
    return key,reason,detail
end

function ns.Coordinate(s,key,reason,detail,now)
    if not key or not s.valid or s.controlled or s.stealth or s.interruptible or s.switchLeft
        or s.defense or s.confirmEnergy or not s.config.adaptive or s.config.held
        or s.config.preset~="normal" or s.config.fight=="short" or s.config.strategy~="balanced" then
        return key,reason,detail
    end
    local m=s.model
    if not m or not positive(s.regen) or not s.cp or not s.energy or not positive(s.maximum) then
        return key,reason,detail
    end
    if cold and (now>=cold.expires or s.known~=cold.book) then cold=nil end
    if cold and s.cp==5 and s.known.evis and s.usable.evis and positive(m.evisCost) and s.energy>=m.evisCost
        and (s.short or not s.known.slice or (s.sliceLeft and s.sliceLeft>ns.RefreshWindow(s)))
        and (key=="cold" or key=="blade" or key=="rush" or reason=="BUILD" or key=="evis") then
        return change(s,"evis","SPEND","COLD_SPEND")
    end
    if s.poolCost and s.poolAt and s.poolAt+.15>now and s.cp<ns.FinishAt(s)
        and reason=="BUILD" and (key=="strike" or key=="backstab") then
        local price=m[key.."Cost"]
        local delay=max(0,s.poolAt-now)
        local gain=delay*s.regen
        if m.tickDelay and m.tickPeriod and m.tickGain and m.tickPeriod>0 then
            gain=delay<m.tickDelay and 0 or (1+math.floor((delay-m.tickDelay)/m.tickPeriod))*m.tickGain
        end
        if positive(price) and price<=s.energy and s.energy-price+gain<s.poolCost
            and s.energy+gain<s.maximum then
            s.pooling=true
            return change(s,key,"SAVE","KICK_RESERVE")
        end
    end
    if key=="cold" and s.cp==5 and s.usable.evis and positive(m.evisCost) and s.energy>=m.evisCost then
        s.follow="evis"
    end
    if (key=="blade" or key=="rush") and s.config.burst and s.config.rush and ns.BladeAllowed(s.config)
        and not s.protectSlice and not s.holdBurst and not s.short and s.sliceLeft and s.sliceLeft>=6
        and s.cp<ns.FinishAt(s) and positive(m.bladeCost) and m.bladeCost<=s.energy
        and s.cost and s.cost.slice and m.swing and ns.CanPairRush(s) then
        -- A confirmed cleave window is fleeting. In single target, start
        -- regeneration first only when another input won't risk capping.
        local rushFirst=not s.cleaveWindow and s.energy+2*s.regen*(1+m.margin)<s.maximum
        s.follow=rushFirst and "blade" or "rush"
        if rushFirst and key=="blade" then return change(s,"rush","BURST","SYNC_RUSH") end
        if not rushFirst and key=="rush" and s.cleaveWindow then return change(s,"blade","HASTE","SYNC_BLADE") end
    end
    if key=="blade" and s.cleaveWindow and reason=="HASTE" then detail="SYNC_BLADE" end
    return key,reason,detail
end

L.poolKick="Reserve Energy for Kick"
L.poolBrief="Watch for the cast"
L.cleavePair="Blade Flurry · 2 targets"
ns.OptimizerText={
    SYNC_RUSH="Start Adrenaline Rush while Energy is low and Slice and Dice has time left. Recheck Blade Flurry next.",
    SYNC_BLADE="A second hostile NPC is attacking you within melee range. Check nearby crowd control before using Blade Flurry.",
    COLD_SPEND="Cold Blood was just used. Eviscerate is affordable and the buff refresh is safe.",
    KICK_RESERVE="A dangerous cast repeated at this point on both previous pulls. Hold briefly for a real Kick cue.",
    EARLY_ESCAPE="Recent hits leave very little time. Use Sprint to disengage if your escape route is clear.",
    EARLY_GOUGE="The target may outlast you. A frontal Gouge can buy time to disengage. Damage breaks it.",
}
L.optimizeInfo="Planning window %.1fs   Finish at %d CP   %s"
L.optimizeStats="Main hand %.2fs   Raw swing rate ~%.1f damage/s%s"
L.optimizeDamage="Energy efficiency   %s"
L.optimizeChoice="Automatic comparison"
L.optimizeFixed="Current rules"
L.optimizeCost="Reserve %.0f Energy by the end of the sequence."
L.optimizeCrit="   Melee crit %.1f%%"
L.optimizeHint="Recheck %s after the current action."
L.optimizeCap="Search budget reached. A shorter complete comparison is shown."
L.optimizeClose="Conservative finishing estimate   %.0f%% of low rolls"
L.optimizeSwing="Estimated swing contribution of Blade Flurry over this window   ~%.0f raw damage before any extra target"
function ns.PrintOptimizer(s)
    local m=s and s.model
    if not m then return end
    local window=min(m.window,s.lifetime or m.window)
    print(L.optimizeInfo:format(window,ns.FinishAt(s),s.dynamicFinish and L.optimizeChoice or L.optimizeFixed))
    if s.plan and s.plan.limited then print(L.optimizeCap) end
    if m.hp then print(L.optimizeClose:format(m.calibration*100)) end
    if m.speed and m.swing then
        print(L.optimizeStats:format(m.speed,m.swing,m.crit and L.optimizeCrit:format(m.crit*100) or ""))
        if s.ready.blade and s.usable.blade and not s.holdBurst then
            print(L.optimizeSwing:format(m.swing*.20*min(window,15)*(1+(m.crit or 0))))
        end
    end
    local values={}
    for _,k in ipairs({"strike","backstab"}) do
        local price=m[k.."Cost"]
        if positive(m[k]) and positive(price) then
            values[#values+1]=("%s %.2f"):format(ns.book.labels[k] or k,m[k]/price)
        end
    end
    if #values>0 then print(L.optimizeDamage:format(table.concat(values,"   "))) end
    if positive(m.reserve) then print(L.optimizeCost:format(m.reserve)) end
    if s.follow then print(L.optimizeHint:format(ns.book.labels[s.follow] or s.follow)) end
end

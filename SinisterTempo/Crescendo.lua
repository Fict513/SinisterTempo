-- Optional personal advice. Compare observed decisions, never inferred
-- casts. An unobserved alternative has zero samples, even if it would
-- have won a forecast. Shadow mode leaves the normal icon unchanged.
local _,ns=...
local fmt,abs,min,max,floor,ceil=string.format,math.abs,math.min,math.max,math.floor,math.ceil
local objectives={velocity="Velocity",assassin="Assassin",survivor="Survivor",adaptive="Adaptive"}
local weapons={[7]="Sword",[4]="Mace",[13]="Fist weapon",[15]="Dagger"}
local arm={strike=1,backstab=2,evis=3,slice=4,save=5}
local keys={"strike","backstab","evis","slice","save"}
local labels={"Strike","Backstab","Eviscerate","Slice and Dice","Save Energy"}
local metrics={"cycle time","personal DPS","health loss","health loss","cycle time","kill time"}
local needed,checks=12,3
local stats,previous,blocked
local function reset()
    stats={comparisons=0,changes=0,stale=0,scanned=0,checks=0,confidence="Learning"}
    previous,blocked=nil,nil
end
reset()
local function mode()
    local b=ns.db and ns.db.playbook
    if b and b.enabled==true and (b.crescendo=="shadow" or b.crescendo=="live") then return b.crescendo end
    return "off"
end
local function objective()
    return objectives[ns.db.crescendoObjective] or "Adaptive"
end
function ns.InitCrescendo(saved,old)
    reset()
    if saved and saved.enabled and old and (old.crescendo=="shadow" or old.crescendo=="live") then
        saved.crescendo=old.crescendo
    end
    if not objectives[ns.db.crescendoObjective] then ns.db.crescendoObjective=nil end
end
local function number(v,lo,hi)
    return type(v)=="number" and v>=lo and v<=hi
end
local function integer(v,lo,hi)
    return number(v,lo,hi) and v%1==0
end
-- One independent sample per CP band, before and after the first
-- spender, plus one closing decision. The numeric key packs bands and
-- categories only. No timestamp, names, health totals or spell log.
local function band(s,r,mask,hp)
    local row=r.row
    local slice=s.short and 0 or min(9,1+floor(s.sliceLeft/2))
    local start=(arm[row.builder] or 0)*11+(row.cp>0 and (row.spender=="slice" and 5 or 0)+row.cp or 0)
    local key=(start*15+row.cooldown+(row.timing=="late" and 7 or 0))*10+slice
    key=key*11+floor(hp*10+.5)
    key=(key*2+(s.chain and 1 or 0))*11+floor(r.pull.hp*10+.5)
    key=(key*101+floor(s.energy/10+.5))*32+mask
    return key
end
local function offered(mask,id)
    return floor(mask/2^(id-1))%2==1
end
local function decode(v)
    return floor(v/10000),floor(v/1000)%10,floor(v/100)%10,floor(v/10)%10,v%10
end
local function restore(r,x,slot,cp)
    local v=x[slot]
    -- Even the largest band and its four outcome digits fit exactly in
    -- 14 decimal digits when serialized by a Lua 5.1 client.
    if not integer(v,1,33*15*10*11*2*11*101*32*10000-1) then return end
    local key,metric,base,actual,prediction=decode(v)
    local mask=key%32
    if not metrics[metric] or not keys[base] or not keys[actual] or not offered(mask,base)
        or not offered(mask,actual) or prediction>0 and (not keys[prediction] or not offered(mask,prediction)
        or prediction==base) or offered(mask,2) and r.family~=15
        or (slot=="swingChoice")~=offered(mask,5) or floor(key/32)%101>floor(r.max/10+.5)
        or cp==5 and (offered(mask,1) or offered(mask,2))
        or cp==0 and (offered(mask,3) or offered(mask,4)) then return end
    r[slot]=v
end
function ns.RestoreCrescendoRow(r,x)
    for cp=0,5 do
        restore(r,x,"choice"..cp,cp)
        if r.cp>0 then restore(r,x,"again"..cp,cp) end
    end
    if integer(x.swingCP,0,4) then
        restore(r,x,"swingChoice",x.swingCP)
        if r.swingChoice then r.swingCP=x.swingCP end
    end
end
local function record(r,o,id)
    if not o or not id or not offered(o.mask,id) or r.row[o.slot] then return end
    r.row[o.slot]=o.band*10000+o.metric*1000+o.base*100+id*10+(o.shadow or 0)
    if o.slot=="swingChoice" then r.row.swingCP=o.cp end
    if o.result and (not r.best or o.result.n>=r.best.n) then r.best=o.result end
end
function ns.CrescendoEnd(r)
    -- Keep the strongest actually observed comparison in the post-fight
    -- summary. An unused last frame must not replace the tested decision.
    local x=r.best
    if x then
        stats.confidence,stats.evidence,stats.experiment,stats.checks=x.confidence,x.evidence,x.experiment,x.seen
        stats.why=x.message
    end
end
function ns.CrescendoCast(r,s,move,now)
    local o=s.crescendoObservation
    r.swing=nil
    if o and number(now-o.at,0,.85) then record(r,o,arm[move]) end
end
function ns.CrescendoKill(r,now)
    local o=r.swing
    if o and number(now-o.at,max(.08,o.delay-.12),o.delay+.22) then record(r,o,arm.save) end
end
local function measure(s,hp)
    local obj=objective()
    if obj=="Velocity" then return 1 end
    if obj=="Assassin" then return 2 end
    if obj=="Survivor" then return 3 end
    if hp<=.65 or s.config.goal=="safe" then return 4 end
    if s.chain then return 5 end
    return 6
end
local function value(row,metric)
    if metric==1 or metric==5 then return row.gap and row.seconds+row.gap end
    if metric==2 then return row.dps end
    if metric==3 or metric==4 then return row.loss end
    return row.seconds
end
local function median(t)
    table.sort(t)
    local n=#t
    return (t[floor((n+1)/2)]+t[ceil((n+1)/2)])/2
end
local function recent(t)
    local n=#t
    return median({t[n-3],t[n-2],t[n-1],t[n]})
end
local function compare(r,o,id)
    local a,b,lossA,lossB,gapA,gapB={},{},{},{},{},{}
    local previous,switches,seen=nil,0,0
    local metric=o.metric
    for _,row in ipairs(r.peers) do
        local v=row[o.slot]
        if v and (o.slot~="swingChoice" or row.swingCP==o.cp) then
            local key,measureId,base,actual,shadow=decode(v)
            local n=value(row,metric)
            if key==o.band and n and (actual==o.base or actual==id) then
                local side=actual==o.base
                local t,loss,gap=side and a or b,side and lossA or lossB,side and gapA or gapB
                t[#t+1],loss[#loss+1]=n,row.loss
                if row.gap then gap[#gap+1]=row.gap end
                if previous and previous~=actual then switches=switches+1 end
                previous=actual
                if measureId==metric and base==o.base and shadow==id then seen=seen+1 end
            end
        end
    end
    local x={id=id,n=min(#a,#b),seen=seen,confidence="Learning",lead=0}
    x.evidence=fmt("%s %d / %s %d · %s · %d CP",labels[o.base],#a,labels[id],#b,metrics[metric],o.cp)
    x.experiment=fmt("Need %d more %s and %d more %s on matched pulls.",max(0,needed-#a),labels[o.base],max(0,needed-#b),labels[id])
    if x.n<needed then
        if metric==2 then x.why="Need matched readings from your personal damage meter."
        elseif metric==1 or metric==5 then x.why="Cycle time requires a similar next pull within 30 seconds."
        else x.why="Need 12 recent pulls per action under the same conditions." end
        return x
    end
    x.confidence="Unclear"
    x.experiment="Alternate comparable choices on the same enemy when safe."
    if switches<2 then x.why="Need two switches to limit order bias." return x end
    local lastA,lastB=recent(a),recent(b)
    local left,right=median(a),median(b)
    local sign=metric==2 and 1 or -1
    local gain=(right-left)*sign
    x.lead=gain/max(1,abs(left),abs(right))
    local health=metric==3 or metric==4
    local unit=health and " pct points" or metric==2 and " DPS" or "s"
    x.evidence=x.evidence..fmt(" · %.1f vs %.1f%s",left,right,unit)
    local low,high=a,b
    if left>right then low,high=b,a end
    if (lastB-lastA)*sign*gain<=0 and gain~=0 then
        x.stale,x.why=true,"Recent results no longer agree with the earlier lead."
    elseif low[ceil(#low*.75)]>=high[ceil(#high*.25)] or abs(x.lead)<.08
        or abs(gain)<(health and 5 or metric==2 and 0 or .35) then
        x.why="Small lead or overlapping middle ranges."
    elseif gain<0 then x.why="Matched results support the normal choice."
    elseif median(lossB)>median(lossA)+4 or lossB[ceil(#lossB*.75)]>lossA[ceil(#lossA*.75)]+5 then
        x.why="The alternative costs too much health."
    elseif health and min(#gapA,#gapB)>=6 and median(gapB)>median(gapA)+1 then
        x.why="The alternative needs longer recovery between pulls."
    else
        x.strong,x.confidence=true,"Strong"
        x.experiment=seen<checks and "Complete three shadow checks before changing an icon."
            or "Keep checking these results on comparable pulls."
    end
    return x
end
-- Each peer scan is bounded by the live window. A repeated update at
-- identical CP and bands uses the prior evidence but rechecks legality.
local function evidence(r,o)
    local index=o.slot.."."..o.band.."."..o.metric.."."..o.base
    local cache=r.comparisons or {}
    r.comparisons=cache
    if cache[index] then return cache[index] end
    if (r.checks or 0)>=24 then return end
    r.checks=(r.checks or 0)+1
    local best
    for i=1,#keys do
        if i~=o.base and offered(o.mask,i) then
            local x=compare(r,o,i)
            if not best or x.strong and not best.strong or x.strong==best.strong and
                (x.n>best.n or x.n==best.n and x.lead>best.lead) then best=x end
        end
    end
    cache[index]=best
    stats.comparisons=stats.comparisons+1
    stats.scanned=max(stats.scanned,#r.peers)
    if best and best.stale then stats.stale=stats.stale+1 end
    return best
end

local detailOK={HORIZON_CHEAP=true,HORIZON_BUILD=true,HORIZON_FINISH=true,CHAIN_RESERVE=true,
    SAVE_ENERGY=true,ADAPT_CLOSE=true,ADAPT_QUICK=true,DYING=true,ECONOMICAL=true}
local function safe(s,key,reason,detail,now)
    local c,m,p=s.config,s.model,s.encounterPlan
    if not arm[key] or not (reason=="BUILD" and (key=="strike" or key=="backstab")
        or reason=="SPEND" and key=="evis" or reason=="SAVE" and (detail=="CHAIN_RESERVE" or detail=="SAVE_ENERGY"))
        or not c or not c.enabled or not c.adaptive or c.preset~="normal" or c.strategy~="balanced"
        or c.fight=="short" or c.held or s.environment~="field" or not m or (m.budget and m.budget>0)
        or not s.valid or s.stealth~=false or s.melee~=true or s.busy or s.confirmEnergy or s.actionDeadline
        or s.controlled or s.switchOnly or s.switchLeft or s.interruptible or s.askKick or s.castEnd
        or s.pooling or s.poolCost or s.threatCost or s.escapeCost or s.threatWarning or s.defense or s.pressure
        or s.danger and s.danger~=0 or s.mechanic or s.ccRisk or s.crowded or s.cleaveWindow or s.extraRisk
        or s.riskTime or s.tickUncertain or s.networkDelay and not number(s.networkDelay,0,.45)
        or s.saveForNext or s.packReserve or s.follow or s.protectSlice or s.holdBurst or s.momentumWake
        or s.encoreKey or s.planSuperseded or s.plan and s.plan.limited
        or p and (p.limited or p.chain and (p.chain.applied or p.chain.choice~="current") or p.pressure or p.threatCost)
        or s.planExpiry and s.planExpiry<=now or not s.ready or not s.usable or not s.low
        or not ns.book or not weapons[ns.book.weaponType] or s.known~=ns.book.known
        or s.hasDagger~=(ns.book.weaponType==15) or ns.book.hasDagger~=s.hasDagger
        or not integer(s.cp,0,5) or not number(s.maximum,1,1000) or not number(s.energy,1,s.maximum)
        or not number(s.regen,.01,1000) or not number(s.targetHP,1,1e10)
        or not s.short and not number(s.sliceLeft,3,120)
        or not number(m.reserve or 0,0,s.maximum) or detail and not detailOK[detail] then return end
    return true
end
-- A confirmed pending swing can justify a very brief hold only for
-- chain pulls. Never credit a predicted tick to current funding.
local function swing(s,r,key,metric)
    local m=s.model
    if not s.short or not s.chain or s.config.goal~="xp" or metric~=1 and metric~=5
        or s.cp>=ns.FinishAt(s) or not number(s.lifetime,.1,1.1) or m.hp~=s.targetHP
        or not m.minimum or not number(m.calibration,.30,.60)
        or not number(s.swingDelay,.08,min(.45,s.lifetime)) or s.swingError and s.swingError>.10
        or (s.networkDelay or 0)>=s.lifetime then return end
    local report=ns.PersonalClosingReport(r,s,key)
    local hit=report.moves[key]
    if not report.gaps or not hit or not report.swing or report.swing<m.hp or hit.overkill<0
        or hit.left>=report.reserve then return end
    local gain=s.regen*(s.swingDelay+.05)
    if m.tickDelay and m.tickDelay<=s.swingDelay+.05 and m.tickGain then gain=max(gain,m.tickGain) end
    if s.energy+gain>=s.maximum then return end
    return report
end
local function observe(s,r,key,reason,now,hp)
    local c,m=s.config,s.model
    local metric=measure(s,hp)
    local base=arm[key]
    if not ns.PersonalReady(s,key) then return end
    local slot=(r.row.cp>0 and "again" or "choice")..s.cp
    local mask=2^(base-1)
    local report=swing(s,r,key,metric)
    if report then
        slot,mask="swingChoice",mask+16
        if reason=="SAVE" then base=arm.save end
    elseif reason=="SAVE" or s.context=="dying" or s.pace=="closing" or m.hp then
        return
    else
        local function offer(k)
            if key~=k and ns.PersonalReady(s,k) then mask=mask+2^(arm[k]-1) end
        end
        if s.short and m.strictFinish then
            if s.cp<5 and (reason=="BUILD" or c.autoFinish) then
                offer("strike")
                if c.dagger and s.hasDagger and m.backstab then offer("backstab") end
            end
            if s.cp>0 and c.autoFinish and m.evis and number(m.evis[s.cp],1,1e8) then offer("evis") end
        elseif not s.short and key=="evis" and c.autoFinish and not c.levelDirect and s.sliceLeft<=5.5
            and s.sliceLeft>ns.RefreshWindow(s) and s.cp>0 and number(s.lifetime or s.typical,10,180) then
            offer("slice")
        end
        if mask==2^(base-1) then return end
    end
    if r.row[slot] then return end
    local o={slot=slot,band=band(s,r,mask,hp),metric=metric,base=base,cp=s.cp,mask=mask,at=now}
    if report then
        o.delay,o.report=s.swingDelay,report
        r.swing=o
    end
    s.crescendoObservation=o
    return o
end
-- Reprice only legal alternatives. A manual CP lock remains binding.
-- In auto mode consider a spend now (including 1 CP) or the best later
-- threshold through 5 CP, under the same funding and target deadline.
local function replacement(s,o,id)
    if id==arm.save then return o.report end
    local key=keys[id]
    if not ns.PersonalReady(s,key) then return end
    local m,p=s.model,s.plan
    if id==arm.slice then
        if not s.short and o.base==arm.evis and s.sliceLeft>ns.RefreshWindow(s)
            and s.cost.slice<=m.evisCost and s.energy-s.cost.slice>=(s.encounterPlan and s.encounterPlan.reserve or 0) then return true end
        return
    end
    if not s.short or not p or p.first~=keys[o.base] or p.finish or p.limited
        or p.threshold~=ns.FinishAt(s) or not number(p.damage,1,1e10)
        or s.energy-m[key.."Cost"]<max(m.reserve or 0,s.encounterPlan and s.encounterPlan.reserve or 0) then return end
    local best
    local function test(cp,forced)
        local alt=ns.PlanHorizon(s,cp,false,forced)
        if alt and not alt.limited and alt.first==key and alt.threshold==cp
            and number(alt.damage,1,1e10) and (not best or alt.damage>best.damage) then best=alt end
    end
    if id==arm.evis then
        if s.config.autoFinish and s.cp>0 then test(s.cp) end
    elseif o.base==arm.evis then
        if not s.config.autoFinish or not number(s.lifetime or s.typical,4,180) then return end
        for cp=s.cp+1,5 do test(cp) end
    else
        if s.cp<ns.FinishAt(s) then test(ns.FinishAt(s),key) end
    end
    if best and best.damage>=p.damage*.95 then return best end
end
local function apply(s,key,o,x,plan)
    local nextKey=keys[x.id]
    local action=x.id==arm.evis and "SPEND" or x.id==arm.slice and "REFRESH" or "BUILD"
    local extra=""
    local threshold
    if x.id==arm.save then
        nextKey,action=key,"SAVE"
        s.momentumWake=o.delay+.04
        extra=fmt(" Swing ~%.2fs, ~%d overkill, keep %d Energy.",o.delay,o.report.moves[key].overkill,ceil(o.report.reserve))
    elseif x.id~=arm.slice then
        threshold=plan.threshold
        if s.config.autoFinish then s.dynamicFinish=threshold end
        extra=fmt(" Finish at %d CP on this reading.",threshold)
    end
    -- A different first action invalidates every preview, metric and
    -- deadline derived from the displaced path. Do not reuse a forced
    -- opening as an unbiased plan in the after-action report.
    s.plan,s.selectedPlan,s.fixedPlan,s.planThreshold,s.planAt=nil,nil,nil,nil,nil
    s.priorFinish,s.routes,s.encounterPlan,s.follow,s.nextMove=nil,nil,nil,nil,nil
    s.previewPlan,s.shadowNext,s.planSuperseded=nil,nil,true
    s.crescendoKey,s.crescendoAction=nextKey,action
    s.crescendoCue=fmt("%s · %s · %d CP",objective(),labels[x.id],s.cp)
    s.crescendoReason=fmt("%s · %s. %d shadow checks.%s",objective(),x.evidence,x.seen,extra)
    stats.last=s.crescendoReason
    return nextKey,action,nil
end
local function choose(s,key,reason,detail,now,active)
    if not safe(s,key,reason,detail,now) then return nil,"Priority, incomplete data or an existing reserve takes precedence." end
    local r=ns.CrescendoPull(s,now)
    if not r then return nil,"Need a complete, unshared field pull with fresh evidence." end
    if s.cp==0 and r.row.builder=="none" and ns.db.playbook.encore then
        return nil,"Encore owns the opening builder."
    end
    if r.caution then
        return nil,fmt("Recent failed pull. Need %d more clean kills before personal advice.",
            (r.caution.deaths>0 and 6 or 3)-r.caution.clean)
    end
    local hp=ns.ApexHealth("player")
    if not number(hp,.45,1) then return nil,"Health is low or unavailable." end
    local o=observe(s,r,key,reason,now,hp)
    if not o then return nil,"No eligible alternative. Respect locks, current buffs and costs." end
    local x=evidence(r,o)
    if not x then return nil,"Comparison budget reached. Keep the normal choice." end
    o.result=x
    stats.setup,stats.family=r.setup,r.row.family
    stats.confidence,stats.evidence,stats.experiment,stats.checks=x.confidence,x.evidence,x.experiment,x.seen
    if not x.strong then return nil,x.why end
    local pick=x.id==arm.save and key or keys[x.id]
    if ns.MaestroTrust and not ns.MaestroTrust() or ns.VirtuosoTrust and not ns.VirtuosoTrust(pick) then
        return nil,"Personal forecasts are unreliable."
    end
    local plan=replacement(s,o,x.id)
    if not plan or reason=="SAVE" then return nil,"Keep the normal choice. The alternative failed the current route check." end
    local info=fmt("%s vs %s · %d/%d completed shadow checks",labels[x.id],labels[o.base],min(checks,x.seen),checks)
    if active=="shadow" or x.seen<checks then
        o.shadow=x.id
        return nil,"Shadow only · "..info
    end
    if blocked and blocked.pull==r.pull and blocked.cp==s.cp and now<blocked.untilTime then
        return nil,"Waiting for the decision to settle."
    end
    if not r.applied then r.applied={} end
    if not r.applied[o.slot] then stats.changes=stats.changes+1 r.applied[o.slot]=true end
    previous={pull=r.pull,cp=s.cp}
    return {o=o,x=x,plan=plan},info
end
function ns.CrescendoChoice(s,key,reason,detail,now)
    local active=mode()
    s.crescendoKey,s.crescendoCue,s.crescendoReason,s.crescendoAction,s.crescendoObservation=nil,nil,nil,nil,nil
    if active=="off" then return key,reason,detail end
    local priced,minimum=s.pricedKey,s.minimum
    local result,why=choose(s,key,reason,detail,now,active)
    s.pricedKey,s.minimum=priced,minimum
    stats.why=why
    local o=s.crescendoObservation
    if o and o.result then o.result.message=why end
    if result then return apply(s,key,result.o,result.x,result.plan) end
    if previous then
        if previous.pull==ns.CurrentPull() and previous.cp==s.cp then
            previous.untilTime=now+1.25
            blocked=previous
        end
        previous=nil
    end
    return key,reason,detail
end

function ns.CrescendoSummary()
    local t=ns.PlaybookSummary(stats.setup)
    local active=mode()
    local obj=objective()
    local weapon=weapons[ns.book and ns.book.weaponType] or "Unknown weapon"
    local headline=active=="off" and "Crescendo off" or active=="live" and "Live advice enabled" or "Shadow comparisons"
    local guidance=active=="off" and "Use /stempo crescendo shadow to compare choices without changing the icon."
        or stats.why or "Compare funded alternatives on fresh solo field pulls."
    local mismatch=not t.contextMatches or stats.family and stats.family~=(ns.book and ns.book.weaponType)
    local expired=(mismatch or t.recent==0 and t.stale>0) and active~="off"
    if expired then guidance=mismatch and "Setup changed. Compare fresh observations on this build."
        or "Recent evidence expired. Keep the normal rotation." end
    return {enabled=active=="live",learning=t.enabled,mode=active,objective=obj,weapon=weapon,
        headline=headline.." · "..obj,detail=fmt("%s · %d recent kills · %d failed pulls · %d deaths",weapon,t.recent,t.failures,t.deaths),
        why=guidance,last=stats.last or "No live changes this session.",
        evidence=expired and "Previous comparisons no longer apply." or stats.evidence or "Need 12 matched pulls per action within seven days.",
        confidence=active=="off" and "Off" or expired and "Stale" or stats.confidence,
        checks=expired and 0 or stats.checks,changes=stats.changes,comparisons=stats.comparisons,failures=t.failures,
        deaths=t.deaths,stale=t.stale,drift=stats.stale,scanned=stats.scanned,finishers=t.finishers,
        experiment=not expired and stats.experiment or "Vary one choice at the same CP when safe. Keep other conditions alike.",
        storage=t.storage,skips=t.skips}
end
function ns.CrescendoCommand(arg)
    if InCombatLockdown() then return print("Wait until combat ends.") end
    arg=(arg or ""):lower():match("^%s*(.-)%s*$")
    local obj=arg:match("^objective%s+(%a+)$") or arg
    if objectives[obj] then
        ns.db.crescendoObjective=obj
        reset()
    elseif arg=="on" or arg=="shadow" then
        if not (ns.db.playbook and ns.db.playbook.enabled) then ns.PlaybookCommand("on") end
        ns.db.playbook.crescendo=arg=="on" and "live" or "shadow"
        stats.why=nil
    elseif arg=="off" then
        if ns.db.playbook then ns.db.playbook.crescendo=nil end
        reset()
    elseif arg=="list" then ns.PlaybookCommand("list")
    elseif arg~="" and arg~="status" then
        print("/stempo crescendo shadow, on, off, status or list")
        print("/stempo crescendo objective velocity, assassin, survivor or adaptive")
        print("Shadow and on enable Playbook. Off keeps Playbook recording. Playbook reset clears all personal pulls.")
        return
    end
    local t=ns.CrescendoSummary()
    print(t.headline.." · "..t.detail)
    print(t.storage.." · "..t.skips)
    print(fmt("%d older than one week · %d reversed comparisons · %d live changes",t.stale,t.drift,t.changes))
    print(t.confidence.." · "..t.evidence)
    print(t.why)
    if arg=="list" and t.learning then
        print("First spenders on recent pulls with the same opening. Times are medians for Eviscerate.")
        for _,f in ipairs(t.finishers) do
            local duration=f.seconds and fmt(" · kill %.1fs",f.seconds) or ""
            local cycle=f.cycle and fmt(" · cycle %.1fs (%d)",f.cycle,f.cycles) or ""
            print(fmt("%d CP · Eviscerate %d · Slice %d%s%s",f.cp,f.evis,f.slice,duration,cycle))
        end
    end
    if t.mode~="off" then print(t.experiment) print(t.last) end
    return t
end

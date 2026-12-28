-- Foresight uses checked snapshot values only. Every branch starts with
-- the observed resources. Simulated Energy and points never enter the HUD.
local _,ns=...
local min,max,abs,floor,ceil=math.min,math.max,math.abs,math.floor,math.ceil
local L=ns.L
local function valid(x,lo,hi) return type(x)=="number" and x>=lo and x<=hi end
local function price(x,cap) return valid(x,1,cap) end
local function active(s)
    local cfg=s.config
    return (s.autoScene=="autoSingle" or s.autoScene=="autoBoss")
        and cfg and cfg.enabled and cfg.autoMode and cfg.adaptive and not cfg.held and not cfg.burstOnly
        and cfg.preset=="normal" and cfg.strategy=="balanced" and (cfg.fight=="level" or cfg.fight=="long")
        and s.valid and s.melee==true and s.fightCount==1 and not (ns.practice or ns.replayStep or cfg.unlocked
            or s.stealth or s.busy or s.switchOnly or s.switchLeft or s.interruptible or s.castActive
            or s.askKick or s.groupCast or s.kickReserved or s.pressureHold or s.phaseHold or s.focusRisk
            or s.controlled or s.targetControl or s.ccRisk or s.controlRisk or s.crowded or s.extraRisk
            or s.damageImmune or s.threatWarning or s.defense or s.pressure or s.escapeCost
            or s.mechanic or s.cleaveWindow or s.safeAdds or s.rearBlocked
            or s.danger and s.danger~=0 or s.controlChecked and s.controlRisk~=false)
end

-- Session only. Replaying a trace and rerendering one health reading must
-- never manufacture evidence. The pull owns a single frozen prediction.
local groups,order,stats
function ns.InitOutlook()
    groups,order={},{}
    stats={checked=0,changed=0,samples=0,tested=0,baseline=0,personal=0,groups=0}
end
function ns.OutlookStatus() return stats end

local function current(s,now)
    local a=ns.CurrentPull()
    if not a or a.mixed or not a.full or not a.key or not ns.book or not ns.book.pve
        or s.known~=ns.book.known or not valid(s.enemyID,1,2147483647)
        or not valid(now,a.time,a.time+180) or not valid(a.seen,now-2.5,now) then return end
    if a.outlookKey~=a.key then
        local id,level,zone=a.key:match("^([1-9]%d*)/([1-9]%d*)/(%a+)$")
        if not id or tonumber(level)>100 then return end
        a.outlookKey,a.outlookID,a.outlookZone=a.key,tonumber(id),zone
    end
    if a.outlookID==s.enemyID and a.outlookZone==s.environment then return a end
end
local function matching(r,now)
    -- A rebuilt spellbook or a settings change ends the comparison group.
    return r and r.known==ns.book.known and r.weapon==ns.book.weaponID
        and r.off==ns.book.offhandID and r.revision==ns.settingsRevision
        and valid(now,r.at,r.at+1800)
end

-- Estimate bias from the median of up to twelve raw forecast ratios.
-- Validate that correction on later kills before letting it affect advice.
local function calibrate(r)
    local ratios,miss,won,tests,gain={},0,0,0,0
    for i,v in ipairs(r) do
        ratios[i]=v.ratio
        if abs(v.ratio-1)>.35 then miss=miss+1 end
        if v.direction and v.direction==r.direction then
            tests=tests+1
            gain=gain+v.gain
            if v.gain>.01 then won=won+1 end
        end
    end
    local n=#ratios
    r.scale,r.trial,r.state=1,nil,"learning"
    if n<5 then return end
    table.sort(ratios)
    local center=(ratios[floor((n+1)/2)]+ratios[ceil((n+1)/2)])*.5
    if miss*2>=n or ratios[ceil(n*.75)]-ratios[ceil(n*.25)]>.24
        or abs(r[n].ratio-1)>.35 and abs(r[n-1].ratio-1)>.35 then
        r.state="uncertain"
    elseif abs(center-1)<.06 then
        r.state="steady"
    else
        local direction=center>1 and 1 or -1
        r.trial=1+max(-.15,min(.15,(center-1)*n/(n+4)))
        r.state="checking"
        if direction==r.direction and tests>=3 and won*4>=tests*3 and gain>0 then
            r.scale,r.state=r.trial,"calibrated"
        end
        r.direction=direction
    end
end
local function observed(s,reason,now)
    local a=ns.CurrentPull()
    if not a or a.outlookDirty or not a.full or a.mixed or not a.key then return end
    if not active(s) or s.confirmEnergy or s.pooling or s.castEnd
        or s.phaseBurst or s.recheck or s.veto or not s.energy or not s.cp
        or not current(s,now) then
        a.outlookDirty=true
        return
    end
    if a.outlookSample or not (reason=="BUILD" or reason=="WAIT" or reason=="SPEND" or reason=="REFRESH")
        or not valid(a.hp,.30,.65) or a.drops<3 or now-a.seen>.15
        or not valid(s.lifetime,1,30) or not valid(ns.book.weaponID,1,1e8) then return end
    local r=groups[a.key]
    local trial=matching(r,now) and r.trial or nil
    a.outlookSample={at=now,life=s.lifetime,known=s.known,weapon=ns.book.weaponID,off=ns.book.offhandID,
        revision=ns.settingsRevision,trial=trial,direction=trial and r.direction}
end
function ns.FinishOutlook(a,now)
    local t=a.outlookSample
    a.outlookSample=nil
    if not t or a.outlookDirty or a.mixed or not a.full or not a.key or not ns.book.pve
        or not ns.db.enabled or not ns.db.autoMode or not ns.db.adaptive or not matching(t,now)
        or not valid(now,a.time+1,a.time+180) or not valid(a.seen,now-2.5,now)
        or not valid(a.finalAttack,a.time,now) or now<=t.at then return end
    local actual=now-t.at
    local v={ratio=actual/t.life,direction=t.direction}
    if t.trial then
        local original,personal=abs(actual-t.life),abs(actual-t.life*t.trial)
        stats.tested=stats.tested+1
        stats.baseline,stats.personal=stats.baseline+original,stats.personal+personal
        v.gain=original-personal
    end
    local r=groups[a.key]
    if r then
        for i,k in ipairs(order) do if k==a.key then table.remove(order,i) break end end
    elseif #order==48 then groups[table.remove(order,1)]=nil end
    if not matching(r,now) then
        r={known=t.known,weapon=t.weapon,off=t.off,revision=t.revision}
        groups[a.key]=r
    end
    order[#order+1]=a.key
    if #r==12 then table.remove(r,1) end
    r[#r+1],r.at=v,now
    calibrate(r)
    stats.samples,stats.groups=stats.samples+1,#order
    stats.latest={samples=#r,scale=r.scale,state=r.state}
end

local function available(s,key,cost)
    if not price(cost,s.maximum) or not s.known[key] or s.ready[key]==false then return end
    if s.cost and s.cost[key] and s.cost[key]~=cost then return end
    if s.energy>=cost then return s.usable[key]==true and not s.low[key] end
    return s.usable[key]==false and s.low[key]==true
end
local function context(s,key,reason,now)
    local m=s.model
    if not m or m.budget or (reason~="BUILD" and reason~="WAIT")
        or (key~="backstab" and key~="strike") or not active(s)
        or s.context=="dying" and s.pace~="quick" or s.pace=="closing" or s.follow or s.afterKick
        or s.recheck or s.confirmEnergy or s.actionDeadline or s.tickUncertain or s.capRisk
        or s.pooling or s.poolAt or s.poolCost or s.protectSlice or s.huntRoute or s.momentumWake
        or s.nextPull or s.plan and (s.plan.finish or s.plan.limited)
        or not valid(s.maximum,1,1e4) or not valid(s.energy,0,s.maximum) or not valid(s.cp,0,4)
        or s.cp%1~=0 or not valid(s.lifetime,2.5,30) or not valid(m.margin,.01,1)
        or not valid(m.window,1,60) or not valid(s.regen,.01,1e4) or not s.known
        or not s.usable or not s.low or not s.ready or type(m.evis)~="table" then return end
    local p=ns.CurrentPull()
    if not p or p.drops<3 or p.spentCP==s.cp or not current(s,now) then return end
    local threshold=ns.FinishAt(s)
    if not valid(threshold,2,5) or threshold%1~=0 or s.cp>=threshold or threshold-s.cp>3
        or not valid(m.evis[threshold],1,1e7) or not available(s,"evis",m.evisCost)
        or not available(s,key,m[key.."Cost"]) or not valid(m[key],1,1e7)
        or (reason=="BUILD")~=(s.usable[key]==true) then return end
    local cheaper=key=="backstab" and s.config.dagger and s.hasDagger==true and ns.Builder(s)==key
        and available(s,"strike",m.strikeCost) and s.usable.strike and m.strikeCost<m.backstabCost
        and valid(m.strike,1,1e7)
    local early=s.short and s.config.fight=="level" and s.config.autoFinish and s.cp>=2
        and s.usable.evis and valid(m.evis[s.cp],1,m.evis[threshold]) and not s.chain
    if not cheaper and not early then return end
    local rate,gcd=m.forecastRate or s.regen,m.secondsPerAction or 1
    if not valid(rate,.01,1e4) or not valid(gcd,1,2) then return end
    if m.tickDelay or m.tickPeriod or m.tickGain then
        if not valid(m.tickPeriod,.2,4) or not valid(m.tickDelay,.001,m.tickPeriod+.001)
            or not price(m.tickGain,s.maximum) then return end
    end
    local c={s=s,m=m,rate=rate,gcd=gcd,threshold=threshold,cheap=cheaper,early=early,
        reserve=m.reserve or 0,limit=min(10,m.window),builder=key}
    if not valid(c.reserve,0,s.maximum) then return end
    if s.phaseDeadline or s.phaseBurst then
        local deadline=s.phaseDeadline or s.phaseBurst
        if not valid(deadline,now,now+180) then return end
        c.limit=min(c.limit,deadline-now)
        c.deadline=deadline
    end
    if not s.short and s.known.slice then
        local cost=s.cost and s.cost.slice
        if not valid(s.sliceLeft,3,90) or not available(s,"slice",cost) then return end
        c.slice,c.expires=cost,s.sliceLeft-m.margin
        c.limit=min(c.limit,c.expires-gcd)
    end
    if s.threatDelay or s.threatCost then
        if not s.config.kick or not s.config.kickPredict or s.kickBlocked or not s.ready.kick
            or not available(s,"kick",s.threatCost) or not s.usable.kick
            or not valid(s.threatDelay,.85,180) then return end
        c.due,c.kick=s.threatDelay,s.threatCost
        -- A cast is only a possibility. Compare the path up to its onset.
        -- Do not simulate Kick or assume a new cast after that deadline.
        c.limit=min(c.limit,c.due)
    end
    if c.limit<=m.margin or s.playerLife and not valid(s.playerLife,c.limit+1,1e6) then return end
    local r=groups[p.key]
    if p.outlookDirty or not matching(r,now) then r=nil end
    c.state,c.samples,c.scale=r and r.state or "learning",r and #r or 0,r and r.scale or 1
    return c
end

local function ticks(m,t)
    return t<m.tickDelay and 0 or 1+floor((t-m.tickDelay)/m.tickPeriod+1e-7)
end
local function income(c,t,u)
    local m=c.m
    if u<=t then return 0 end
    if m.tickDelay then return (ticks(m,u)-ticks(m,t))*m.tickGain end
    return (u-t)*c.rate
end
local function funded(c,energy,at,price)
    if energy>=price then return at end
    local m=c.m
    if not m.tickDelay then return at+(price-energy)/c.rate end
    return m.tickDelay+(ticks(m,at)+ceil((price-energy)/m.tickGain)-1)*m.tickPeriod
end

-- Follow each legal first move through its next spend. Rebuilding one
-- point and paying for Slice must still fit after that spend. A future
-- ability can never pay for the opening move. At most five actions per
-- branch, including a replay in which the opening misses without a refund.
local function run(c,first,builder,seconds,miss,trace)
    local s,m=c.s,c.m
    local cp,energy,at,total=s.cp,s.energy,0,0
    local limit=min(seconds,c.limit)
    local best,finish
    for i=1,5 do
        local k=i==1 and first or cp>=c.threshold and "evis" or builder
        local cost=m[k.."Cost"]
        local when=funded(c,energy,at,cost)
        if i==1 and when>0 and first~=c.builder then return end
        if when+m.margin+1e-6>=limit then break end
        local left=min(s.maximum,energy+income(c,at,when))-cost
        if left<-.001 then return end
        if c.due and left+income(c,when,c.due)<c.kick then break end
        local spend=k=="evis"
        if not (miss and i==1) then
            total=total+(spend and m.evis[cp] or m[k])
            cp=spend and 0 or cp+1
        end
        at=when+c.gcd
        energy=min(s.maximum,left+income(c,when,at))
        local safe=left+income(c,when,limit)>=c.reserve
        if c.slice then
            if cp==0 then
                local price=m[builder.."Cost"]
                local build=funded(c,energy,at,price)
                local spare=min(s.maximum,energy+income(c,at,build))-price
                safe=safe and build+c.gcd<c.expires and spare+income(c,build,c.expires)>=c.slice
                    and (not c.due or build>c.due or spare+income(c,build,c.due)>=c.kick)
            else
                safe=safe and at<c.expires and left+income(c,when,c.expires)>=c.slice
            end
        end
        if not safe then break end
        if trace then
            trace.steps[i],trace.times[i],trace.energy[i],trace.points[i]=k,when,max(0,left),cp
        end
        best=total
        if spend and cp==0 then finish=when break end
    end
    return best,finish
end

local function compare(c,key,reason)
    local life=c.s.lifetime*c.scale
    local p={first=key,reason=reason,paths=0,steps={},times={},energy={},points={},
        seconds=min(life,c.limit),samples=c.samples,state=c.state,scale=c.scale}
    local function path(first,builder)
        p.paths=p.paths+1
        local mid,finish=run(c,first,builder,life)
        if mid then
            local fast=run(c,first,builder,.8*life)
            local slow=run(c,first,builder,1.2*life)
            local miss=run(c,first,builder,life,true)
            if fast and slow and miss then
                return {first=first,builder=builder,mid=mid,fast=fast,slow=slow,miss=miss,finish=finish}
            end
        end
    end
    local base=path(key,key)
    local alternate=c.cheap and path(key,"strike")
    -- Compare against the better continuation of the current opening.
    if alternate and (not base or alternate.mid>base.mid) then base,alternate=alternate,base end
    local choice=base
    local function improves(x,y)
        return not y or x.mid>1.08*y.mid and x.fast>1.05*y.fast
            and x.slow>1.05*y.slow and x.miss>=y.miss
    end
    local function consider(x)
        if not x or not x.finish and not c.kick or c.state=="uncertain" then return end
        if not base then
            -- A failed baseline can authorize only immediate protection
            -- of a measured Kick price, never a speculative damage gain.
            if not c.kick or c.due>2.5 or x.first~="strike" or not c.cheap
                or c.s.energy-c.m.backstabCost+income(c,0,c.due)>=c.kick
                or c.s.energy-c.m.strikeCost<c.kick or c.due>.8*life then return end
            p.reserve=true
        elseif not improves(x,base) or not improves(x,alternate) then return end
        if not choice or x.mid>choice.mid then choice=x end
    end
    if c.cheap then consider(path("strike","strike")) consider(path("strike",key)) end
    if c.early and not c.kick then consider(path("evis",key)) end
    if not choice then return end
    if choice~=base then
        if not ns.MaestroTrust() or not ns.VirtuosoTrust(choice.first) then choice=base end
        if not choice then return end
    end
    p.first,p.changed=choice.first,choice~=base
    p.damage,p.finish=run(c,p.first,choice.builder,life,false,p)
    if p.changed then p.reason=p.first=="evis" and "SPEND" or "BUILD" end
    return p
end

function ns.OutlookChoice(s,key,reason,detail,now)
    s.outlook=nil
    if detail and detail~="ADAPT_QUICK" then return key,reason,detail end
    local c=context(s,key,reason,now)
    if not c then return key,reason,detail end
    local p=compare(c,key,reason)
    s.outlook=p
    if not p or not p.changed then return key,reason,detail end
    s.plan,s.selectedPlan,s.encounterPlan,s.routes,s.planSuperseded=nil,nil,nil,nil,true
    if c.deadline and p.finish then
        -- Recheck before the last projected input no longer fits the phase.
        s.planExpiry=min(s.planExpiry or math.huge,c.deadline-p.finish-c.m.margin)
    end
    return p.first,p.reason,p.reserve and "OUTLOOK_KICK" or p.first=="evis" and "OUTLOOK_SPEND" or "OUTLOOK_BUILD"
end
function ns.OutlookObserve(s,key,reason,now)
    local p=s.outlook
    if p and (p.first~=key or p.reason~=reason or s.veto or s.actionDeadline or s.encoreKey or s.crescendoKey) then
        s.outlook,p=nil,nil
    end
    if p then
        if p.changed and key=="evis" then s.dynamicFinish=s.cp end
        stats.last,stats.checked=p,stats.checked+1
        if p.changed then stats.changed=stats.changed+1 end
    end
    observed(s,reason,now)
end

ns.OptimizerText.OUTLOOK_KICK="Sinister Strike leaves the Energy for a possible Kick. Check the actual cast bar."
ns.OptimizerText.OUTLOOK_SPEND="With automatic finishers enabled, spending now is likely to do more damage before the window closes."
ns.OptimizerText.OUTLOOK_BUILD="Sinister Strike can fit a stronger sequence before the window closes."
L.outlookLine="Foresight   %d comparisons   %d changes   %d clean timing samples this session"
L.outlookTest="Mean timing error   %.2fs before adjustment   %.2fs with adjustment   %d checks on later kills"
L.outlookSample=" Timing adjusted by %+.0f%% from %d similar kills."
L.outlookUncertain=" Recent fight lengths varied too much to change the recommendation."
L.outlookRoute="Last comparison   %s   %d paths over ~%.1fs   %s"
L.outlookProfile="Last timing sample   %d comparable kills   %s   %+.0f%% adjustment"
function ns.OutlookWhy(s,key,reason)
    local p=s.outlook
    if not p or p.first~=key or p.reason~=reason then return "" end
    if p.state=="uncertain" then return L.outlookUncertain end
    if p.state=="calibrated" then return L.outlookSample:format(100*(p.scale-1),p.samples) end
    return ""
end
function ns.OutlookReport()
    print(L.outlookLine:format(stats.checked,stats.changed,stats.samples))
    local latest=stats.latest
    if latest then print(L.outlookProfile:format(latest.samples,latest.state,100*(latest.scale-1))) end
    if stats.tested>0 then
        print(L.outlookTest:format(stats.baseline/stats.tested,stats.personal/stats.tested,stats.tested))
    end
    local p=stats.last
    if not p then return end
    local steps={}
    for i,k in ipairs(p.steps) do
        steps[i]=("%.1fs %s (%.0f Energy, %d CP)"):format(p.times[i],ns.book.labels[k] or k,p.energy[i],p.points[i])
    end
    print(L.outlookRoute:format(p.state,p.paths,p.seconds,table.concat(steps," > ")))
end

-- Apex is an isolated, hypothetical combat model. Its only input is a
-- caller-owned table of plain numbers, booleans and spell keys. It never
-- reads the client, writes a profile or grants permission to cast.
local _,ns=...
local min,max,abs=math.min,math.max,math.abs
local eps=1e-8
-- Published base totals, by verified Forever rank. See ENCOUNTERS-16.
-- Deliberately omit unknown AP scaling and reactive proc frequency.
local bleeds={
    [1943]={30,44,61,81,104},
    [8639]={40,61,86,115,148},
    [8640]={63,93,128,169,216},
    [11273]={90,130,177,231,292},
    [11274]={124,179,244,319,404},
    [11275]={186,261,346,443,551},
}
local strategies={"balanced","aggressive","survival"}
local modes={balanced=true,aggressive=true,survival=true}
local poisons={none=true,instant=true,deadly=true}
local abilities={"strike","backstab","evis","slice","blade","rush","cold","evasion","rupture","riposte"}
local cdLength={blade=120,rush=300,cold=180,evasion=300}
local discounts={[0]=0,3,5}
-- At most 300 seconds, two .1s weapons at up to 1.56x haste and a
-- .1s Energy clock. Allow an advance + resolution per swing as well as
-- periodic damage, action locks, pull transitions and cooldown expiry.
local eventLimit=26000

local function valid(n,lo,hi,whole)
    return type(n)=="number" and n>=lo and n<=hi and (not whole or n%1==0)
end
local function fallback(a,b)
    if a==nil then return b end
    return a
end

-- The three required fields are enemy hp, unbuffed mean main-hand hit
-- (main) and seconds per swing (speed). off is the actual off-hand hit
-- after its penalty. Supplied special damage is non-critical. Fractions
-- are in [0,1], bonus is conditional on a landed builder. Explicit costs
-- already include talents. These defaults are scenario assumptions.
local function prepare(i,base)
    if type(i)~="table" then return nil,"Expected a scenario." end
    for _,k in ipairs({"known","talents","cooldowns","cooldownDurations","evis"}) do
        if i[k]~=nil and type(i[k])~="table" then return nil,"Invalid "..k end
    end
    local c={known={},talents={},evis={},cooldowns={},cooldownDurations={}}
    -- Gear comparisons reuse exactly the same encounter and starting state.
    local context=base or i
    c.riskKnown=(base and base.riskKnown or not base and i.incoming~=nil and (i.playerHP~=nil or i.incoming==0)) or false
    local problem
    local function field(name,value,lo,hi,whole)
        if valid(value,lo,hi,whole) then return value end
        problem=problem or ("Invalid "..(name=="pack" and "enemy count" or name))
        return lo
    end
    local function scenario(k,default,lo,hi,whole)
        c[k]=field(k,fallback(context[k],default),lo,hi,whole)
    end
    local function stat(k,default,lo,hi)
        if base then default=base[k] end
        c[k]=field(k,fallback(i[k],default),lo,hi)
    end
    scenario("hp",nil,.01,1e9)
    scenario("playerHP",c.hp,.01,1e9)
    scenario("incoming",0,0,1e8)
    scenario("seconds",90,.01,300)
    scenario("gap",2,0,60)
    scenario("pack",1,1,4,true)
    scenario("pulls",1,1,5,true)
    scenario("burstFrom",1,1,c.pulls,true)
    scenario("maximum",100,1,1000)
    scenario("energy",c.maximum,0,c.maximum)
    scenario("cp",0,0,5,true)
    scenario("threshold",3,1,5,true)
    scenario("regen",10,0,500)
    if context.tickDelay~=nil or context.tickPeriod~=nil or context.tickGain~=nil then
        scenario("tickPeriod",nil,.1,60)
        scenario("tickDelay",nil,0,c.tickPeriod)
        scenario("tickGain",nil,.01,1000)
    end
    c.strategy=fallback(context.strategy,"balanced")
    if not modes[c.strategy] then return nil,"Invalid strategy" end
    stat("main",nil,.01,1e7)
    stat("speed",nil,.1,20)
    stat("off",0,0,1e7)
    if c.off>0 then stat("offSpeed",nil,.1,20) end
    stat("crit",.10,0,1)
    stat("avoid",.08,0,1)
    stat("bonus",0,0,1)
    stat("dodge",0,0,1)
    stat("parry",0,0,1)
    c.split=i.dodge~=nil or i.parry~=nil or (base and base.split)
    if c.dodge+c.parry>c.avoid+eps then return nil,"Invalid avoidance components" end
    scenario("reaction",0,0,2)
    if context.swingDelay then scenario("swingDelay",nil,0,20) end
    if context.offDelay and c.offSpeed then scenario("offDelay",nil,0,20) end
    stat("poisonHit",.25*c.main,0,1e7)
    c.poison=fallback(i.poison,base and base.poison or "none")
    c.offPoison=fallback(i.offPoison,base and i.poison==nil and base.offPoison or c.poison)
    if not poisons[c.poison] or not poisons[c.offPoison] then return nil,"Invalid poison" end
    c.dagger=fallback(i.dagger,base and base.dagger or false)
    if type(c.dagger)~="boolean" then return nil,"Invalid dagger flag" end
    for k,limit in pairs({efficient=2,lethality=5,sliceTalent=3}) do
        local rank=(i.talents or {})[k]
        c.talents[k]=field(k,fallback(rank,base and base.talents[k] or 0),0,limit,true)
    end
    for _,k in ipairs(abilities) do
        local v=(i.known or {})[k]
        if v==nil and base then v=base.known[k] end
        if v==nil then v=(k=="strike" or k=="evis" or k=="backstab") end
        if type(v)=="number" then
            if not valid(v,1,1e9,true) then return nil,"Invalid spell "..k end
            v=true
        end
        if type(v)~="boolean" then return nil,"Invalid spell "..k end
        c.known[k]=v
        if cdLength[k] then
            local duration=fallback((context.cooldownDurations or {})[k],cdLength[k])
            c.cooldownDurations[k]=field(k.." duration",duration,k=="cold" and 10 or 15,1800)
            c.cooldowns[k]=field(k.." cooldown",fallback((context.cooldowns or {})[k],0),0,1800)
        end
    end
    c.builder=c.dagger and c.known.backstab and "backstab" or "strike"
    if not c.known[c.builder] or not c.known.evis then return nil,"Missing builder or Eviscerate" end
    c.ruptureID=fallback(i.ruptureID,base and base.ruptureID)
    c.bleedBlocked=context.bleedBlocked==true
    c.riposteReady=context.riposteReady==true
    c.known.rupture=c.known.rupture and not c.bleedBlocked and bleeds[c.ruptureID]~=nil
    c.known.riposte=c.known.riposte and c.riposteReady
    c.finishMode=fallback(i.finishMode,base and base.finishMode or "standard")
    if c.finishMode~="standard" and c.finishMode~="direct" and c.finishMode~="bleed" and c.finishMode~="upkeep" then return nil,"Invalid finish mode" end
    if c.finishMode=="bleed" and not c.known.rupture then return nil,"No supported Rupture" end
    if c.finishMode=="upkeep" and not c.known.slice then return nil,"No supported Slice" end
    stat("ruptureCost",25,.01,1000)
    stat("riposteCost",10,.01,1000)
    local discount=discounts[c.talents.efficient]
    local rawCost=base and base.strikeCost+discounts[base.talents.efficient] or 45
    c.strikeCost=field("strikeCost",fallback(i.strikeCost,rawCost-discount),.01,1000)
    stat("backstabCost",60,.01,1000)
    stat("evisCost",35,.01,1000)
    stat("sliceCost",25,.01,1000)
    stat("bladeCost",25,0,1000)
    for _,k in ipairs({"strike","backstab","evis","slice","blade","rupture","riposte"}) do
        if c.known[k] and (k~="backstab" or c.dagger) and c[k.."Cost"]>c.maximum then
            return nil,"Maximum Energy too low for "..k
        end
    end
    -- Keep the rank's flat bonus and change only the weapon component.
    local strike=base and base.strike+c.main-base.main or 1.2*c.main
    local stab=base and base.backstab+1.5*(c.main-base.main) or 1.75*c.main
    c.strike=field("strike",fallback(i.strike,strike),.01,1e8)
    c.backstab=field("backstab",fallback(i.backstab,stab),.01,1e8)
    for n=1,5 do
        local v=base and base.evis[n] or c.main*(.35+.9*n)
        if i.evis then v=i.evis[n] end
        c.evis[n]=field("evis "..n,v,.01,1e8)
        if n>1 and c.evis[n]<c.evis[n-1] then return nil,"Invalid Eviscerate ranks" end
    end
    if problem then return nil,problem end
    return c
end

-- Each replay has private clocks. Replaying the first two damaging special
-- attacks gives at most nine weighted paths (normal, avoided, bonus).
-- Later specials use a half-unit carry for each rate, accruing one event
-- per whole unit. Crit and white hits use their means throughout. This is
-- a bounded sensitivity comparison, not a measured distribution of deaths.
local function replay(c,strategy,forced,a,b,roll)
    -- Keep modeled damage totals, but never infer player death from target HP.
    local playerHP=c.riskKnown and c.playerHP or math.huge
    local aggressive,safe=strategy=="aggressive",strategy=="survival"
    local threshold=max(1,min(5,c.threshold+(aggressive and 1 or safe and -1 or 0)))
    local defendAt=aggressive and 3 or 8
    local r={steps={},times={},actions=0,damage=0,poisonDamage=0,swings=0,avoids=0,
        bonusPoints=0,kills=0,taken=0,clear=0,risk=0,weight=1}
    local now,lock,resume,tick=0,0,0,c.tickDelay
    local energy,cp=c.energy,c.cp
    local mainLeft,offLeft=c.swingDelay or c.speed,c.offDelay or c.offSpeed
    local ticks,bleedAt,bleedHit=0,0,0
    r.bleed,r.ripostes,r.dodges,r.parries,r.misses,r.unsplit=0,0,0,0,0,0
    local function avoided()
        local x=roll()
        if x>=c.avoid then return false end
        if not c.split then r.unsplit=r.unsplit+1
        elseif x<c.dodge then r.dodges=r.dodges+1
        elseif x<c.dodge+c.parry then r.parries=r.parries+1
        else r.misses=r.misses+1 end
        return true
    end
    local slice,blade,rush,cold,evasion=0,0,0,0,0
    local charges,dotAt,dotEnd=0,0,0
    local cd={}
    for k,t in pairs(c.cooldowns) do cd[k]=t end
    local enemies,pull,hp,second=c.pack,1,c.hp,c.hp
    local trials,missCarry,bonusCarry=0,.5,.5
    local landed=1-c.avoid
    local swingRate=(c.main/c.speed+c.off/(c.offSpeed or 1))*landed*(1+c.crit)
    local builder=c.builder
    local rate=c.tickPeriod and c.tickGain/c.tickPeriod or c.regen
    local nominal=swingRate+c[builder]*min(1,rate/c[builder.."Cost"])*landed
    local function active(k)
        return c.known[k] and (pull>=c.burstFrom or k=="evasion") and cd[k]<=now+eps
    end
    local function choose()
        if r.actions==0 and forced then return forced end
        local pressure=c.incoming*enemies
        local life=pressure>0 and (playerHP-r.taken)/pressure or math.huge
        if active("evasion") and pressure>0 and (safe or life<=defendAt+eps) then
            return "evasion"
        end
        local work=hp+(enemies>1 and second+(enemies-2)*c.hp or 0)
        if active("blade") and (enemies>1 or work>nominal*(aggressive and 6 or 12))
            and energy>=c.bladeCost then return "blade" end
        if active("rush") and energy<=c.maximum*(aggressive and .65 or .4) then return "rush" end
        if cp>0 and c.finishMode=="upkeep" and slice<=now+1 and work>nominal*8 then return "slice" end
        if cp>=threshold and ticks==0 and c.finishMode=="bleed" and hp>nominal*(6+cp*2)
            and c.seconds-now>=6+cp*2 then return "rupture" end
        if cp>0 and (cp>=threshold or hp<=c.evis[cp]) then
            if active("cold") and energy>=c.evisCost and hp>c.evis[cp] then return "cold" end
            return "evis"
        end
        if c.finishMode~="direct" and c.known.slice and cp>=(aggressive and 2 or 1) and slice<=now+1
            and work>nominal*(safe and 18 or aggressive and 15 or 10) then return "slice" end
        return builder
    end
    -- Overkill never spills to another enemy. Blade copies physical hits
    -- to at most one secondary target. A coating belongs to its own hand.
    local function damage(amount,poison,periodic)
        local effective=min(hp,amount)
        hp=hp-effective
        r.damage=r.damage+effective
        if periodic then
            r.bleed=r.bleed+effective
        elseif poison then
            r.poisonDamage=r.poisonDamage+effective
        elseif blade>now+eps and enemies>1 then
            local copy=min(second,amount)
            second=second-copy
            r.damage=r.damage+copy
        end
    end
    local function coat(kind,chance)
        if hp<=eps or chance<=0 then return end
        if kind=="instant" then
            if not roll then damage(.20*chance*c.poisonHit,true)
            elseif roll()<.20 then damage(c.poisonHit,true) end
        elseif kind=="deadly" then
            -- Mean doses, four three-second ticks per dose, refreshed on
            -- contact. Faster hands reach the five-dose ceiling earlier.
            if roll and roll()>=.30 then return end
            if charges==0 then dotAt=now+3 end
            charges,dotEnd=min(5,charges+(roll and 1 or .30*chance)),now+12
        end
    end
    local function settle()
        if hp<=eps then
            enemies,r.kills=enemies-1,r.kills+1
            hp,second,cp,charges,ticks=second,c.hp,0,0,0
            if enemies>0 and hp<=eps then -- Cleave killed both at once.
                enemies,r.kills,hp=enemies-1,r.kills+1,c.hp
            end
        elseif enemies>1 and second<=eps then
            enemies,r.kills,second=enemies-1,r.kills+1,c.hp
        end
        if enemies==0 then
            if pull==c.pulls then r.clear=1 return end
            pull,resume=pull+1,now+c.gap
            enemies,hp,second=c.pack,c.hp,c.hp
            mainLeft,offLeft=c.speed,c.offSpeed
        end
    end
    local function special(k)
        local build=k=="strike" or k=="backstab"
        local bonus=build and c.bonus or 0
        trials=trials+1
        local miss,extra
        if roll then
            miss=avoided()
            extra=not miss and build and roll()<bonus
        elseif trials<=2 then
            local branch=trials==1 and a or b
            miss,extra=branch==2,branch==3
            r.weight=r.weight*(miss and c.avoid or landed*(extra and bonus or 1-bonus))
            if r.weight==0 then return end
        else
            missCarry=missCarry+c.avoid
            miss=missCarry>=1
            if miss then missCarry=missCarry-1
            elseif build then
                bonusCarry=bonusCarry+bonus
                extra=bonusCarry>=1
                if extra then bonusCarry=bonusCarry-1 end
            end
        end
        local crit=cold>now+eps and 1 or c.crit
        cold=0
        if miss then r.avoids=r.avoids+1 return end -- No assumed refund.
        if roll then crit=roll()<crit and 1 or 0 end
        if k=="rupture" then
            ticks,bleedAt=cp+3,now+2
            bleedHit=bleeds[c.ruptureID][cp]/ticks
            cp=0
        elseif k=="riposte" then
            r.ripostes=r.ripostes+1
            damage(1.5*c.main*(1+crit))
        elseif build then
            damage(c[k]*(1+crit*(1+.1*c.talents.lethality)))
            coat(c.poison,1)
            if extra and cp<4 then r.bonusPoints=r.bonusPoints+1 end
            cp=min(5,cp+(extra and 2 or 1))
        else
            damage(c.evis[cp]*(1+crit))
            cp=0
        end
        settle()
    end
    local function cast(k,cost)
        r.actions=r.actions+1
        if r.actions<=32 then r.steps[r.actions],r.times[r.actions]=k,now end
        energy=max(0,energy-cost)
        lock=now+c.reaction+((k=="rush" or k=="cold" or k=="evasion") and .1 or 1)
        if cd[k] then cd[k]=now+c.cooldownDurations[k] end
        if k=="rush" then rush=now+15
        elseif k=="blade" then blade=now+15
        elseif k=="evasion" then evasion=now+15
        elseif k=="cold" then cold=now+10
        elseif k=="slice" then
            slice=now+(6+3*cp)*(1+.15*c.talents.sliceTalent)
            cp=0
        else special(k) end
    end
    -- Advance directly to the next event. Swing progress survives haste
    -- changes, GCDs and Energy pulses cross pull gaps on the same clock.
    -- Inclusive pulse and swing endpoints, no input at the horizon.
    for event=1,eventLimit do
        if r.clear==1 then break end
        if tick and tick<=now+eps then
            energy=min(c.maximum,energy+c.tickGain*(rush>now+eps and 2 or 1))
            tick=tick+c.tickPeriod
        end
        local fighting=resume<=now+eps
        if fighting and ticks>0 and bleedAt<=now+eps then
            local crit=roll and (roll()<c.crit and 1 or 0) or c.crit
            damage(bleedHit*(1+crit),false,true)
            ticks,bleedAt=ticks-1,bleedAt+2
            settle()
        elseif fighting and charges>0 and dotAt<=now+eps then
            damage(charges*c.poisonHit/4,true)
            dotAt=dotAt+3
            if dotAt>dotEnd+eps then charges=0 end
            settle()
        elseif fighting and mainLeft<=eps then
            mainLeft=c.speed
            r.swings=r.swings+1
            if not roll or not avoided() then
                local hit=roll and 1 or landed
                local crit=roll and (roll()<c.crit and 1 or 0) or c.crit
                damage(c.main*hit*(1+crit))
                coat(c.poison,hit)
            end
            settle()
        elseif fighting and offLeft and offLeft<=eps then
            offLeft=c.offSpeed
            r.swings=r.swings+1
            if not roll or not avoided() then
                local hit=roll and 1 or landed
                local crit=roll and (roll()<c.crit and 1 or 0) or c.crit
                damage(c.off*hit*(1+crit))
                coat(c.offPoison,hit)
            end
            settle()
        elseif now>=c.seconds-eps then break
        else
            local income=tick and 0 or c.regen*(rush>now+eps and 2 or 1)
            local haste=(blade>now+eps and 1.2 or 1)*(slice>now+eps and 1.3 or 1)
            local pressure=fighting and c.incoming*enemies*(evasion>now+eps and .5 or 1) or 0
            local due=min(c.seconds,tick or c.seconds)
            if rush>now+eps then due=min(due,rush) end
            if blade>now+eps then due=min(due,blade) end
            if slice>now+eps then due=min(due,slice) end
            if evasion>now+eps then due=min(due,evasion) end
            local acted=false
            if not fighting then due=min(due,resume)
            elseif lock>now+eps then due=min(due,lock)
            else
                if forced and r.actions==0 and r.kills>0 then return nil,"First target lost" end
                local k=choose()
                local cost=c[k.."Cost"] or 0
                if energy+eps>=cost then
                    cast(k,cost)
                    if r.weight==0 then return end
                    acted=true
                elseif income>0 then due=min(due,now+(cost-energy)/income) end
            end
            if not acted then
                if fighting then
                    due=min(due,now+min(mainLeft,offLeft or math.huge)/haste)
                    if ticks>0 then due=min(due,bleedAt) end
                    if charges>0 then due=min(due,dotAt) end
                    for _,t in pairs(cd) do if t>now+eps then due=min(due,t) end end
                    if pressure>0 then
                        local death=now+(playerHP-r.taken)/pressure
                        -- Crossing the defensive threshold can interrupt
                        -- an Energy wait, even between weapon swings.
                        if active("evasion") and death-defendAt>now+eps then
                            due=min(due,death-defendAt)
                        end
                        -- Continuous damage wins ties with a discrete attack.
                        -- Coalesce roundoff at a tick or a GCD boundary.
                        if death<=due+eps then due,r.risk=min(death,due),1 end
                    end
                end
                local dt=due-now
                if dt<=0 then return nil,"Invalid event clock" end
                if fighting then
                    mainLeft=mainLeft-dt*haste
                    if offLeft then offLeft=offLeft-dt*haste end
                end
                energy=min(c.maximum,energy+income*dt)
                now,r.taken=due,min(playerHP,r.taken+pressure*dt)
                if r.risk==1 then r.taken=playerHP break end
            end
        end
        if event==eventLimit then return nil,"Simulation limit reached" end
    end
    if forced and r.actions==0 then return nil,"First move did not fit" end
    -- A short fight may end before either trial. Count unused paths once.
    if not roll and ((trials<1 and a~=1) or (trials<2 and b~=1)) then return end
    r.seconds,r.energy,r.cp,r.trials=now,energy,cp,trials
    return r
end

local totals={"damage","seconds","taken","energy","cp","kills","clear","risk",
    "poisonDamage","swings","avoids","bonusPoints","actions","bleed","ripostes","misses","dodges","parries"}
local function run(c,strategy,forced,id)
    if forced~=nil then
        if not c.known[forced] or (forced=="backstab" and not c.dagger) then return nil,"Unknown first move" end
        if forced=="riposte" and c.energy<c.riposteCost then return nil,"Reactive window not funded" end
        if (forced=="evis" or forced=="slice" or forced=="rupture") and c.cp<1 then return nil,"First move needs points" end
        if (forced=="strike" or forced=="backstab") and c.cp==5 then return nil,"Points already full" end
        if (c.cooldowns[forced] or 0)>0 then return nil,"First move on cooldown" end
    end
    local result={riskKnown=c.riskKnown,id=id,strategy=strategy,branches=0,deltaDps=0,deltaSeconds=0,deltaRisk=0}
    local weight,largest=0,0
    for _,k in ipairs(totals) do result[k]=0 end
    local outcomes={1}
    if c.avoid>0 then outcomes[#outcomes+1]=2 end
    if c.bonus>0 and c.avoid<1 then outcomes[#outcomes+1]=3 end
    for _,a in ipairs(outcomes) do
        for _,b in ipairs(outcomes) do
            local p,reason=replay(c,strategy,forced,a,b)
            if reason then return nil,reason end
            if p then
                result.branches=result.branches+1
                weight=weight+p.weight
                for _,k in ipairs(totals) do result[k]=result[k]+p[k]*p.weight end
                -- Steps and times are one actual trace, never averaged keys.
                if p.weight>largest then
                    largest=p.weight
                    result.steps,result.times,result.first=p.steps,p.times,p.steps[1]
                end
                if p.trials<2 then break end
            end
        end
        if weight==1 then break end
    end
    if abs(weight-1)>eps then return nil,"Incomplete opening paths" end
    for _,k in ipairs(totals) do result[k]=result[k]/weight end
    -- Include time between pulls. Count at least one second for a one-shot.
    result.dps=result.damage/max(1,result.seconds)
    return result
end

-- LabRun honors first directly. LabCompare keeps a free baseline and
-- evaluates first as a separate counterfactual, independently of upgrade.
-- Neither run assumes healing or downtime outside the supplied pull gap.
-- Dagger builds assume a legal rear position. Risk and clear are weighted
-- fractions, so a timeout can make their sum less than one. Steps/times
-- show up to 32 actions on the single highest-weight opening path.
function ns.LabRun(i)
    local c,reason=prepare(i)
    if not c then return nil,reason end
    return run(c,c.strategy,i.first,"base")
end

local function better(r,best)
    if abs(r.clear-best.clear)>eps then return r.clear>best.clear end
    if abs(r.risk-best.risk)>eps then return r.risk<best.risk end
    if abs(r.kills-best.kills)>eps then return r.kills>best.kills end
    if abs(r.dps-best.dps)>eps then return r.dps>best.dps end
    return r.taken<best.taken-eps
end
function ns.LabCompare(i)
    local c,reason=prepare(i)
    if not c then return nil,reason end
    local base
    base,reason=run(c,c.strategy,nil,"base")
    if not base then return nil,reason end
    local comparison={base=base,best=base,rows={base}}
    local function append(r)
        r.deltaDps,r.deltaSeconds,r.deltaRisk=r.dps-base.dps,r.seconds-base.seconds,r.risk-base.risk
        comparison.rows[#comparison.rows+1]=r
        if better(r,comparison.best) then comparison.best=r end
    end
    for _,mode in ipairs(strategies) do
        if mode~=c.strategy then
            local r,issue=run(c,mode,nil,mode)
            if not r then return nil,issue end
            append(r)
        end
    end
    if i.upgrade~=nil then
        local alternate,issue=prepare(i.upgrade,c)
        if alternate then comparison.upgrade,issue=run(alternate,c.strategy,nil,"upgrade") end
        comparison.upgradeError=issue
        if comparison.upgrade then append(comparison.upgrade) end
    end
    if i.first~=nil then
        comparison.whatIf,comparison.whatIfError=run(c,c.strategy,i.first,"whatIf")
        if comparison.whatIf then append(comparison.whatIf) end
    end
    return comparison
end

-- Reproducible independent trials. A local stream avoids changing any
-- other addon's math.random state. Cap each explicit, out-of-combat job.
function ns.LabSampler(i,n,seed)
    if InCombatLockdown and InCombatLockdown() then return nil,"Combat" end
    if not valid(n,8,1000,true) or not valid(seed,1,2147483646,true) then return nil,"Invalid trials" end
    local c,err=prepare(i)
    if not c then return nil,err end
    if i.first then
        local ok,why=run(c,c.strategy,i.first,"verify")
        if not ok then return nil,why end
    end
    local state=seed
    local function roll()
        state=state*48271%2147483647
        return state/2147483647
    end
    local data={n=n,seed=seed,clear=0,riskKnown=c.riskKnown,risk=0,damage=0,poison=0,seconds=0,dps=0,avoids=0,misses=0,dodges=0,parries=0,unsplit=0,bleed=0}
    local sorted={}
    local completed,first=0,i.first
    return function(limit)
        if InCombatLockdown and InCombatLockdown() then return nil,"Combat" end
        if completed==n then return data end
        if not valid(limit,1,1000,true) then return nil,"Invalid slice" end
        for k=completed+1,min(n,completed+limit) do
            local r,why=replay(c,c.strategy,first,nil,nil,roll)
            if not r then return nil,why end
            data.clear,data.risk=data.clear+r.clear,data.risk+r.risk
            data.seconds,data.damage=data.seconds+r.seconds,data.damage+r.damage
            data.poison,data.avoids=data.poison+r.poisonDamage,data.avoids+r.avoids
            sorted[k]=r.damage/max(1,r.seconds)
            data.misses,data.parries,data.dodges=data.misses+r.misses,data.parries+r.parries,data.dodges+r.dodges
            data.unsplit=data.unsplit+r.unsplit
            data.bleed=data.bleed+r.bleed
            data.dps=data.dps+sorted[k]
            completed=k
        end
        if completed<n then return false,nil,completed end
        for _,k in ipairs({"clear","risk","seconds","damage","poison","avoids","dps","misses","dodges","parries","unsplit","bleed"}) do data[k]=data[k]/n end
        table.sort(sorted)
        data.low,data.median,data.high=sorted[math.ceil(n*.1)],(sorted[math.floor((n+1)/2)]+sorted[math.ceil((n+1)/2)])/2,sorted[math.ceil(n*.9)]
        return data
    end
end
function ns.SampleLab(i,n,seed)
    local job,why=ns.LabSampler(i,n,seed)
    if not job then return nil,why end
    return job(n)
end

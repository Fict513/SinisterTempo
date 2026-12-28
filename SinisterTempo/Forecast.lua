local _,ns=...
local L=ns.L
local function readable(x)
    return issecretvalue and not issecretvalue(x) and canaccessvalue and canaccessvalue(x)
end
local function query(fn,...)
    if not fn then return nil end
    local ok,v=pcall(fn,...)
    if ok and readable(v) then return v end
end
local function positive(v)
    return type(v)=="number" and v>0 and v<math.huge
end

-- Read the equipped subclass, independent of the saved dagger preference.
-- Re-read on equipment/book changes. Never parse an inaccessible tooltip.
local function weapon()
    local id=query(GetInventoryItemID,"player",16)
    local classes,kinds=Enum.ItemClass,Enum.ItemWeaponSubclass
    if not positive(id) or not C_Item or not C_Item.GetItemInfoInstant
        or not classes or not kinds or not kinds.Dagger or not classes.Weapon then return end
    local ok,_,_,_,_,_,class,sub=pcall(C_Item.GetItemInfoInstant,id)
    if ok and readable(class) and readable(sub) and class==classes.Weapon and type(sub)=="number" then
        return sub==kinds.Dagger,sub,id
    end
end

local function text(id)
    local v=id and query(C_Spell.GetSpellDescription,id)
    if type(v)~="string" or #v>2048 or v:find("%$") then return end
    return (v:lower():gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("(%d),(%d%d%d)","%1%2"):gsub("–","-"))
end
local function finisher(v)
    if not v then return end
    local result,minimum={},{}
    for cp=1,5 do
        local prefix=cp.."%s+point[s]?%s*:%s*"
        local a,b=v:match(prefix.."(%d+)%s*%-%s*(%d+)%s+damage")
        if not a then a,b=v:match(prefix.."(%d+)%s+to%s+(%d+)%s+damage") end
        if not a then a=v:match(prefix.."(%d+)%s+damage") end
        local low,high=tonumber(a),tonumber(b or a)
        if not positive(low) or high<low or high>1000000 then return end
        minimum[cp],result[cp]=low,(low+high)/2
        if cp>1 and result[cp]<=result[cp-1] then return end
    end
    return result,minimum
end

function ns.RefreshWeapon(book)
    book.hasDagger,book.weaponType,book.weaponID=weapon()
    local off=query(GetInventoryItemID,"player",17)
    book.offhandID=positive(off) and off or nil
    book.weaponStats=nil
    book.damage,book.damageIssue=nil,"api"
    if not C_Spell or not C_Spell.GetSpellDescription or not UnitDamage then return end
    book.damageIssue="rank"
    local k=book.known
    if not k.evis or not (k.strike or k.backstab) then return end
    local strike,stab,description=text(k.strike),text(k.backstab),text(k.evis)
    book.damageIssue="description"
    if not description or not (strike or stab) then return end
    book.damageIssue="format"
    local evis,evisMin=finisher(description)
    if not evis then return end
    local m={evis=evis,evisMin=evisMin}
    local shank=text(k.shank)
    if shank then m.offhand=tonumber((shank:match("(%d+)%%%s+weapon damage"))) end
    if strike then
        m.extra=tonumber(strike:match("(%d+)%s+damage in addition to your normal weapon damage")
            or strike:match("weapon damage plus%s+(%d+)") or strike:match("weapon damage%s*%+%s*(%d+)"))
        m.factor=tonumber((strike:match("(%d+)%%%s+%a*%s*weapon damage"))) or 100
    end
    if stab and book.hasDagger~=false then
        m.percent=tonumber((stab:match("(%d+)%%%s+%a*%s*weapon damage")))
        m.bonus=tonumber(stab:match("weapon damage plus%s+(%d+)") or stab:match("weapon damage%s*%+%s*(%d+)"))
    end
    if m.extra or (m.percent and m.bonus) then book.damage,book.damageIssue=m,nil end
end

-- An estimate of nominal, non-critical damage from the current rank.
-- No assumed armor, miss chance, hidden damage, external spell coefficients
-- or automatic attribution of a health change to this Rogue.
local function weaponStats(book)
    -- Verify permission even on a cache hit. Gear, damage, haste, crit and
    -- restriction events invalidate the cache. Never cache opaque values.
    if not C_Secrets or query(C_Secrets.ShouldUnitStatsBeSecret)~=false then
        book.weaponStats=nil
        return nil,"stats"
    end
    local now=GetTime()
    if book.weaponStats and now<book.weaponStats.untilTime then return book.weaponStats end
    local ok,low,high,offLow,offHigh=pcall(UnitDamage,"player")
    if not ok or not readable(low) or not readable(high) or not positive(low)
        or not positive(high) or high<low then return nil,"weapon" end
    local r={low=low,avg=(low+high)/2,untilTime=now+.25}
    if readable(offLow) and readable(offHigh) and positive(offLow) and positive(offHigh) and offHigh>=offLow then
        r.offLow,r.offHigh=offLow,offHigh
    end
    if UnitAttackSpeed then
        local success,speed,offSpeed=pcall(UnitAttackSpeed,"player")
        if success and readable(speed) and positive(speed) and speed>=.1 then
            r.speed,r.swing=speed,r.avg/speed
            if r.offLow and readable(offSpeed) and positive(offSpeed) and offSpeed>=.1 then
                r.offSpeed=offSpeed
                r.swing=r.swing+(r.offLow+r.offHigh)/2/offSpeed
            end
        end
    end
    local crit=query(GetCritChance)
    if type(crit)=="number" and crit>=0 and crit<=100 then r.crit=crit/100 end
    book.weaponStats=r
    return r
end

local function modelFor(s,book,price,ready)
    local d=book.damage
    local stats,issue=weaponStats(book)
    if not stats then return nil,issue end
    local low,avg,offLow,offHigh=stats.low,stats.avg,stats.offLow,stats.offHigh
    local model={margin=ns.ReactionFloor(s.config),evis=d.evis,strictFinish=s.short,
        speed=stats.speed,offSpeed=stats.offSpeed,swing=stats.swing,crit=stats.crit,depth=10,
        offSwingLow=offLow,mainSwingLow=low,mainSwing=avg,sliceScale=book.sliceScale,critBonus=book.critBonus,
        secondsPerAction=1,calibration=ns.KillFactor()}
    if d.offhand and s.short and s.ready.shank and s.usable.shank
        and offLow then
        local cost=price(s.known.shank)
        if positive(cost) and cost<=s.energy and positive(d.offhand) then
            model.shankDamage=(offLow+offHigh)*d.offhand/200
            model.shankGain,model.shankMax=s.shankMinGain,s.shankGain
            model.shankCost=cost
        end
    end
    if d.extra then model.strike=avg*(d.factor/100)+d.extra end
    if d.percent and d.bonus and s.config.dagger and book.hasDagger~=false then
        model.backstab=avg*(d.percent/100)+d.bonus
    end
    -- A short, observed closing window is required for the damage
    -- comparison. Low rolls with a safety margin are still estimates.
    if s.short and s.targetHP and s.lifetime and s.lifetime<=2.5
        and (s.environment=="field" or s.environment=="party") then
        model.hp=s.targetHP
        model.minimum={evis=d.evisMin,
            strike=model.strike and (low*d.factor/100+d.extra),
            backstab=model.backstab and (low*d.percent/100+d.bonus),
            shank=model.shankDamage and offLow*d.offhand/100}
    end
    for _,key in ipairs({"strike","evis","backstab"}) do
        if model[key] then
            model[key.."Cost"]=s.cost and s.cost[key] or price(s.known[key])
        end
    end
    local window=ns.ForecastWindow(s.environment)
    if s.short then
        if s.chain and s.lifetime and s.lifetime<4 and model.strikeCost then
            model.reserve=math.min(25,model.strikeCost)
        end
    elseif s.known.slice then
        if not s.sliceLeft or s.sliceLeft<=3 then
            -- Keep the long-horizon optimizer out of a renewal deadline.
            -- A separate paired comparison can still test one last spend.
            if s.autoScene and s.lifetime and s.lifetime>6 and s.lifetime<=14
                and s.sliceLeft and s.sliceLeft<=2 and s.known.slice==6774 and s.cp>=ns.FinishAt(s)
                and s.usable.slice and s.usable.evis and ready and ready(s.known.slice,"slice")
                and s.known.evis and ready(s.known.evis,"evis") then
                model.sliceCost=price(s.known.slice)
                s.huntModel=model
            end
            return nil,"buff"
        end
        -- Leave one full action and the price of the next refresh.
        window=math.min(window,s.sliceLeft-1)
        local cost=s.cost and s.cost.slice
        if not positive(cost) then return nil,"cost" end
        model.reserve=cost
    end
    model.window=window
    if s.ready.blade and s.usable.blade then model.bladeCost=s.cost and s.cost.blade or price(s.known.blade) end
    ns.ApplyProfileWindow(s,model)
    ns.Calibrate(s,model)
    return model
end

function ns.ReadForecast(s,price,ready)
    if not s.environment or not ns.book.damage or s.melee~=true or not s.energy
        or not s.maximum or not s.cp or s.interruptible or s.controlled or s.defense
        or s.config.held or s.config.strategy~="balanced" then return end
    s.model,s.modelIssue=modelFor(s,ns.book,price,ready)
    if (s.model or s.huntModel) and not s.regenChecked then
        s.regenChecked=true
        local regen=query(GetPowerRegen)
        if positive(regen) then s.regen=regen end
    end
end

L.economical="A cheaper attack may finish this enemy while leaving more Energy. Check the target after the hit."
L.killLine="Possible finish at %.1fs against %.0f health. This is an estimate."
L.energyLine="Chain pull   ~%.0f Energy after the projected sequence."
L.planGain="Shank can fund more damage before the deadline. Recheck your points after the hit."
L.planBuild="Build now. The projected sequence can deal more damage before the deadline than opening with Shank."
L.controlHeading="Control"
L.predictedChoice="The cheaper Sinister Strike leaves room for more damage before the next deadline."
L.predictReserve="A short chain pull is ending. Keep Energy for the next target."
L.projectedDefense="Recent hits could take your remaining health before the enemy falls. Evasion can help against melee attacks."
L.learnedHold=" Holding burst a little longer because recent uses against this enemy type came close to the kill."
L.rapidDefense="Your health dropped quickly while under attack. Evasion can help against melee attacks."
L.controlNow="Interrupt the incoming control spell."
L.controlWait="Keep Energy for Kick. There is time to interrupt this control spell."
L.burstHold=" Holding major cooldowns for a longer fight."
L.planUsage="Use /stempo plan with a hostile target. The first icon always takes priority."
L.planLabel="Sinister Tempo   %s   Reaction margin %.2fs"
L.planNone="No reliable damage forecast right now. Follow the current icon."
L.planResult="Projected over %.1fs   %s   ~%.0f raw damage   %d paths checked"
L.planNote="Assumes successful hits. Armor, misses and critical strikes can change the outcome."
L.learnedLife="Typical remaining time for this enemy type   %.1fs"
L.weaponDagger="Main hand   Dagger"
L.weaponOther="Main hand   Other weapon"
L.environments={field="Outdoor",elite="Elite",party="Dungeon trash",raid="Raid trash",boss="Boss",dungeonBoss="Dungeon boss",raidBoss="Raid boss"}
function ns.PrintForecast(s,reason)
    if not s or not s.config then return print(ns.PlanReason(s,reason)) end
    if s.environment then print(L.planLabel:format(L.environments[s.environment],ns.ReactionFloor(s.config))) end
    if s.hasDagger~=nil then print(s.hasDagger and L.weaponDagger or L.weaponOther) end
    if s.typical then print(L.learnedLife:format(s.typical)) end
    local p=s.plan
    if not p then return print(L.planNone.." "..ns.PlanReason(s,reason)) end
    local names={}
    for i,key in ipairs(p.steps) do names[i]=ns.book.labels[key] or key end
    print(L.planResult:format(p.seconds,table.concat(names," > "),p.damage,p.evaluated))
    if p.finish then print(L.killLine:format(p.seconds,s.targetHP)) end
    if s.chain and p.energy then print(L.energyLine:format(p.energy)) end
    ns.PrintOptimizer(s)
    print(L.planNote)
end

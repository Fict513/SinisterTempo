-- Predator. Profiles describe possible mechanics. A recommendation needs
-- evidence on this target, and all inputs stay under the player's control.
local _,ns=...
local min,max=math.min,math.max
local function allowed(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end
local function read(fn,...)
    if not fn then return end
    local ok,v=pcall(fn,...)
    if ok and allowed(v) then return v end
end
local function positive(v) return type(v)=="number" and v>0 and v<math.huge end

-- Rebuild the reference on demand, even before stealth or a pull sample.
-- Do not reuse the last rendered enemy when a target has just changed.
local function reference()
    if not ns.db.enabled or not ns.book or not ns.book.pve or not ns.ValidTarget() then return end
    local b,id=ns.IdentifyEnemy()
    if not id or not b and ns.enemyProfiles[id] then return end
    local lvl=read(UnitLevel,"player")
    local target=read(UnitLevel,"target")
    local k=ns.Environment(ns.book.instance,read(UnitClassification,"target"),read(UnitIsBossMob,"target")==true)
    local key=positive(lvl) and lvl<=100 and lvl%1==0 and (id.."/"..lvl.."/"..k) or nil
    local r=key and ns.BestiaryEntry(key)
    local name=read(UnitName,"target")
    if type(name)~="string" or #name>80 or name=="" or name:find("[|%c]") then name=b and b.name or "Enemy" end
    local x={profile=b,id=id,notes=ns.Immunity("target"),memory=r,life=key and ns.PriorLifetime(key),
        name=name,level=positive(target) and target<256 and target or nil,kind=k}
    if r then
        for _,c in ipairs(r.spells) do
            if c.count>=2 and c.kind~="ability" and (not x.first or c.time<x.first.time) then x.first=c end
        end
        x.runner=r.flees>=2
    end
    return x
end

local function marks(row)
    if not row then return end
    local items={}
    for _,key in ipairs({"kick","stun","bleed","poison","gouge"}) do
        if row[key] then items[#items+1]=key end
    end
    if #items>0 then return "Marked immune · "..table.concat(items,", ") end
end
local function tip(x)
    local b=x.profile
    if x.notes and x.notes.kick then return "Kick marked ineffective · plan another response" end
    if x.first then
        return ("Past pulls · %s at ~%.1fs · watch the cast"):format(x.first.kind,x.first.time)
    end
    if x.runner then return "Previously fled · slow before it reaches allies" end
    if b then
        local label=b.strength or (b.role=="pack" and "Multiple enemies" or b.role) or "Encounter"
        return label.." · "..(b.counter or b.hint)
    end
end

-- This only describes an option. Never change a selection, consume a vial
-- or infer susceptibility from the creature type or its name.
local function poison(x,slot)
    if ns.VenomAdvice then
        local tip=ns.VenomAdvice(x,slot)
        if tip then return tip end
    end
    if x.notes and x.notes.poison then return "Poison immunity marked · keep your current coating" end
    if slot==16 then return "Instant · immediate damage" end
    if x.runner then return "Crippling · repeated escapes on earlier pulls" end
    local b=x.profile
    if x.first or b and (b.role=="caster" or b.role=="healer" or b.heal) then
        return "Mind-numbing · consider for susceptible casters"
    end
    if (x.life and x.life>=15) or (not x.life and (x.kind=="dungeonBoss" or x.kind=="raidBoss" or x.kind=="boss")) then
        return "Deadly · sustained damage if periodic damage is safe"
    end
    if x.life and x.life<=6 then return "Instant · short pulls favor immediate damage" end
    return "Crippling · optional movement slow"
end
function ns.PoisonSuggestion(slot)
    local x=reference()
    if x then return poison(x,slot) end
end
function ns.HuntReport()
    local x=reference()
    if not x then return end
    local b=x.profile
    local title=x.name..(x.level and " · Level "..x.level or "").." · NPC "..x.id
    print("Sinister Tempo   "..title)
    local line=tip(x)
    print(line or "No verified profile. Follow the live cast bar and normal rotation.")
    if b then
        if x.first or x.runner or (x.notes and x.notes.kick) then
            print("Reference   "..(b.strength or b.name).." · "..(b.counter or b.hint))
        end
        local ids={}
        for id in pairs(b.spells or {}) do ids[#ids+1]=id end
        table.sort(ids)
        for _,id in ipairs(ids) do print("Possible cast   "..id.." · "..b.spells[id].warning) end
        for _,r in ipairs(b.auras or {}) do print("Possible effect   "..r.id.." · "..r.warning) end
    end
    local immune=marks(x.notes)
    if immune then print(immune) end
    if x.memory then
        for _,c in ipairs(x.memory.spells) do
            print(("Past pulls   %d · %s · %.1fs · %d sample(s)"):format(c.id,c.kind,c.time,c.count))
        end
        if x.runner then print("Previously fled at low health. Watch for nearby enemies.") end
    end
    if x.life then print(("Typical kill time   %.1fs"):format(x.life)) end
    if ns.coatingButtons and not InCombatLockdown() and ns.coatingButtons[16]:IsVisible() then
        if not (x.notes and x.notes.poison) then
            print("Main hand   "..poison(x,16))
            print("Off hand   "..poison(x,17))
        end
    end
    return true
end

local function hover(t)
    if t~=GameTooltip or not t.GetUnit or not t.AddLine or InCombatLockdown() then return end
    if t.IsForbidden and read(t.IsForbidden,t)~=false then return end
    local ok,_,unit=pcall(t.GetUnit,t)
    if not ok or not allowed(unit) or type(unit)~="string"
        or (unit~="target" and read(UnitIsUnit,unit,"target")~=true) then return end
    local x=reference()
    if not x then return end
    local line,immune=tip(x),marks(x.notes)
    if line then t:AddLine("Tempo · "..line,1,.82,.42,true) end
    if immune then t:AddLine(immune,.49,.92,.87,true) end
end
function ns.InitHunt()
    local proc=TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    local unit=Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if proc and unit and pcall(proc,unit,hover) then return end
    if GameTooltip and GameTooltip.HookScript then pcall(GameTooltip.HookScript,GameTooltip,"OnTooltipSetUnit",hover) end
end

local normal={BUILD=true,SPEND=true,HASTE=true,BURST=true,ENERGY=true,REFRESH=true,WAIT=true}
function ns.HuntCue(s,reason)
    if not (normal[reason] or reason=="RANGE") or not s.config.adaptive then return end
    local row=s.enemySpell
    if row then
        if s.safeAdds and not s.holdBurst then return "Adds · second target in range" end
        if s.castLocked and s.enemySource=="cast" then
            local spell=row.warning:match("^(.-) · ") or row.warning
            return spell.." · cannot interrupt"
        end
        if row.phase=="adds" then return "Adds · check before cleaving" end
        if row.phase=="downtime" then return "Hold burst · "..(row.warning:match("^(.-) · ") or row.warning) end
        if row.phase=="burst" then return "Damage window · check cooldowns" end
        if s.askKick then return "Priority cast · request backup" end
        if s.kickBlocked or not s.config.kick or not s.interruptible then
            return row.warning:match("^(.-) · check Kick") or row.warning
        end
        return row.warning
    end
    if s.fleeRisk and s.autoScene and not s.utility then return "May flee · watch nearby enemies" end
end

function ns.HuntWhy(s,key,reason)
    local row=s.enemySpell
    if row then
        if s.enemySource=="cast" and (reason=="INTERRUPT" or reason=="PREPARE") and s.healing then
            return ""
        end
        local source=s.enemySource=="aura" and "Active effect" or "Current cast"
        local why=(" %s %s."):format(source,row.warning:match("^(.-) · ") or row.warning)
        if s.castLocked and s.enemySource=="cast" then why=why.." This cast cannot be interrupted." end
        if s.safeAdds and not s.holdBurst then why=why.." A second engaged enemy is in reach. Recheck nearby control."
        elseif s.holdBurst then why=why.." Save major cooldowns for a clear window." end
        return why
    end
    if s.pooling and s.poolCost then return (" Keep %.0f Energy for a possible cast. Wait for the real cast bar."):format(s.poolCost) end
    if s.fleeRisk then return " This enemy fled at low health on earlier pulls." end
    if reason=="OPENER" then
        if s.stunBlocked then return " Stun immunity marked. Cheap Shot excluded." end
        if s.bleedBlocked then return " Bleed immunity marked. Garrote excluded." end
    end
    if s.huntRoute and key==s.huntRoute.first and reason==s.huntRoute.reason then return " "..s.huntRoute.why end
    local plan=s.encounterPlan
    if s.autoScene and normal[reason] and plan and plan.count and plan.count>1 and plan.steps[1]==key then
        return (" Compared %d routes over ~%.1fs."):format(plan.count,plan.seconds)
    end
    return ""
end

-- Compare the last Slice refresh against spending those points immediately.
-- Both paths start from the same observed weapon speeds, prices and Energy.
-- A five-action cap prevents this local comparison becoming a second full
-- encounter simulator. Only the first action can reach the live HUD.
local function finishPath(s,m,first,builder,seconds,trace)
    local cp,energy,t=s.cp,s.energy,0
    local threshold=ns.FinishAt(s)
    local left,rate=s.sliceLeft,s.regen
    local swing=m.swing/(left>0 and 1.30 or 1)
    local direct,cap=0,s.maximum
    local endTime=seconds-m.margin
    for index=1,5 do
        local k=index==1 and first or cp>=threshold and "evis" or builder
        local price=m[k.."Cost"]
        if not positive(price) or price>cap then return end
        local wait=max(0,(price-energy)/rate)
        if index==1 and wait>0 then return end
        t=t+wait
        if t>=endTime then break end
        if trace then trace[#trace+1]=k end
        if k=="slice" then
            left=(6+cp*3)*(m.sliceScale or 1)
            cp=0
        elseif k=="evis" then
            if not positive(m.evis[cp]) then return end
            direct,cp=direct+m.evis[cp],0
        else
            direct=direct+m[k]
            cp=min(5,cp+1)
        end
        t=t+1
        energy=min(cap,min(cap,energy+rate*wait)-price+rate)
    end
    return direct+swing*(seconds+.30*min(seconds,left))
end
local function renewal(s,m,key,reason,detail)
    if key~="slice" or reason~="REFRESH" or s.known.slice~=6774 or not positive(m.swing)
        or not m.evis or not positive(s.lifetime) or s.lifetime<=6 or s.lifetime>14
        or s.cp<ns.FinishAt(s) or s.cp>5 or s.ready.evis==false or not s.usable.evis
        or s.ready.slice==false or not s.usable.slice or s.protectSlice or s.poolCost or s.threatCost
        or s.chain or s.cleaveWindow or s.playerLife and s.playerLife<=s.lifetime then return end
    local b=ns.Builder(s)
    if not b or not positive(m[b]) or s.ready[b]==false or not (s.usable[b] or s.low[b]) then return end
    local spend,refresh={},{}
    local e=finishPath(s,m,"evis",b,s.lifetime,spend)
    local r=finishPath(s,m,"slice",b,s.lifetime,refresh)
    if not e or not r then return end
    local win=e>r*1.12
    -- An uncertain lifetime or a close result preserves the usual upkeep.
    for _,duration in ipairs({s.lifetime*.8,s.lifetime*1.2}) do
        local fast=finishPath(s,m,"evis",b,duration)
        local slow=finishPath(s,m,"slice",b,duration)
        if not fast or not slow or fast<=slow*1.12 then win=false end
    end
    local chosen=win and "evis" or "slice"
    local why=win and "Direct damage wins across three fight lengths." or "The last refresh still has value or the estimate is close."
    s.huntRoute={first=chosen,reason=win and "SPEND" or reason,spend=spend,refresh=refresh,
        why=("%s About %.1fs left."):format(why,s.lifetime)}
    if win then return chosen,"SPEND","HUNT_FINISH" end
    return key,reason,detail
end

function ns.HuntChoice(s,key,reason,detail,now)
    local cfg=s.config
    if not s.autoScene or not cfg.autoMode or not cfg.adaptive or cfg.held or cfg.preset~="normal"
        or cfg.strategy~="balanced" or cfg.fight=="short" or not s.valid or s.melee~=true
        or s.controlled or s.targetControl or s.busy or s.stealth or s.interruptible or s.castActive
        or s.switchLeft or s.defense or s.ccRisk or s.mechanic or s.actionDeadline or s.confirmEnergy
        or s.follow or s.threatWarning or s.context=="dying" or not s.cp or not s.energy
        or not positive(s.maximum) or not positive(s.regen) or s.energy>s.maximum
        or s.energy<0 or s.cp<0 or s.cp>5 or s.cp%1~=0 then return key,reason,detail end
    if s.huntModel then
        local k,r,d=renewal(s,s.huntModel,key,reason,detail)
        if k then return k,r,d end
    end
    -- A readable price can protect a repeated threat even if weapon damage
    -- text is unavailable. Use an already funded cheaper builder when safe.
    if s.poolAt and s.poolCost and s.huntCost and cfg.kick and cfg.kickPredict and not s.kickBlocked
        and s.ready.kick and s.usable.kick and s.poolAt+.15>now and s.poolAt-now<=.850001
        and s.cp<ns.FinishAt(s) and (key=="strike" or key=="backstab")
        and (reason=="BUILD" or reason=="SAVE" and s.pooling) and not s.protectSlice then
        local cost=s.huntCost[key]
        local gain=max(0,s.poolAt-now)*s.regen
        local m=s.model
        if m and m.tickDelay and positive(m.tickPeriod) and m.tickGain then
            local t=s.poolAt-now-m.tickDelay
            gain=t<0 and 0 or m.tickGain*(1+math.floor(t/m.tickPeriod))
        end
        if positive(cost) and s.energy>=cost and s.energy-cost+gain<s.poolCost then
            if key=="backstab" and s.known.strike and s.huntStrike and s.usable.strike and positive(s.huntCost.strike)
                and s.energy-s.huntCost.strike>=s.poolCost and not s.rearBlocked then
                s.pooling,s.plan,s.encounterPlan,s.routes,s.planSuperseded=nil,nil,nil,nil,true
                s.huntRoute={first="strike",reason="BUILD",why="The cheaper builder leaves enough Energy for a possible Kick."}
                return "strike","BUILD","HUNT_RESERVE"
            elseif s.energy+gain<s.maximum and s.energy>=s.poolCost then
                s.pooling,s.plan,s.encounterPlan,s.routes,s.planSuperseded=true,nil,nil,nil,true
                return key,"SAVE","KICK_RESERVE"
            end
        end
    end
    return key,reason,detail
end

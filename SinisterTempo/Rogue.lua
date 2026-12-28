local _, ns = ...
local pcall,type,ipairs=pcall,type,ipairs
local energy, combo = Enum.PowerType.Energy, Enum.PowerType.ComboPoints

-- Ascending spell ranks in the Forever spellbook. Only emit a known rank.
local ranks = {
    strike   = {1752, 1757, 1758, 1759, 1760, 8621, 11293, 11294},
    evis     = {2098, 6760, 6761, 6762, 8623, 8624, 11299, 11300, 31016},
    slice    = {5171, 6774},
    shank    = {1329283, 1329549},
    backstab = {53, 2589, 2590, 2591, 8721, 11279, 11280, 11281, 25300},
    ambush   = {8676, 8724, 8725, 11267, 11268, 11269},
    garrote  = {703, 8631, 8632, 8633, 11289, 11290},
    rupture  = {1943,8639,8640,11273,11274,11275},
    cheap    = {1833}, riposte = {14251}, blade = {13877}, rush = {13750}, cold = {14177},
    kick     = {1766,1767,1768,1769},
    evasion  = {5277},
    gouge    = {1776,1777,8629,11285,11286},
    sprint   = {2983,8696,11305},
    feint    = {1966,6768,8637,11303,25302},
    kidney   = {408,8643},
}

-- Never interpret a potentially restricted value until both checks have passed.
-- The only opaque data path is the direct transfer to native bars below.
-- Keep references to the client predicates. Each individual value is
-- tested anew, including repeated reads during the same frame.
local pcall,type=pcall,type
local secret,access,tableAccess=issecretvalue,canaccessvalue,canaccesstable
local function readable(v)
    return secret and not secret(v) and (v==nil or (access and access(v)))
end

local function inspectable(t)
    return readable(t) and type(t) == "table" and canaccesstable and canaccesstable(t)
end

local function get(fn, ...)
    if not fn then return nil end
    local ok, value = pcall(fn, ...)
    if ok and secret and access and not secret(value) and access(value) then return value end
    return nil
end

-- Use the same guarded read for numeric values.
local function getNumber(fn,...)
    if not fn then return end
    local ok,v=pcall(fn,...)
    if ok and secret and access and not secret(v) and access(v) and type(v)=="number" then return v end
end
local function getTable(fn,id)
    if not fn then return end
    local ok,t=pcall(fn,id)
    if ok and secret and access and tableAccess and not secret(t) and access(t) and type(t)=="table" and tableAccess(t) then return t end
end

-- Only a successful query returning no cast confirms the player is idle.
local function idle(fn)
    if not fn then return nil end
    local ok, name = pcall(fn, "player")
    if not ok or not readable(name) then return nil end
    return name == nil
end

local function number(v)
    if readable(v) and type(v) == "number" then return v end
    return nil
end

function ns.IsRogue()
    if WOW_PROJECT_CAMELOT then
        if WOW_PROJECT_ID ~= WOW_PROJECT_CAMELOT then return false end
    else
        local version, _, _, interface = GetBuildInfo()
        if interface ~= 16001 or not version:match("^1%.60%.") then return false end
    end
    local _, class = UnitClass("player")
    if not readable(class) or class == nil then return nil end
    return class == "ROGUE"
end

ns.spellRanks=ranks
local function knownRank(ids)
    local trusted=true
    for i = #ids, 1, -1 do
        local base = ids[i]
        local id = getNumber(C_Spell.GetOverrideSpell, base, 0, true)
        if id~=base then trusted=false end
        if id and id > 0 and id ~= base and get(C_SpellBook.IsSpellKnown, id)==true then
            return id, base, false
        end
        local learned=get(C_SpellBook.IsSpellKnown,base)
        if learned==true then return base,base,trusted end
        if learned~=false then trusted=false end
    end
    return nil,nil,trusted
end

-- Cache node locations, not active ranks. Never use uncommitted talent edits.
local nodesFor,activeConfig
local talentIDs={[1329284]="flash",[14165]="sliceTalent",[14128]="lethality",[13732]="efficient"}
local function talentNodes(id)
    if activeConfig==id and nodesFor then return nodesFor end
    local cfg=get(C_Traits.GetConfigInfo,id)
    if not inspectable(cfg) or not inspectable(cfg.treeIDs) then return end
    local index={}
    for _,tree in ipairs(cfg.treeIDs) do
        local list=get(C_Traits.GetTreeNodes,number(tree))
        if not inspectable(list) then return end
        for _,raw in ipairs(list) do
            local nodeID=number(raw)
            local node=nodeID and get(C_Traits.GetNodeInfo,id,nodeID)
            if inspectable(node) and inspectable(node.entryIDs) and #node.entryIDs==1 then
                local entry=get(C_Traits.GetEntryInfo,id,number(node.entryIDs[1]))
                local definition=inspectable(entry) and number(entry.definitionID)
                local info=definition and get(C_Traits.GetDefinitionInfo,definition)
                local key=inspectable(info) and talentIDs[number(info.spellID)]
                if key then index[key]=nodeID end
            end
        end
    end
    activeConfig,nodesFor=id,index
    return index
end
local function refreshShank(book)
    book.flash,book.sliceTalent,book.lethality,book.efficient=nil,nil,nil,nil
    book.sliceScale,book.critBonus,book.talentsPending=nil,nil,nil
    if C_ClassTalents and C_Traits and not InCombatLockdown() then
        local id=getNumber(C_ClassTalents.GetActiveConfigID)
        local index=id and talentNodes(id)
        if index then
            for key,nodeID in pairs(index) do
                local node=get(C_Traits.GetNodeInfo,id,nodeID)
                local r=inspectable(node) and number(node.activeRank)
                if r and r>=0 and r<=5 and r%1==0 then book[key]=r end
            end
        end
        -- Numeric rank scaling is only used when the live talent text
        -- independently agrees. Base spell costs already include Efficient Strikes.
        local function bonus(spell,rank,phrase,base)
            if not rank or rank<=0 then return end
            local v=get(C_Spell.GetSpellDescription,spell)
            if type(v)~="string" or #v>512 or not v:lower():find(phrase,1,true) then return end
            local pct=tonumber(v:match("(%d+)%%") or "")
            if pct==rank*base and pct<=60 then return pct/100 end
        end
        book.sliceScale=1+(bonus(14165,book.sliceTalent,"duration",15) or 0)
        book.critBonus=bonus(14128,book.lethality,"critical strike damage bonus",10)
    elseif C_ClassTalents and C_Traits then book.talentsPending=true end
    if not book.known.shank then return end
    -- Reserve the maximum bonus when the live rank is unconfirmed.
    local baseGain = book.order.shank == 1329283 and 10 or 20
    book.shankGain = baseGain + 3 * (book.flash or 5)
    book.shankMinGain = baseGain + 3 * (book.flash or 0)
end

function ns.RefreshTalents()
    if ns.book then refreshShank(ns.book) end
end

local watched, watchedKick, requests = nil, nil, {}
local retryDelays = { 0.5, 2 }

local function requestData(id, request)
    request.attempts = request.attempts + 1
    request.pending = true
    C_Spell.RequestLoadSpellData(id)
end

local function retryData(id, request)
    local delay = retryDelays[request.attempts]
    if not delay or request.timer or request.pending then return end
    request.timer = C_Timer.NewTimer(delay, function()
        request.timer = nil
        if requests[id] == request then requestData(id, request) end
    end)
end

function ns.SpellLoaded(id, success)
    if not number(id) or not readable(success) then return false end
    local request = requests[id]
    if not request then return false end
    request.pending = false
    -- Even after the last failure, a late success can refresh the current ID.
    if success == true then return true end
    retryData(id, request)
    return false
end

function ns.RefreshBook()
    secret,access,tableAccess=issecretvalue,canaccessvalue,canaccesstable
    local book = { known = {}, labels = {}, icons = {}, order = {}, rankTrusted={}, sliceAuras = {} }
    ns.book = book
    if IsInInstance then
        local ok,inside,kind=pcall(IsInInstance)
        if ok and readable(inside) and inside==true and readable(kind) and (kind=="party" or kind=="raid") then
            book.instance,book.pve=kind,true
        elseif ok and readable(inside) and inside==false and readable(kind) and kind=="none" then
            book.pve=true
        end
    end
    -- Retain the retry budget only while the same effective ID lacks data.
    local previous = requests
    requests = {}
    if not (C_SpellBook and C_Spell and C_SpellBook.IsSpellKnown) then watched=nil return end
    for key, ids in pairs(ranks) do
        local id, base, trusted = knownRank(ids)
        book.rankTrusted[key]=trusted
        if id then
            book.known[key] = id
            book.order[key] = base
            book.labels[key] = get(C_Spell.GetSpellName, id)
            -- GetSpellTexture returns the effective file ID before the original.
            -- A missing/invalid ID hides the suggestion until spell data loads.
            local fileID = getNumber(C_Spell.GetSpellTexture, id)
            if fileID and fileID>0 then book.icons[key] = fileID end
            if (not book.icons[key] or not book.labels[key]) and C_Spell.RequestLoadSpellData then
                local request = requests[id] or previous[id] or { attempts = 0 }
                requests[id] = request
                if request.attempts == 0 then
                    requestData(id, request)
                else
                    -- A successful notification can precede the texture or name.
                    retryData(id, request)
                end
            end
        end
    end
    for id, request in pairs(previous) do
        if not requests[id] and request.timer then request.timer:Cancel() end
    end
    -- The buff can use its own ID, its rank's ID, or the first rank's ID.
    -- Deduplicate when refreshing the spellbook, outside the combat update loop.
    if book.known.slice then
        local ids = book.sliceAuras
        ids[1] = book.known.slice
        if book.order.slice ~= ids[1] then ids[2] = book.order.slice end
        if ids[1] ~= 5171 and ids[2] ~= 5171 then ids[#ids+1] = 5171 end
    end
    book.boot = get(C_SpellBook.IsSpellKnown, 1329286)
    refreshShank(book)
    ns.RefreshWeapon(book)
    if ns.ApexBook then ns.ApexBook(book) end
    local check = book.known.strike or book.known.backstab
    if watched ~= check and C_Spell.EnableSpellRangeCheck then
        if watched then pcall(C_Spell.EnableSpellRangeCheck, watched, false) end
        if check then pcall(C_Spell.EnableSpellRangeCheck, check, true) end
    end
    watched = check
    if watchedKick ~= book.known.kick and C_Spell.EnableSpellRangeCheck then
        if watchedKick then pcall(C_Spell.EnableSpellRangeCheck, watchedKick, false) end
        if book.known.kick then pcall(C_Spell.EnableSpellRangeCheck, book.known.kick, true) end
    end
    watchedKick = book.known.kick
end

local function mayReadPower(power)
    return C_Secrets and get(C_Secrets.ShouldUnitPowerBeSecret, "player", power) == false
end

local function readSlice(now, ids)
    if not (C_Secrets and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return end
    local unknown = false
    for _, id in ipairs(ids) do
        if get(C_Secrets.ShouldSpellAuraBeSecret, id) ~= false then
            unknown = true
        else
            local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
            if not ok or not readable(aura) then
                unknown = true
            elseif aura ~= nil then
                -- The value was checked above. Only its table and expiration field remain.
                if type(aura)~="table" or not tableAccess or not tableAccess(aura) then return end
                local expires = number(aura.expirationTime)
                if not expires or expires <= 0 then return end
                return math.max(0, expires - now),expires
            end
        end
    end
    if not unknown then return 0 end
end

-- SpellShared 71542 marks isEnabled and isActive NeverSecret, even where
-- timestamps can be secret. Only public flags decide readiness. Optional
-- historical durations need an independent affirmative access check.
local function ready(id,key)
    local cd = getTable(C_Spell.GetSpellCooldown, id)
    if not cd then return end
    local active,enabled=cd.isActive,cd.isEnabled
    if secret(active) or not access(active) or secret(enabled) or not access(enabled) then return end
    if enabled==false then return false end
    if active==true then
        if enabled==true and (key=="blade" or key=="rush" or key=="cold") then ns.MeasureActiveCooldown(key,id,cd) end
        return false,enabled==true
    end
    if enabled==true and active==false then return true end
end

-- For optional cooldowns an explicit lockout rules out the action on
-- its own. Avoid reading two more fields that cannot change that result.
local function optional(s,key)
    local id=s.known[key]
    if not id then return end
    s.cooldownChecks=(s.cooldownChecks or 0)+1
    local status=ready(id,key)
    s.ready[key]=status
    if status==false or not C_Spell.IsSpellUsable then return end
    local ok,usable,low=pcall(C_Spell.IsSpellUsable,id)
    if ok and readable(usable) then s.usable[key]=usable end
    if ok and s.usable[key]~=true and readable(low) then s.low[key]=low end
end

local function check(s, key, cooldown)
    local id = s.known[key]
    if not id then return end
    if C_Spell.IsSpellUsable then
        local ok, usable, low = pcall(C_Spell.IsSpellUsable, id)
        if ok and readable(usable) then s.usable[key] = usable end
        if ok and s.usable[key]~=true and readable(low) then s.low[key] = low end
    end
    if cooldown and (s.usable[key] ~= false or s.low[key]) then
        s.cooldownChecks=(s.cooldownChecks or 0)+1
        local available,cooling=ready(id,key)
        s.ready[key]=available
        if key=="kick" and cooling then s.kickCooldown=true end
    end
end

local function energyCost(id)
    if not id then return end
    local costs=getTable(C_Spell.GetSpellPowerCost,id)
    if not costs then return end
    -- The root check confirmed all three predicates are available. Test
    -- each child separately before using it, including the aura flags.
    local hidden,allowed,tableAccess,type=secret,access,tableAccess,type
    for j=1,#costs do
        local row=costs[j]
        if not hidden(row) and allowed(row) and type(row)=="table" and tableAccess(row) then
            local kind,aura=row.type,row.hasRequiredAura
            if not hidden(kind) and allowed(kind) and kind==energy and not hidden(aura) and allowed(aura) then
                local required=row.requiredAuraID
                if aura or (not hidden(required) and allowed(required) and required==0) then
                    local price=row.minCost
                    if not hidden(price) and allowed(price) and type(price)=="number" then return price end
                    return nil
                end
            end
        end
    end
end

-- Share a single filtered price between the decision, Wait hint and HUD.
function ns.RecheckQuote(s,key)
    s.cost[key]=energyCost(s.known[key])
    s.pricesAt=nil
end
local function minimum(s,key)
    if key=="kick" and s.kickCost then return s.kickCost end
    if s.cost and (s.cost[key] or key=="slice" or (key=="evis" and s.checkedEvis)
        or (s.checkedBuilders and (key=="strike" or key=="backstab"))) then return s.cost[key] end
    if s.pricedKey~=key then
        s.pricedKey,s.minimum=key,energyCost(s.known[key])
    end
    return s.minimum
end

function ns.MarkerCost(s,key,reason)
    if not s.energy or s.energy<0 or not s.maximum or not (s.maximum>0 and s.maximum<math.huge)
        or reason=="CONTROL" or reason=="RANGE" or reason=="GUIDE" or reason=="CONFIRM"
        or reason=="SWITCH" or reason=="POOL" or reason=="SAVE" then return end
    if reason=="WAIT" then return s.waitCost end
    if reason=="PREPARE" then return s.kickCost end
    if s.usable and s.usable[key] and s.known then
        local cost=minimum(s,key)
        if cost and cost<=s.energy then return cost end
    end
end

function ns.BelowMinimum(s,key)
    if not s.energy or s.energy<0 then return false end
    local cost=minimum(s,key)
    return cost and cost<math.huge and cost>s.energy
end

-- Only a reported shortage and a readable minimum can support an Energy hint.
function ns.EnergyNeeded(s, key)
    if not s.low[key] or not s.energy then return end
    local cost=minimum(s,key)
    if cost and cost<math.huge and s.energy>=0 and cost>s.energy then return math.ceil(cost-s.energy),cost end
end

-- The label and optional wake share one estimate. Never substitute a rate
-- when this snapshot already tried to read regeneration and access failed.
function ns.EnergyDelay(s,cost)
    if not (cost and s.energy and s.energy>=0 and s.maximum and s.maximum<math.huge
            and cost<=s.maximum and cost>s.energy) then return end
    local rate=s.regen
    if not rate and not s.regenChecked then rate=getNumber(GetPowerRegen) end
    if rate and rate>0 and rate<math.huge then
        local delay=ns.TickWait(s.model,cost-s.energy) or (cost-s.energy)/rate
        if delay>0 and delay<math.huge then return delay end
    end
end

function ns.ShortFight(cfg, book)
    if cfg.preset == "boss" or cfg.preset == "pack" then return false end
    return cfg.fight == "short" or (cfg.fight == "level" and (cfg.levelDirect or book.order.slice ~= 6774))
end

-- Health may be entirely opaque on Forever. Check the maximum predicate
-- and both return values independently. Never estimate a hidden value.
local function healthFraction(unit)
    if not C_Secrets or get(C_Secrets.ShouldUnitHealthMaxBeSecret,unit)~=false then return end
    local current=getNumber(UnitHealth,unit,false)
    if not current or not (current>0 and current<math.huge) then return end
    local maximum=getNumber(UnitHealthMax,unit)
    if maximum and maximum>=current and maximum<math.huge then return current/maximum,current end
end

-- A target swap alone is not a kill. Retain only the brief opportunity
-- following the observed death of an engaged non-player enemy.
local engaged, chainUntil
ns.ApexHealth=healthFraction
function ns.ResetEncounter(keepChain)
    ns.ResetLifetime()
    ns.DropObservation()
    engaged=nil
    if not keepChain then chainUntil=nil end
end

function ns.ObserveDefeat()
    if engaged and get(UnitIsDeadOrGhost,"target")==true then
        ns.FinishPull(GetTime())
        ns.ResetEncounter(false)
        chainUntil=GetTime()+8
    end
end

local function levelBand(cfg,fraction)
    if cfg.fight~="level" then return end
    if fraction<=0.15 then return "dying" end
    if cfg.levelDirect then return end
    if fraction<=0.35 then return "short" end
    local class=get(UnitClassification,"target")
    if class=="elite" or class=="rareelite" or class=="worldboss" then return "long" end
end

local function creatureKey(environment,snapshot)
    -- A denied identity is final for this snapshot. Do not try a second
    -- GUID read when constructing the learning key or choosing an opener.
    local id
    if snapshot and ns.book.pve then id=snapshot.enemyID else id=ns.PublicCreatureID("target") end
    local level=id and getNumber(UnitLevel,"player")
    if level and level>=1 and level<=100 then return id.."/"..level.."/"..environment end
end

function ns.LevelContext(cfg,snapshot)
    local auto=cfg.adaptive and cfg.fight~="short"
    if cfg.preset~="normal" or (not auto and cfg.fight~="level") or get(UnitIsPlayer,"target")~=false then
        ns.ResetEncounter(false)
        return
    end
    local fraction,health=healthFraction("target")
    if not fraction then ns.ResetEncounter(false) return end
    local band=levelBand(cfg,fraction)
    if not auto then return band,true end
    local now=GetTime()
    if chainUntil and now>=chainUntil then chainUntil=nil end
    local seconds,expiry,typical,environment
    if get(UnitAffectingCombat,"target")==true and get(UnitAffectingCombat,"player")==true then
        engaged=true
        local observed
        seconds,expiry,observed=ns.SampleLifetime(now,fraction)
        -- A forecast that asks the player to stop spending must expire
        -- promptly if damage stops. Duplicate observations never extend it.
        if seconds and seconds<=(chainUntil and 1.1 or 0.75) then
            expiry=math.min(expiry,observed+math.max(0.2,seconds+0.10))
            if now>=expiry then seconds,expiry=nil,nil end
        end
        environment=ns.Environment(ns.book.instance,get(UnitClassification,"target"),get(UnitIsBossMob,"target")==true)
        local key=creatureKey(environment,snapshot)
        local untilTime
        typical,untilTime=ns.BeginPull(key,now,fraction,seconds)
        if untilTime and not seconds then expiry=untilTime end
    else
        ns.ResetEncounter(true)
    end
    local book=ns.book
    if book.order.slice==6774 and not book.instance and not book.level and not (cfg.fight=="level" and cfg.levelDirect) then
        book.level=getNumber(UnitLevel,"player")
    end
    local context,pace=ns.EncounterPlan(cfg,book,band,fraction,seconds,engaged and chainUntil)
    local chain=engaged and chainUntil and cfg.fight=="level" or nil
    if pace=="chain" or (chain and seconds and seconds<=4) then expiry=math.min(expiry or chainUntil,chainUntil) end
    local lead=environment=="field" and ns.LongerNext(cfg) and 2 or ns.CooldownLead()
    local hold,personal=ns.HoldBurst(cfg,environment,seconds,typical,lead)
    local pack=ns.PackReserve and ns.PackReserve(cfg,environment,seconds or typical)
    if pack then hold=true end
    return context,true,pace,expiry,seconds,typical,environment,chain,hold,health,personal,pack
end

local usedDefense,watchGouge
function ns.DefenseSuccess(id)
    if not id or not ns.book then return end
    local k=ns.book.known
    if id==k.gouge then watchGouge=true end
    if id==k.evasion or id==k.sprint or id==k.gouge then usedDefense=true end
end

function ns.ResetDefense(targetChange)
    -- Keep the watch, never the previous target's aura. Every new target
    -- is checked independently until this combat ends.
    if not targetChange then usedDefense,watchGouge=nil,nil end
end

function ns.WatchGouge()
    return watchGouge
end

function ns.Danger(cfg,targetLife)
    if not cfg.survival or cfg.preset~="normal" or cfg.fight~="level" then return end
    local k=ns.book.known
    if not (k.evasion or k.gouge or k.sprint) or get(UnitAffectingCombat,"player")~=true then return end
    local fraction=healthFraction("player")
    local pressure,life,deadline
    if cfg.adaptive then pressure,life,deadline=ns.Pressure(GetTime(),fraction) end
    if not fraction then return end
    if fraction<=0.15 then return 3 end
    if cfg.adaptive and cfg.goal=="safe" and life and targetLife and life+.6<targetLife
        and fraction<=.70 and life<=4.5 then
        return life<=2 and 3.5 or 2.5,deadline,life
    end
    if life and targetLife and life+ns.ReactionFloor(cfg)<targetLife and fraction<=0.50 and life<=2.5 then
        return life<=1.5 and 3.5 or 2.5,deadline,life
    end
    if fraction<=0.25 then return 2 end
    if fraction<=0.35 then return 1 end
    if k.evasion and pressure and fraction<=0.55 then return 0.75,pressure end
    if k.evasion and life and fraction<=0.70 and life<=4 and targetLife and life+ns.ReactionFloor(cfg)<targetLife then
        return 0.85,deadline,life
    end
    if fraction<=0.45 and k.evasion then return 0.5,nil,life end
    return 0,nil,life
end

local function checkDefense(s,book)
    local cfg=s.config
    if not cfg.survival or cfg.preset~="normal" or cfg.fight~="level" then return end
    local id=book.known.gouge
    if watchGouge and id and C_Secrets and C_UnitAuras and get(C_Secrets.ShouldSpellAuraBeSecret,id)==false then
        local aura=get(C_UnitAuras.GetUnitAuraBySpellID,"target",id)
        if inspectable(aura) then
            local expires=number(aura.expirationTime)
            if expires and expires>0 and expires<math.huge then s.gougeEnd=expires end
            s.controlled=not s.gougeEnd or s.gougeEnd>GetTime()
        end
    end
    s.danger,s.pressure,s.playerLife=ns.Danger(cfg,s.lifetime)
    local extra=s.autoScene and s.attackers and s.attackers>0
    if extra and s.danger and s.fightCount and s.fightCount>1 then
        local fraction=healthFraction("player")
        if fraction and s.attackers>=2 and fraction<=.55 and book.icons.evasion and s.danger<.5 then s.danger=.5 end
        if fraction and s.attackers>=2 and fraction<=.22 and s.danger<3 then s.danger=3 end
    end
    if s.autoScene and (s.danger or 0)>0 and (extra or s.pressure) then
        if s.danger>=2 or s.pressure or s.attackers>=2 then s.pressureHold,s.holdBurst=true,true end
    end
    if s.danger==0 then usedDefense=nil end
    s.crowdCheck=s.danger==0.5 or nil
    if s.crowdCheck and not (extra and s.attackers>=2) and not ns.ExtraAttacker() then return end
    -- Only one defensive suggestion per low-health episode after the
    -- player acts. Do not immediately spend a second cooldown.
    if not s.danger or s.danger==0 or usedDefense or s.controlled
        or get(UnitIsPlayer,"target")~=false or get(UnitAffectingCombat,"target")~=true
        or (not extra and get(UnitIsUnit,"targettarget","player")~=true) then return end
    if s.melee==true and book.icons.evasion then
        check(s,"evasion",true)
        if s.ready.evasion and s.usable.evasion then s.defense="evasion" return end
    end
    if s.danger>=2 and s.melee==true and (not extra or get(UnitIsUnit,"targettarget","player")==true) and book.icons.gouge and s.energy
        and not s.gougeBlocked and get(UnitIsBossMob,"target")~=true
        and get(C_Spell.IsSpellInRange,id,"target")==true then
        local class=get(UnitClassification,"target")
        local cost=energyCost(id)
        if (class=="normal" or class=="rare" or class=="trivial") and cost and cost>=0 and cost<=s.energy then
            check(s,"gouge",true)
            if s.ready.gouge and s.usable.gouge then s.defense="gouge" return end
        end
    end
    if s.danger>=3 and book.icons.sprint then
        check(s,"sprint",true)
        if s.ready.sprint and s.usable.sprint then s.defense="sprint" end
    end
end

function ns.ValidTarget()
    local exists=get(UnitExists,"target")
    if exists==false then return false,nil,"absent" end
    if exists~=true then return false,"Target presence is unknown." end
    local hostile=get(UnitCanAttack,"player","target")
    if hostile==false then
        if get(UnitIsDeadOrGhost,"target")==true then return false,nil,"dead" end
        return false
    end
    if hostile~=true then return false,"Cannot confirm whether the target is attackable." end
    local dead=get(UnitIsDeadOrGhost,"target")
    if dead==true then return false,nil,"dead" end
    if dead~=false then return false,"Target health state is unknown." end
    local playerDead=get(UnitIsDeadOrGhost,"player")
    if playerDead==true then return false,"Your character is dead." end
    if playerDead~=false then return false,"Player health state is unknown." end
    local mounted=get(IsMounted)
    if mounted==true then return false,"Dismount to see combat advice." end
    if mounted~=false then return false,"Mount state is unknown." end
    return true
end

function ns.CastBar(value)
    if readable(value) and ((type(value)=="number" and value>0) or
       (type(value)=="string" and value~="")) then return value end
end

-- The seventh channel return and eighth cast return are notInterruptible
-- in Forever 71542. Only an explicit public false permits the reminder.
local function readCast(unit, fn, channel)
    if not fn then return false,nil,"Target cast API is unavailable." end
    local ok, name, _, _, started, ends, _, seventh, eighth, ninth, tenth, eleventh = pcall(fn,unit)
    if not ok then return false,nil,"Target cast state is unknown." end
    local spellID=ninth
    if channel then spellID=eighth end
    spellID=number(spellID)
    if not readable(name) then
        if not spellID or spellID<=0 then return false,nil,"Target cast state is unknown." end
        name=nil
    elseif not name then return nil end
    local flag = eighth
    if channel then flag = seventh end
    if not readable(flag) or flag==nil then return false,nil,"Interruptibility is unknown." end
    local bar=tenth
    if channel then bar=eleventh end
    return flag == false, number(ends), nil, name, spellID,number(started),channel,ns.CastBar(bar)
end

local healing=ns.IsHealingCast

local function casting(unit)
    local ok,ends,note,name,spellID,started,channel,bar=readCast(unit,UnitCastingInfo,false)
    if ok==nil then return readCast(unit,UnitChannelInfo,true) end
    return ok,ends,note,name,spellID,started,channel,bar
end

-- Compare only public data from this target's active cast. A delayed end
-- time does not restart the response clock. No GUIDs enter the history.
function ns.SameStart(previous,channel,eventBar)
    if not previous or previous.channel~=channel then return false end
    if previous.bar and eventBar then return previous.bar==eventBar end
    local _,_,_,name,id,started,kind,bar=casting("target")
    if kind~=channel then return false end
    if previous.bar and bar then return previous.bar==bar end
    if not started or previous.started~=started then return false end
    if previous.id and id then return previous.id==id end
    return name~=nil and previous.name==name
end

-- Retain public tokens only. Revisit active casts, never scan frames.
local plates, candidates={},{}
function ns.IsTrackedPlate(unit)
    return readable(unit) and type(unit)=="string" and plates[unit]==true
end

-- A visible second attacker must be distinct, hostile and targeting the
-- player. Merely counting nearby plates could include bystanders or CC.
-- Confirm a public breakable control on a nearby NPC. This is a veto,
-- never permission to attack another unit. Limit work on crowded pulls.
local breaks={[118]=true,[12824]=true,[12825]=true,[12826]=true,[6770]=true,
    [2070]=true,[11297]=true,[2094]=true,[1776]=true,[1777]=true,[8629]=true,[11285]=true,[11286]=true,
    [3355]=true,[14308]=true,[14309]=true, -- Freezing Trap
    [9484]=true,[9485]=true,[10955]=true, -- Shackle Undead
    [2637]=true,[18657]=true,[18658]=true,[6358]=true} -- Hibernate, Seduction
local function vulnerable(unit,strict)
    if not C_UnitAuras or not C_Secrets then return end
    local list=get(C_UnitAuras.GetUnitAuras,unit,"HARMFUL",12)
    if not inspectable(list) then return end
    local incomplete=strict and #list>=12
    for i=1,math.min(12,#list) do
        local aura=list[i]
        if inspectable(aura) then
            local id=number(aura.spellId)
            if strict and (not id or get(C_Secrets.ShouldSpellAuraBeSecret,id)~=false) then
                incomplete=true
            elseif id and breaks[id] and (strict or get(C_Secrets.ShouldSpellAuraBeSecret,id)==false) then
                local expires=number(aura.expirationTime)
                if not expires or not (expires>0 and expires<math.huge) then return true,nil,id end
                if expires>GetTime() then return true,expires,id end
            end
        elseif strict then incomplete=true end
    end
    if strict and not incomplete then return false end
end

-- An explicit Auto selection authorizes Pack advice only after a fresh
-- second-enemy check. Manual Cleave keeps the older, less restrictive probe.
local function partyOpponent(unit)
    local target=unit.."target"
    if get(UnitIsUnit,target,"player")==true then return true end
    if get(UnitIsPlayer,target)~=true then return false end
    if get(UnitInParty,target)==true then return true end
    local slot=getNumber(UnitInRaid,target)
    return slot and slot>=1 and slot<=40 or false
end
function ns.CoatingControlRisk()
    local risk=vulnerable("target",true)
    if risk~=false then return risk end
    local count=0
    for unit in pairs(plates) do
        count=count+1
        if count>12 then return end
        local hostile=get(UnitCanAttack,"player",unit)
        if hostile==nil then return end
        if hostile then
            local status=vulnerable(unit,true)
            if status~=false then return status end
        end
    end
    return false
end

-- Score only visible enemies already fighting the player or group. A
-- previously leading plate wins a close tie only while it remains eligible.
local priorFocus
local function assess(s)
    s.watchCleave=true
    local count,attackers,n=1,get(UnitIsUnit,"targettarget","player")==true and 1 or 0,0
    if not next(plates) then
        priorFocus=nil
        s.attackers,s.fightCount=attackers,count
        return
    end
    local now=GetTime()
    local score,best,label,kind,deadline,uncertain
    for unit in pairs(plates) do
        n=n+1
        if n>12 then s.crowded=true priorFocus=nil return end
        if get(UnitIsUnit,unit,"target")==false and get(UnitIsVisible,unit)==true
            and get(UnitAffectingCombat,unit)==true and s.known.strike
            and get(C_Spell.IsSpellInRange,s.known.strike,unit)==true and partyOpponent(unit) then
            local profile,id=ns.IdentifyEnemy(unit)
            local clear=vulnerable(unit,true)==false
            if not id or not clear then uncertain=true end
            if id and clear then
                count=count+1
                local onPlayer=get(UnitIsUnit,unit.."target","player")==true
                if onPlayer then attackers=attackers+1 end
                local can,ends,_,name,spell=casting(unit)
                local row=profile and profile.spells and profile.spells[spell]
                local rank,why,expires
                if ends and ends<math.huge and ends>now*1000 then
                    local p=row and row.priority
                    if p=="heal" or healing(name,spell) then rank,why=5,"healing"
                    elseif p=="control" or ns.ControlCast(name,spell) then rank,why=4,"control cast"
                    elseif p=="danger" or spell and ns.db.dangerIDs[spell] then rank,why=4,"dangerous cast" end
                    if rank then
                        expires=ends/1000
                        if can==false then why=why.." (locked)" end
                    end
                end
                if not rank and profile then
                    if profile.role=="healer" then rank,why=3,"healer"
                    elseif profile.role=="caster" then rank,why=2,"caster"
                    elseif onPlayer then rank,why=1,"attacking you" end
                end
                if rank then
                    local total=rank*10000-(expires and math.min(9000,ends-now*1000) or 0)+(unit==priorFocus and 140 or 0)
                    if not score or total>score or total==score and unit<best then
                        local who=profile and profile.name or get(UnitName,unit)
                        if type(who)=="string" and who~="" then best,score,label,kind,deadline=unit,total,who,why,expires end
                    end
                end
            end
        end
    end
    s.attackers=attackers
    if not uncertain then s.fightCount=count end
    s.focusName,s.focusUnit,s.focusKind,s.focusEnd=label,best,kind,deadline
    priorFocus=best
    if deadline then
        s.focusRisk,s.holdBurst=true,true
        s.planExpiry=math.min(s.planExpiry or math.huge,deadline)
    end
    if count>1 then s.planExpiry=math.min(s.planExpiry or math.huge,now+.4) end
end

local function packCheck(s)
    local n,extra=0,false
    for unit in pairs(plates) do
        n=n+1
        if n>12 then s.crowded=true return nil end
        local same=get(UnitIsUnit,unit,"target")
        if same==nil then return nil end
        if same==false then
            local enemy=get(UnitCanAttack,"player",unit)
            if enemy==nil then return nil end
            if enemy then
                if get(UnitExists,unit)~=true or get(UnitIsVisible,unit)~=true then return nil end
                local range=get(C_Spell.IsSpellInRange,s.known.strike,unit)
                if range==nil then return nil end
                if range then
                    if get(UnitIsPlayer,unit)~=false or get(UnitIsDeadOrGhost,unit)~=false then return nil end
                    local controlled=vulnerable(unit,true)
                    if controlled then s.ccRisk=true end
                    if controlled~=false or get(UnitAffectingCombat,unit)~=true or not partyOpponent(unit) then return nil end
                    extra=true
                end
            end
        end
    end
    return extra
end

-- Use a snapshot-local overlay. Never activate a preset or change the
-- player's stored strategy, learning mode, Kick, cooldown or HUD settings.
local function automatic(s,cfg)
    if not cfg.adaptive or cfg.preset~="normal" or cfg.fight=="short" or cfg.held then return cfg end
    local view=setmetatable({cleave=false,blade=false},{__index=cfg})
    local kind=s.environment
    if not kind or not ns.book.pve or not s.valid or s.melee~=true or s.stealth or s.switchOnly then return view end
    if kind=="boss" or kind=="raidBoss" or kind=="dungeonBoss" then
        s.autoScene="autoBoss"
        view.strategy=cfg.bossStrategy~="inherit" and cfg.bossStrategy or cfg.strategy
        if s.known.slice and s.context~="dying" and s.context~="short" and s.pace~="closing" then
            s.short=false
        end
        return view
    end
    s.autoScene="autoSingle"
    if not s.known.blade or not cfg.blade or not s.known.strike then return view end
    s.watchCleave=true
    if get(UnitIsBossMob,"target")~=false or not get(UnitClassification,"target") then
        s.autoScene="autoBlocked"
        return view
    end
    local pack=packCheck(s)
    if pack then
        local risk=s.controlRisk
        if not s.controlChecked then risk=vulnerable("target",true) end
        if risk~=false then pack=nil end
    end
    if pack==nil then s.autoScene="autoBlocked" return view end
    if not pack then return view end
    view.strategy=cfg.packStrategy~="inherit" and cfg.packStrategy or "cleave"
    view.cleave,view.blade=true,true
    s.cleaveWindow,s.autoScene=true,"autoPack"
    if not s.holdBurst then
        s.holdBurst,s.personalHold=ns.HoldBurst(view,kind,s.lifetime,s.typical,ns.CooldownLead())
        s.packReserve=ns.PackReserve and ns.PackReserve(view,kind,s.lifetime or s.typical)
        if s.packReserve then s.holdBurst=true end
    end
    return view
end

function ns.ExtraAttacker(inRangeID)
    local checked,extra=0,nil
    for unit in pairs(plates) do
        checked=checked+1
        if checked>12 then return nil,nil,inRangeID and true or nil end
        if get(UnitIsUnit,unit,"target")==false and get(UnitExists,unit)==true
            and get(UnitIsVisible,unit)==true and get(UnitIsPlayer,unit)==false
            and get(UnitCanAttack,"player",unit)==true and get(UnitIsDeadOrGhost,unit)==false
            and (not inRangeID or get(C_Spell.IsSpellInRange,inRangeID,unit)==true) then
            if inRangeID then
                if vulnerable(unit) then return nil,true end
            end
            if get(UnitAffectingCombat,unit)==true and get(UnitIsUnit,unit.."target","player")==true then
                if not inRangeID then return true end
                extra=true
            end
        end
    end
    return extra
end

function ns.PlateEvent(event,unit)
    if event=="PLAYER_LEAVING_WORLD" then plates,candidates,priorFocus={},{},nil return end
    if not readable(unit) or type(unit)~="string" or not unit:match("^nameplate%d+$") then return false end
    if event=="NAME_PLATE_UNIT_REMOVED" then
        if priorFocus==unit then priorFocus=nil end
        plates[unit],candidates[unit]=nil,nil
    elseif event=="NAME_PLATE_UNIT_ADDED" then
        plates[unit],candidates[unit]=true,true
    elseif plates[unit] then candidates[unit]=true
    else return false end
    return true
end

function ns.RecheckPlates()
    for unit in pairs(plates) do candidates[unit]=true end
end

-- A repeated reading of the same shortage must neither restart the wait
-- nor count the elapsed part against a short cast a second time.
ns.energyGrace=0.02
function ns.RescaleWake(at,oldDelay,newDelay,now)
    local remaining=at-now-ns.energyGrace
    if remaining>0 and oldDelay~=newDelay then
        return now+remaining/oldDelay*newDelay+ns.energyGrace
    end
    return at
end

local function forecastKick(s,previous,now)
    if not s.kickDelay then return end
    if previous and previous.kickWake and previous.kickDelay and s.known==previous.known
        and s.energy==previous.energy and s.maximum==previous.maximum and s.kickCost==previous.kickCost then
        s.kickWake=ns.RescaleWake(previous.kickWake,previous.kickDelay,s.kickDelay,now)
        s.kickEarly=previous.kickEarly
        s.switchForecast=previous.switchForecast
    else
        s.kickWake=now+s.kickDelay+ns.energyGrace
    end
    if s.kickWake>now then s.kickRemaining=math.max(0,s.kickWake-now-ns.energyGrace) end
end

-- In instances, give public group heals a small advantage over a
-- similarly timed single-target cast. Preserve the hard switch deadline.
local healLead={[13857]=350,[15585]=350,[1064]=250,[14900]=250,[15799]=250,[16367]=250,[16588]=150}
local function nearbyHeal(s,id,previous)
    local now,best,score=GetTime()
    local cutoff=now+(s.kickMargin or s.config.margin)+ns.switchTime+(s.kickRemaining or s.kickDelay or 0)+1e-6
    for unit in pairs(candidates) do
        local ok,ends,_,name,spell=casting(unit)
        local exact
        if ok and ends and ends/1000>now and s.autoScene and spell then
            local profile=ns.IdentifyEnemy(unit)
            local ability=profile and profile.spells and profile.spells[spell]
            exact=ability and ability.priority=="heal"
        end
        if not ok or not ends or ends/1000<=now or not (exact or healing(name,spell)) then
            candidates[unit]=nil
        elseif ends/1000>cutoff and (not s.autoScene or vulnerable(unit,true)==false)
            and get(UnitExists,unit)==true and (s.switchOnly or get(UnitIsUnit,unit,"target")==false)
            and get(UnitIsVisible,unit)==true and get(UnitIsPlayer,unit)==false
            and get(UnitCanAttack,"player",unit)==true and get(UnitIsDeadOrGhost,unit)==false
            and get(UnitAffectingCombat,unit)==true and get(C_Spell.IsSpellInRange,id,unit)==true then
            local blocked=ns.Immunity(unit)
            if not (blocked and blocked.kick) then
                -- Prefer the earliest viable heal. Avoid bouncing the label
                -- for small timing corrections, never extend the cutoff.
                local lead=ns.book.instance and s.config.adaptive and spell and
                    (ns.db.dangerIDs[spell] and 500 or healLead[spell]) or 0
                local priority=ends-(unit==previous and 120 or 0)-lead
                if not best or priority<score or (priority==score and (unit==previous or (best~=previous and unit<best))) then
                    local caster=get(UnitName,unit)
                    if type(caster)=="string" and caster~="" then
                        best,score=unit,priority
                        s.switchEnd,s.switchLeft,s.switchName,s.switchUnit=ends/1000,ends/1000-now,caster,unit
                    end
                end
            end
        end
    end
end

local function checkKick(s, id)
    if get(UnitAffectingCombat,"player")~=true then return end
    s.kickMargin=ns.ReactionFloor(s.config)
    if s.config.adaptive and ns.ResponseBudget then s.kickMargin=math.max(s.kickMargin,ns.ResponseBudget("kick") or 0) end
    s.inspectPlates=s.config.kickHeals and next(candidates)~=nil
    if s.inspectPlates then check(s,"kick",true) end
    if s.kickBlocked or get(UnitAffectingCombat,"target")~=true then return end
    local canInterrupt, ends, note, name, spellID,started,channel,bar = casting("target")
    s.kickNote=note
    s.castRead=true
    s.castActive=canInterrupt~=nil and (not ends or ends>GetTime()*1000)
    s.castLocked=canInterrupt==false and not note or nil
    if s.boss then ns.BossCast(s,spellID,name,ends) end
    if canInterrupt then
        -- Cast validity is independent of the optional countdown and forecast.
        if ends and ends/1000<=GetTime() then return end
        local inRange=get(C_Spell.IsSpellInRange,id,"target")
        if inRange==nil then s.kickNote="Kick range is unknown." end
        if inRange~=true then return end
        if not ends and s.config.timers then s.kickNote="Cast end time is unknown." end
        s.interruptible = true
        s.castIdentity={started=started,channel=channel,bar=bar,id=spellID,name=name}
        s.healing=s.castPriority=="heal" or s.bossHeal or s.config.kickHeals and healing(name,spellID)
        s.dangerCast=s.config.adaptive and ((s.castPriority=="danger" or s.castPriority=="control") or (spellID and ns.db.dangerIDs[spellID]) or ns.ControlCast(name,spellID))
        if ends then s.castEnd=ends/1000 end
        if not s.inspectPlates then check(s, "kick", true) end
        if ns.VirtuosoCast then ns.VirtuosoCast(s,spellID) end
        if s.healing then
            if s.kickCooldown then s.healLimit="cooldown"
            elseif s.ready.kick and s.usable.kick==false and s.low.kick==true then
                s.healLimit="energy"
            end
        end
    end
end

-- A miss prompts a fresh snapshot. No spell or caster is inferred.
function ns.MissedAttack(unit,kind)
    return ns.IsTargetUnit(unit) and readable(kind)
        and (kind=="MISS" or kind=="DODGE" or kind=="PARRY" or kind=="IMMUNE")
end

function ns.IsTargetUnit(unit)
    return readable(unit) and unit=="target"
end

function ns.IsPlayerUnit(unit)
    return readable(unit) and unit=="player"
end

function ns.PlayerSuccess(unit,id)
    if readable(unit) and unit=="player" then return number(id) end
end

local function finishKick(s,previousSwitch,previousKick,planning)
    if planning and s.regen and s.regen>0 then
        s.kickCost=s.kickCost or energyCost(s.known.kick)
        s.kickDelay=ns.EnergyDelay(s,s.kickCost)
        forecastKick(s,previousKick,GetTime())
        if s.castEnd then s.castLeft=s.castEnd-GetTime() end
        local delay=s.kickRemaining or s.kickDelay
        if s.groupCast and delay and s.castLeft and s.castLeft>0
            and delay+(s.kickMargin or s.config.margin)>=s.castLeft then s.askKick=true end
    end
    if s.inspectPlates and s.ready.kick and (s.usable.kick or s.kickDelay) then
        nearbyHeal(s,s.known.kick,previousSwitch)
    end
end

-- A failed rear attack is evidence about this target for a few seconds.
-- No facing inference from threat, no unit identifiers and no saved cooldown.
local rearUntil,lastMiss
function ns.ClearFlank()
    rearUntil,lastMiss=nil,nil
end
function ns.FlankMiss(s,key,msg)
    if not s or not s.valid or s.controlled or s.melee~=true or not s.config.flank
        or (key~="backstab" and key~="ambush" and key~="garrote")
        or not readable(msg) or type(msg)~="string" or msg==""
        or not readable(SPELL_FAILED_NOT_BEHIND) or msg~=SPELL_FAILED_NOT_BEHIND then return end
    local now=GetTime()
    if rearUntil and now<rearUntil then return end
    rearUntil=now+((lastMiss and now-lastMiss<12) and 5 or 2)
    lastMiss=now
    return true
end
function ns.FlankSuccess(id)
    if not lastMiss or not id or not ns.book then return end
    local k=ns.book.known
    if id==k.ambush or id==k.garrote or id==k.backstab then ns.ClearFlank() end
end

function ns.Snapshot(previousSwitch,previousKick,powerUpdate)
    secret,access,tableAccess=issecretvalue,canaccessvalue,canaccesstable
    local cfg, book = ns.RotationConfig(), ns.book
    local k = book.known
    -- Let Lua size the hot tables once. Nil still means unknown for every
    -- observation. These are new tables even on consecutive Energy events.
    local s = {config=cfg,known=k,boot=book.boot,hasDagger=book.hasDagger,
        usable={strike=nil,backstab=nil,slice=nil,evis=nil},
        ready={kick=nil,shank=nil,blade=nil,riposte=nil,cold=nil,rush=nil},low={},
        shankGain=book.shankGain,shankMinGain=book.shankMinGain,short=ns.ShortFight(cfg,book),
        valid=nil,pause=nil,stealth=nil,melee=nil,energy=nil,maximum=nil,cp=nil,
        regen=nil,sliceLeft=nil,sliceExpires=nil,context=nil,pace=nil,planExpiry=nil,
        lifetime=nil,typical=nil,environment=nil,chain=nil,holdBurst=nil,targetHP=nil,
        cost=nil,regenChecked=nil,checkedBuilders=nil,checkedEvis=nil,cooldownChecks=nil}
    local missing
    s.valid,s.pause,missing=ns.ValidTarget()
    if not s.valid then
        if missing=="dead" then ns.ObserveDefeat() end
        ns.ResetEncounter(missing=="dead" or missing=="absent")
        -- A confirmed empty or dead target permits exactly one kind of
        -- advice. No player damage or target cast is evaluated in this gap.
        if not (missing and cfg.kickHeals and cfg.kick and k.kick and book.icons.kick
                and next(candidates) and InCombatLockdown() and get(UnitAffectingCombat,"player")==true
                and get(UnitIsDeadOrGhost,"player")==false and get(IsMounted)==false) then return s end
        s.switchOnly=true
    end
    if not C_Spell or not C_SpellBook or not C_SpellBook.IsSpellKnown then
        s.pause="Spellbook data is unavailable."
        s.busy=true
        return s
    end
    if s.valid and book.pve then
        s.enemy,s.enemyID=ns.IdentifyEnemy("target",true)
        if cfg.adaptive then s.boss=s.enemy end
    end
    local record=s.valid and ns.Immunity("target")
    if record then
        s.stunBlocked,s.bleedBlocked,s.poisonBlocked=record.stun,record.bleed,record.poison
        s.kickBlocked,s.gougeBlocked=record.kick,record.gouge
    end
    s.stealth = get(IsStealthed)
    if s.stealth == nil then
        s.pause="Stealth state is unknown."
    else
        local free=idle(UnitCastingInfo)
        if free==nil then s.pause="Player cast state is unknown."
        elseif not free then s.pause="Waiting for your cast to finish."
        else
            free=idle(UnitChannelInfo)
            if free==nil then s.pause="Player channel state is unknown."
            elseif not free then s.pause="Waiting for your channel to finish." end
        end
    end
    if s.pause then s.busy=true return s end
    if s.switchOnly then
        if s.stealth then return s end
        s.inspectPlates=true
        check(s,"kick",true)
    elseif not s.stealth then
        if cfg.preset=="normal" then
            s.context,s.targetHealthRead,s.pace,s.planExpiry,s.lifetime,s.typical,s.environment,s.chain,s.holdBurst,s.targetHP,s.personalHold,s.packReserve=ns.LevelContext(cfg,s)
        elseif engaged or chainUntil or ns.CurrentPull() then ns.ResetEncounter(false) end
        if cfg.fight=="level" and cfg.preset=="normal" and cfg.adaptive and cfg.opener~="builder"
            and (k.cheap or k.ambush or k.garrote) and not InCombatLockdown()
            and get(UnitAffectingCombat,"player")==false and get(UnitAffectingCombat,"target")==false
            and get(UnitIsPlayer,"target")==false then s.prepull=true end
        s.flash=book.flash
        if s.context then
            s.baseShort=s.short
            s.short=s.context~="long" or not k.slice
        end
    end
    if not s.switchOnly then
        if watched then s.melee = get(C_Spell.IsSpellInRange, watched, "target") end
        if cfg.ccguard and book.pve and get(UnitIsPlayer,"target")==false then
            -- Only Auto needs to prove the absence of control. On a
            -- single target, inspect secrecy flags only for recognized IDs.
            local risk,expires,id=vulnerable("target",cfg.autoMode)
            s.controlChecked,s.controlRisk=true,risk
            if risk then
                -- A status icon, never a learned move or a binding.
                local icon=getNumber(C_Spell.GetSpellTexture,id)
                book.icons.control=icon and icon>0 and icon or "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
                s.targetControl,s.controlled,s.controlEnd=id,true,expires
            end
        end
        if cfg.autoMode then
            cfg=automatic(s,cfg)
            s.config=cfg
            if s.autoScene and not s.targetControl then assess(s) end
        end
        if s.targetControl then return s end
        if cfg.flank and rearUntil and rearUntil>GetTime() then
            s.rearBlocked=rearUntil
            s.planExpiry=math.min(s.planExpiry or math.huge,rearUntil)
        end
        if cfg.kick and k.kick and book.icons.kick and not s.stealth then checkKick(s,k.kick) end
        -- Boss mechanics outlive a rejected timing sample. A cast read for
        -- information here can never grant Kick permission.
        if s.boss then
            if not s.stealth and not s.castRead then
                local can,ends,note,name,id=casting("target")
                s.castLocked=can==false and not note or nil
                s.castActive=can~=nil and (not ends or ends>GetTime()*1000)
                ns.BossCast(s,id,name,ends)
            end
            ns.BossAuras(s)
            if s.autoScene then ns.ReadPhase(s,GetTime()) end
            if s.damageImmune then
                -- Only exact, unexpired auras qualify. A cast or a hint
                -- alone cannot stop attacks. Keep self-defense available.
                local icon=getNumber(C_Spell.GetSpellTexture,s.damageImmune)
                book.icons.control=icon and icon>0 and icon or "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
                s.interruptible,s.castIdentity,s.inspectPlates=nil,nil,nil
                s.holdBurst,s.controlEnd=true,s.immuneEnd
                if not s.stealth then checkDefense(s,book) end
                return s
            end
            -- A summon is not a second target. Check all observed plates
            -- and the primary, just as in the automatic multi-enemy path.
            if s.enemyPhase=="adds" and s.autoScene=="autoBoss" and s.melee==true
                and ns.db.blade and k.blade and k.strike and not s.holdBurst then
                s.watchCleave=true
                local safe=s.controlChecked and s.controlRisk==false or not s.controlChecked and vulnerable("target",true)==false
                if safe and packCheck(s) then
                    cfg.cleave,cfg.blade=true,true
                    s.cleaveWindow,s.safeAdds=true,true
                end
                s.planExpiry=math.min(s.planExpiry or math.huge,GetTime()+.4)
            end
            if s.mechanic and not s.bossHeal and not s.safeAdds and s.enemyPhase~="burst" then s.holdBurst=true end
        end
        if s.melee == false and not s.interruptible and not s.inspectPlates then
            if not s.stealth then checkDefense(s,book) end
            return s
        end
        check(s, "strike")
        if not s.rearBlocked and book.hasDagger~=false and (cfg.dagger or not k.strike) then check(s, "backstab") end
    end
    if mayReadPower(energy) then s.energy = getNumber(UnitPower, "player", energy) end
    -- Stealth can also need a one-shot Energy check. Validate capacity
    -- before the opener path skips combo points and all non-opener spells.
    if s.energy then s.maximum = getNumber(UnitPowerMax, "player", energy) end
    -- The usability event can trail a debit. A public minimum may veto a
    -- ready flag, but a price alone can never make an ability usable.
    if s.energy and s.energy>=0 and s.ready.kick and s.usable.kick then
        s.kickCost=energyCost(k.kick)
        if s.kickCost and s.kickCost<math.huge and s.kickCost>s.energy then
            s.usable.kick,s.low.kick=false,true
            if s.healing then s.healLimit="energy" end
        end
    end
    local planningKick=cfg.kickPredict and (s.inspectPlates or ((not cfg.kickHeals or s.healing or s.dangerCast) and s.castEnd and s.interruptible)) and s.ready.kick
        and s.usable.kick==false and s.low.kick and s.energy and s.maximum
    if s.switchOnly then
        if planningKick then s.regenChecked,s.regen=true,getNumber(GetPowerRegen) end
        finishKick(s,previousSwitch,previousKick,planningKick)
        return s
    end
    if s.stealth then
        s.bossTarget=get(UnitIsBossMob,"target")==true
        if get(UnitIsPlayer,"target")==false and cfg.adaptive then
            local kind=ns.Environment(book.instance,get(UnitClassification,"target"),s.bossTarget)
            local key=creatureKey(kind,s)
            s.openerKey=key
            s.earlyThreat=ns.OpeningHistory(key)
            ns.SelectOpener(s,key)
        end
        for _,key in ipairs(ns.OpenerOrder(s)) do
            if ns.OpenerAllowed(s,key) and book.icons[key] then
                check(s,key,true)
                if s.ready[key] and (s.usable[key] or s.low[key]) then break end
            end
        end
        return s
    end

    checkDefense(s,book)
    if s.autoScene and s.interruptible then ns.ReserveKick(s,GetTime()) end
    if mayReadPower(combo) then s.cp = getNumber(GetComboPoints, "player", "target") end
    if k.slice and not s.short then
        s.sliceLeft,s.sliceExpires = readSlice(GetTime(), book.sliceAuras)
        check(s, "slice")
    end
    check(s, "evis")
    -- A very short burst of *only* power notifications may reuse the
    -- optional lockouts and planning prices of a sustained rotation. Live
    -- health, range, resource, CC, casts and usability are still polled.
    -- Never renew the timestamp from a reused value or reuse a positive
    -- readiness flag. A queued non-power event invalidates this path.
    local prior
    if s.sliceLeft and s.sliceLeft>2 and not s.environment and not s.interruptible and not s.controlled
        and s.energy and s.cp and s.maximum and not s.switchLeft then
        local now=GetTime()
        if powerUpdate and powerUpdate.pricesAt and now-powerUpdate.pricesAt<.09 and now>=powerUpdate.pricesAt
            and powerUpdate.known==k and powerUpdate.config==cfg and powerUpdate.cp==s.cp
            and powerUpdate.maximum==s.maximum and s.sliceExpires==powerUpdate.sliceExpires then
            prior=powerUpdate
        end
        s.pricesAt=prior and prior.pricesAt or now
    end
    if prior and prior.ready.riposte==false then s.ready.riposte=false else optional(s,"riposte") end
    -- On a plain sustained rotation the current Energy veto is definitive.
    -- A model can still use future cooldowns, so keep all of its probes.
    local plainRenewal=not s.environment and s.sliceLeft and s.sliceLeft>0 and s.energy and s.maximum and s.maximum>0
    if (s.energy or cfg.assist) and not (plainRenewal and s.boot==false and s.shankGain
        and s.energy+s.shankGain>s.maximum) then
        if prior and prior.ready.shank==false then s.ready.shank=false else optional(s,"shank") end
    end
    if s.context~="dying" and not s.holdBurst then
        if ns.BladeAllowed(cfg) then
            if prior and prior.ready.blade==false then s.ready.blade=false else optional(s,"blade") end
        end
        if cfg.burst and cfg.rush and not (plainRenewal and s.energy>.45*s.maximum) then optional(s,"rush") end
        -- Without a projection, Cold Blood only competes at five points.
        -- Keep the query for unknown points and every modeled encounter.
        if cfg.burst and cfg.cold and (s.cp==5 or not s.cp or s.environment) then optional(s,"cold") end
    end
    local maintaining = s.sliceLeft and s.sliceLeft > 0
    if maintaining and not s.environment then s.snapshotBuilder=ns.Builder(s) end
    local finish = s.cp and k.evis and ns.FinishAt(s)
    if s.context=="dying" and finish and s.cp>=finish and s.usable.evis and ns.BelowMinimum(s,"evis") then
        s.usable.evis,s.low.evis=false,true
    end
    local shortWait = (s.short or not k.slice) and finish and s.cp >= finish and s.low.evis
    local shortBuild=(s.short or not k.slice) and cfg.strategy=="finish" and finish
        and s.cp and (s.cp==finish-1 or s.cp==finish-2) and (s.usable.evis or s.low.evis) and s.maximum and ns.Builder(s)
    local parryBuilder=s.context=="dying" and finish and s.cp<finish and s.melee==true
        and s.ready.riposte and s.usable.riposte and ns.Builder(s)
    if parryBuilder and not (s.usable[parryBuilder]==false and s.low[parryBuilder]) then parryBuilder=nil end
    if s.pace=="closing" and s.cp and s.energy and s.maximum and s.melee==true then
        local builder=ns.Builder(s)
        if builder then s.closeCost=energyCost(k[builder]) end
        if builder=="backstab" and k.strike then s.directCost=energyCost(k.strike) end
        if s.cp>0 and k.evis then s.closeSpend=energyCost(k.evis) end
    end
    if s.energy and (s.closeCost or s.closeSpend or planningKick or maintaining or s.ready.shank or shortWait or shortBuild or parryBuilder or s.ready.rush) then
        s.regenChecked=true
        s.regen = getNumber(GetPowerRegen)
    end
    finishKick(s,previousSwitch,previousKick,planningKick)
    if parryBuilder and s.regen and s.regen>0 then
        local builderCost=energyCost(k[parryBuilder])
        s.cost={[parryBuilder]=builderCost}
        s.checkedBuilders=true
        s.builderDelay=ns.EnergyDelay(s,builderCost)
        if s.builderDelay and get(C_Spell.IsSpellInRange,k.riposte,"target")==true then
            s.cost.riposte=energyCost(k.riposte)
        end
    elseif shortBuild and s.regen and s.regen>0 then
        s.checkedBuilders,s.checkedEvis=true,true
        s.cost={evis=energyCost(k.evis),[shortBuild]=energyCost(k[shortBuild])}
        if shortBuild=="backstab" and k.strike then s.cost.strike=energyCost(k.strike) end
    elseif shortWait and s.regen and s.regen > 0 then
        s.cost = {evis=minimum(s,"evis")}
        s.checkedEvis = true
    elseif maintaining and s.regen and s.regen > 0 then
        local builder = s.snapshotBuilder or ns.Builder(s)
        -- Only future setup prices may be shared. Re-read the primary
        -- builder each time. A changed price invalidates the whole quote.
        local quoted=prior and prior.cost
        local paid
        if quoted and builder and builder==prior.snapshotBuilder and quoted[builder] then
            paid=energyCost(k[builder])
            if paid~=quoted[builder] then quoted=nil else s.quoteBuilder=builder end
        else quoted=nil end
        s.cost = {slice=quoted and quoted.slice or energyCost(k.slice),strike=nil,backstab=nil,evis=nil}
        -- During the final reserve, only a fully funded spare builder
        -- can affect the decision. No damage cooldown is considered.
        local reserve = s.cp and s.cp>0 and s.sliceLeft<=2
        -- Keep prices comparable just below the cap threshold too.
        -- The planner still requires a cap within two actions to spend.
        if reserve and (s.sliceLeft<=1+cfg.margin or not s.usable.slice or not s.maximum
           or s.energy+(2+ns.renewalSlack)*s.regen<s.maximum or s.cp>=ns.FinishAt(s)) then return s end
        s.checkedBuilders = true
        if builder then s.cost[builder] = paid or energyCost(k[builder]) end
        if builder == "backstab" and k.strike then
            s.cost.strike = quoted and quoted.strike or energyCost(k.strike)
        end
        if reserve then return s end
        -- Skip cost tables for known unavailable cooldowns. An unknown
        -- cooldown can still require a cost check for a client suggestion.
        if k.blade and ns.BladeAllowed(cfg) and s.ready.blade ~= false and s.usable.blade ~= false then
            s.cost.blade = energyCost(k.blade)
        end
        if k.riposte and s.ready.riposte ~= false and s.usable.riposte ~= false then
            s.cost.riposte = energyCost(k.riposte)
        end
        if finish and (s.cp >= finish or (s.cp >= finish-2 and
           (s.cost.blade or s.cost.riposte or cfg.strategy=="finish" or (s.ready.shank and s.boot)
             or (builder=="backstab" and s.cost.strike)))) then
            s.checkedEvis = true
            s.cost.evis = quoted and quoted.evis or energyCost(k.evis)
        end
    end
    if s.environment and s.melee==true and s.config.adaptive and not s.controlled then
        ns.CheckThreat(s)
        if s.ready.blade and s.usable.blade and k.strike and ns.BladeAllowed(cfg) then
            s.watchCleave=true
            if s.autoScene=="autoPack" then
                -- Range can change without a nameplate or aura event.
                s.planExpiry=math.min(s.planExpiry or math.huge,GetTime()+.4)
            elseif not s.autoScene then
                s.cleaveWindow,s.ccRisk,s.crowded=ns.ExtraAttacker(k.strike)
            end
            if s.ccRisk or s.crowded then s.ready.blade,s.usable.blade=false,false end
        elseif cfg.survival and (cfg.layoutMode=="apex" or cfg.layoutMode=="compact") then
            s.crowdCheck=true
            s.extraRisk=ns.ExtraAttacker()
        end
        if cfg.kick and cfg.kickPredict and k.kick and not s.interruptible and not s.kickBlocked and not s.castActive
            and (s.short or (s.sliceLeft and s.sliceLeft>5)) and not s.switchLeft and not s.defense and s.context~="dying"
            and (not s.lifetime or s.lifetime>=1.5) then
            local now=GetTime()
            local due,label,period=ns.ExpectedThreat(now)
            if s.autoScene and s.enemyID and ns.BestiaryThreat then
                local threat=ns.BestiaryThreat(now,s)
                if threat and (not due or threat.due<due) then
                    due,label,period=threat.due,threat.kind,threat.period
                    s.huntReserve=threat.id
                end
            end
            if due and due-now>0.850001 then
                s.planExpiry=math.min(s.planExpiry or due,due-.85)
            end
            if due and get(C_Spell.IsSpellInRange,k.kick,"target")==true then
                check(s,"kick",true)
                if s.ready.kick and s.usable.kick then
                    local reserve=energyCost(k.kick)
                    if reserve and reserve>0 and s.energy and reserve<=s.energy then
                        s.threatDelay,s.threatCost,s.threatPeriod=math.max(0,due-now),reserve,period
                    end
                    if s.threatCost and due-now<=.850001 then
                        s.poolCost,s.poolAt,s.poolLabel=reserve,due,label
                        if s.autoScene then
                            s.huntStrike=k.strike and s.usable.strike and ready(k.strike,"strike")
                            s.huntCost={}
                            for _,move in ipairs({"strike","backstab","evis"}) do
                                if k[move] and s.usable[move] then s.huntCost[move]=energyCost(k[move]) end
                            end
                            if not s.regenChecked then s.regenChecked,s.regen=true,getNumber(GetPowerRegen) end
                        end
                        s.planExpiry=math.min(s.planExpiry or (due+.15),due+.15)
                    end
                end
            end
        end
    end
    if cfg.goal=="safe" and cfg.survival and s.short and s.danger and s.danger>0
        and k.gouge and not s.gougeBlocked then
        local cost=energyCost(k.gouge)
        if cost and s.maximum and cost>0 and cost<=s.maximum then s.escapeCost=cost end
    end
    if s.boss or s.extraRisk or s.threatWarning or s.groupCast or s.crowded or s.ccRisk then ns.RaidPlan(s,GetTime()) end
    if s.safeAdds then
        s.ready.cold,s.ready.rush,s.usable.cold,s.usable.rush=false,false,false,false
    elseif s.mechanic and not s.bossHeal and s.enemyPhase~="burst" then
        s.holdBurst=true
        s.ready.blade,s.ready.cold,s.ready.rush=false,false,false
        s.usable.blade,s.usable.cold,s.usable.rush=false,false,false
    end
    if ns.apex and ns.apex.untilTime and ns.apex.ttd and ns.apex.ttd<=5 and ns.apex.untilTime>GetTime()
        and cfg.survival and (cfg.layoutMode=="apex" or cfg.layoutMode=="compact") then
        s.planExpiry=math.min(s.planExpiry or math.huge,ns.apex.untilTime)
    end
    if s.environment then ns.ReadForecast(s,energyCost,ready) end
    return s
end

-- A single optional alternative above the HUD. Check after the primary
-- decision so a control, interrupt, finisher or defense gets the whole HUD.
local function utilityReady(s,key)
    local id=s.known[key]
    if not id or not ns.book.rankTrusted[key] or not ns.book.icons[key] or not ns.book.labels[key]
        or ready(id,key)~=true or get(C_Spell.IsSpellUsable,id)~=true
        or get(C_Spell.IsSpellInRange,id,"target")~=true then return end
    local price=energyCost(id)
    if price and price>0 and price<=s.energy then return key end
end
function ns.UtilityAdvice(s,reason)
    if not s.config.utility or not ns.book.pve or not s.valid or s.melee~=true or s.stealth
        or (reason~="BUILD" and reason~="WAIT") or s.controlled or s.defense or s.mechanic
        or s.interruptible or s.switchLeft or s.askKick or s.castEnd or s.pooling or s.poolAt
        or s.ccRisk or s.crowded or s.groupCast or s.extraRisk or s.confirmEnergy or s.rearBlocked
        or not s.energy or not s.maximum or not (s.energy>0 and s.energy<=s.maximum)
        or not s.cp or s.cp<0 or s.cp>=ns.FinishAt(s) or s.cp%1~=0
        or get(UnitIsPlayer,"target")~=false or get(UnitAffectingCombat,"player")~=true
        or get(UnitAffectingCombat,"target")~=true or get(UnitIsUnit,"targettarget","player")~=true then return end
    local group=get(IsInGroup)
    if group==true and s.known.feint and C_Secrets then
        if get(C_Secrets.ShouldUnitThreatStateBeSecret,"player","target")~=false then return end
        local rank=getNumber(UnitThreatSituation,"player","target")
        if rank==2 or rank==3 then return utilityReady(s,"feint") end
    elseif group==false and not ns.book.instance and s.known.kidney and s.cp>0 and not s.stunBlocked
        and get(UnitIsBossMob,"target")==false and get(UnitClassification,"target")=="normal" then
        local hp=healthFraction("target")
        if not hp or hp>.25 or not UnitCreatureType then return end
        -- The second return is a culture-independent creature type ID.
        local ok,_,kind=pcall(UnitCreatureType,"target")
        if ok and number(kind)==7 then return utilityReady(s,"kidney") end
    end
end

-- Only accept an independently available, learned offensive recommendation.
-- Do not silently re-enable a cooldown the player has chosen to save.
function ns.ClientChoice(s)
    if not s.config.assist or not C_AssistedCombat or get(C_AssistedCombat.IsAvailable) ~= true then return end
    local id = getNumber(C_AssistedCombat.GetNextCastSpell, false)
    if not id or id <= 0 then return end
    for key, knownID in pairs(s.known) do
        if knownID == id and ns.AcceptClient(s, key) then return key end
    end
end

-- Opaque resources go directly to the native bars. The optional
-- interpolation mode is selected from public observations in Display.
-- No value is retained or obtained back from a widget for decision-making.
local function drawPoints(pips)
    local amount = GetComboPoints("player", "target")
    for i = 1, 5 do pips[i]:SetValue(amount) end
end

local function drawEnergy(bar, interpolation,power,maximum)
    bar:SetMinMaxValues(0, maximum or UnitPowerMax("player", energy))
    if interpolation then
        bar:SetValue(power or UnitPower("player", energy), interpolation)
    else
        bar:SetValue(power or UnitPower("player", energy))
    end
end

function ns.DrawResources(pips, bar, interpolation,skipPoints,same,power,maximum)
    local ok=same
    if not same then
        ok=not skipPoints and GetComboPoints~=nil and pcall(drawPoints,pips)
        for i=1,5 do pips[i]:SetShown(ok) end
    end
    local shown = false
    if UnitPower and UnitPowerMax then
        shown = pcall(drawEnergy, bar, interpolation,power,maximum)
        if not shown and interpolation then shown = pcall(drawEnergy, bar,nil,power,maximum) end
    end
    bar:SetShown(shown)
    return ok, shown
end

local _,ns=...
local min,max,abs=math.min,math.max,math.abs
local function plain(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end
local function number(v,lo,hi)
    return plain(v) and type(v)=="number" and v>=lo and v<=hi and v or nil
end
local function read(f,...)
    if not f then return nil end
    local ok,v=pcall(f,...)
    if ok and plain(v) then return v end
    return nil
end
local function tableOK(t)
    return plain(t) and type(t)=="table" and canaccesstable and canaccesstable(t)
end
local function median(v)
    local c={}
    for i,n in ipairs(v) do c[i]=n end
    table.sort(c)
    return (c[math.floor((#c+1)/2)]+c[math.ceil((#c+1)/2)])/2
end
local function push(t,n,limit)
    if #t>=limit then table.remove(t,1) end
    t[#t+1]=n
end
local last,chain,swings,cd,clock,transitions
local function reset()
    last,chain,swings,cd=nil,nil,{},{}
    transitions={}
    clock={kills=0,seconds=0,returns=0,gap=0,finishers=0}
end
reset()
function ns.ResetMomentum()
    reset()
    local db=ns.db
    local old=db.dangerIDs
    db.dangerIDs={}
    if type(old)=="table" then
        local n=0
        for k,v in pairs(old) do
            if type(k)=="number" and k>=1 and k<100000000 and k%1==0 and v==true then
                db.dangerIDs[k]=true
                n=n+1
                if n==32 then break end
            end
        end
    end
end
function ns.DangerCommand(arg)
    local ids=ns.db.dangerIDs
    local list={}
    for id in pairs(ids) do list[#list+1]=id end
    table.sort(list)
    if arg=="" then
        print("Priority spell IDs   "..(#list>0 and table.concat(list,", ") or "None"))
        return print("/stempo danger SPELLID   Remove with /stempo danger SPELLID off")
    end
    local id,mode=arg:match("^(%d+)%s*(%a*)$")
    id=tonumber(id)
    if not id or id<1 or id>=100000000 or (mode~="" and mode~="off") then return print("Invalid priority spell ID.") end
    if mode=="off" then ids[id]=nil
    elseif #list<32 or ids[id] then ids[id]=true
    else return print("Remove a priority spell first. Limit 32.") end
    ns.SettingsChanged("dangerIDs")
    print(("Priority spell %d   %s"):format(id,ids[id] and "On" or "Off"))
end

-- A repeating short-to-long outdoor route can justify holding burst a
-- little earlier. Only trust the three most recent matching departures.
local function followsLonger(key)
    local nextKey,n=nil,0
    for i=#transitions,1,-1 do
        local t=transitions[i]
        if t.from==key then
            if not t.longer or (nextKey and nextKey~=t.to) then return end
            n,nextKey=n+1,t.to
            if n==3 then return true end
        end
    end
end
function ns.LongerNext(cfg)
    local a=ns.CurrentPull()
    return cfg.fight=="level" and cfg.goal=="xp" and cfg.adaptive and (cfg.burst or cfg.cleave)
        and a and not a.mixed and a.longerNext
end

-- A next target is only a scenario. Use consecutive complete outdoor pulls
-- of the same creature, level and loadout, with no intervening target sample.
function ns.MomentumStart(a,now)
    local prior=last
    last=nil
    if not a.full or not a.key or not a.key:match("/field$") then chain,transitions=nil,{} return end
    local dt=prior and now-prior.at
    if dt and dt>=0 and dt<=8 then
        a.predecessor=prior
    elseif prior then
        transitions={}
    end
    a.longerNext=followsLonger(a.key)
    if not chain or chain.key~=a.key or not a.predecessor or prior.key~=a.key then
        chain={key=a.key,gaps={},lives={},health={}}
        return
    end
    if prior.trial then prior.trial.cycle=prior.life+dt if ns.ClearOpenerCache then ns.ClearOpenerCache() end end
    clock.gap,clock.returns=clock.gap+dt,clock.returns+1
    push(chain.gaps,dt,7)
    if #chain.gaps>=3 and #chain.lives>=3 and #chain.health>=3 then
        local life,hp=median(chain.lives),median(chain.health)
        local gap=median(chain.gaps)
        if abs(prior.life-life)<=max(1,life*.4) and abs(dt-gap)<=max(1,gap*.6) then
            a.nextPull={gap=gap,life=life,hp=hp,count=#chain.gaps}
        end
    end
end
function ns.MomentumEnd(a,now)
    if not chain or chain.key~=a.key or not a.full or not a.startHP or a.mixed then
        last,chain,transitions=nil,nil,{}
        return
    end
    local life=now-a.time
    local before=a.predecessor
    if before then
        push(transitions,{from=before.key,to=a.key,
            longer=before.key~=a.key and life>=max(12,before.life*1.6)},24)
    end
    clock.kills,clock.seconds=clock.kills+1,clock.seconds+life
    if a.spend then clock.finishers=(clock.finishers or 0)+1 end
    push(chain.lives,life,7)
    push(chain.health,a.startHP,7)
    last={at=now,life=life,key=a.key,trial=a.cycleTrial}
end
function ns.CycleStats() return clock end
function ns.MomentumReport()
    local c=clock
    print(("Outdoor fights   %d complete   %.1fs fighting   %.1fs between %d repeated pulls"):format(
        c.kills,c.seconds,c.gap,c.returns))
    if c.returns>0 then
        print(("Matched return   %.1fs mean   Combat pace %.1f kills per combat minute"):format(
            c.gap/c.returns,60*c.kills/c.seconds))
    end
    local r=c.plan
    if r then
        print(("Last two-pull estimate   %.1fs fight + %.1fs gap + %.1fs next   %.1fs total   %.0f Energy at next pull"):format(
            r.current,r.gap,r.next,r.total,r.energy))
        if r.saved and r.saved>0 then print(("Estimated time saved %.2fs across two pulls"):format(r.saved)) end
    else print("Waiting for comparable outdoor pulls with readable health and Energy.") end
    if c.swings then print(c.swings) end
    if c.kills>0 then print(("First spender observed in %d of %d outdoor kills"):format(c.finishers or 0,c.kills)) end
end

local active={blade=true,rush=true,cold=true}
function ns.MeasureCooldown(key,id,info)
    if not active[key] or not id or not tableOK(info) or not plain(info.isActive)
        or info.isActive~=true or not plain(info.isEnabled) or info.isEnabled~=true then return end
    return ns.MeasureActiveCooldown(key,id,info)
end
-- Internal fast path. Both callers checked the cooldown table and its
-- two public active/enabled flags for this exact combat snapshot.
function ns.MeasureActiveCooldown(key,id,info)
    if not active[key] or not C_Secrets or not plain(info.isOnGCD) or info.isOnGCD~=false then return end
    if read(C_Secrets.ShouldSpellCooldownBeSecret,id)~=false then return end
    -- Only an explicitly public, non-GCD duration with ordinary playback rate.
    if number(info.modRate,1,1)~=1 then return end
    local duration=number(info.duration,10,1800)
    if duration then cd[key]=duration end
end
function ns.MomentumEvent(event,arg,second)
    if event=="PLAYER_SWING" then
        local types=Enum.PlayerSwingType
        if not types or not ns.db.enabled or not plain(second) or not number(arg,.1,10) then
            swings={}
            return true
        end
        local key=second==types.MainHand and "main" or second==types.OffHand and "off"
        if not key then return end
        local now=GetTime()
        local prev=swings[key]
        local confirmed=prev and abs(prev.at-now)<=.18 and abs(prev.period-arg)<=.12
        if prev and prev.confirmed then
            if key=="main" then ns.PulseClock("main",now-prev.at) else ns.OffClock(now-prev.at) end
        end
        swings[key]={period=arg,at=now+arg,confirmed=confirmed}
        return true
    elseif event=="UNIT_ATTACK_SPEED" or event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED"
        or event=="PLAYER_DEAD" or event=="ADDON_RESTRICTION_STATE_CHANGED" then swings={} end
    if event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LEAVING_WORLD"
        or event=="PLAYER_LEVEL_UP" or event=="TRAIT_CONFIG_UPDATED" or event=="PLAYER_TALENT_UPDATE"
        or event=="PLAYER_SPECIALIZATION_CHANGED" or event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_DEAD" then
        last,chain,swings,cd=nil,nil,{},{}
        transitions={}
        local a=ns.CurrentPull()
        if a then a.longerNext,a.predecessor=nil,nil end
        clock.swings,clock.plan=nil,nil
    end
end
function ns.CheckThreat(s)
    if s.environment~="party" and s.environment~="raid" and s.environment~="dungeonBoss"
        and s.environment~="raidBoss" then return end
    if not C_Secrets or read(C_Secrets.ShouldUnitThreatStateBeSecret,"player","target")~=false then return end
    local v=number(read(UnitThreatSituation,"player","target"),0,3)
    if not v or v%1~=0 then return end
    s.threatRank=v
    if v>=2 and read(UnitIsUnit,"targettarget","player")==true then
        s.threatWarning=true
        if s.config.goal=="safe" then
            s.holdBurst=true
            s.ready.blade,s.ready.rush,s.ready.cold=false,false,false
            s.usable.blade,s.usable.rush,s.usable.cold=false,false,false
        end
    end
end
function ns.MomentumContext(s,now)
    local a,m=ns.CurrentPull(),s.model
    if a and a.full and not a.startHP and a.drops==0 and s.targetHP and a.hp>0 then
        a.startHP=s.targetHP/a.hp
    end
    if s.holdBurst and s.environment=="field" and ns.LongerNext(s.config) then s.saveForNext=true end
    if not m then return end
    if a and not a.mixed and s.environment=="field" and ns.Goal(s)=="xp"
        and a.nextPull and a.startHP and abs(a.nextPull.hp-a.startHP)<=.12*a.startHP then
        s.nextPull=a.nextPull
    end
    if next(cd) and C_Secrets then
        for key,d in pairs(cd) do
            local id=s.known[key]
            if id and read(C_Secrets.ShouldSpellCooldownBeSecret,id)==false then
                s.cooldownDurations=s.cooldownDurations or {}
                s.cooldownDurations[key]=d
            end
        end
    end
    local function when(hand,speed)
        local v=swings[hand]
        if v and v.confirmed and speed and abs(v.period-speed)<.12 and v.at>now and v.at-now<=v.period then return v.at-now end
    end
    s.swingDelay,s.offDelay=when("main",m.speed),when("off",m.offSpeed)
    if s.swingDelay and s.melee and C_SwingTimer and Enum.PlayerSwingType
        and read(C_SwingTimer.IsTargetWithinSwingRange,Enum.PlayerSwingType.MainHand)==true then
        if m.tickDelay then s.tickFirst=m.tickDelay<s.swingDelay end
    else s.swingDelay=nil end
    if s.offDelay and (not s.melee or not C_SwingTimer or not Enum.PlayerSwingType or not Enum.PlayerSwingType.OffHand
        or read(C_SwingTimer.IsTargetWithinSwingRange,Enum.PlayerSwingType.OffHand)~=true) then s.offDelay=nil end
end
function ns.MomentumResult(s)
    local p=s.encounterPlan
    if p and p.chain then clock.plan=p.chain end
    if s.swingDelay then
        clock.swings=("Last swing estimate   Main %.2fs%s%s"):format(s.swingDelay,
            s.offDelay and ("   Off hand %.2fs"):format(s.offDelay) or "",
            s.tickFirst~=nil and (s.tickFirst and "   Energy tick first" or "   Swing before Energy tick") or "")
    end
end

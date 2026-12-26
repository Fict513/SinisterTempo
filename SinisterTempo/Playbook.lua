-- An optional, per-character record of complete pulls. The primary action
-- remains the engine's decision. These comparisons only supply a second line.
local _,ns=...
local fmt,abs,min,max,floor,ceil=string.format,math.abs,math.min,math.max,math.floor,math.ceil
local limit,minimum,retention=128,6,21*86400
local saved,run,prior,opening,traits,rejected,lastReason,cache,lastFinish
local moves={"strike","backstab","shank","slice","evis","cheap","ambush","garrote","blade","rush","cold","riposte","kick"}
local actions={strike="Sinister Strike",backstab="Backstab",evis="Eviscerate",slice="Slice and Dice",
    cheap="Cheap Shot",ambush="Ambush",garrote="Garrote",early="early",late="delayed",
    reserve="reserve",spend="spend",single="single target",cleave="Blade Flurry",plain="no stealth"}
local axes={"builder","spender","opener","timing","policy","style"}
local labels={builder="First builder",spender="First spender",opener="Opener",timing="Burst timing",
    policy="Last Energy",style="Single vs cleave"}
local values={
    builder={strike=true,backstab=true,none=true},spender={evis=true,slice=true,none=true},
    opener={cheap=true,ambush=true,garrote=true,plain=true},timing={early=true,late=true,none=true},
    policy={reserve=true,spend=true,none=true},style={single=true,cleave=true,none=true}}
local function numeric(x,lo,hi)
    return type(x)=="number" and x>=lo and x<=hi
end
local function integer(x,lo,hi)
    return numeric(x,lo,hi) and x%1==0
end
local function public(x)
    return issecretvalue and not issecretvalue(x) and canaccessvalue and canaccessvalue(x)
end
local function readable(t)
    return public(t) and type(t)=="table" and canaccesstable and canaccesstable(t)
end
local function read(fn,...)
    if not fn then return end
    local ok,value=pcall(fn,...)
    if ok and public(value) then return value end
end
local function clock()
    local now=read(GetServerTime or time)
    if integer(now,1,1e11) then return now end
end
local function fresh(row,now)
    return now and integer(row.date,now-retention,now)
end
-- Record committed nodes, including selected choice entries. Do this only
-- outside combat on configuration changes. A partial tree is not a match.
local function tree()
    if not C_ClassTalents and not C_Traits then return "0" end
    if not C_ClassTalents or not C_Traits or InCombatLockdown() then return end
    local id=read(C_ClassTalents.GetActiveConfigID)
    if not integer(id,1,1e9) then return end
    local cfg=read(C_Traits.GetConfigInfo,id)
    if not readable(cfg) or not readable(cfg.treeIDs) or #cfg.treeIDs<1 or #cfg.treeIDs>8 then return end
    local stamp={}
    for _,t in ipairs(cfg.treeIDs) do
        if not public(t) or not integer(t,1,1e9) then return end
        local nodes=read(C_Traits.GetTreeNodes,t)
        if not readable(nodes) or #nodes>512 then return end
        for _,key in ipairs(nodes) do
            if not public(key) or not integer(key,1,1e9) then return end
            local node=read(C_Traits.GetNodeInfo,id,key)
            if not readable(node) or not public(node.activeRank) or not integer(node.activeRank,0,100) then return end
            if node.activeRank>0 then
                local entry=node.activeEntry
                if not readable(entry) or not public(entry.entryID) or not integer(entry.entryID,1,1e9) then return end
                stamp[#stamp+1]=table.concat({key,entry.entryID,node.activeRank},".")
                if #stamp>100 then return end
            end
        end
    end
    table.sort(stamp)
    return #stamp>0 and table.concat(stamp,".") or "0"
end
local options={"dagger","autoFinish","levelDirect","burst","cleave","rush","cold","blade","kick",
    "kickPredict","kickHeals","survival"}
local modes={level=1,long=2,xp=1,dps=2,safe=3,balanced=1,finish=2,cleave=3,
    auto=1,cheap=2,ambush=3,garrote=4,builder=5}
local function signature(c)
    local b=ns.book
    local lv=read(UnitLevel,"player")
    if not c.enabled or not c.adaptive or c.preset~="normal" or c.fight=="short" or c.held
        or not traits or not b or b.talentsPending or not integer(lv,1,100) or not integer(b.weaponID,1,1e9)
        or not integer(b.offhandID or 0,0,1e9) or not b.known or not b.known.strike then return end
    -- A protected off-hand result is not evidence of an empty slot.
    if not GetInventoryItemID then return end
    local ok,off=pcall(GetInventoryItemID,"player",17)
    if not ok or not public(off) or (off or 0)~=(b.offhandID or 0) then return end
    local id={lv,b.weaponID,b.offhandID or 0,b.boot and 1 or 0,(b.flash or -1)+1,
        (b.lethality or -1)+1,(b.efficient or -1)+1,(b.sliceTalent or -1)+1,
        modes[c.fight],modes[c.goal],modes[c.strategy],modes[c.opener],c.threshold,floor(c.margin*10+.5)}
    for _,k in ipairs(options) do id[#id+1]=c[k] and 1 or 0 end
    for _,k in ipairs(moves) do id[#id+1]=b.known[k] or 0 end
    return table.concat(id,".").."/"..traits
end
local environments={field=true,elite=true,party=true,raid=true,boss=true,dungeonBoss=true,raidBoss=true}
local function enemy(key)
    if type(key)~="string" or #key>40 then return end
    local id,level,kind=key:match("^(%d+)/(%d+)/(%a+)$")
    if environments[kind] and integer(tonumber(id),1,1e9) and integer(tonumber(level),1,100) then
        return id,level,kind
    end
end
local function validSetup(id,level)
    if type(id)~="string" or #id>3000 then return end
    local fixed,ranks=id:match("^(%d[%d%.]*)/(%d[%d%.]*)$")
    if not fixed or fixed:match("^(%d+)%.")~=level or id:find("..",1,true) or id:find("./",1,true)
        or id:sub(-1)=="." then return end
    local n=0
    for value in fixed:gmatch("%d+") do
        n=n+1
        local upper=n>=15 and n<15+#options and 1 or n>=4 and n<=14 and 6 or 1e9
        if not integer(tonumber(value),0,upper) then return end
    end
    if n~=14+#options+#moves then return end
    if ranks=="0" then return true end
    n=0
    for value in ranks:gmatch("%d+") do
        n=n+1
        if not integer(tonumber(value),1,n%3==0 and 100 or 1e9) then return end
    end
    return n<=300 and n%3==0
end
-- Rebuild a whitelist of primitive fields. Neither a display string nor a
-- runtime object can survive a reload. Only health bands and net percentage
-- loss are retained. There are no raw health totals, GUIDs or cast logs.
local function restore(x,now)
    if type(x)~="table" or not fresh(x,now) then return end
    local _,level=enemy(x.enemy)
    if not level or not validSetup(x.setup,level)
        or not integer(x.level,1,100) or not integer(x.pack,0,1)
        or not integer(x.energy,0,100) or not integer(x.max,1,1000) or not integer(x.points,0,5)
        or not integer(x.health,0,10) or not integer(x.fresh,9,10)
        or not integer(x.cp,0,5) or not numeric(x.seconds,1,180) or not numeric(x.loss,-100,100)
        or not integer(x.cooldown,0,7) or not integer(x.startCD,0,7)
        or x.gap~=nil and not numeric(x.gap,0,30) or x.dps~=nil and not numeric(x.dps,.01,1e10)
        or x.close~=nil and (x.close~="evis" and x.close~="strike" and x.close~="backstab" or type(x.quick)~="boolean")
        or x.close=="evis" and not integer(x.closeCP,1,5) or x.close~="evis" and x.closeCP~=nil
        or x.close==nil and x.quick~=nil then return end
    local r={date=x.date,enemy=x.enemy,setup=x.setup,level=x.level,pack=x.pack,energy=x.energy,max=x.max,
        points=x.points,health=x.health,fresh=x.fresh,cp=x.cp,seconds=x.seconds,loss=x.loss,
        gap=x.gap,dps=x.dps,close=x.close,closeCP=x.closeCP,quick=x.quick,cooldown=x.cooldown,startCD=x.startCD}
    for _,k in ipairs(axes) do
        if not values[k][x[k]] then return end
        r[k]=x[k]
    end
    if r.builder=="none" or r.energy>floor(r.max/10+.5)
        or (r.spender=="none")~=(r.cp==0) or (r.timing=="none")~=(r.cooldown==0)
        or (r.style~="none" and (r.pack==0 or r.startCD%2==0))
        or (r.style=="cleave")~=(r.pack==1 and r.cooldown%2==1) then return end
    return r
end
function ns.InitPlaybook(reset)
    local x=ns.db.playbook
    saved,run,prior,opening,traits,cache,lastFinish=nil,nil,nil,nil,nil,nil,nil
    rejected,lastReason=0,nil
    if not reset and type(x)=="table" and x.version==1 and type(x.enabled)=="boolean" and type(x.rows)=="table" then
        saved={version=1,enabled=x.enabled,rows={}}
        local now=clock()
        for i=max(1,#x.rows-limit+1),#x.rows do
            local row=restore(x.rows[i],now)
            if row then saved.rows[#saved.rows+1]=row end
        end
        if saved.enabled then traits=tree() end
    end
    ns.db.playbook=saved
end

local function reject(reason)
    run=nil
    rejected,lastReason=rejected+1,reason
end
local changes={PLAYER_LEVEL_UP=true,PLAYER_EQUIPMENT_CHANGED=true,PLAYER_TALENT_UPDATE=true,
    TRAIT_CONFIG_UPDATED=true,PLAYER_SPECIALIZATION_CHANGED=true,WEAPON_SLOT_CHANGED=true,
    WEAPON_ENCHANT_CHANGED=true,SPELLS_CHANGED=true,ADDON_RESTRICTION_STATE_CHANGED=true,
    PLAYER_ENTERING_WORLD=true,PLAYER_LEAVING_WORLD=true,PLAYER_DEAD=true}
local function grouped()
    return IsInGroup and read(IsInGroup)~=false
end
function ns.PlaybookEvent(event,arg)
    if not saved or not saved.enabled then return end
    if changes[event] then
        prior,opening,cache,lastFinish=nil,nil,nil,nil
        if event~="PLAYER_DEAD" then traits=tree() end
        if run then reject("Setup, life or access changed.") end
    elseif event=="PLAYER_REGEN_DISABLED" then
        local previous=prior
        prior=nil
        local setup=signature(ns.RotationConfig())
        if not setup or not clock() then return reject("Check Adaptive, weapons, talents and Leveling or Long mode.") end
        if grouped() then return reject("Solo pulls only.") end
        local hp=ns.ApexHealth("player")
        if not hp then return reject("Player health unavailable.") end
        lastFinish=nil
        run={setup=setup,at=GetTime(),hp=hp,prior=previous,spells={}}
    elseif event=="PLAYER_REGEN_ENABLED" then
        if not traits then traits=tree() end
    elseif event=="PLAYER_TARGET_CHANGED" then
        opening=nil
        if run then reject("Target changed during combat.") end
    elseif run and (event=="UNIT_MAXHEALTH" or event=="UNIT_MAXPOWER") then
        reject("Resource limits changed.")
    end
end
local function mask(t)
    return (t.blade and 1 or 0)+(t.rush and 2 or 0)+(t.cold and 4 or 0)
end
local function begin(r,p,s,now)
    local level=read(UnitLevel,"target")
    local hp=ns.ApexHealth("target")
    if not integer(level,1,100) or not hp or hp<.9 or abs(p.time-r.at)>1 or now-p.time>1
        or (UnitIsTapDenied and read(UnitIsTapDenied,"target")~=false) then return reject("Need one fresh, readable, unshared enemy.") end
    local extra,cc,crowded=ns.ExtraAttacker(s.known.strike)
    if cc or crowded or not extra and ns.ExtraAttacker() then return reject("Uncertain second target.") end
    local start=mask(s.ready)
    local row={setup=r.setup,enemy=p.key,level=level,pack=extra and 1 or 0,energy=floor(s.energy/10+.5),
        max=s.maximum,points=s.cp,health=floor(r.hp*10+.5),fresh=floor(hp*10+.5),startCD=start,
        opener="plain",builder="none",spender="none",cp=0,policy="none",timing="none",style="none",cooldown=0}
    if opening and opening.enemy==p.key and opening.setup==r.setup and numeric(now-opening.at,0,1.25) then
        row.opener,row.energy,row.points=opening.move,opening.energy,0
    end
    opening=nil
    if extra and start%2==1 then row.style="single" end
    local prior=r.prior
    if prior and prior.row.setup==row.setup and prior.row.enemy==p.key and prior.row.level==level
        and prior.row.pack==row.pack and numeric(p.time-prior.kill,0,30) then
        prior.row.gap=p.time-prior.kill
        cache=nil
    end
    r.row,r.pull,r.prior=row,p,nil
    return true
end

-- Within each axis hold loadout, encounter, start bands and other observed
-- choices constant. Blade Flurry itself is the tested change for cleave.
local function condition(x,axis)
    local cleave=axis=="style"
    local pieces={x.enemy,x.level,x.pack,x.energy,x.max,x.points,x.health,x.fresh,x.startCD,x.cp,
        cleave and floor(x.cooldown/2) or x.cooldown}
    for _,name in ipairs(axes) do
        if name~=axis and not (cleave and name=="timing") then pieces[#pieces+1]=x[name] end
    end
    return table.concat(pieces,":")
end
local function description(x)
    local id,lv,kind=enemy(x.enemy)
    return fmt("#%s L%d · %s%s · Rogue %s",id,x.level,kind,x.pack==1 and " + add" or "",lv)
end
local function distribution(t)
    table.sort(t)
    local n=#t
    if n==0 then return {n=0} end
    return {n=n,median=(t[floor((n+1)/2)]+t[ceil((n+1)/2)])/2,q1=t[ceil(.25*n)],q3=t[ceil(.75*n)]}
end
local function metric(r,name)
    if name=="cycle" then return r.gap and r.seconds+r.gap end
    return r[name]
end
local units={cycle="cycle",seconds="kill",dps="DPS",loss="health loss",gap="gap"}
local function compare(g,a,b,name)
    local left,right,healthA,healthB={},{},{},{}
    local last,changes=nil,0
    for _,r in ipairs(g.rows) do
        local arm,v=r[g.axis],metric(r,name)
        if v and (arm==a or arm==b) then
            local samples,health=arm==a and left or right,arm==a and healthA or healthB
            samples[#samples+1],health[#health+1]=v,r.loss
            if last and last~=arm then changes=changes+1 end
            last=arm
        end
    end
    local x,y=distribution(left),distribution(right)
    local n=min(x.n,y.n)
    local out={x=x,y=y,n=n,metric=name}
    if n==0 then
        out.short=fmt("%s %d/%d samples",units[name],x.n,y.n)
        return out
    end
    local format=name=="dps" and "%.0f" or name=="loss" and "%.1f%%" or "%.1fs"
    out.short=fmt("%s %s/%s (%d/%d)",units[name],fmt(format,x.median),fmt(format,y.median),x.n,y.n)
    local sign=name=="dps" and -1 or 1
    local leftBetter=(y.median-x.median)*sign>0
    local low,high=x,y
    if low.median>high.median then low,high=high,low end
    local gain=high.median-low.median
    out.lead=gain/max(1,abs(high.median),abs(low.median))
    if n<minimum then out.why="Need six per side."
    elseif changes<2 then out.why="Alternate both options to limit order bias."
    elseif low.q3>=high.q1 or out.lead<.08 or gain<(name=="dps" and 0 or name=="loss" and 5 or .35) then
        out.why="Small lead or overlapping middle ranges."
    elseif (distribution(healthA).median-distribution(healthB).median)*(leftBetter and 1 or -1)>4 then
        out.why="Faster option costs more health."
    else
        out.winner=leftBetter and a or b
    end
    return out
end
local function compareArms(g,a,b,goal)
    local axis=g.axis
    local kill,cycle,dps=compare(g,a,b,"seconds"),compare(g,a,b,"cycle"),compare(g,a,b,"dps")
    local gap=compare(g,a,b,"gap")
    local use
    if goal=="safe" then use=compare(g,a,b,"loss")
    elseif goal=="dps" then use=dps.n>=minimum and dps or kill
    else use=cycle.n>=minimum and cycle or kill end
    if axis=="policy" then use=cycle end
    local x,y=use.x,use.y
    local w=use.winner
    local reason=use.why or "Need six per option with the selected measure."
    if w and axis=="policy" and (goal~="xp" or not cycle.winner) then w=nil reason="Use cycle time for the leveling goal." end
    if w and axis=="style" and goal=="dps" and dps.n<minimum then w=nil reason="Need player DPS for cleave." end
    local confidence=w and (use.n>=12 and "Strong" or "Moderate") or (use.n>=minimum and "Unclear" or "Learning")
    local ranges=use.n>0 and fmt("Middle 50%%   %.1f-%.1f / %.1f-%.1f",x.q1,x.q3,y.q1,y.q3) or "No comparable readings."
    local title=actions[a].." vs "..actions[b]
    local result={axis=labels[axis],name=axis,situation=description(g.row),winner=w,confidence=confidence,
        detail=fmt("%s   %s",title,use.short),evidence=ranges,
        headline=w and fmt("Favor %s · %s",actions[w],units[use.metric]) or reason,
        metric=use.metric,a=a,b=b,countA=x.n,countB=y.n,n=use.n,lead=use.lead or 0,
        metrics=kill.short.."   "..gap.short.."   "..cycle.short.."   "..dps.short,control=g.row}
    if axis=="timing" then
        local cd=g.row.cooldown%2==1 and "Blade Flurry" or g.row.cooldown%4>=2 and "Adrenaline Rush" or "Cold Blood"
        result.headline=w and fmt("%s · %s %s",cd,actions[w],w=="early" and "(first 3s)" or "(after 3s)") or reason
        result.cooldown=cd
    end
    return result
end
local function better(a,b)
    if (not a.winner)~=(not b.winner) then return a.winner~=nil end
    if a.n~=b.n then return a.n>b.n end
    if a.lead~=b.lead then return a.lead>b.lead end
    if a.situation~=b.situation then return a.situation<b.situation end
    return a.detail<b.detail
end
local function analyze(setup,goal)
    local now=clock()
    if cache and cache.setup==setup and now and now>=cache.at and now<=cache.expiry then return cache end
    local groups,index={},{}
    local data={setup=setup,at=now,expiry=math.huge,rows={},situations=0,kills=0,enemies={}}
    if not saved or not setup or not now then return data end
    for _,r in ipairs(saved.rows) do
        if r.setup==setup and fresh(r,now) then
            data.expiry=min(data.expiry,r.date+retention)
            local key=description(r)
            local enemy=data.enemies[key]
            if not enemy then
                enemy={count=0,damage={},returns={},times={}}
                data.situations=data.situations+1
                data.enemies[key]=enemy
            end
            enemy.count,data.kills=enemy.count+1,data.kills+1
            enemy.times[#enemy.times+1]=r.seconds
            data.last=key
            if r.close then
                local attack=r.close..(r.closeCP or "")
                local history=enemy.damage[attack] or {n=0,quick=0}
                enemy.damage[attack]=history
                history.n=history.n+1
                if r.quick then history.quick=history.quick+1 end
            end
            if r.gap then enemy.returns[#enemy.returns+1]=r.gap end
            for _,axis in ipairs(axes) do
                local arm=r[axis]
                if arm~="none" and (axis~="style" or r.cooldown<2) then
                    local id=axis..condition(r,axis)
                    local g=index[id]
                    if not g then
                        g={axis=axis,rows={},row=r,arms={}}
                        index[id],groups[#groups+1]=g,g
                    end
                    g.arms[arm]=true
                    g.rows[#g.rows+1]=r
                end
            end
        end
    end
    for _,g in ipairs(groups) do
        for a in pairs(g.arms) do
            for b in pairs(g.arms) do
                if a<b then data.rows[#data.rows+1]=compareArms(g,a,b,goal) end
            end
        end
    end
    table.sort(data.rows,better)
    cache=data
    return data
end
local function sameStart(a,b)
    return a.enemy==b.enemy and a.level==b.level and a.pack==b.pack and a.max==b.max
        and a.points==b.points and a.health==b.health and a.energy==b.energy and a.fresh==b.fresh
        and a.startCD==b.startCD
end
local function fits(row,x)
    local v,axis=x.control,x.name
    if not sameStart(v,row) then return false end
    for _,name in ipairs(axes) do
        local arm=row[name]
        if name~=axis and arm~="none" and v[name]~=arm and not (axis=="style" and name=="timing") then return false end
    end
    if row.spender~="none" and row.cp~=v.cp then return false end
    if axis~="style" and row.cooldown>0 and row.cooldown~=v.cooldown then return false end
    return true
end
local function allowed(x,c)
    local name=x.name
    if c.strategy~="balanced" or c.held then return false end
    if name=="builder" then return c.dagger and ns.book.hasDagger==true end
    if name=="spender" then return not c.levelDirect and c.autoFinish end
    if name=="opener" then return c.opener=="auto" end
    if name=="timing" then
        local v=x.control.cooldown
        return v==1 and ns.BladeAllowed(c) or v==2 and c.rush and c.burst or v==4 and c.cold and c.burst
    end
    if name=="style" then return c.cleave and ns.BladeAllowed(c) end
    return c.goal=="xp"
end

local function hint(s,x)
    local a,b=x.countA,x.countB
    local title=actions[x.winner]
    if x.name=="timing" then title=x.cooldown.." "..title end
    s.playbookCue=fmt("%s · %d/%d · %s",title,a,b,x.confidence)
    s.playbookReason=fmt("%s   %s   %s   %s",x.headline,x.detail,x.evidence,x.confidence)
end
local function advice(r,s,key,reason,now)
    local row=r.row
    for _,x in ipairs(r.data.rows) do
        if x.winner and allowed(x,s.config) and fits(row,x) then
            local name,w=x.name,x.winner
            -- Don't send the player in two directions. Reinforce the actual
            -- cue only when the opportunity and its prerequisites still hold.
            if name=="builder" and reason=="BUILD" and key==w and row.builder=="none" and s.usable[key]
                or name=="spender" and (reason=="SPEND" or reason=="REFRESH" or reason=="HASTE")
                    and key==w and row.spender=="none" and s.usable[key] and s.cp==x.control.cp
                or name=="policy" and s.chain and ((w=="reserve" and reason=="SAVE")
                    or (w=="spend" and reason=="BUILD" and s.lifetime and s.lifetime<=1.1))
                or name=="style" and s.cleaveWindow and row.cooldown==0
                    and (w=="cleave" and key=="blade" and s.usable.blade or w=="single" and reason=="BUILD")
                or name=="timing" and not s.holdBurst and row.cooldown==0 and s.usable[key]
                    and mask({[key]=true})==x.control.cooldown and (now-r.at<=3)==(w=="early") then
                return hint(s,x)
            end
        end
    end
end
-- Only the current icon can receive a closing estimate. Use a fraction of
-- a calibrated low roll, never average damage, a crit or an inferred hit.
local function close(r,s,key,reason,now)
    local m=s.model
    if not m or not m.minimum or not s.short or s.environment~="field" or r.row.pack~=0
        or not numeric(s.lifetime,.01,2.5) or not numeric(m.hp,1,1e9) or m.hp~=s.targetHP
        or not numeric(m.calibration,.30,.60) or not s.usable[key] or s.poolCost or s.escapeCost
        or s.config.held or s.config.strategy~="balanced" then return end
    if reason=="SAVE" and s.chain and s.config.goal=="xp" and s.cp<ns.FinishAt(s)
        and s.lifetime<=1.1 and s.swingDelay and s.swingDelay<=min(.65,s.lifetime)
        and m.mainSwingLow and m.mainSwingLow*m.calibration>=m.hp and r.history
        and #r.history.returns>=minimum then
        local gaps=distribution(r.history.returns)
        if gaps.q3<=6 and s.energy<s.maximum and s.regen and s.energy+s.regen*s.swingDelay<s.maximum then
            s.playbookCue=fmt("Save %dE · swing ~%.1fs",s.energy,s.swingDelay)
            s.playbookReason=fmt("Moderate · %d returns, median %.1fs. A low swing may finish. Recheck immediately.",gaps.n,gaps.median)
            lastFinish=s.playbookCue.."   "..s.playbookReason
            return true
        end
    end
    if not ((key=="strike" or key=="backstab") and reason=="BUILD" and s.cp<ns.FinishAt(s)
        or key=="evis" and reason=="SPEND" and s.cp>=ns.FinishAt(s)) then return end
    local low=m.minimum[key]
    if key=="evis" then low=low and low[s.cp] end
    local cost=m[key.."Cost"]
    if not numeric(low,1,1e8) or not numeric(cost,1,s.energy) or low*m.calibration<m.hp then return end
    r.estimate={at=now,move=key}
    local seen=r.history and r.history.damage[key..(key=="evis" and s.cp or "")]
    local n,hits=seen and seen.n or 0,seen and seen.quick or 0
    if n<minimum or hits/n<.8 then
        lastFinish=fmt("%s · %d/%d deaths within 0.8s. Need six checks and 80%% consistency.",actions[key],hits,n)
        return
    end
    local left,surplus=floor(s.energy-cost),floor(low*m.calibration-m.hp)
    s.playbookCue=fmt("Possible finish · ~%dE left · %d/%d",left,hits,n)
    s.playbookReason=fmt("%s · %s. ~%d overkill at %.0f%% of a low roll. %d/%d followed by death within 0.8s. Hits can miss.",
        hits>=12 and hits/n>=.9 and "Strong" or "Moderate",actions[key],surplus,m.calibration*100,hits,n)
    lastFinish=s.playbookCue.."   "..s.playbookReason
    return true
end
local function risk(s)
    return s.switchOnly or s.switchLeft or s.controlled or s.defense or s.threatWarning or s.mechanic
        or s.pooling or s.interruptible or s.askKick or s.ccRisk or s.crowded or s.riskTime
end
local function openerHint(s,key)
    if s.config.opener~="auto" or not s.openerKey or not s.usable[key] or not s.ready[key]
        or not ns.OpenerAllowed(s,key) or s.earlyThreat or grouped() then return end
    local level=read(UnitLevel,"target")
    local hp=ns.ApexHealth("target")
    local player=ns.ApexHealth("player")
    if not level or not hp or hp<.9 or not player or not numeric(s.energy,1,1000) or ns.ExtraAttacker() then return end
    local data=analyze(signature(s.config),ns.Goal(s))
    for _,x in ipairs(data.rows) do
        local v=x.control
        if x.name=="opener" and x.winner==key and allowed(x,s.config) and v.enemy==s.openerKey
            and v.pack==0 and v.level==level and v.max==s.maximum and v.energy==floor(s.energy/10+.5)
            and v.health==floor(player*10+.5) and v.fresh==floor(hp*10+.5) then return hint(s,x) end
    end
end
function ns.PlaybookDecision(s,key,reason,now)
    s.playbookCue,s.playbookReason=nil,nil
    if not saved or not saved.enabled then return end
    local r=run
    if not r then
        if reason=="OPENER" and s.valid and s.stealth and s.melee and not risk(s) then openerHint(s,key) end
        return
    end
    local p=ns.CurrentPull()
    if not p or not p.full or p.mixed or not enemy(p.key) or not p.setup or p~=s.trialPull or r.kill
        or r.pull and p~=r.pull or not s.valid or not s.known or not s.config.adaptive or s.melee~=true
        or not integer(s.cp,0,5) or not integer(s.maximum,1,1000) or not numeric(s.energy,0,s.maximum)
        or s.busy or s.stealth or reason=="GUIDE" or reason=="CLIENT" or risk(s) then
        return reject("Mixed, partial or priority pull.")
    end
    if not r.row then
        if not begin(r,p,s,now) then return end
        r.data=analyze(r.setup,ns.Goal(s))
        r.history=r.data.enemies[description(r.row)]
    end
    if (s.cleaveWindow or s.extraRisk) and r.row.pack==0 then return reject("Extra attacker joined.") end
    r.estimate=nil
    if s.confirmEnergy or s.actionDeadline or reason=="CONFIRM" then return end
    if reason=="SAVE" and s.chain and s.lifetime and s.lifetime<=1.1 and s.usable[key] then
        r.save=r.save or now
    elseif r.save and not r.spendAt then r.save=nil end
    if s.config.held or s.config.strategy~="balanced" then return end
    if not close(r,s,key,reason,now) then advice(r,s,key,reason,now) end
end
function ns.PlaybookCast(id,s,now)
    if not saved or not saved.enabled then return end
    local r=run
    local move
    if s and s.known and id then
        for _,k in ipairs(moves) do if s.known[k]==id then move=k break end end
    end
    if move and s.stealth and values.opener[move] and s.openerKey and numeric(s.energy,0,1000) then
        opening={at=now,move=move,enemy=s.openerKey,energy=floor(s.energy/10+.5),setup=signature(s.config)}
        return
    end
    if not r then return end
    if not move or not r.pull or r.pull~=ns.CurrentPull() or r.pull~=s.trialPull
        or not numeric(now-s.trialTime,0,1.25) or r.kill then return reject("Cast could not be verified.") end
    local row=r.row
    if move=="strike" or move=="backstab" then
        if row.builder=="none" then row.builder=move end
    elseif move=="evis" or move=="slice" then
        if not integer(s.cp,1,5) then return reject("Unknown finisher cost.") end
        if row.spender=="none" then row.spender,row.cp=move,s.cp end
    elseif move=="rush" or move=="blade" or move=="cold" then
        if row.timing=="none" then row.timing=now-r.at<=3 and "early" or "late" end
        r.spells[move]=true
        row.cooldown=mask(r.spells)
        if move=="blade" and row.pack==1 then
            if not s.cleaveWindow or row.style=="none" then return reject("No confirmed cleave opportunity.") end
            row.style="cleave"
        end
    else return reject("Additional action changed the comparison.") end
    if r.save and numeric(now-r.save,0,1.1) and (move=="strike" or move=="backstab" or move=="evis") then r.spendAt=now end
    local estimate=r.estimate
    if not row.close and estimate and estimate.move==move and numeric(now-estimate.at,0,.6) then
        row.close,r.predicted=move,now
        if move=="evis" then row.closeCP=s.cp end
    end
    r.estimate=nil
end
function ns.PlaybookKill(p,now)
    local r=run
    if not r then return end
    local hp=ns.ApexHealth("player")
    if p~=r.pull or p.mixed or r.kill or not hp or grouped() or p.firstThreat or not numeric(now-p.time,1,180)
        or r.row.builder=="none" or (r.row.pack==0 and ns.ExtraAttacker()) then return reject("Need one complete, comparable kill.") end
    local row=r.row
    row.seconds,row.loss,r.kill=now-p.time,100*(r.hp-hp),now
    if row.close then row.quick=numeric(now-r.predicted,0,.8) end
    if r.save and numeric(now-r.save,.12,1.5) then
        row.policy=r.spendAt and "spend" or "reserve"
    end
end
function ns.PlaybookEnd(last)
    local r=run
    run,opening=nil,nil
    if not r then return end
    local t=last and last.total
    local now=clock()
    if not now or not r.kill or not t or last.partial or last.mixed or r.pull.mixed
        or not numeric(GetTime()-r.kill,0,1.5) or not numeric(t.duration,r.row.seconds-1,r.row.seconds+1.5)
        or signature(ns.RotationConfig())~=r.setup then return reject("Incomplete combat or changed setup.") end
    r.row.date=now
    local row=restore(r.row,now)
    if not row then return reject("Incomplete measurements.") end
    local rows=saved.rows
    if #rows>=limit then table.remove(rows,1) end
    rows[#rows+1]=row
    prior={row=row,kill=r.kill,at=r.at}
    cache=nil
end
function ns.PlaybookMeter(key,at,elapsed,total)
    if not saved or not saved.enabled or not prior or prior.row.dps or prior.row.enemy~=key
        or not numeric(at,prior.at-.05,prior.at+.05) or not numeric(elapsed,1,181.5)
        or abs(elapsed-prior.row.seconds)>1.5 or not numeric(total,1,1e12) then return end
    local dps=total/elapsed
    if numeric(dps,.01,1e10) then prior.row.dps=dps cache=nil end
end

local function nextStep(x)
    local w=x.winner
    if x.name=="opener" then
        if w=="plain" then return "Retest an opening builder without stealth." end
        return "Retest "..actions[w].." from stealth where usable."
    end
    if x.name=="builder" then return "Retest "..actions[w].." as your first builder." end
    if x.name=="spender" then return fmt("Retest %s at %d CP as the first spend.",actions[w],x.control.cp) end
    if x.name=="style" then return w=="cleave" and "Retest Blade Flurry only with a safe second target." or "Retest single-target attacks with a visible add." end
    if x.name=="timing" then return "Retest "..x.cooldown..(w=="early" and " in the first three seconds." or " after three seconds.") end
    return w=="reserve" and "Retest saving Energy near the kill." or "Retest a late attack when the target is still alive."
end
function ns.PlaybookSummary()
    local result={enabled=saved and saved.enabled or false,kills=0,situations=0,rejected=rejected or 0,
        lastReason=lastReason,headline="Personal playbook is off.",confidence="Off",rows={},enemies={},
        detail="Opt in to compare similar solo kills.",nextStep="Use /stempo playbook on.",
        evidence="Up to 128 pulls for this character, retained for 21 days.",
        finish=lastFinish or "Finishes need six observed casts on similar enemies."}
    if not result.enabled then return result end
    local c=ns.RotationConfig()
    local setup=signature(c)
    local data=analyze(setup,ns.Goal({config=c}))
    result.kills,result.situations=data.kills,data.situations
    result.headline,result.confidence="Learning this setup","Learning"
    result.detail=fmt("%d clean kills · %d situations · %d skipped",data.kills,data.situations,result.rejected)
    result.nextStep=setup and "Vary one choice on similar pulls. Aim for six each." or "Check Adaptive, gear, talents and Leveling or Long mode."
    result.evidence="No matched alternatives for this setup yet."
    local situation=run and run.row and description(run.row) or data.last
    for key,entry in pairs(data.enemies) do
        local times,gaps=distribution(entry.times),distribution(entry.returns)
        result.enemies[#result.enemies+1]={situation=key,count=times.n,median=times.median,
            returns=gaps.n,gap=gaps.median,selected=key==situation}
    end
    table.sort(result.enemies,function(a,b)
        if a.selected~=b.selected then return a.selected end
        return a.situation<b.situation
    end)
    local info=data.enemies[situation]
    if info then
        result.evidence=fmt("%s · %d kills · median %.1fs",situation,info.count,distribution(info.times).median)
    end
    local pick
    for i,x in ipairs(data.rows) do
        local copy={}
        for k,v in pairs(x) do if k~="control" then copy[k]=v end end
        copy.eligible=allowed(x,c) and true or false
        if not copy.eligible and copy.winner then copy.headline="Comparison only · honor rotation settings." copy.winner=nil end
        result.rows[i]=copy
        if x.situation==situation and (not run or run.row and fits(run.row,x))
            and (not pick or not pick.winner and copy.winner) and (not x.winner or copy.eligible) then pick=x end
    end
    if pick then
        result.headline,result.confidence=pick.headline,pick.confidence
        result.evidence,result.detail=pick.evidence,pick.situation.."   "..pick.detail
        result.metrics=pick.metrics
        if pick.winner then result.nextStep=nextStep(pick) end
    end
    return result
end
function ns.PlaybookCommand(arg)
    if InCombatLockdown() then return print("Wait until combat ends.") end
    arg=(arg or ""):lower():match("^%s*(.-)%s*$")
    if arg=="reset" then
        ns.InitPlaybook(true)
        return print("Personal playbook cleared and turned off.")
    elseif arg=="on" or arg=="off" then
        if not saved and arg=="on" then saved={version=1,rows={}} ns.db.playbook=saved end
        if saved then saved.enabled=arg=="on" end
        run,prior,opening,cache,lastFinish=nil,nil,nil,nil,nil
        traits=arg=="on" and tree() or nil
        print(arg=="on" and "Playbook on. Save up to 128 clean pulls for 21 days on this character." or "Playbook off. Saved pulls retained.")
    elseif arg~="" and arg~="status" and arg~="list" then
        print("/stempo playbook on, off, status, list or reset")
        print("Use Adaptive and Leveling or Long mode. Pull fresh solo NPCs under the same conditions.")
        print("Alternate first builders, spenders at equal CP, stealth openers, burst within or after 3s, reserve or spend near death, or cleave with a safe add.")
        print("Need six per arm, two switches, separate middle ranges, an 8% lead and 0.35s for time. Keep health loss comparable.")
        return
    end
    local v=ns.PlaybookSummary()
    print(fmt("Playbook · %s   %s",v.confidence,v.headline))
    print(v.detail)
    print(v.evidence)
    if v.metrics then print(v.metrics) end
    if v.lastReason then print("Last skip   "..v.lastReason) end
    if v.enabled then print(v.finish) end
    if arg=="list" then
        for _,e in ipairs(v.enemies) do
            local gap=e.gap and fmt("   Gap %.1fs (%d returns)",e.gap,e.returns) or ""
            print(fmt("%s   %d kills   Median %.1fs%s",e.situation,e.count,e.median,gap))
        end
        for _,x in ipairs(v.rows) do
            print(fmt("%s   %s   %s · %s",x.situation,x.axis,x.headline,x.confidence))
            print(x.detail.."   "..x.evidence)
            print(x.metrics)
        end
        print("Medians. Cycle includes the gap until the next similar pull, up to 30s. DPS requires a matched personal meter.")
        print("Observed associations only. Outside damage and movement can affect results.")
    end
    print(v.nextStep)
    return v
end

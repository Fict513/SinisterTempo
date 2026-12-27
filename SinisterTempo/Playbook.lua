-- An optional, per-character record of complete pulls. By default the
-- comparisons supply a second line only. Encore is a separate opt-in.
local _,ns=...
local fmt,abs,min,max,floor,ceil=string.format,math.abs,math.min,math.max,math.floor,math.ceil
local limit,minimum,week,retention=4096,6,7*86400,21*86400
-- Summary reports use the whole archive. Limit in-combat comparisons to
-- the newest examples for the exact loadout and enemy, even on a cache miss.
local liveLimit,failureLimit=128,128
local bySetup,watch,gapReason,gapSkips
local saved,run,prior,opening,traits,rejected,lastReason,cache,lastFinish,histogram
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
        or not integer(b.weaponType,0,99) or not integer(b.offhandID or 0,0,1e9)
        or not b.known or not b.known.strike then return end
    -- A protected off-hand result is not evidence of an empty slot.
    if read(GetInventoryItemID,"player",16)~=b.weaponID then return end
    local ok,off=pcall(GetInventoryItemID,"player",17)
    if not ok or not public(off) or (off or 0)~=(b.offhandID or 0) then return end
    local id={lv,b.weaponID,b.offhandID or 0,b.boot and 1 or 0,(b.flash or -1)+1,
        (b.lethality or -1)+1,(b.efficient or -1)+1,(b.sliceTalent or -1)+1,
        modes[c.fight],modes[c.goal],modes[c.strategy],modes[c.opener],c.threshold,floor(c.margin*10+.5)}
    for _,k in ipairs(options) do id[#id+1]=c[k] and 1 or 0 end
    for _,k in ipairs(moves) do id[#id+1]=b.known[k] or 0 end
    -- Keep manual history valid. A distinct suffix prevents automatic pack
    -- and boss policies from borrowing evidence from a manual rotation.
    if c.autoMode then
        id[#id+1]=1
        id[#id+1]=modes[c.packStrategy] or 0
        id[#id+1]=modes[c.bossStrategy] or 0
    end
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
    local n,total=0,14+#options+#moves
    for value in fixed:gmatch("%d+") do
        n=n+1
        local upper=n>=15 and n<15+#options and 1 or n>=4 and n<=14 and 6 or 1e9
        if not integer(tonumber(value),0,upper) then return end
    end
    if n~=total and not (n==total+3 and fixed:match("%.1%.[0-3]%.[0-3]$")) then return end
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
    if not level or not validSetup(x.setup,level) or x.family~=nil and not integer(x.family,0,99)
        or not integer(x.level,1,100) or not integer(x.pack,0,1)
        or not integer(x.energy,0,100) or not integer(x.max,1,1000) or not integer(x.points,0,5)
        or not integer(x.health,0,10) or not integer(x.fresh,9,10)
        or not integer(x.cp,0,5) or not numeric(x.seconds,1,180) or not numeric(x.loss,-100,100)
        or not integer(x.cooldown,0,7) or not integer(x.startCD,0,7)
        or x.gap~=nil and not numeric(x.gap,0,30) or x.dps~=nil and not numeric(x.dps,.01,1e10)
        or x.close~=nil and (x.close~="evis" and x.close~="strike" and x.close~="backstab" or type(x.quick)~="boolean")
        or x.close=="evis" and not integer(x.closeCP,1,5) or x.close~="evis" and x.closeCP~=nil
        or x.close==nil and x.quick~=nil then return end
    local r={date=x.date,enemy=x.enemy,setup=x.setup,family=x.family,level=x.level,pack=x.pack,energy=x.energy,max=x.max,
        points=x.points,health=x.health,fresh=x.fresh,cp=x.cp,seconds=x.seconds,loss=x.loss,
        gap=x.gap,dps=x.dps,close=x.close,closeCP=x.closeCP,quick=x.quick,cooldown=x.cooldown,startCD=x.startCD}
    -- XP is useful only with an isolated, measured field return. A
    -- malformed optional reading must not discard a valid old kill.
    if r.gap and r.gap>1.2 and r.pack==0 and r.enemy:match("/field$")
        and integer(x.xp,1,1e8) then r.xp=x.xp end
    for _,k in ipairs(axes) do
        if not values[k][x[k]] then return end
        r[k]=x[k]
    end
    if r.builder=="none" or r.energy>floor(r.max/10+.5)
        or (r.spender=="none")~=(r.cp==0) or (r.timing=="none")~=(r.cooldown==0)
        or (r.style~="none" and (r.pack==0 or r.startCD%2==0))
        or (r.style=="cleave")~=(r.pack==1 and r.cooldown%2==1) then return end
    if ns.RestoreCrescendoRow and r.family then ns.RestoreCrescendoRow(r,x) end
    return r
end
local function bucket(key,level,pack,family)
    return table.concat({key,level,pack,family or "-"},".")
end
local function indexRow(row)
    local map=bySetup[row.setup] or {}
    local key=bucket(row.enemy,row.level,row.pack,row.family)
    local list=map[key] or {}
    bySetup[row.setup],map[key]=map,list
    if #list==liveLimit then table.remove(list,1) end
    list[#list+1]=row
end
local function unindex(row)
    local map=bySetup[row.setup]
    local key=bucket(row.enemy,row.level,row.pack,row.family)
    local list=map and map[key]
    if not list then return end
    for i=1,#list do
        if list[i]==row then table.remove(list,i) break end
    end
    if #list==0 then map[key]=nil end
    if not next(map) then bySetup[row.setup]=nil end
end
-- A failed attempt is a safety signal only. It must never enter kill,
-- damage, time, Energy or comparison denominators as a successful pull.
local function restoreFailure(x,now)
    if type(x)~="table" or not fresh(x,now) or (x.kind~="death" and x.kind~="failed") then return end
    local _,level=enemy(x.enemy)
    if level and validSetup(x.setup,level) and integer(x.level,1,100) and integer(x.family,0,99) then
        return {kind=x.kind,date=x.date,enemy=x.enemy,level=x.level,setup=x.setup,family=x.family}
    end
end
function ns.InitPlaybook(reset)
    local x=ns.db.playbook
    saved,run,prior,opening,traits,cache,lastFinish=nil,nil,nil,nil,nil,nil,nil
    rejected,lastReason,histogram,bySetup,watch=0,nil,{},{},nil
    gapReason,gapSkips=nil,0
    if ns.ResetEncore then ns.ResetEncore() end
    if not reset and type(x)=="table" and x.version==1 and type(x.enabled)=="boolean" and type(x.rows)=="table" then
        -- Version 1 rows keep their original meaning. Legacy saves have
        -- no explicit tie-break consent, even when recording was enabled.
        saved={version=1,enabled=x.enabled,encore=x.enabled and x.encore==true,rows={},failures={}}
        local now=clock()
        for i=max(1,#x.rows-limit+1),#x.rows do
            local row=restore(x.rows[i],now)
            if row then saved.rows[#saved.rows+1]=row indexRow(row) end
        end
        if type(x.failures)=="table" then
            for i=max(1,#x.failures-failureLimit+1),#x.failures do
                local f=restoreFailure(x.failures[i],now)
                if f then saved.failures[#saved.failures+1]=f end
            end
        end
        if saved.enabled then traits=tree() end
    end
    ns.db.playbook=saved
    if ns.InitCrescendo then ns.InitCrescendo(saved,x) end
end

local function skipGap(reason)
    gapReason,gapSkips=reason,gapSkips+1
end
local function reject(reason)
    if run and run.prior then skipGap("Next pull excluded. "..reason) end
    run=nil
    rejected,lastReason=rejected+1,reason
    histogram[reason]=(histogram[reason] or 0)+1
end
local changes={PLAYER_LEVEL_UP=true,PLAYER_EQUIPMENT_CHANGED=true,PLAYER_TALENT_UPDATE=true,
    TRAIT_CONFIG_UPDATED=true,PLAYER_SPECIALIZATION_CHANGED=true,WEAPON_SLOT_CHANGED=true,
    WEAPON_ENCHANT_CHANGED=true,SPELLS_CHANGED=true,ADDON_RESTRICTION_STATE_CHANGED=true,
    PLAYER_ENTERING_WORLD=true,PLAYER_LEAVING_WORLD=true,PLAYER_DEAD=true}
local function grouped()
    return IsInGroup and read(IsInGroup)~=false
end
local function expireFailures(now)
    local list=saved.failures
    local kept=0
    for i=1,#list do
        if fresh(list[i],now) then kept=kept+1 list[kept]=list[i] end
    end
    for i=#list,kept+1,-1 do list[i]=nil end
end
local function failure(kind)
    local r=watch
    watch=nil
    if not r or r.kill or r.pull~=ns.CurrentPull() or r.pull.mixed or r.row.pack~=0
        or not numeric(GetTime()-r.at,1,180) or read(IsInGroup)~=false or read(UnitIsTapDenied,"target")~=false
        or read(UnitLevel,"target")~=r.row.level or signature(ns.RotationConfig())~=r.setup then return end
    if kind=="failed" and (r.pull.drops<1 or r.row.builder=="none" or not ns.ApexHealth("target")
        or read(UnitIsDeadOrGhost,"target")~=false) then return end
    local now=clock()
    if not now then return end
    expireFailures(now)
    local list=saved.failures
    if #list>=failureLimit then table.remove(list,1) end
    list[#list+1]={kind=kind,date=now,enemy=r.row.enemy,level=r.row.level,setup=r.setup,family=r.row.family}
    cache=nil
end
function ns.PlaybookEvent(event,arg)
    if not saved or not saved.enabled then return end
    if changes[event] then
        if event=="PLAYER_DEAD" then failure("death") end
        if prior then skipGap("Setup, life or access changed before the next pull.") end
        watch=nil
        prior,opening,cache,lastFinish=nil,nil,nil,nil
        if event~="PLAYER_DEAD" then traits=tree() end
        if run then reject("Setup, life or access changed.") end
    elseif event=="PLAYER_REGEN_DISABLED" then
        watch=nil
        local previous=prior
        prior=nil
        local setup=signature(ns.RotationConfig())
        if not setup or not clock() then
            if previous then skipGap("Setup or clock unavailable on the next pull.") end
            return reject("Check Adaptive, weapons, talents and Leveling or Long mode.")
        end
        if grouped() then
            if previous then skipGap("Next pull was grouped or ownership was unclear.") end
            return reject("Solo pulls only.")
        end
        local hp=ns.ApexHealth("player")
        if not hp then
            if previous then skipGap("Player health unavailable on the next pull.") end
            return reject("Player health unavailable.")
        end
        lastFinish=nil
        run={setup=setup,at=GetTime(),hp=hp,prior=previous,spells={}}
    elseif event=="PLAYER_REGEN_ENABLED" then
        failure("failed")
        if not traits then traits=tree() end
    elseif event=="PLAYER_TARGET_CHANGED" then
        opening,watch=nil,nil
        if run then reject("Target changed during combat.") end
    elseif event=="UNIT_MAXHEALTH" or event=="UNIT_MAXPOWER" then
        watch=nil
        if run then reject("Resource limits changed.") end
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
    local row={setup=r.setup,enemy=p.key,family=ns.book.weaponType,level=level,pack=extra and 1 or 0,energy=floor(s.energy/10+.5),
        max=s.maximum,points=s.cp,health=floor(r.hp*10+.5),fresh=floor(hp*10+.5),startCD=start,
        opener="plain",builder="none",spender="none",cp=0,policy="none",timing="none",style="none",cooldown=0}
    if opening and opening.enemy==p.key and opening.setup==r.setup and numeric(now-opening.at,0,1.25) then
        row.opener,row.energy,row.points=opening.move,opening.energy,0
    end
    opening=nil
    if extra and start%2==1 then row.style="single" end
    local prior=r.prior
    if prior then
        local last,seconds=prior.row,p.time-prior.kill
        if last.setup~=row.setup or last.family~=row.family then skipGap("The next setup or weapon changed.")
        elseif last.enemy~=p.key then skipGap("The next enemy or environment changed.")
        elseif last.level~=level then skipGap("The enemy level changed.")
        elseif last.pack~=row.pack then skipGap("The next pull had a different number of enemies.")
        elseif seconds>30 then skipGap("The next pull started more than 30 seconds later.")
        elseif seconds<0 then skipGap("The next pull overlapped the previous kill.")
        else
            last.gap=seconds
            -- Apex owns the XP ambiguity window. Read its final value
            -- only after that full window and before losing this pair.
            local reward=prior.reward
            if seconds>1.2 and reward and not reward.ambiguous and integer(reward.xp,1,1e8) then
                last.xp=reward.xp
            end
            cache=nil
        end
    end
    r.row,r.pull,r.prior=row,p,nil
    watch=r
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
local goalMetric={xp="cycle",dps="dps",safe="loss"}
-- Weight the three retained weeks 4:2:1. Replication is only for
-- quantiles. Sample counts and alternation always refer to real pulls.
local function sample(t,health,value,row,now,weighted)
    local weight=now-row.date<=week and 4 or now-row.date<=2*week and 2 or 1
    for j=1,weighted and weight or 1 do
        t[#t+1],health[#health+1]=value,row.loss
    end
    t.count=(t.count or 0)+1
    t.recent=(t.recent or 0)+(weight==4 and 1 or 0)
end
local function readings(t)
    local x=distribution(t)
    x.n,x.recent=t.count or 0,t.recent or 0
    return x
end
local function compare(g,a,b,name,recentOnly)
    local left,right,healthA,healthB={},{},{},{}
    local last,changes=nil,0
    for _,r in ipairs(g.rows) do
        local arm,v=r[g.axis],metric(r,name)
        if v and (arm==a or arm==b) and (not recentOnly or g.now-r.date<=week) then
            local samples,health=arm==a and left or right,arm==a and healthA or healthB
            sample(samples,health,v,r,g.now,g.older and not recentOnly)
            if last and last~=arm then changes=changes+1 end
            last=arm
        end
    end
    local x,y=readings(left),readings(right)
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
    elseif min(x.recent,y.recent)<3 then out.why="Need three per side from the last week."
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
    local strong=w and min(x.recent,y.recent)>=12 and (not g.older or compare(g,a,b,use.metric,true).winner==w)
    local confidence=w and (strong and "Strong" or "Moderate") or (use.n>=minimum and "Unclear" or "Learning")
    local ranges=use.n>0 and fmt("Middle 50%%   %.1f-%.1f / %.1f-%.1f",x.q1,x.q3,y.q1,y.q3) or "No comparable readings."
    local title=actions[a].." vs "..actions[b]
    local result={axis=labels[axis],name=axis,situation=description(g.row),winner=w,confidence=confidence,
        detail=fmt("%s   %s",title,use.short),evidence=ranges,
        headline=w and fmt("Favor %s · %s",actions[w],units[use.metric]) or reason,
        metric=use.metric,a=a,b=b,countA=x.n,countB=y.n,n=use.n,lead=use.lead or 0,
        medianA=x.median,medianB=y.median,
        recentA=x.recent,recentB=y.recent,
        needA=max(0,minimum-x.n,3-x.recent),needB=max(0,minimum-y.n,3-y.recent),
        metrics=kill.short.."   "..gap.short.."   "..cycle.short.."   "..dps.short,control=g.row}
    if axis=="builder" then
        local target=goal=="xp" and cycle or goal=="dps" and dps or use
        result.goalMetric=goalMetric[goal]
        result.goalA,result.goalB=target.x.recent,target.y.recent
        result.strongGoal=strong and target==use and true or false
    end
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
local function analyze(setup,goal,target,enemyKey)
    local now=clock()
    local family=ns.book and ns.book.weaponType
    if cache and cache.setup==setup and cache.family==family and cache.goal==goal and cache.target==target
        and now and now>=cache.at and now<=cache.expiry then return cache end
    local groups,index={},{}
    local data={setup=setup,family=family,goal=goal,target=target,at=now,expiry=math.huge,rows={},
        live={},risks={},situations=0,kills=0,recent=0,enemies={}}
    if not saved or not setup or not now then return data end
    local rows=saved.rows
    if target then
        rows=bySetup[setup] and bySetup[setup][target] or {}
        for _,f in ipairs(saved.failures) do
            if f.setup==setup and f.family==family and f.enemy==enemyKey and integer(f.date,now-week,now) then
                local risk=data.risks[f.level] or {deaths=0,failed=0,clean=0,since=0}
                data.risks[f.level]=risk
                local reason=f.kind=="death" and "deaths" or "failed"
                risk[reason]=risk[reason]+1
                risk.since=max(f.date,risk.since)
                data.expiry=min(data.expiry,f.date+week)
            end
        end
    end
    for _,r in ipairs(rows) do
        if r.setup==setup and (not r.family or r.family==family) and fresh(r,now) then
            local age=now-r.date
            local recent=age<=week
            if recent and target and r.family==family then
                data.live[#data.live+1]=r
                local risk=data.risks[r.level]
                if risk and r.pack==0 and r.date>risk.since then risk.clean=risk.clean+1 end
            end
            data.expiry=min(data.expiry,r.date+(recent and week or age<=2*week and 2*week or retention))
            local key=description(r)
            local enemy=data.enemies[key]
            if not enemy then
                enemy={count=0,damage={},returns={},recentReturns={},times={},builders={},single={}}
                data.situations=data.situations+1
                data.enemies[key]=enemy
            end
            enemy.count,data.kills=enemy.count+1,data.kills+1
            if recent then data.recent=data.recent+1 end
            if recent and not target then
                enemy.recent=enemy.recent or {}
                enemy.recent[#enemy.recent+1]=r
            end
            enemy.times[#enemy.times+1]=r.seconds
            data.last=key
            if recent and r.close then
                local attack=r.close..(r.closeCP or "")
                local history=enemy.damage[attack] or {n=0,quick=0}
                enemy.damage[attack]=history
                history.n=history.n+1
                if r.quick then history.quick=history.quick+1 end
            end
            if r.gap then enemy.returns[#enemy.returns+1]=r.gap end
            if recent and r.gap then enemy.recentReturns[#enemy.recentReturns+1]=r.gap end
            if recent and r.xp then enemy.xpSamples=(enemy.xpSamples or 0)+1 end
            for _,axis in ipairs(axes) do
                local arm=r[axis]
                if arm~="none" and (axis~="style" or r.cooldown<2) then
                    local id=axis..condition(r,axis)
                    local g=index[id]
                    if not g then
                        g={axis=axis,rows={},row=r,arms={},now=now}
                        index[id],groups[#groups+1]=g,g
                        if axis=="builder" then enemy.builders[#enemy.builders+1]=g end
                    end
                    g.arms[arm]=true
                    if not recent then g.older=true end
                    g.rows[#g.rows+1]=r
                end
            end
        end
    end
    for _,g in ipairs(groups) do
        local first=next(g.arms)
        if not target and g.axis~="builder" and not next(g.arms,first) then
            local single=data.enemies[description(g.row)].single
            if not single[g.axis] or #g.rows>#single[g.axis].rows then single[g.axis]=g end
        end
        for a in pairs(g.arms) do
            for b in pairs(g.arms) do
                if a<b then
                    local pair=compareArms(g,a,b,goal)
                    data.rows[#data.rows+1]=pair
                    if g.axis=="builder" then g.pair=pair end
                end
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
            if name=="builder" and not r.conflict and reason=="BUILD" and key==w and row.builder=="none" and s.usable[key]
                and r.pull.drops==0 and numeric(now-r.at,0,1.25)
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
-- Compare funded attacks for the explanation only. A low roll is an
-- estimate. It never grants permission to spend below the threshold.
local function closingReport(r,s,key)
    local m,threshold=s.model,ns.FinishAt(s)
    local result={moves={},reserve=m.reserve or 0}
    local notes={}
    local function price(k)
        if not s.known[k] or not s.usable[k] or s.ready[k]==false or s.low[k] then return end
        if k=="backstab" and (not s.config.dagger or s.hasDagger~=true) then return end
        if k=="evis" and s.cp<threshold then
            if s.cp>0 then notes[#notes+1]=fmt("Eviscerate held to %d CP",threshold) end
            return
        end
        local value,cost=m.minimum[k],m[k.."Cost"]
        if k=="evis" then value=type(value)=="table" and value[s.cp] end
        if not numeric(value,1,1e8) or not numeric(cost,1,s.energy) then return end
        local low=floor(value*m.calibration)
        local left=floor(s.energy-cost)
        local over=low-m.hp
        local eligible=k=="evis" or s.cp<threshold
        result.moves[k]={low=low,left=left,overkill=over,eligible=eligible}
        if k~=key then
            notes[#notes+1]=fmt("%s ~%d (%+d), %dE left%s",actions[k],low,over,left,eligible and "" or " · spend has priority")
        end
    end
    price("strike")
    price("backstab")
    price("evis")
    if numeric(s.swingDelay,.001,min(.65,s.lifetime)) and numeric(m.mainSwingLow,1,1e8)
        and not (s.swingError and s.swingError>.10) then
        result.swing=floor(m.mainSwingLow*m.calibration)
        result.swingAt=s.swingDelay
        notes[#notes+1]=fmt("swing ~%d in %.2fs",result.swing,s.swingDelay)
    end
    local gaps=r.history and r.history.recentReturns
    if s.chain and s.config.goal=="xp" and gaps and #gaps>=minimum and numeric(s.regen,.01,1000) then
        local d=r.gaps or distribution(gaps)
        r.gaps=d
        if d.q3<=6 then
            result.gaps=d
            -- A short return leaves less time to refill. Do not count
            -- speculative regeneration as Energy available right now.
            if numeric(m.strikeCost,1,s.maximum) then
                result.reserve=max(result.reserve,ceil(m.strikeCost-d.q1*s.regen))
            end
        end
    end
    if result.reserve>0 then
        local chosen=result.moves[key]
        notes[#notes+1]=fmt("~%dE reserve%s",ceil(result.reserve),
            chosen and chosen.left<result.reserve and " · attack dips below it" or "")
    end
    result.detail=table.concat(notes," · ")
    s.playbookFinish=result
    return result
end
ns.PersonalClosingReport=closingReport
local function close(r,s,key,reason,now)
    local m=s.model
    if not m or not m.minimum or not s.short or s.environment~="field" or r.row.pack~=0
        or not numeric(s.lifetime,.01,2.5) or not numeric(m.hp,1,1e9) or m.hp~=s.targetHP
        or not numeric(m.calibration,.30,.60) or not s.usable[key] or s.poolCost or s.escapeCost
        or s.config.held or s.config.strategy~="balanced" or s.threatCost
        or (reason~="SPEND" and reason~="BUILD" and reason~="SAVE") then return end
    local report=closingReport(r,s,key)
    local swing=report.swing and report.swing>=m.hp
    if reason=="SAVE" and s.chain and s.config.goal=="xp" and s.cp<ns.FinishAt(s)
        and s.lifetime<=1.1 and swing and report.gaps and not s.tickUncertain then
        local gaps=report.gaps
        local gain=s.regen*s.swingDelay
        if m.tickDelay and m.tickDelay<=s.swingDelay and m.tickGain then gain=max(gain,m.tickGain) end
        if s.energy+gain<s.maximum and (s.networkDelay or 0)<s.lifetime then
            s.playbookCue=fmt("Save %dE · swing ~%.1fs",s.energy,s.swingDelay)
            s.playbookReason=fmt("Moderate · %d returns, median %.1fs. A low swing may finish. Recheck immediately. %s",
                gaps.n,gaps.median,report.detail)
            lastFinish=s.playbookCue.."   "..s.playbookReason
            return true
        end
    end
    if not ((key=="strike" or key=="backstab") and reason=="BUILD" and s.cp<ns.FinishAt(s)
        or key=="evis" and reason=="SPEND" and s.cp>=ns.FinishAt(s)) then return end
    local hit=report.moves[key]
    if not hit or not hit.eligible then return end
    local notes=report.detail~="" and "   "..report.detail or ""
    if hit.overkill<0 then
        lastFinish=fmt("%s · low roll ~%d short.%s",actions[key],-hit.overkill,notes)
        return
    end
    local response=max(s.networkDelay or 0,ns.ResponseBudget and ns.ResponseBudget(key) or 0)
    if response>=s.lifetime or swing and s.swingDelay<=max(.1,response) then
        lastFinish="The target may fall before this attack lands."..notes
        return
    end
    r.estimate={at=now,move=key}
    local seen=r.history and r.history.damage[key..(key=="evis" and s.cp or "")]
    local n,hits=seen and seen.n or 0,seen and seen.quick or 0
    if n<minimum or hits/n<.8 then
        lastFinish=fmt("%s · %d/%d deaths within 0.8s. Need six checks and 80%% consistency.%s",actions[key],hits,n,notes)
        return
    end
    local left,surplus=hit.left,hit.overkill
    s.playbookCue=fmt("Possible finish · ~%dE left · %d/%d",left,hits,n)
    s.playbookReason=fmt("%s · %s. ~%d overkill at %.0f%% of a low roll. %d/%d followed by death within 0.8s. Hits can miss.",
        hits>=12 and hits/n>=.9 and "Strong" or "Moderate",actions[key],surplus,m.calibration*100,hits,n)..notes
    lastFinish=s.playbookCue.."   "..s.playbookReason
    return true
end
local function risk(s)
    return s.rearBlocked or s.utility or s.switchOnly or s.switchLeft or s.controlled or s.defense or s.threatWarning or s.mechanic
        or s.pooling or s.interruptible or s.askKick or s.ccRisk or s.crowded or s.riskTime
end
local function openerHint(s,key)
    if s.config.opener~="auto" or not s.openerKey or not s.usable[key] or not s.ready[key]
        or not ns.OpenerAllowed(s,key) or s.earlyThreat or grouped() then return end
    local level=read(UnitLevel,"target")
    local hp=ns.ApexHealth("target")
    local player=ns.ApexHealth("player")
    if not level or not hp or hp<.9 or not player or not numeric(s.energy,1,1000) or ns.ExtraAttacker() then return end
    local data=analyze(signature(s.config),ns.Goal(s),bucket(s.openerKey,level,0,ns.book.weaponType),s.openerKey)
    for _,x in ipairs(data.rows) do
        local v=x.control
        if x.name=="opener" and x.winner==key and allowed(x,s.config) and v.enemy==s.openerKey
            and v.pack==0 and v.level==level and v.max==s.maximum and v.energy==floor(s.energy/10+.5)
            and v.health==floor(player*10+.5) and v.fresh==floor(hp*10+.5) then return hint(s,x) end
    end
end
local function matched(r,s,reason,now)
    local p=ns.CurrentPull()
    if s.interruptible or s.askKick or s.switchLeft or s.pooling then return reject("Interrupt or Energy reserve.") end
    if s.autoScene=="autoBlocked" then return reject("Uncertain second target.") end
    if s.rearBlocked or s.utility then return reject("Position or utility advice.") end
    if s.defense or s.controlled or s.ccRisk or s.threatWarning then return reject("Defense, control or threat.") end
    if s.melee~=true then return reject("Melee range unavailable.") end
    if not integer(s.cp,0,5) or not integer(s.maximum,1,1000) or not numeric(s.energy,0,s.maximum) then
        return reject("Unreadable Energy or combo points.")
    end
    if not p or not p.full or p.mixed or not enemy(p.key) or not p.setup or p~=s.trialPull or r.kill
        or r.pull and p~=r.pull or not s.valid or not s.known or not s.config.adaptive
        or s.busy or s.stealth or reason=="GUIDE" or reason=="CLIENT" or risk(s) then
        return reject("Mixed, partial or priority pull.")
    end
    if not r.row then
        if not begin(r,p,s,now) then return end
        r.data=analyze(r.setup,ns.Goal(s),bucket(p.key,r.row.level,r.row.pack,r.row.family),p.key)
        r.history=r.data.enemies[description(r.row)]
        local risk=r.data.risks[r.row.level]
        r.recentRisk=risk
        if risk and risk.clean<(risk.deaths>0 and 6 or 3) then r.caution=risk end
    end
    if (s.cleaveWindow or s.extraRisk) and r.row.pack==0 then return reject("Extra attacker joined.") end
    return true
end
-- Crescendo sees only observations on this target with the same start
-- bands, opener and setup. Fail closed if the source expires mid-pull.
function ns.CrescendoPull(s,now)
    local r=run
    if not r or not saved or not saved.enabled then return end
    ns.TrackSetup(s,now)
    if not matched(r,s,"BUILD",now) or r.row.pack~=0 or r.pull.firstThreat
        or read(IsInGroup)~=false or read(UnitIsTapDenied,"target")~=false
        or read(UnitLevel,"target")~=r.row.level or ns.ExtraAttacker()
        or ns.book.weaponType~=r.row.family or not integer(clock(),r.data.at or 1e11,r.data.expiry) then return end
    local fraction,hp=ns.ApexHealth("target")
    if not fraction or fraction~=r.pull.hp or hp~=s.targetHP then return end
    if not r.peers then
        r.peers={}
        for _,row in ipairs(r.data.live) do
            if sameStart(row,r.row) and row.opener==r.row.opener then r.peers[#r.peers+1]=row end
        end
    end
    return r
end
-- ReadDecision normally records the setup later in this same update.
-- Capture it here only for a potential first-builder tie. Check every
-- comparable stratum once per pull so conflicting results veto a change.
function ns.PlaybookCandidate(s,now)
    local r=run
    if not saved or not saved.enabled or not saved.encore or not r then return end
    ns.TrackSetup(s,now)
    if not matched(r,s,"BUILD",now) then return end
    local row=r.row
    if not r.history or r.caution or not integer(clock(),r.data.at or 1e11,r.data.expiry)
        or row.pack~=0 or row.builder~="none" or row.spender~="none" or row.cooldown~=0
        or row.points~=s.cp or row.energy~=floor(s.energy/10+.5) or r.pull.firstThreat or r.pull.drops~=0
        or not numeric(now-r.at,0,1.25) or read(IsInGroup)~=false or read(UnitIsTapDenied,"target")~=false
        or read(UnitLevel,"target")~=row.level or not numeric(ns.ApexHealth("target"),.9,1)
        or ns.ExtraAttacker() then return end
    if not r.checked then
        r.checked=true
        local best,winner
        for _,g in ipairs(r.history.builders) do
            local x=g.pair
            if x and allowed(x,s.config) and fits(row,x) then
                if x.metric==x.goalMetric and x.winner then
                    if winner and x.winner~=winner then
                        r.conflict=true
                        return nil,true
                    end
                    winner=x.winner
                end
                if x.strongGoal and (not best or better(x,best)) then best=x end
            end
        end
        r.choice=best
    end
    return r.choice,r.conflict
end
function ns.PlaybookDecision(s,key,reason,now)
    if s.playbookCue or s.playbookReason or s.playbookFinish then
        s.playbookCue,s.playbookReason,s.playbookFinish=nil,nil,nil
    end
    if not saved or not saved.enabled then return end
    local r=run
    if not r then
        if reason=="OPENER" and s.valid and s.stealth and s.melee and not risk(s) then openerHint(s,key) end
        return
    end
    if not matched(r,s,reason,now) then return end
    r.estimate=nil
    -- A replacement snapshot may veto a pending hold before the swing.
    -- In that case a kill cannot be counted as following the old advice.
    if r.swing and (r.swing.cp~=s.cp or s.veto or s.confirmEnergy or s.actionDeadline or s.poolCost
        or s.threatCost or s.escapeCost or s.personalHold or s.holdBurst or s.groupCast or s.dangerCast
        or s.pressure or s.danger and s.danger~=0) then r.swing=nil end
    if s.veto then s.crescendoObservation=nil return end
    if s.confirmEnergy or s.actionDeadline or reason=="CONFIRM" then return end
    if reason=="SAVE" and s.chain and s.lifetime and s.lifetime<=1.1 and s.usable[key] then
        r.save=r.save or now
    elseif r.save and not r.spendAt then r.save=nil end
    if s.config.held or s.config.strategy~="balanced" then return end
    if s.encoreReason and key==s.encoreKey and reason=="BUILD" then
        s.playbookCue,s.playbookReason=s.encoreCue,s.encoreReason
        return
    end
    if r.caution then return end
    if not close(r,s,key,reason,now) and not s.crescendoKey then advice(r,s,key,reason,now) end
    if s.crescendoReason and key==s.crescendoKey and reason==s.crescendoAction then
        s.playbookCue,s.playbookReason=s.crescendoCue,s.crescendoReason
    end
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
    if ns.CrescendoCast then ns.CrescendoCast(r,s,move,now) end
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
    if ns.CrescendoKill then ns.CrescendoKill(r,now) end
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
    expireFailures(now)
    local rows=saved.rows
    local kept=0
    for i=1,#rows do
        if fresh(rows[i],now) then kept=kept+1 rows[kept]=rows[i] else unindex(rows[i]) end
    end
    for i=#rows,kept+1,-1 do rows[i]=nil end
    if #rows>=limit then unindex(table.remove(rows,1)) end
    rows[#rows+1]=row
    indexRow(row)
    if ns.CrescendoEnd then ns.CrescendoEnd(r) end
    prior={row=row,kill=r.kill,at=r.at}
    local reward=ns.apex and ns.apex.pending
    if row.pack==0 and row.enemy:match("/field$") and reward and reward.at==r.kill
        and reward.key==row.enemy and reward.dt==row.seconds then prior.reward=reward end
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
local function historyStats(result,now,setup)
    local builds={}
    if saved then
        for _,f in ipairs(saved.failures) do
            if fresh(f,now) and setup==f.setup and ns.book.weaponType==f.family then
                result.failures=result.failures+1
                if f.kind=="death" then result.deaths=result.deaths+1 end
            end
        end
        for i=#saved.rows,1,-1 do
            local r=saved.rows[i]
            if fresh(r,now) then
                result.stored=result.stored+1
                local id=r.setup.."#"..(r.family or "")
                local b=builds[id]
                if not b then
                    -- Anonymous setup numbers are local to this report.
                    -- Do not hand the UI saved rows or a raw trait stamp.
                    local level,main,off=r.setup:match("^(%d+)%.(%d+)%.(%d+)%.")
                    result.builds=result.builds+1
                    b={index=result.builds,level=tonumber(level),main=tonumber(main),off=tonumber(off),
                        active=r.setup==setup and (not r.family or r.family==ns.book.weaponType),
                        family=r.family,count=0,recent=0}
                    builds[id]=b
                    result.buildRows[b.index]=b
                end
                b.count=b.count+1
                if now-r.date<=week then b.recent=b.recent+1 end
            end
        end
    end
    result.storage=fmt("%d/%d pulls · %d setups · 21 days",result.stored,limit,result.builds)
    local best,count=nil,0
    for reason,n in pairs(histogram or {}) do
        result.histogram[reason]=n
        if n>count or n==count and reason<best then best,count=reason,n end
    end
    result.skips=best and fmt("%d skipped · %d × %s",result.rejected,count,best) or "No skips this session."
end
-- Report zero observations explicitly for an untried alternative. A
-- possible experiment is not a recommendation to override the icon.
local alternatives={spender={"evis","slice"},timing={"early","late"},policy={"reserve","spend"},style={"single","cleave"}}
local function unpaired(t,entry,c,goal)
    local known=ns.book.known
    t.experiment="Repeat this pull with the same setup and starting Energy."
    for _,axis in ipairs(axes) do
        local g=entry.single[axis]
        if g and (not run or run.row and sameStart(run.row,g.row)) then
            local a=g.row[axis]
            local b
            if axis=="opener" then
                if a~="plain" then b="plain"
                elseif known.garrote then b="garrote"
                elseif known.cheap then b="cheap"
                elseif known.ambush and c.dagger and ns.book.hasDagger then b="ambush" end
            elseif axis~="spender" or known.evis and known.slice then
                local arms=alternatives[axis]
                if arms then b=a==arms[1] and arms[2] or arms[1] end
            end
            if b then
                local x=compareArms(g,a,b,goal)
                if allowed(x,c) then
                    t.deficit=fmt("%s %d (+%d) · %s 0 (+6)",actions[a],x.countA,x.needA,actions[b])
                    t.experiment=fmt("%s · compare %s when eligible. Keep other choices alike.",x.cooldown or x.axis,actions[b])
                    return
                end
            end
        end
    end
end
-- A single observed builder has no comparison row. Still show its
-- matched denominator and the zero on the other side without inventing
-- a winner. Never combine different first spends or start bands.
local function experiment(t,entry,c,goal,pick)
    if pick then
        t.deficit=fmt("%s %d (+%d) · %s %d (+%d)",actions[pick.a],pick.countA,pick.needA,
            actions[pick.b],pick.countB,pick.needB)
        t.experiment=t.nextStep
        if pick.needA+pick.needB>0 then
            local name=actions[pick.needA>pick.needB and pick.a or pick.b]
            t.experiment=fmt("Alternate %s options. Try %s next if eligible.",pick.axis:lower(),name)
        elseif not pick.winner then t.experiment=pick.headline end
    elseif entry then unpaired(t,entry,c,goal) end
    if not entry or not c.dagger or not ns.book or ns.book.hasDagger~=true or not ns.book.known.backstab
        or c.strategy~="balanced" or c.held then return end
    local best
    for _,g in ipairs(entry.builders) do
        if (not run or run.row and sameStart(run.row,g.row) and run.row.opener==g.row.opener)
            and g.row.pack==0 and g.row.enemy:match("/field$") then
            local x=g.pair or compareArms(g,"backstab","strike",goal)
            if not best or better(x,best) then best=x end
        end
    end
    if not best then return end
    local a,b=best.goalA,best.goalB
    t.builderDeficit=fmt("7d %s · Backstab %d (+%d) · Strike %d (+%d)",units[best.goalMetric],
        a,max(0,12-a),b,max(0,12-b))
    t.builderExperiment=best.strongGoal and nextStep(best)
        or goal=="dps" and a+b==0 and "Use matched personal meter readings for both builders."
        or goal=="xp" and a+b==0 and "Repeat this enemy within 30s to measure cycle time."
        or a>=12 and b>=12 and "Results are unclear. Alternate first builders on like pulls."
        or fmt("Try %s first if usable. Keep the pull and other choices alike.",a<b and "Backstab" or "Sinister Strike")
    if run and run.conflict then t.builderExperiment="Groups disagree. Repeat both builders with the same first spend." end
    if not pick then
        t.deficit=fmt("Backstab %d (+%d) · Strike %d (+%d)",best.countA,best.needA,best.countB,best.needB)
        t.experiment=fmt("Try %s as the first builder if usable.",best.countA<best.countB and "Backstab" or "Sinister Strike")
    end
end
-- Show actual first spenders at each threshold. These descriptive rows
-- are never a vote for a live action. Live comparisons additionally
-- require the same resources and available actions at the decision.
local function firstSpenders(entry)
    local out={}
    local peers=entry and entry.recent
    local sample=peers and peers[#peers]
    for cp=1,5 do
        local slice,times,cycles=0,{},{}
        for _,r in ipairs(peers or {}) do
            if r.cp==cp and sameStart(r,sample) and r.builder==sample.builder and r.opener==sample.opener
                and r.cooldown==sample.cooldown and r.timing==sample.timing then
                if r.spender=="slice" then slice=slice+1
                elseif r.spender=="evis" then
                    times[#times+1]=r.seconds
                    if r.gap then cycles[#cycles+1]=r.seconds+r.gap end
                end
            end
        end
        out[cp]={cp=cp,evis=#times,slice=slice,seconds=distribution(times).median,
            cycles=#cycles,cycle=distribution(cycles).median}
    end
    return out
end
function ns.PlaybookSummary(expectedSetup)
    local result={enabled=saved and saved.enabled or false,kills=0,situations=0,rejected=rejected or 0,
        encore=saved and saved.enabled and saved.encore==true or false,histogram={},stored=0,builds=0,buildRows={},recent=0,capacity=limit,
        failures=0,deaths=0,stale=0,liveLimit=liveLimit,finishers={},xpSamples=0,cycleSamples=0,
        gapReason=gapReason or "No return gaps excluded this session.",gapSkips=gapSkips or 0,
        lastReason=lastReason,headline="Personal playbook is off.",confidence="Off",rows={},enemies={},
        detail="Opt in to compare similar solo kills.",nextStep="Use /stempo playbook on.",
        evidence=fmt("Up to %d pulls for this character, retained for 21 days.",limit),
        deficit="Need six matched pulls per choice, three this week.",experiment="Start with a fresh solo pull.",
        finish=lastFinish or "Finishes need six recent casts on similar enemies."}
    local c=result.enabled and ns.RotationConfig()
    local setup=c and signature(c)
    result.contextMatches=not expectedSetup or setup==expectedSetup
    historyStats(result,saved and clock(),setup)
    if not result.enabled then return result end
    local data=analyze(setup,ns.Goal({config=c}))
    result.kills,result.situations,result.recent=data.kills,data.situations,data.recent
    result.stale=data.kills-data.recent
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
    result.finishers=firstSpenders(info)
    if info then
        result.evidence=fmt("%s · %d kills · median %.1fs",situation,info.count,distribution(info.times).median)
        result.cycleSamples=#info.recentReturns
        result.xpSamples=info.xpSamples or 0
    end
    local pick
    for i,x in ipairs(data.rows) do
        local copy={}
        for k,v in pairs(x) do if k~="control" then copy[k]=v end end
        copy.eligible=allowed(x,c) and true or false
        if not copy.eligible and copy.winner then copy.headline="Comparison only · honor rotation settings." copy.winner=nil end
        result.rows[i]=copy
        if x.situation==situation and (not run or run.row and fits(run.row,x))
            and (not pick or not pick.winner and copy.winner) and copy.eligible then pick=x end
    end
    if pick then
        result.headline,result.confidence=pick.headline,pick.confidence
        result.evidence,result.detail=pick.evidence,pick.situation.."   "..pick.detail
        result.metrics=pick.metrics
        if pick.winner then result.nextStep=nextStep(pick) end
    end
    if setup then
        experiment(result,info,c,data.goal,pick)
        if info and not (pick and pick.winner) then result.nextStep=result.experiment end
    else result.experiment=result.nextStep end
    return result
end
function ns.PlaybookCommand(arg)
    if InCombatLockdown() then return print("Wait until combat ends.") end
    arg=(arg or ""):lower():match("^%s*(.-)%s*$")
    if arg=="reset" then
        ns.InitPlaybook(true)
        return print("Personal playbook cleared and turned off.")
    elseif arg=="on" or arg=="off" then
        if not saved and arg=="on" then saved={version=1,rows={},failures={}} ns.db.playbook=saved end
        if saved then saved.enabled=arg=="on" end
        if saved and not saved.enabled then
            saved.encore,saved.crescendo=false,nil
            if ns.InitCrescendo then ns.InitCrescendo(saved) end
            if ns.ResetEncore then ns.ResetEncore() end
        end
        run,prior,opening,cache,lastFinish,watch=nil,nil,nil,nil,nil,nil
        traits=arg=="on" and tree() or nil
        print(arg=="on" and fmt("Playbook on. Save up to %d clean pulls and %d failed attempts for 21 days on this character.",limit,failureLimit) or "Playbook off. Saved pulls retained.")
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
    print(v.storage)
    if v.enabled then print(fmt("%d recent returns · %d with XP · %d gaps excluded. %s",v.cycleSamples,v.xpSamples,v.gapSkips,v.gapReason)) end
    if v.enabled then print(fmt("%d older than one week · %d failed attempts including %d deaths on this setup.",v.stale,v.failures,v.deaths)) end
    if v.metrics then print(v.metrics) end
    if v.lastReason then print("Last skip   "..v.lastReason) end
    if v.enabled then
        print(v.finish)
        print(v.deficit)
        print(v.experiment)
    end
    if arg=="list" then
        for reason,n in pairs(v.histogram) do print(fmt("Skipped %d × %s",n,reason)) end
        for _,b in ipairs(v.buildRows) do
            print(fmt("Setup %d%s · L%d · weapons %d/%d · %d kills, %d this week",b.index,
                b.active and " (current)" or "",b.level,b.main,b.off,b.count,b.recent))
        end
        for _,e in ipairs(v.enemies) do
            local gap=e.gap and fmt("   Gap %.1fs (%d returns)",e.gap,e.returns) or ""
            print(fmt("%s   %d kills   Median %.1fs%s",e.situation,e.count,e.median,gap))
        end
        for _,x in ipairs(v.rows) do
            print(fmt("%s   %s   %s · %s",x.situation,x.axis,x.headline,x.confidence))
            print(x.detail.."   "..x.evidence)
            print(fmt("Last week %d/%d · need %d/%d more",x.recentA,x.recentB,x.needA,x.needB))
            print(x.metrics)
        end
        print("Comparisons weight each older week half as much. Cycle includes a similar return within 30s. DPS needs a matched personal meter.")
        print("Observed associations only. Outside damage and movement can affect results.")
    end
    if not v.enabled or v.nextStep~=v.experiment then print(v.nextStep) end
    return v
end

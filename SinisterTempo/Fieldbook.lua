local _,ns=...
local fmt=string.format
local records,trials,kills,total,pendingOpen,openerCache
function ns.ClearOpening() pendingOpen=nil end
local counts={"kills","early","late","cheap","ambush","garrote","heals","control","evis","slice"}
local function valid(v,max)
    return type(v)=="number" and v>=0 and v<=max and v%1==0
end
local function restore(r)
    if type(r)~="table" or type(r.key)~="string" or #r.key>48 or not r.key:match("^%d+/%d+/%a+$")
        or not valid(r.kills,9999) or r.kills<1 or type(r.mean)~="number" or not (r.mean>=1 and r.mean<=180) then return end
    local row={key=r.key,mean=r.mean}
    for _,k in ipairs(counts) do
        if not valid(r[k],r.kills) then return end
        row[k]=r[k]
    end
    if row.early+row.late>row.kills or row.cheap+row.ambush+row.garrote>row.kills
        or row.control+row.heals>row.kills or row.evis+row.slice>row.kills then return end
    return row
end
function ns.InitFieldbook(reset)
    records,trials,kills,total,pendingOpen,openerCache={},{},0,0,nil,nil
    local saved=ns.db.fieldbook
    ns.db.fieldbook={}
    if not reset and type(saved)=="table" then
        for i=math.max(1,#saved-47),#saved do
            local row=restore(saved[i])
            if row and not records[row.key] then
                records[row.key]=row
                table.insert(ns.db.fieldbook,row)
            end
        end
    end
end

-- Snapshot only ordinary settings. Reject a comparison if any of these change mid-pull.
local settings={"strategy","goal","fight","preset","levelDirect","threshold","autoFinish","opener","dagger",
    "kick","kickHeals","kickPredict","cleave","burst","rush","blade","cold","held","burstOnly","margin","survival"}
function ns.TrackSetup(s,now)
    local a=ns.CurrentPull()
    if not a or not a.key or not a.full or not s.valid then return end
    s.trialPull,s.trialTime=a,now
    if a.mixed then return end
    local cfg,book=s.config,ns.book
    if not a.setup then
        if pendingOpen and pendingOpen.enemy==a.key and now-pendingOpen.at<=1.25 then a.opening=pendingOpen.move end
        pendingOpen=nil
        local setup={lethality=book.lethality,efficient=book.efficient,sliceTalent=book.sliceTalent,offhand=book.offhandID,weapon=book.weaponID,flash=book.flash,boot=book.boot,known=s.known,short=s.short,
            energy=s.energy and math.floor(s.energy/25),cp=s.cp}
        for _,k in ipairs(settings) do setup[k]=cfg[k] end
        a.setup=setup
    else
        local t=a.setup
        if t.lethality~=book.lethality or t.sliceTalent~=book.sliceTalent or t.efficient~=book.efficient then a.mixed=true end
        if t.offhand~=book.offhandID or t.weapon~=book.weaponID or t.flash~=book.flash or t.boot~=book.boot or s.known~=t.known then a.mixed=true end
        for _,k in ipairs(settings) do if t[k]~=cfg[k] then a.mixed=true break end end
    end
end

local moves={"strike","backstab","shank","cheap","ambush","garrote","slice","evis","blade","rush"}
function ns.TrackMove(id,s,now)
    local a=ns.CurrentPull()
    if s.stealth and s.openerKey and id and s.known then
        for _,move in ipairs({"cheap","garrote","ambush"}) do
            if id==s.known[move] then
                pendingOpen={enemy=s.openerKey,move=move,at=now}
                return
            end
        end
    end
    if not a or a~=s.trialPull or now-s.trialTime>1.25 or not s.known or not id then return end
    for _,key in ipairs(moves) do
        if id==s.known[key] then
            if key=="strike" or key=="backstab" or key=="evis" then
                a.finalAttack=now
                a.heldEnergy=nil
            end
            if key=="blade" or key=="rush" then
                if not a.cooldown then a.cooldown,a.cdName=now,key end
            elseif key=="slice" or key=="evis" then
                a.spend=a.spend or key
            elseif not a.opening and not a.spend then
                a.opening=key
            end
            return
        end
    end
end

local function addTrial(a,dt)
    local t=a.setup
    if not t or a.mixed or not t.weapon or not t.energy or not t.cp or not a.spend or not a.opening then return end
    local common={a.key,a.cdName or "none",t.energy,t.cp,t.flash or "?",tostring(t.boot),t.lethality or "-",t.efficient or "-",t.sliceTalent or "-"}
    for _,move in ipairs(moves) do common[#common+1]=t.known[move] or 0 end
    for _,k in ipairs(settings) do
        if k~="autoFinish" and k~="threshold" and k~="dagger" and k~="levelDirect" and k~="opener" then
            common[#common+1]=tostring(t[k])
        end
    end
    local timing=a.cooldown and (a.cooldown-a.time<=3 and "early" or "delayed") or "none"
    local finish=t.short and t.autoFinish and t.fight=="level" and t.strategy=="balanced" and "adaptive" or t.threshold.." CP"
    if #trials>=96 then table.remove(trials,1) end
    openerCache=nil
    local held=a.heldEnergy and a.time+dt-a.heldEnergy
    local late=a.finalAttack and a.time+dt-a.finalAttack
    local policy=held and held>=.12 and held<=1.5 and "reserve" or late and late>=0 and late<=.8 and "attack" or nil
    local row={base=table.concat(common,"/"),key=a.key,seconds=dt,finish=finish,
        policy=policy,opener=t.opener or "auto",gear=t.weapon,off=t.offhand,dagger=t.dagger,goal=t.goal,
        strategy=t.strategy,known=t.known,mode=t.fight,
        spender=a.spend,timing=timing,weapon=tostring(t.weapon).."/"..tostring(t.offhand or 0)..(t.dagger and " dagger" or " strike"),
        direct=t.levelDirect,opening=a.opening}
    trials[#trials+1]=row
    a.cycleTrial=row
end

function ns.RecordKill(a,now)
    if not a.full or not a.key then return end
    local dt=now-a.time
    kills,total=kills+1,total+dt
    local row=records[a.key]
    if not row then
        local list=ns.db.fieldbook
        if #list>=48 then records[table.remove(list,1).key]=nil end
        row={key=a.key}
        list[#list+1],records[a.key]=row,row
    end
    if not row.kills or row.kills>=9999 then
        for _,k in ipairs(counts) do row[k]=0 end
        row.mean=dt
    end
    row.kills=row.kills+1
    row.mean=row.mean+(dt-row.mean)/row.kills
    local function bump(k) row[k]=row[k]+1 end
    if a.cooldown then bump(now-a.cooldown<=3 and "late" or "early") end
    if a.spend then bump(a.spend) end
    if a.opening=="cheap" or a.opening=="ambush" or a.opening=="garrote" then bump(a.opening) end
    if a.firstThreat then bump(a.firstThreat.kind=="control" and "control" or "heals") end
    addTrial(a,dt)
end
function ns.FieldReport(key)
    local r=records[key]
    if not r then return end
    print(fmt("Fieldbook   %d kills   %.1fs mean   First threats %d heals, %d controls",r.kills,r.mean,r.heals,r.control))
    print(fmt("Recorded openings   Cheap Shot %d   Ambush %d   Garrote %d   First spend   Eviscerate %d   Slice %d",
        r.cheap,r.ambush,r.garrote,r.evis,r.slice))
    print(fmt("First Blade Flurry or Adrenaline Rush   %d within 3s of death out of %d uses",r.late,r.late+r.early))
end

-- Group only on demand. Compare a single dimension within a shared setup.
local axes={"finish","spender","timing","weapon","opening","policy"}
local function sameOpenerSetup(v,s)
    return v.gear==ns.book.weaponID and v.off==ns.book.offhandID and v.known==s.known
        and v.goal==s.config.goal and v.strategy==s.config.strategy and v.mode==s.config.fight
        and v.dagger==s.config.dagger and v.direct==s.config.levelDirect
end
local function comparison(axis,key,s,includeReturn)
    local groups={}
    for _,v in ipairs(trials) do
        if (not key or v.key==key) and (not s or sameOpenerSetup(v,s))
            and (axis~="policy" or v.policy and v.cycle) and (not includeReturn or v.cycle) then
            local parts={v.base}
            if axis~="opening" then parts[#parts+1]=v.opener end
            if axis~="spender" then parts[#parts+1]=tostring(v.direct) end
            for _,other in ipairs(axes) do
                if other~=axis and other~="policy" and not (axis=="weapon" and other=="opening"
                    and (v.opening=="strike" or v.opening=="backstab")) then parts[#parts+1]=v[other] end
            end
            local group=table.concat(parts,":")
            local rows=groups[group] or {}
            groups[group]=rows
            local label=v[axis]
            local r=rows[label] or {n=0,sum=0,lo=181,hi=0,name=label,key=v.key}
            rows[label]=r
            local seconds=(axis=="policy" or includeReturn) and v.cycle or v.seconds
            r.n,r.sum,r.lo,r.hi=r.n+1,r.sum+seconds,math.min(r.lo,seconds),math.max(r.hi,seconds)
            r.mean=r.sum/r.n
        end
    end
    local first,second,score,bestID
    for group,rows in pairs(groups) do
        for name,x in pairs(rows) do
            for other,y in pairs(rows) do
                local n=math.min(x.n,y.n)
                if name<other and n>=5 and (not score or n>score or n==score and group..name..other<bestID) then
                    first,second=x,y
                    score,bestID=n,group..name..other
                end
            end
        end
    end
    if not first then return end
    if first.mean>second.mean then first,second=second,first end
    return first,second,first.hi<second.lo and first.mean<=second.mean*.92
end
function ns.ClearOpenerCache() openerCache=nil end
function ns.TestedOpener(key,s)
    if not key or not trials or #trials<10 then return end
    local candidate=openerCache
    if candidate and candidate.key==key and sameOpenerSetup(candidate,s) then return candidate.name end
    local best,_,clear=comparison("opening",key,s)
    -- An XP opener must also win across repeated returns when comparable
    -- cycle samples exist. A conflict leaves the existing default intact.
    if s.config.goal=="xp" then
        local cycle,_,stable=comparison("opening",key,s,true)
        if cycle then clear=stable and (not clear or best.name==cycle.name) best=cycle end
    end
    openerCache={gear=ns.book.weaponID,off=ns.book.offhandID,known=s.known,mode=s.config.fight,
        goal=s.config.goal,strategy=s.config.strategy,dagger=s.config.dagger,direct=s.config.levelDirect,
        key=key,name=clear and best.name or nil}
    return openerCache.name
end
function ns.BestCycle(key,s)
    if not key or not trials or #trials<10 then return end
    local a,b,clear=comparison("finish",key,s,true)
    if clear then return tonumber(a.name:match("^([234]) CP$")),a.mean,b.mean end
end
function ns.TrialReport()
    local a=ns.CurrentPull()
    local key=a and a.key
    print(fmt("Session trials   %d eligible kills   %s   Five per option required",#trials,key or "All enemy types"))
    local matched=false
    for _,axis in ipairs(axes) do
        local x,y,clear=comparison(axis,key)
        if x then
            matched=true
            print(fmt("%s   %s   %s %.1fs (%d)   %s %.1fs (%d)   %s",x.key,axis=="policy" and "Energy policy including return" or axis,x.name,x.mean,x.n,y.name,y.mean,y.n,
                clear and ("Retest "..x.name.." on similar pulls.") or "Inconclusive"))
        end
    end
    if not matched then return print("No matched pairs yet. Keep the enemy and setup constant and vary one choice.") end
    print("Observed kill times can include outside damage. Settings stay unchanged.")
end
function ns.InstinctReport()
    local mid,initial,covered=ns.SessionEnergy()
    local ready,responses=ns.SessionKicks()
    local missed,late=ns.FinisherStats()
    print(fmt("Instinct   %d complete kills   %.1fs fighting   %.1fs mean",kills,total,kills>0 and total/kills or 0))
    print(fmt("Energy capped   %.1fs at start, %.1fs later over %.1fs read   Kick casts during cues %d/%d",
        initial,mid,covered,responses,ready))
    print(fmt("Unspent finisher opportunities %d   Late cooldowns %d",missed,late))
    local gap=ns.PullGap()
    if gap and kills>0 then
        print(fmt("Median quick return %.1fs   Estimated fight + return %.1fs",gap,total/kills+gap))
    end
    if ready>=3 and responses*2<ready then print("Review Kick cues with /stempo replay then /stempo explain. A cast does not confirm an interrupt.")
    elseif missed>=3 then print("Review unspent points with /stempo replay then /stempo explain.")
    elseif covered>=30 and mid>.1*covered then print("Try spending a builder before the next Energy tick.")
    elseif late>=3 then print("Test an earlier cooldown on comparable pulls.") end
    ns.TrialReport()
    if ns.db.goal=="xp" then ns.XPReport() end
end

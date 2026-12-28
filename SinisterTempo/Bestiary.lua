local _,ns=...

-- Precision tracks the first urgent cast. Keep a short list of distinct
-- abilities as well, so that a later heal can have its own response window.
-- Pulls are already invalidated by Learning on a heal or identity change.
local limit,slots,slack=48,6,.60
local records={}
local environments={field=true,elite=true,party=true,raid=true,boss=true,dungeonBoss=true,raidBoss=true}
local function public(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end
local function inspect(t)
    return public(t) and type(t)=="table" and canaccesstable and canaccesstable(t)
end
local function between(v,lo,hi)
    return public(v) and type(v)=="number" and v>=lo and v<=hi
end
local function integer(v,lo,hi)
    return between(v,lo,hi) and v%1==0
end
local function creature(key)
    if not public(key) or type(key)~="string" or #key>48 then return end
    local id,level,env=key:match("^([1-9]%d*)/([1-9]%d*)/(%a+)$")
    if id and #id<=10 and tonumber(id)<=2147483647 and tonumber(level)<=100 and environments[env] then return tonumber(id) end
end
local function find(list,id,channel)
    if not list then return end
    for _,c in ipairs(list) do
        if c.id==id and c.channel==channel then return c end
    end
end
local function restore(v)
    if not inspect(v) or not creature(v.key) or not integer(v.flees,0,20) or not inspect(v.spells) then return end
    local row={key=v.key,flees=v.flees,spells={}}
    for i=1,math.min(slots,#v.spells) do
        local c=v.spells[i]
        if inspect(c) and integer(c.id,1,99999999) and public(c.channel) and type(c.channel)=="boolean"
            and public(c.kind) and (c.kind=="heal" or c.kind=="danger" or c.kind=="control" or c.kind=="ability")
            and integer(c.count,1,20) and between(c.time,0,180) and not find(row.spells,c.id,c.channel) then
            local r={id=c.id,channel=c.channel,kind=c.kind,count=c.count,time=c.time}
            if integer(c.periodCount,1,c.count) and between(c.period,2,90) then
                r.period,r.periodCount=c.period,c.periodCount
            end
            row.spells[#row.spells+1]=r
        end
    end
    if row.flees>0 or #row.spells>0 then return row end
end

function ns.InitBestiary(reset)
    records={}
    local old=ns.db.bestiary
    ns.db.bestiary={}
    if reset or not inspect(old) then return end
    for i=math.max(1,#old-limit+1),#old do
        local row=restore(old[i])
        if row and not records[row.key] then
            records[row.key]=row
            table.insert(ns.db.bestiary,row)
        end
    end
end
function ns.BestiaryEntry(key)
    if creature(key) then return records[key] end
end

-- Validate current identities independently of labels. A previous custom
-- danger mark stops influencing predictions as soon as the player removes it.
local function classify(id,npc)
    local profile=ns.enemyProfiles and ns.enemyProfiles[npc]
    local ability=profile and profile.spells and profile.spells[id]
    if ability and (ability.priority=="heal" or ability.priority=="control" or ability.priority=="danger") then
        return ability.priority
    end
    local boss=ns.roster and ns.roster[npc]
    if boss and boss.spell==id and (boss.priority=="heal" or boss.priority=="control" or boss.priority=="danger") then
        return boss.priority
    end
    if ns.IsHealingCast(nil,id) then return "heal" end
    if ns.ControlCast(nil,id) then return "control" end
    if ns.db.dangerIDs and ns.db.dangerIDs[id] then return "danger" end
    return "ability"
end

local function current(a,now,s)
    if not a or not a.full or a.mixed or not a.key or not ns.db.enabled or not ns.db.adaptive
        or not ns.book.pve or not between(now,a.time,a.time+180) then return end
    local npc=creature(a.key)
    if not npc then return end
    -- Snapshot already checked this identity. Never fall back to another
    -- lookup when a snapshot produced no public ID.
    local profile,id
    if s then profile,id=s.enemy,s.enemyID else profile,id=ns.IdentifyEnemy() end
    if public(id) and id==npc and (profile or not ns.enemyProfiles[npc]) then return npc end
end

local function observe(a,npc,s,now)
    local cast=s.castIdentity
    if not inspect(cast) or not public(s.interruptible) or s.interruptible~=true
        or not integer(cast.id,1,99999999) or not public(cast.channel) or type(cast.channel)~="boolean"
        or not between(cast.started,a.time*1000,now*1000) or not between(s.castEnd,now,now+180)
        or s.castEnd<=now then return end
    local start=cast.started/1000
    if now-start>=1 then return end
    local list=a.enemySpells
    local c=find(list,cast.id,cast.channel)
    if c then
        -- Delays, duplicate START events and repeated snapshots are one cast.
        local dt=start-c.last
        if dt<2 then return end
        c.last=start
        if dt>90 or (c.period and math.abs(c.period-dt)>slack) then
            c.irregular=true
        elseif not c.period then c.period=dt end
        return
    end
    if list and #list>=slots then return end
    if not list then list={} a.enemySpells=list end
    list[#list+1]={id=cast.id,channel=cast.channel,kind=classify(cast.id,npc),time=start-a.time,last=start}
end

-- No movement, creature type, threat loss, fear aura or missing target
-- establishes a retreat. Accept only an exact monster emote from this spawn.
local fleeText=" attempts to run away in fear!"
function ns.NoteFlee(message,senderGUID,now)
    if not public(message) or type(message)~="string" or not public(senderGUID) or type(senderGUID)~="string" then return end
    local a=ns.CurrentPull()
    if not a or not a.hp or a.hp<=0 or a.hp>.30 or not current(a,now) or now-a.seen>1 then return end
    local ok,guid=pcall(UnitGUID,"target")
    if not ok or not public(guid) or guid~=senderGUID then return end
    if message~="%s"..fleeText then
        local found,name=pcall(UnitName,"target")
        if not found or not public(name) or type(name)~="string" or name=="" or message~=name..fleeText then return end
    end
    a.fled=true
    return true
end

-- A missed or inconsistent window expires. Never advance a timer by assuming
-- an unseen cast took place. Repeat windows anchor on an actual cast start.
local function predict(a,npc,row,now)
    local best
    for _,c in ipairs(row.spells) do
        if c.count>=2 and c.kind~="ability" and classify(c.id,npc)==c.kind then
            local seen=find(a.enemySpells,c.id,c.channel)
            local period=c.periodCount and c.periodCount>=2 and c.period or nil
            local due
            if not seen then due=a.time+c.time
            elseif period and not seen.irregular and seen.kind==c.kind and math.abs(seen.time-c.time)<=slack
                and (not seen.period or math.abs(seen.period-period)<=slack) then
                due=seen.last+period
            end
            if due and due+.15>now and (not best or due<best.due) then
                best={id=c.id,kind=c.kind,time=c.time,channel=c.channel,count=c.count,
                    period=period,due=due,expires=due+.15}
            end
        end
    end
    return best
end

function ns.BestiaryThreat(now,s)
    local a=ns.CurrentPull()
    local row=a and records[a.key]
    if not row then return end
    local npc=current(a,now,s)
    if npc then return predict(a,npc,row,now) end
end

function ns.ObserveBestiary(s,now)
    s.enemyThreat,s.fleeRisk=nil,nil
    if not s.valid or not s.config.adaptive or s.stealth or s.controlled or s.switchOnly or s.busy then return end
    local a=ns.CurrentPull()
    local row=a and records[a.key]
    if not row and not s.castIdentity then return end
    local npc=current(a,now,s)
    if not npc then return end
    if s.castIdentity then observe(a,npc,s,now) end
    if not row then return end
    if row.flees>=2 and a.hp>0 and a.hp<=.30 then s.fleeRisk=true end
    if s.config.kick and not s.kickBlocked and not s.interruptible and not s.castActive then
        s.enemyThreat=predict(a,npc,row,now)
    end
end

-- Replace a type's evidence on each comparable kill. Missing abilities
-- retire immediately. Two consistent starts, and independently two consistent
-- intervals, are necessary before either signal can guide a recommendation.
function ns.FinishBestiary(a,now)
    if not a.full or a.mixed or not ns.book.pve or not creature(a.key) or not between(now,a.time+1,a.time+180) then return end
    local old=records[a.key]
    if not old and not a.enemySpells and not a.fled then return end
    local list=ns.db.bestiary
    if old then
        for i,r in ipairs(list) do if r==old then table.remove(list,i) break end end
        records[a.key]=nil
    end
    if not a.enemySpells and not a.fled then return end
    local row={key=a.key,flees=a.fled and math.min(20,(old and old.flees or 0)+1) or 0,spells={}}
    for _,c in ipairs(a.enemySpells or {}) do
        local prior=old and find(old.spells,c.id,c.channel)
        local r={id=c.id,channel=c.channel,kind=c.kind,time=c.time,count=1}
        if c.period and not c.irregular then r.period,r.periodCount=c.period,1 end
        if prior and prior.kind==c.kind and math.abs(prior.time-c.time)<=slack then
            r.count=math.min(20,prior.count+1)
            if r.period and prior.period and math.abs(prior.period-r.period)<=slack then
                r.periodCount=math.min(20,prior.periodCount+1)
            end
        end
        row.spells[#row.spells+1]=r
    end
    if #list>=limit then records[table.remove(list,1).key]=nil end
    list[#list+1],records[a.key]=row,row
end

local _,ns=...
local L=ns.L
-- Keyed by the same checked creature type, player level and environment
-- as the lifetime model. Only repeated spell timing persists. Never store names of players or GUIDs.
local enemies,order,reviews
function ns.ResetPrecision(reset)
    enemies,order,reviews={},{},{checked=0,quick=0,choices=0,lower=0,gap=0,held=0}
    if not ns.db then return end
    local saved=ns.db.enemyPatterns
    ns.db.enemyPatterns={}
    if reset or type(saved)~="table" then return end
    for i=math.max(1,#saved-47),#saved do
        local v=saved[i]
        if type(v)=="table" and type(v.key)=="string" and #v.key<=48 and not enemies[v.key]
            and v.key:match("^%d+/%d+/%a+$") and (v.kind=="control" or v.kind=="heal")
            and type(v.id)=="number" and v.id>0 and v.id<100000000 and v.id%1==0
            and type(v.time)=="number" and v.time>=0 and v.time<=180 then
            local c={kind=v.kind,time=v.time,id=v.id}
            if type(v.period)=="number" and v.period>=2 and v.period<=90 then c.period=v.period end
            enemies[v.key]={kills=0,control=0,heals=0,outcomes={},casts={c,c},saved=true}
            order[#order+1]=v.key
            ns.db.enemyPatterns[#ns.db.enemyPatterns+1]={key=v.key,kind=c.kind,time=c.time,id=c.id,period=c.period}
        end
    end
end
ns.ResetPrecision()

local function remember(a)
    if not a or not a.key then return end
    local r=enemies[a.key]
    if not r then
        if #order>=48 then enemies[table.remove(order,1)]=nil end
        r={kills=0,control=0,heals=0,outcomes={},casts={}}
        enemies[a.key]=r
        order[#order+1]=a.key
    end
    return r
end

function ns.KillFactor()
    local a=ns.CurrentPull()
    local r=a and enemies[a.key]
    if not r or #r.outcomes<3 then return .60 end
    local late=0
    for _,v in ipairs(r.outcomes) do if not v then late=late+1 end end
    -- Only reduce confidence. Outcomes can include damage from others.
    return math.max(.30,.60-.30*late/#r.outcomes)
end

-- One first-cast observation per pull. Duplicate starts and delayed
-- cast updates never add samples or restart the clock.
function ns.RecordEnemyCast(s,now)
    if not s.interruptible or not s.castIdentity or not (s.healing or s.dangerCast) then return end
    local a=ns.CurrentPull()
    if not a or not a.full or not a.key then return end
    local id=s.castIdentity.id
    local started=s.castIdentity.started
    local begin=started and started/1000
    if not begin or not (begin>=a.time and begin<=now and now-begin<1) then return end
    local label=s.castIdentity.name
    if type(label)~="string" or label=="" or #label>96 or label:find("[|%c]") then label=nil end
    if type(id)~="number" or not (id>0 and id<100000000) then id=nil end
    if not (id or label) then return end
    local first=a.firstThreat
    if first then
        if id and id==first.id and first.kind==(s.dangerCast and "control" or "heal") then
            local dt=begin-a.time-first.time
            if dt>=2 and dt<=90 and not first.period then first.period=dt end
            if dt>=2 then a.lastRepeat=begin end
        end
        return
    end
    a.firstThreat={label=label,id=id,kind=s.dangerCast and "control" or "heal",time=begin-a.time}
end

-- Consume only complete observations. A death near a predicted last hit
-- confirms timing, never that this Rogue dealt the killing blow.
function ns.FinishPrecision(a,now)
    if not a.full or not a.key then return end
    local r=remember(a)
    r.kills=r.kills+1
    if a.predictedAt then
        local quick=now>=a.predictedAt and now-a.predictedAt<=.8
        local list=r.outcomes
        if #list==8 then table.remove(list,1) end
        list[#list+1]=quick
        reviews.checked=reviews.checked+1
        if quick then reviews.quick=reviews.quick+1 end
    end
    if a.firstThreat then
        if a.firstThreat.kind=="control" then r.control=r.control+1 else r.heals=r.heals+1 end
    end
    if #r.casts==3 then table.remove(r.casts,1) end
    r.casts[#r.casts+1]=a.firstThreat or false
    -- Save a single aggregate, never the name, GUID or sequence of casts.
    local list=ns.db.enemyPatterns
    for i=#list,1,-1 do
        if list[i].key==a.key or not enemies[list[i].key] then table.remove(list,i) end
    end
    local b,c=r.casts[#r.casts-1],a.firstThreat
    r.saved=nil
    if b and c and c.id and b.id==c.id and b.kind==c.kind and math.abs(b.time-c.time)<=.6 then
        local period=b.period and c.period and math.abs(b.period-c.period)<=.6 and math.min(b.period,c.period) or nil
        list[#list+1]={key=a.key,id=c.id,kind=c.kind,time=math.floor(math.min(b.time,c.time)*100+.5)/100,period=period}
        r.saved=true
    end
end

function ns.OpeningHistory(key)
    local r=key and enemies[key]
    local row=r and r.saved and r.casts[#r.casts]
    return row and row.time
end

-- Require the same interruptible spell at a similar time on the two
-- previous pulls. The short reserve disappears when that window passes.
function ns.ExpectedThreat(now)
    local a=ns.CurrentPull()
    if not a or not a.key or not a.full then return end
    local r=enemies[a.key]
    if not r or #r.casts<2 then return end
    local b,c=r.casts[#r.casts-1],r.casts[#r.casts]
    if not b or not c or b.kind~=c.kind or b.id~=c.id or (not b.id and b.label~=c.label)
        or math.abs(b.time-c.time)>.6 then return end
    local due=a.time+math.min(b.time,c.time)
    local period=b.period and c.period and math.abs(b.period-c.period)<=.6 and math.min(b.period,c.period) or nil
    local first=a.firstThreat
    if first then
        if not period or not first.id or first.id~=c.id or first.kind~=c.kind
            or math.abs(first.time-math.min(b.time,c.time))>.6
            or (first.period and math.abs(first.period-period)>.6) then return end
        due=(a.lastRepeat or a.time+first.time)+period
    end
    if due+.15<=now then return end
    return due,c.label or c.kind,period
end

local moves={"strike","backstab","shank","evis"}
function ns.ObserveChoice(id,s,now)
    local a=ns.CurrentPull()
    if not id or not a or not s or not s.plan or not s.planAt or now-s.planAt>1.25
        or s.choiceUsed or s.known~=ns.book.known or a~=s.observedPull then return end
    local p=s.plan
    local actual
    for _,key in ipairs(moves) do
        if s.known[key]==id then actual=key break end
    end
    if not actual then return end
    s.choiceUsed=true
    if p.finish and p.count==1 and actual==p.first and s.usable[actual] then
        a.predictedAt=a.predictedAt or now
    end
    if p.finish or not p.byFirst or not s.usable[actual] or not s.usable[p.first] or p.limited then return end
    local damage=p.byFirst[actual]
    if not damage and actual~=p.first and s.short then
        local other=ns.PlanHorizon(s,p.threshold,false,actual)
        if other and not other.finish and other.first==actual then damage=other.damage end
    end
    if not damage then return end
    if actual==p.first then
        local alternative
        for key in pairs(p.byFirst) do
            if key~=actual and s.usable[key] then alternative=true break end
        end
        if not alternative then return end
    end
    reviews.choices=reviews.choices+1
    local gap=p.damage-damage
    if gap>math.max(1,p.damage*.025) then
        reviews.lower=reviews.lower+1
        reviews.gap=reviews.gap+gap
        reviews.last=ns.book.labels[p.first] or p.first
    end
end

function ns.WatchDecision(s,key,reason,now)
    local a=ns.CurrentPull()
    if s.plan and s.plan.first==key and reason~="CONFIRM" then
        s.planAt,s.observedPull=now,a
        ns.ShadowObserve(s,key,reason,now)
        if s.config.simRecord then ns.CaptureScenario(s,key,reason,now) end
    end
    if a and s.pooling and not a.poolCounted then
        a.poolCounted=true
        reviews.held=reviews.held+1
    end
end

L.enemyNo="Select an engaged, readable NPC to review this session's first dangerous casts."
L.enemySaved="Repeated first cast saved for this creature type and player level."
L.enemyRecord="Enemy type   %d completed pulls   First threats   %d heals   %d controls"
L.enemyCast="Latest first threat   %s at %.1fs   %s"
L.enemyTiming="Timing repeated. A brief Kick reserve may apply."
L.enemyUnknown="Timing not yet consistent."
L.precisionReview="Finishing predictions   %d of %d confirmed casts followed by death within 0.8s   %d early Kick reserves"
L.choiceReview="Alternatives   %d lower estimates in %d comparable choices   Mean projected gap ~%.0f raw damage. Review %s with /stempo plan."
L.choiceEmpty="Comparable choices   %d   No lower-damage alternative observed."
L.choiceNote="These projections overlap. They do not measure lost DPS."
function ns.EnemyReport()
    local shown=ns.HuntReport and ns.HuntReport()
    local a=ns.CurrentPull()
    if not a or not a.key then
        if not shown then print(L.enemyNo) end
        return
    end
    ns.FieldReport(a.key)
    local r=enemies[a.key]
    print(L.enemyRecord:format(r and r.kills or 0,r and r.heals or 0,r and r.control or 0))
    if r and r.saved then print(L.enemySaved) end
    local cast=a.firstThreat or (r and r.casts[#r.casts])
    if cast then
        print(L.enemyCast:format(cast.label or cast.kind,cast.time,ns.ExpectedThreat(GetTime()) and L.enemyTiming or L.enemyUnknown))
    end
    if a.typical and not shown then print(("Typical kill time   %.1fs"):format(a.typical)) end
end

function ns.PrecisionReport()
    print(L.precisionReview:format(reviews.quick,reviews.checked,reviews.held))
    if reviews.lower>0 then
        print(L.choiceReview:format(reviews.lower,reviews.choices,reviews.gap/reviews.lower,reviews.last))
        print(L.choiceNote)
    else print(L.choiceEmpty:format(reviews.choices)) end
end

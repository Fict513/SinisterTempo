-- Personal timing and route evidence. Only explicitly enabled route totals
-- survive logout. Timelines, alert state and forecast trials are session data.
local _,ns=...
local min,max,fmt=math.min,math.max,string.format
local m
local function finite(v,l,h) return type(v)=="number" and v>=l and v<=h end
local function routeName(k)
    return type(k)=="string" and #k<=16 and k:match("^[a-z0-9][a-z0-9%-_]*$") and k or nil
end
local function valid(r)
    return type(r)=="table" and routeName(r.name) and type(r.key)=="string" and #r.key<=28
        and r.key:match("^%d+/%d+/field$") and tonumber(r.key:match("/(%d+)/"))==r.level and finite(r.level,1,100) and r.level%1==0
        and finite(r.n,1,1000) and r.n%1==0 and finite(r.xp,1,1e8)
        and finite(r.dt,r.n,300*r.n) and finite(r.gap,0,30*r.n)
        and finite(r.rest,0,r.gap) and finite(r.visits,1,r.n) and r.visits%1==0
end
function ns.InitMaestro(reset)
    local old=type(ns.db.maestro)=="table" and ns.db.maestro or {}
    local db={schema=1,limit=(old.limit==0 or old.limit==1 or old.limit==3 or old.limit==4) and old.limit or 2,
        side=(old.side=="left" or old.side=="right") and old.side or "auto",
        audio=old.audio==true,hover=old.hover==true,route=routeName(old.route),routes={}}
    if not reset and old.schema==1 and type(old.routes)=="table" then
        for i=1,48 do
            local r=old.routes[i]
            if valid(r) then
                db.routes[#db.routes+1]={name=r.name,key=r.key,level=r.level,n=r.n,xp=r.xp,dt=r.dt,gap=r.gap,rest=r.rest,visits=r.visits}
            end
        end
    end
    m={seen={},scores={},enemies={},late=0,waste=0,holds=0,changes=0,repeats=0,checks={},db=db}
    ns.db.maestro,ns.maestro=db,m
    if ns.InitJourney then ns.InitJourney(reset) end
    if ns.ResetOutfit then ns.ResetOutfit() end
    if ns.InitStage then ns.InitStage(reset) end
    if ns.ResetPulse then ns.ResetPulse() end
    if db.hover and ns.EnableArmory then ns.EnableArmory() end
end
function ns.MaestroForecast(enemy,predicted,actual)
    if not m or not enemy or not predicted or not actual then return end
    local r=m.scores[enemy]
    if not r then
        if #m.enemies==48 then m.scores[table.remove(m.enemies,1)]=nil end
        r={enemy=enemy,n=0,hits=0}
        m.scores[enemy]=r
        m.enemies[#m.enemies+1]=enemy
    end
    local ok=predicted==actual and 1 or 0
    if r.n==12 then r.hits=r.hits-table.remove(r,1) end
    r[#r+1]=ok
    r.n,r.hits=#r,r.hits+ok
    m.latest,m.checks.forecast=r,true
end
function ns.MaestroTrust()
    if not m or not ns.db.adaptive then return true end
    local p=ns.CurrentPull()
    local r=p and not p.mixed and m.scores[p.key]
    return not r or r.n<6 or r.hits*2>=r.n
end
function ns.MaestroRoute(r,gap,rest)
    if not m or not m.db.route or not r or r.ambiguous or r.route~=m.db.route
        or type(r.key)~="string" then return end
    -- The second field of the public creature key is the Rogue's level.
    -- Equality of the return key also excludes level-ups between pulls.
    local level=tonumber(r.key:match("/(%d+)/field$"))
    if not level or level~=tonumber(r.level) then return end
    local row={name=r.route,key=r.key,level=level,xp=r.xp,dt=r.dt,gap=gap,rest=rest,n=1,visits=1}
    if not valid(row) then return end
    if ns.JourneyPair then ns.JourneyPair(r,r.dt+gap,rest) end
    local list=m.db.routes
    for i,a in ipairs(list) do
        if a.key==row.key and a.name==row.name and a.level==row.level then
            table.remove(list,i)
            if a.n>=1000 then
                a.n,a.visits=500,math.max(1,math.floor(a.visits*.5))
                for _,k in ipairs({"xp","dt","gap","rest"}) do a[k]=a[k]*.5 end
            end
            if a.n<1000 then
                row.n,row.visits=a.n+1,a.visits+(m.seen[a] and 0 or 1)
                for _,k in ipairs({"xp","dt","gap","rest"}) do row[k]=row[k]+a[k] end
            end
            m.seen[a]=nil
            break
        end
    end
    if #list>=48 then m.seen[table.remove(list,1)]=nil end
    list[#list+1]=row
    m.seen[row],m.checks.xp=true,true
end
function ns.MaestroRoutes()
    local list={}
    for _,r in ipairs(m.db.routes) do
        local elapsed=r.dt+r.gap
        local rate=3600*r.xp/elapsed
        local ready=r.n>=5 and elapsed>=45
        list[#list+1]={name=r.name,level=r.level,enemy=r.key:match("^%d+/%d+"),n=r.n,visits=r.visits,ready=ready,
            rate=rate,gap=r.gap/r.n,rest=r.rest/r.n,ceiling=3600*r.xp/r.dt-rate}
    end
    table.sort(list,function(a,b)
        if a.ready~=b.ready then return a.ready end
        if a.rate~=b.rate then return a.rate>b.rate end
        return a.name..a.enemy<b.name..b.enemy
    end)
    for i,r in ipairs(list) do
        for j=1,i-1 do
            local best=list[j]
            if r.ready and r.level==best.level then
                r.relative=100*(r.rate/best.rate-1)
                r.weak=r.relative<=-15
                r.leader=best.name
                break
            end
        end
    end
    return list
end
function ns.MaestroEvent(event)
    if (event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_LOGOUT" or event=="PLAYER_LEAVING_WORLD") then ns.CancelResearch() end
    if ns.EndArrange and (event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_LOGOUT" or event=="ADDON_RESTRICTION_STATE_CHANGED") then ns.EndArrange() end
    if not m then return end
    if event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_LEVEL_UP" or event=="TRAIT_CONFIG_UPDATED" or event=="PLAYER_SPECIALIZATION_CHANGED" or event=="CHARACTER_POINTS_CHANGED"
        or event=="PLAYER_TALENT_UPDATE" or event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_ENTERING_WORLD" then
        if ns.ResetOutfit then ns.ResetOutfit() end
        ns.CancelResearch()
        m.sequence,m.portfolio=nil,nil
        m.swap,m.trials=nil,nil
        m.batch,m.combination,m.lastCast=nil,nil,nil
        m.armory,m.mix,m.scores,m.enemies,m.latest,m.selected=nil,nil,{},{},nil,nil
        if event=="PLAYER_EQUIPMENT_CHANGED" then m.checks.gear=true end
    end
    if event=="PLAYER_DEAD" or event=="PLAYER_REGEN_DISABLED" then m.selected,m.fight,m.index=nil,1,1 end
    if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_ENTERING_WORLD"
        or event=="ADDON_RESTRICTION_STATE_CHANGED" then m.sound,m.previous,m.row=nil,nil,nil end
end
local sounds={interrupt="Snap",risk="Impact",finish="Tap"}
function ns.MaestroSound(kind,now)
    if not m or not m.db.audio or not PlaySoundFile or m.sound==kind then return end
    m.sound=kind
    if sounds[kind] and (not ns.db.stage or ns.db.stage[kind]) and now>=(m.quiet or 0) then
        m.quiet=now+1.25
        pcall(PlaySoundFile,"Interface\\AddOns\\SinisterTempo\\Media\\"..(ns.db.stage and ns.db.stage.soft and "Tap" or sounds[kind])..".ogg","SFX")
    end
end
function ns.MaestroDecision(s,key,reason,now)
    if not m or not ns.apex or not ns.apex.active or ns.practice or ns.replayStep or ns.db.unlocked then return end
    if not s.valid or s.busy or s.confirmEnergy or s.known~=ns.book.known then return end
    if s.boss then m.checks.boss=true end
    if m.db.audio then
        local kind
        if reason=="INTERRUPT" then
            if not (s.healing and ns.db.healSound) then kind="interrupt" end
        elseif reason=="DEFEND" or s.escapeNow then kind="risk"
        elseif key=="evis" and reason=="SPEND" and s.pace=="closing" then kind="finish" end
        ns.MaestroSound(kind,now)
    end
    local row=ns.apex.current
    if not row or not row.enemy then return end
    -- Ordinary builders and finishers report usability without an additional
    -- cooldown probe. Re-evaluate when Energy rises on an unchanged cue.
    if s.cp==5 then
        row.canSpend=s.melee and s.usable and s.usable.evis and not (s.interruptible or s.defense or s.pooling
            or s.ccRisk or s.actionDeadline) and ns.MarkerCost(s,"evis","SPEND")~=nil or nil
    end
    if reason=="SAVE" or reason=="POOL" then
        local full=s.energy and s.energy==s.maximum and s.melee and not (s.pooling or s.holdBurst or s.interruptible
            or s.ccRisk or s.threatWarning or s.actionDeadline or s.defense) and s.usable and s.usable.strike
            and s.cp and s.cp<5 and ns.MarkerCost(s,"strike","BUILD")
        row.fullSince=full and (row.fullSince or now-ns.apex.active.at) or nil
    end
    if m.row==row then return end
    local prev=m.row
    m.row=row
    local window=reason=="INTERRUPT" and s.castEnd and s.castEnd-now or
        (reason=="BUILD" or reason=="SPEND") and s.lifetime
    local reaction=ns.apex.responses[key]
    if window and window>0 and reaction and reaction.n>=5 and window<reaction.median then
        m.late=m.late+1
        row.late=true
    end
    if prev and prev.enemy==row.enemy and not prev.actual and prev.cp==s.cp and row.at-prev.at<=.4
        and row.at>=prev.at and prev.key~=key and reason=="BUILD" and prev.reason=="BUILD" then
        m.changes=m.changes+1
        if key==m.previous then m.repeats=m.repeats+1 end
        m.previous=prev.key
    else m.previous=nil end
end
function ns.MaestroFight(f)
    if not m then return end
    for i,r in ipairs(f.rows) do
        if r.actual then m.checks.cast=true end
        if r.canSpend and (r.actual=="strike" or r.actual=="backstab" or r.actual=="shank") then m.waste=m.waste+1 end
        local stop=r.delay or (f.rows[i+1] and f.rows[i+1].at or f.elapsed)-r.at
        if r.fullSince and r.at+stop-r.fullSince>=.5 then m.holds=m.holds+1 end
    end
end

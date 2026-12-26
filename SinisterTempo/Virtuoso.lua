-- Local measurements. Replays and area names live in this session only.
local _,ns=...
local min,max,abs,fmt=math.min,math.max,math.abs,string.format
local v
local function push(t,x,n)
    if #t>=n then table.remove(t,1) end
    t[#t+1]=x
end
local function finite(n,a,b) return type(n)=="number" and n>=a and n<=b end
local function zone()
    if not GetRealZoneText then return end
    local ok,z=pcall(GetRealZoneText)
    if ok and issecretvalue and not issecretvalue(z) and canaccessvalue and canaccessvalue(z)
        and type(z)=="string" and #z>0 and #z<100 and not z:find("[%c|]") then return z end
end
local moves={"strike","backstab","evis","slice","shank","rush","blade","cold","kick"}
ns.VirtuosoMoves=moves
local function saveResponses()
    local db=ns.db
    if not db.keepTiming or not db.adaptive or not db.apexWeapons then db.vTiming=nil return end
    local record={gear=db.apexWeapons}
    for _,key in ipairs(moves) do
        local r=ns.apex.responses[key]
        if r then
            local values={}
            for i,n in ipairs(r.times) do values[i]=n end
            record[key]=values
        end
    end
    db.vTiming=record
end
function ns.KeepTiming(enabled)
    ns.db.keepTiming=enabled==true
    saveResponses()
end
function ns.InitVirtuoso(clear)
    local db=ns.db
    v={scores={},cpu={},high=0,ticks=0,drift=0,flips=0,breaks={},zones={},fights={},loss={},chain={},casts={},
        pooled=0,delayed=0,early=0}
    ns.virtuoso=v
    db.keepTiming=db.keepTiming==true
    if db.vTheme~="ember" and db.vTheme~="accessible" and db.vTheme~="frost" and db.vTheme~="jade" and db.vTheme~="orchid" and db.vTheme~="dawn" then db.vTheme="classic" end
    local t=db.vTiming
    db.vTiming=nil
    if not clear and db.keepTiming and db.adaptive and type(t)=="table" and type(t.gear)=="string"
        and t.gear:match("^%d+/%d+$") and t.gear==db.apexWeapons then
        for _,k in ipairs(moves) do
            local data=t[k]
            if type(data)=="table" then
                for i=1,15 do
                    if not finite(data[i],.08,2) then break end
                    ns.ApexReaction(k,data[i])
                end
            end
        end
        saveResponses()
    end
end
function ns.VirtuosoCost(ms)
    if not v or not finite(ms,0,60000) then return end
    v.cursor=(v.cursor or 0)%256+1
    v.cpu[v.cursor]=ms
    v.high=max(v.high,ms)
end
function ns.CostStats()
    local t={}
    for i,n in ipairs(v.cpu) do t[i]=n end
    table.sort(t)
    if #t==0 then return end
    return (t[math.floor((#t+1)/2)]+t[math.ceil((#t+1)/2)])/2,t[math.ceil(#t*.95)],v.high
end
local function score(k)
    local r=v.scores[k]
    if not r then
        r={n=0,ok=0,streak=0,actual=0,estimate=0,err=0,samples=0,lost=0,delay=0}
        v.scores[k]=r
    end
    return r
end
function ns.VirtuosoForecast(k,actual)
    if not v or not k then return end
    local r=score(k)
    r.n=r.n+1
    if k==actual then r.ok=r.ok+1 r.streak=0 else r.streak=r.streak+1 end
end
function ns.VirtuosoDamage(k,expected,value)
    if not v or not k or not finite(expected,.001,1e10) or not finite(value,.001,1e10) then return end
    local r=score(k)
    r.samples=r.samples+1
    r.actual,r.estimate=r.actual+value,r.estimate+expected
    r.err=r.err+abs(value-expected)
end
function ns.VirtuosoLost(key,amount)
    if not v or not finite(amount,0,1e9) then return end
    local r=score(key)
    r.lost,r.delay=r.lost+amount,r.delay+1
    v.delayed=v.delayed+1
    local a=ns.apex.active
    if a then a.lost=(a.lost or 0)+amount end
end
function ns.VirtuosoTick(delta)
    if v and delta then
        v.ticks=v.ticks+1
        v.drift=v.drift+(abs(delta)-v.drift)/min(20,v.ticks)
    end
end
-- Suppress an unreliable optional forecast. Keep checking the underlying
-- forecast on future samples, independently of whether a tile was drawn.
function ns.VirtuosoTrust(key)
    local r=v and v.scores[key]
    return not r or r.streak<3
end
function ns.VirtuosoStart(a,now)
    if not v or not a.full or not a.key or not a.key:match("/field$") then return end
    a.area=zone()
    a.hpStart=ns.ApexHealth("player")
    local x=v.chain
    if x.key~=a.key or x.area~=a.area or not x.at or now<x.at or now-x.at>12 then
        v.chain={key=a.key,area=a.area,count=0,gaps={}}
    else
        push(x.gaps,now-x.at,6)
        a.returnGap=now-x.at
    end
end
function ns.VirtuosoKill(p,now)
    if not v or not p.full or not p.key or p.mixed or not p.key:match("/field$") then return end
    local x=v.chain
    if x.key~=p.key or x.area~=p.area then return end
    local hp=ns.ApexHealth("player")
    if hp and p.hpStart then
        local row={key=p.key,area=p.area,loss=max(0,p.hpStart-hp),dt=now-p.time}
        push(v.loss,row,60)
        v.lastLoss=row
    end
    x.count,x.at=x.count+1,now
    if p.setup and p.setup.weapon and p.opening then
        x.openings=x.openings or {}
        local o=x.openings[p.opening] or {n=0,time=0}
        o.n,o.time=o.n+1,o.time+now-p.time
        x.openings[p.opening]=o
    end
end
-- Feed the median of recent, uninterrupted same-enemy returns into the
-- very short leveling reserve. Never undercut escape or interrupt reserves.
function ns.ChainGap(s)
    local a=ns.CurrentPull()
    local x=v and v.chain
    if not x or not a or a.mixed or not a.returnGap or x.key~=a.key or #x.gaps<3 or not s.config.adaptive
        or s.config.fight~="level" or s.config.held or s.config.strategy~="balanced" then return end
    if not x.median or x.forPull~=a then
        local gaps={}
        for i,n in ipairs(x.gaps) do gaps[i]=n end
        table.sort(gaps)
        x.median=(gaps[math.floor((#gaps+1)/2)]+gaps[math.ceil((#gaps+1)/2)])/2
        x.forPull=a
    end
    return x.median
end
function ns.VirtuosoReturn(r,key,gap,rest,area)
    if not v then return end
    if r.kind and rest>0 and rest<30 and r.restStartHP and r.restHP and r.restHP>r.restStartHP then
        push(v.breaks,{kind=r.kind,rate=(r.restHP-r.restStartHP)/rest},32)
    end
    if r.area and r.area==area and r.key==key and r.xp and not r.ambiguous and gap<=30 and r.dt>=1 then
        ns.MaestroRoute(r,gap,rest)
        push(v.zones,{area=area,key=key,level=r.level,dt=r.dt,gap=gap,xp=r.xp},120)
    end
end
function ns.AreaRates()
    local list,groups={},{}
    for _,r in ipairs(v.zones) do
        local id=r.area.."/"..r.level
        local t=groups[id]
        if not t then
            t={area=r.area,level=r.level,n=0,xp=0,dt=0,gap=0}
            groups[id]=t
            list[#list+1]=t
        end
        t.n,t.xp,t.dt,t.gap=t.n+1,t.xp+r.xp,t.dt+r.dt,t.gap+r.gap
        t.rate=3600*t.xp/(t.dt+t.gap)
        t.eligible=t.n>=5 and t.dt+t.gap>=45
    end
    table.sort(list,function(a,b)
        if a.eligible~=b.eligible then return a.eligible end
        return a.rate>b.rate
    end)
    for _,a in ipairs(list) do
        for _,b in ipairs(list) do
            if a.eligible and b.eligible and a.level==b.level and a.area~=b.area and b.rate<a.rate*.85 then
                return list,a,b
            end
        end
    end
    return list
end
function ns.Recovery()
    local hp=ns.ApexHealth("player")
    local r=v.lastLoss
    if not hp or not r or not r.area or zone()~=r.area then return nil,"Finish a local pull with readable health." end
    local losses={}
    for _,x in ipairs(v.loss) do
        if x.key==r.key and x.area==r.area then losses[#losses+1]=x.loss end
    end
    if #losses<4 then return nil,fmt("%d / 4 similar pulls for a health comparison.",#losses) end
    table.sort(losses)
    local high=losses[math.ceil(#losses*.8)]
    local t={hp=hp,loss=high,n=#losses,low=hp-high<.3}
    for _,kind in ipairs({"food","bandage"}) do
        local rates={}
        for _,b in ipairs(v.breaks) do if b.kind==kind then rates[#rates+1]=b.rate end end
        if #rates>=2 then
            table.sort(rates)
            t[kind]=(1-hp)/rates[math.ceil(#rates/2)]
        end
    end
    if t.low then
        t.tip="Recover before another similar pull."
        if t.food and t.bandage then t.tip=t.food<t.bandage and "Food has been quicker. Check supplies." or "Bandaging has been quicker. Check availability." end
    else t.tip="Recent losses leave a margin. Check for adds." end
    return t
end

function ns.VirtuosoFight(f)
    if not v or not f or not f.rows or #f.rows==0 then return end
    -- Keep anonymous immutable model references. Never keep the target ID.
    local row={rows={},dt=f.elapsed,lost=f.lost or 0,casts=0,matches=0,pooled=0,over=0,wait=0}
    for i,r in ipairs(f.rows) do
        local stop=f.rows[i+1] and f.rows[i+1].at or f.elapsed
        local duration=max(0,stop-r.at)
        row.rows[i]={key=r.key,actual=r.actual,energy=r.energy,cp=r.cp,at=r.at,reason=r.reason,delay=r.delay,span=duration,model=r.model,segment=r.segment,targetHP=r.targetHP}
        if r.actual then
            row.casts=row.casts+1
            if r.actual==r.key then row.matches=row.matches+1 end
            if r.cp==5 and (r.actual=="strike" or r.actual=="backstab" or r.actual=="shank") then row.over=row.over+1 end
        end
        if r.reason=="POOL" or r.reason=="SAVE" or r.reason=="PREPARE" then row.pooled=row.pooled+duration
        elseif r.reason=="WAIT" then row.wait=row.wait+duration end
    end
    ns.MaestroFight(f)
    if f.verdict then
        row.verdict=f.verdict
        for _,r in ipairs(row.rows) do
            if r.segment~=f.verdict.segment then row.verdict=nil break end
        end
    end
    push(v.fights,row,100)
    v.index,v.pair=1,1
end
function ns.VirtuosoEvent(event)
    if not v then return end
    if event=="PLAYER_REGEN_DISABLED" then
        v.inFight=true
        v.previous=nil
    elseif event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_DEAD" then
        v.inFight,v.previous=nil,nil
        saveResponses()
        if event=="PLAYER_DEAD" then v.chain={} end
    elseif event=="PLAYER_TARGET_CHANGED" then v.previous=nil
    elseif event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LEAVING_WORLD" then
        v.previous,v.inFight,v.chain,v.lastLoss=nil,nil,{},nil
        if event=="ADDON_RESTRICTION_STATE_CHANGED" then v.fights,v.casts,v.compare={}, {},nil end
    end
end
function ns.VirtuosoCue(s,r,prior)
    if not v then return end
    if r.reason=="POOL" or r.reason=="SAVE" or r.reason=="PREPARE" then v.pooled=v.pooled+1 end
    if prior and not prior.actual and r.key~=prior.key and r.enemy==prior.enemy and r.reason==prior.reason
        and r.cp==prior.cp and r.at-prior.at<=.15 and r.reason=="BUILD" then v.flips=v.flips+1 end
end
function ns.VirtuosoCast(s,id)
    if not v or not s.castEnd or not id or not (s.healing or s.dangerCast) then return end
    local p=ns.CurrentPull()
    if not p or not p.key or p.mixed then return end
    local k=p.key.."/"..id
    local t=v.casts[k]
    if not t then
        if #v.casts>=40 then v.casts[table.remove(v.casts,1)]=nil end
        t={key=p.key,id=id,n=0,kind=s.healing and "Heal" or "Danger"}
        v.casts[k]=t
        v.casts[#v.casts+1]=k
    end
    local start=s.castIdentity.started
    if start and start~=t.start then t.start,t.n=start,t.n+1 end
    if t.n>=2 then s.repeatCast=t.n end
    if p.key:match("/party$") or p.key:match("/raid$") or p.key:match("Boss$") then
        s.groupCast=true
        if s.kickCooldown then s.askKick=true end
    end
end
function ns.VirtuosoSurvival(s)
    if not v or not s.config.survival or not s.riskTime then return end
    -- The observed rate already includes visible adds. Do not multiply it.
    if s.extraRisk or s.cleaveWindow then
        s.riskGroup=true
        if s.riskTime<=3 then s.escapeNow=true end
    end
end
function ns.VirtuosoAdvice()
    local t=ns.TrialSummary()
    if t.enabled or t.winner then return t.headline,t.nextStep end
    for _,k in ipairs(moves) do
        local r=v.scores[k]
        if r and r.streak>=3 then return "Unreliable forecast",k.." missed three next cues. Review the recent fight." end
    end
    local hp=ns.Recovery()
    if hp and hp.low then return "Recovery",hp.tip end
    if v.delayed>=3 then return "Energy cap","Check the late casts in Accuracy before changing your rotation." end
    local _,a,b=ns.AreaRates()
    if b then return "Route comparison","Retest "..a.area.." against "..b.area.." at this level." end
    return "Personal trial","Compare two locked finishers on similar solo pulls."
end

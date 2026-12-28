local _,ns=...
local L=ns.L

-- Only a small aggregate per level, environment and creature type persists.
-- Never serialize a unit GUID, cast, name, target health or action timeline.
local limit=48
local byType,attempt,stats,discard,kick,margin,marginCount
local hits,responses,lateByType={},{},{}
local function finite(v,lo,hi)
    return type(v)=="number" and v>=lo and v<=hi
end

function ns.InitLearning(reset)
    if ns.InitOutlook then ns.InitOutlook(reset) end
    if ns.InitBestiary then ns.InitBestiary(reset) end
    if ns.InitTrials then ns.InitTrials(reset) end
    if ns.InitPlaybook then ns.InitPlaybook(reset) end
    if ns.InitMaestro then ns.InitMaestro(reset) end
    if ns.ResetApex then ns.ResetApex(reset) end
    if ns.ResetMomentum then ns.ResetMomentum() end
    if ns.InitScores then ns.InitScores(reset) end
    if ns.InitFieldbook then ns.InitFieldbook(reset) end
    if ns.ResetPrecision then ns.ResetPrecision(reset) end
    if ns.ResetShadow then ns.ResetShadow() end
    if ns.ResetTracking then ns.ResetTracking() end
    if ns.ResetOutcomes then ns.ResetOutcomes() end
    byType,stats={}, {kills=0,errors=0,total=0,missed=0,late=0,holds=0}
    attempt,discard,kick,margin,marginCount,hits=nil,nil,nil,nil,0,{}
    responses,lateByType={},{}
    local list={}
    local old=ns.db.mobTimes
    if not reset and type(old)=="table" then
        for i=math.max(1,#old-limit+1),#old do
            local r=old[i]
            if type(r)=="table" and type(r.key)=="string" and #r.key<=48
                and r.key:match("^%d+/%d+/%a+$") and not byType[r.key]
                and finite(r.seconds,1,180) and finite(r.count,1,20) and r.count%1==0 then
                local copy={key=r.key,seconds=r.seconds,count=r.count}
                list[#list+1],byType[r.key]=copy,copy
            end
        end
    end
    ns.db.mobTimes=list
end

function ns.ResetPace()
    byType,lateByType,ns.db.mobTimes={},{},{}
    if attempt then attempt.mixed=true attempt.typical=nil end
end
function ns.CurrentPull() return attempt end
function ns.FinisherStats() return stats.missed,stats.late end
function ns.PriorLifetime(key)
    local r=key and byType[key]
    if r and r.count>=3 then return r.seconds end
end

function ns.DropObservation()
    attempt,discard=nil,nil
end

function ns.ResetCue()
    kick=nil
end

-- Only this session can extend a cooldown hold. Do not fold intentional
-- Cold Blood finishers into the longer Blade Flurry / Adrenaline Rush sample.
function ns.CooldownLead()
    local window=attempt and attempt.full and lateByType[attempt.key]
    if not window or #window<3 then return 0 end
    local late=0
    for _,v in ipairs(window) do if v then late=late+1 end end
    return late*3>=#window*2 and 2 or 0
end

function ns.BeginPull(key,now,hp,seconds)
    if not stats then return end
    if attempt and (key~=attempt.key or hp>attempt.hp or now<attempt.time) then
        attempt=nil
        -- A change of identity or heal disqualifies the current pull.
        discard=true
    end
    if discard then return end
    if not attempt then
        local row=key and byType[key]
        attempt={key=key,time=now,hp=hp,seen=now,drops=0,full=hp>=0.90,
            typical=row and row.count>=3 and row.seconds or nil}
        ns.MomentumStart(attempt,now)
        if ns.ApexStart then ns.ApexStart(attempt,now) end
        if ns.TrackStart then ns.TrackStart(attempt,now) end
    end
    local a=attempt
    if hp<a.hp then
        a.hp,a.seen,a.drops=hp,now,a.drops+1
    end
    -- Compare one forecast at half health per fight, not the last tick.
    if not a.due and hp<=0.5 and seconds then a.due=now+seconds end
    if a.typical and a.full and a.drops>0 and now-a.seen<2.5 and now-a.time<a.typical then
        return a.typical*hp,math.min(a.seen+2.5,a.time+a.typical)
    end
end

function ns.FinishPull(now)
    local a=attempt
    ns.DropObservation()
    if not a then return end
    -- One deadline and one observed death. Ignore partial or stalled samples.
    local dt=now-a.time
    if dt<1 or dt>180 or now-a.seen>2.5 or a.drops<2 then return end
    if ns.FinishOutlook then ns.FinishOutlook(a,now) end
    if ns.FinishBestiary then ns.FinishBestiary(a,now) end
    ns.FinishPrecision(a,now)
    ns.RecordKill(a,now)
    ns.MomentumEnd(a,now)
    ns.ScoreKill(a,now)
    if ns.TrialKill then ns.TrialKill(a,now) end
    if ns.PlaybookKill then ns.PlaybookKill(a,now) end
    if ns.ApexKill then ns.ApexKill(a,now) end
    if a.full and a.key and a.key:match("/field$") then ns.TrackEnd(now) end
    stats.kills=stats.kills+1
    if a.due then
        stats.errors=stats.errors+1
        stats.total=stats.total+math.abs(now-a.due)
    end
    if a.finish and now-a.finish>=0.45 and now-a.finish<=3 then stats.missed=stats.missed+1 end
    if a.burst and now-a.burst<=3 then stats.late=stats.late+1 end
    if not a.key or not a.full then return end
    local list=ns.db.mobTimes
    local r=byType[a.key]
    if r then
        -- New conditions should retire an old prediction promptly.
        if dt<r.seconds*0.5 or dt>r.seconds*1.75 then
            r.seconds,r.count=dt,1
            lateByType[a.key]=nil
        else
            r.count=math.min(20,r.count+1)
            r.seconds=r.seconds+(dt-r.seconds)/math.min(r.count,5)
        end
        for i=1,#list do if list[i]==r then table.remove(list,i) break end end
    else
        if #list>=limit then
            local evicted=table.remove(list,1).key
            byType[evicted],lateByType[evicted]=nil,nil
        end
        r={key=a.key,count=1,seconds=dt}
        byType[a.key]=r
    end
    list[#list+1]=r
    local history=lateByType[a.key] or {}
    lateByType[a.key]=history
    if #history==5 then table.remove(history,1) end
    history[#history+1]=a.longBurst~=nil and now-a.longBurst<=3
end

-- Measure only the response to a direct, actionable Kick. Preparation,
-- swaps, playback and unrelated casts do not count as reaction samples.
function ns.ObserveCue(s,reason,key,now)
    if not stats then return end
    if reason=="INTERRUPT" and s.config.adaptive and s.castEnd and s.castEnd>now and not s.switchOnly then
        if not kick then kick={time=now} end
        kick.ends=s.castEnd
    else kick=nil end
    if not attempt then return end
    local a=attempt
    if reason=="SAVE" and not s.pooling then a.heldEnergy=a.heldEnergy or now end
    if a.spentCP and s.cp and s.cp~=a.spentCP then a.spentCP=nil end
    if not a.spentCP and key=="evis" and reason=="SPEND" and s.usable.evis then a.finish=a.finish or now
    else a.finish=nil end
    if s.holdBurst and not a.held then a.held=true stats.holds=stats.holds+1 end
end

function ns.LearnSuccess(id,now,previousCP)
    if not id or not ns.book then return end
    local k=ns.book.known
    if attempt then
        if id==k.evis or id==k.slice then
            attempt.finish=nil
            attempt.spentCP=previousCP and previousCP>0 and previousCP or nil
        end
        if id==k.blade or id==k.rush or id==k.cold then attempt.burst=now end
        if id==k.blade or id==k.rush then attempt.longBurst=now end
    end
    if id~=k.kick or not kick then return end
    local dt=now-kick.time
    local valid=now<=kick.ends and dt>=0.08 and dt<=1
    kick=nil
    if not valid then return end
    -- A single delayed input should not distort the next several pulls.
    if ns.ApexReaction then ns.ApexReaction('kick',dt) end
    if #responses==9 then table.remove(responses,1) end
    responses[#responses+1]=dt
    marginCount=#responses
    local ordered={}
    for i,v in ipairs(responses) do ordered[i]=v end
    table.sort(ordered)
    local middle=math.floor((marginCount+1)/2)
    margin=marginCount%2==1 and ordered[middle] or (ordered[middle]+ordered[middle+1])/2
end

function ns.ReactionFloor(cfg)
    if cfg.adaptive and margin and marginCount>=4 then
        return math.max(cfg.margin,math.min(0.6,margin))
    end
    return cfg.margin
end

-- Require two distinct public health drops in the last two seconds.
function ns.ResetPressure() hits={} end
function ns.Pressure(now,hp)
    if not hp then ns.ResetPressure() return end
    local n=#hits
    if n>0 and (hp>hits[n][2] or now<hits[n][1] or now-hits[n][1]>2) then
        ns.ResetPressure()
        n=0
    end
    if n==0 or hp<hits[n][2] then
        if n>0 and now-hits[n][1]<0.08 then hits[n][2]=hp
        else hits[n+1]={now,hp} end
    end
    while #hits>6 or (#hits>0 and now-hits[1][1]>=2) do table.remove(hits,1) end
    if #hits<3 then return end
    local loss=hits[1][2]-hp
    local deadline=hits[1][1]+2
    local rapid=loss>=0.18 and deadline or nil
    local span=hits[#hits][1]-hits[1][1]
    if span<0.5 or loss<0.12 then return rapid end
    -- Discount a single spike. Both the whole interval and the part
    -- remaining after its largest hit must support the danger estimate.
    local biggest,elapsed=0,0
    for i=2,#hits do
        local drop=hits[i-1][2]-hits[i][2]
        if drop>biggest then biggest,elapsed=drop,hits[i][1]-hits[i-1][1] end
    end
    if loss-biggest<0.04 or span<=elapsed then return rapid end
    local rate=math.min(loss/span,(loss-biggest)/(span-elapsed))
    return rapid,hp/rate,deadline
end

L.learningUsage="Use /stempo learn for this session or /stempo learn reset to clear learned data."
L.learnReset="Sinister Tempo   Cleared enemy times, reaction samples and forecast statistics."
L.learnTimes="Sinister Tempo   %d enemy types saved   %d observed kills this session"
L.learnAccuracy="Mid-fight forecasts   %d checked   Mean absolute error %.2fs"
L.learnWaiting="No comparable mid-fight forecasts yet."
L.learnKick="Kick response   %d recent samples   Effective planning margin %.2fs"
L.learnStats="Review   %d unspent finisher cues at death   %d kills within 3s of a cooldown   %d pulls with burst held   %.1fs capped mid-fight in completed combats"
function ns.LearningReport(arg)
    if arg=="reset" then
        ns.InitLearning(true)
        ns.SettingsChanged("adaptive")
        return print(L.learnReset)
    end
    if arg~="" then return print(L.learningUsage) end
    print(L.learnTimes:format(#ns.db.mobTimes,stats.kills))
    print(stats.errors>0 and L.learnAccuracy:format(stats.errors,stats.total/stats.errors) or L.learnWaiting)
    print(L.learnKick:format(marginCount,ns.ReactionFloor(ns.db)))
    local midCap=ns.SessionEnergy()
    print(L.learnStats:format(stats.missed,stats.late,stats.holds,midCap))
end

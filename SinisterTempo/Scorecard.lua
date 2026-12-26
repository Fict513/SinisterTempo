local _,ns=...
local fmt=string.format
local score,current,waiting,active,epoch,gear,gearBook,history
local moves={strike=true,backstab=true,shank=true,slice=true,evis=true,blade=true,rush=true,cold=true}
local reasons={BUILD=true,SPEND=true,ENERGY=true,BURST=true,HASTE=true,REFRESH=true}
local keys={"fights","casts","followed","tested","agreed","shown","available","late","cap","seen","react","samples",
            "lost","overcap","builders","ready","kicks","time","kills","killTime","avoidable"}
local function blank()
    local t={}
    for _,key in ipairs(keys) do t[key]=0 end
    return t
end
local function valid(t)
    if type(t)~="table" or type(t.gear)~="string" or #t.gear>96 or not t.gear:match("^[%d%-%./]+$") then return end
    local row={gear=t.gear}
    for _,k in ipairs(keys) do
        local v=t[k]
        if type(v)~="number" or not (v>=0 and v<=1e9) then return end
        row[k]=v
    end
    if row.followed>row.casts or row.agreed>row.tested or row.tested>row.shown or row.shown>row.available
        or row.kicks>row.ready or row.cap>row.seen+.001 or row.samples>row.followed or row.fights<1 then return end
    return row
end
local function setup()
    local b=ns.book
    if not b or not b.weaponID then return end
    if gearBook~=b or not gear or gear.lethality~=b.lethality or gear.slice~=b.sliceTalent or gear.efficient~=b.efficient or b.weaponID~=gear.main or b.offhandID~=gear.off or b.flash~=gear.flash or b.boot~=gear.boot then
        gearBook=b
        gear={main=b.weaponID,off=b.offhandID,flash=b.flash,boot=b.boot,lethality=b.lethality,slice=b.sliceTalent,efficient=b.efficient}
        gear.id=table.concat({gear.main,gear.off or 0,gear.flash or -1,gear.boot==nil and -1 or gear.boot and 1 or 0,
            b.lethality or -1,b.efficient or -1,b.sliceTalent or -1,b.known.strike or 0,b.known.backstab or 0,b.known.evis or 0,b.known.shank or 0},"/")
    end
    return gear.id
end
function ns.ResetScores()
    current,waiting,epoch,active,score,gear,gearBook=nil,nil,nil,nil,blank(),nil,nil
end
function ns.InitScores(reset)
    ns.ResetScores()
    local old=ns.db.momentumHistory
    history={}
    if not reset and type(old)=="table" then
        for i=math.max(1,#old-59),#old do
            local v=valid(old[i])
            if v then history[#history+1]=v end
        end
    end
    ns.db.momentumHistory=history
end
local function add(r,s)
    for _,k in ipairs(keys) do r[k]=r[k]+s[k] end
end
local function increment(key,value)
    score[key]=score[key]+(value or 1)
    if active then active[key]=active[key]+(value or 1) end
end
function ns.ScoreEvent(event)
    if event=="PLAYER_REGEN_DISABLED" then
        current,waiting=nil,nil
        if not ns.db.enabled then return end
        active=blank()
        active.gear=setup()
        epoch=GetTime()
    elseif event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_LEAVING_WORLD" or event=="PLAYER_DEAD"
        or event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_TALENT_UPDATE"
        or event=="TRAIT_CONFIG_UPDATED" or event=="PLAYER_LEVEL_UP" then
        current,waiting,gear=nil,nil,nil
        if active and event~="PLAYER_TARGET_CHANGED" then active.mixed=true end
    end
end
function ns.InvalidateScore()
    current,waiting=nil,nil
end
function ns.ScoreKill(a,now)
    if not a.full or not a.key or a.mixed then return end
    increment("kills")
    increment("killTime",now-a.time)
end
function ns.ScoreDecision(s,key,reason,now)
    local a=ns.CurrentPull()
    if not active or not a or not a.key or not s.valid or s.known~=ns.book.known or s.switchLeft
        or s.interruptible or s.defense or s.controlled or s.stealth or s.pooling or s.melee==false then
        return ns.InvalidateScore()
    end
    if active.gear~=setup() then active.mixed=true end
    if waiting and (waiting.pull~=a or now-waiting.at>4 or waiting.known~=s.known) then waiting=nil end
    if not moves[key] or not reasons[reason] or s.confirmEnergy or s.actionDeadline or not s.usable[key] then
        current=nil
        if reason~="WAIT" and reason~="CONFIRM" and reason~="RECOVER" then waiting=nil end
        return
    end
    -- Compare the earlier forecast with a fresh eligible cue after the
    -- resources have actually changed. A delayed echo is not a new cue.
    if waiting and (s.cp~=waiting.cp or s.energy~=waiting.energy or waiting.cooldown and key~=waiting.previous) then
        if ns.VirtuosoForecast then ns.VirtuosoForecast(waiting.key,key) end
        if not waiting.pull.mixed then ns.MaestroForecast(waiting.pull.key,waiting.key,key) end
        if not waiting.shadow then
            ns.PulseForecast(waiting.key,key)
            increment("tested")
            if key==waiting.key then increment("agreed") end
        end
        waiting=nil
    end
    if not current or current.key~=key or current.pull~=a or current.cp~=s.cp or current.known~=s.known then
        current={at=now,key=key,pull=a,cp=s.cp,known=s.known}
    end
    if s.energy and s.maximum and s.energy==s.maximum then current.capped=current.capped or now else current.capped=nil end
    current.state=s
end
function ns.ScoreCast(id,s,key,reason,now)
    local v=current
    current,waiting=nil,nil
    if not id or not active or not v or v.state~=s or not reasons[reason] or v.pull~=ns.CurrentPull() or v.key~=key then return end
    local actual
    for move in pairs(moves) do if id==s.known[move] then actual=move break end end
    local dt=now-v.at
    if not actual or dt<0 or dt>5 then return end
    ns.PulseCast(actual==key)
    increment("casts")
    if actual=="strike" or actual=="backstab" or actual=="shank" then
        increment("builders")
        if s.cp==5 then increment("overcap") end
    end
    if actual~=key then return end
    increment("followed")
    if dt>=.08 and dt<=2 then
        increment("samples")
        increment("react",dt)
        if ns.ApexReaction then ns.ApexReaction(key,dt) end
    end
    local m=s.model
    if not m then return end
    -- Opportunity estimate uses only funded attacks at the Energy cap.
    -- Never charge time waiting for a resource, an interrupt or a cooldown.
    local hit=key=="evis" and m.evis and m.evis[s.cp] or key=="shank" and m.shankDamage or m[key]
    local price=m[key.."Cost"]
    if type(hit)=="number" and price and price>0 and s.maximum and s.energy==s.maximum and v.capped and s.regen and s.regen>0
        and now-v.capped>1+s.config.margin and key~="shank" then
        local energy=math.min(price,(now-v.capped-1-s.config.margin)*s.regen)
        increment("late")
        increment("lost",hit*energy/price)
        if ns.VirtuosoLost then ns.VirtuosoLost(key,hit*energy/price) end
        increment("avoidable",energy)
    end
    increment("available")
    if s.previewPlan and s.nextMove or s.shadowNext then
        if not s.shadowNext then increment("shown") end
        waiting={pull=v.pull,known=s.known,at=now,cp=s.cp,energy=s.energy,previous=key,
            cooldown=key=="rush" or key=="blade" or key=="cold",shadow=s.shadowNext,key=s.shadowNext or s.previewPlan.steps[2]}
    end
end
function ns.ScoreEnd(last)
    current,waiting=nil,nil
    if not active then return end
    if not last or not last.total or not epoch or last.partial or not ns.db.enabled then active=nil return end
    local t=last.total
    increment("fights")
    increment("time",t.duration)
    increment("cap",t.midCap)
    increment("seen",t.energySeen)
    increment("ready",last.interrupts.ready)
    increment("kicks",last.interrupts.responses)
    if ns.PracticeProgress and not last.mixed then ns.PracticeProgress(active) end
    if ns.db.saveHistory and not last.mixed and not active.mixed and active.gear==setup() then
        local row=valid(active)
        if row then
            if #history>=60 then table.remove(history,1) end
            history[#history+1]=row
        end
    end
    active,epoch=nil,nil
end
function ns.ScoreHistory()
    local id=setup()
    local recent,prior=blank(),blank()
    if id and ns.db.saveHistory then
        for i=#history,1,-1 do
            local h=history[i]
            if h.gear==id then
                if recent.fights<5 then add(recent,h) elseif prior.fights<5 then add(prior,h) else break end
            end
        end
    end
    return recent,prior
end
function ns.ClearScores()
    history={}
    ns.db.momentumHistory=history
end
local function pct(n,total)
    return total>0 and fmt("%.0f%%",100*n/total) or "—"
end
ns.Percent=pct
function ns.ScoreSnapshot() return score end
function ns.ScoreTip(r)
    r=r or score
    if r.ready>=3 and r.kicks/r.ready<.6 then return "Practice Kick timing with /stempo practice." end
    if r.overcap>=2 then return "Spend points before building again at five." end
    if r.late>=2 then return "Use your next builder sooner when Energy reaches the cap." end
    if r.seen>=30 and r.cap>.10*r.seen then return "Keep an eye on the next Energy tick while building." end
    if r.tested>=5 and r.agreed<r.tested*.7 then return "Recheck the main icon after each cast. Follow-ups changed often." end
    if r.casts>=8 and r.followed/r.casts<.65 then return "Review the last pull with /stempo replay and /stempo explain." end
    local missed,late=ns.FinisherStats()
    if missed>=3 then return "Check unspent finishers before leaving the current target." end
    if late>=3 then return "Try using a major cooldown earlier on a similar enemy." end
    return "Gather more comparable pulls before changing your rotation."
end
function ns.ScoreReport()
    local r=score
    print(fmt("Momentum   Matched %d/%d recognized casts   Next cue %d/%d   Forecast coverage %d/%d",
        r.followed,r.casts,r.agreed,r.tested,r.shown,r.available))
    print(fmt("At five points   %d/%d builders   Late capped attacks %d   Estimated opportunity ~%.0f damage, %.1f Energy",
        r.overcap,r.builders,r.late,r.lost,r.avoidable))
    local a,b=ns.ScoreHistory()
    if a.samples>=4 then
        print(fmt("Current weapon pair   %.2fs mean response over %d samples",a.react/a.samples,a.samples))
    end
    if a.fights==5 and b.fights==5 then
        print(fmt("Previous five → latest five   Same equipment   Match %s → %s   Mid-fight cap %.1fs → %.1fs",
            pct(b.followed,b.casts),pct(a.followed,a.casts),b.cap,a.cap))
    end
    print("Focus   "..ns.ScoreTip())
end

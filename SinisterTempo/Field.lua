-- Time and XP are measured on user-named routes, including turn-ins.
-- Classifications are supplied by the player, never inferred from an XP spike.
local _,ns=...
local fmt,min,max=string.format,math.min,math.max
local function rate(v) return v and v.seconds>=180 and v.xp>0 and v.xp*3600/v.seconds or nil end
local function weight(t,k,r)
    local v=t[k] or {seconds=0,xp=0}
    v.seconds,v.xp=v.seconds+r.seconds,v.xp+r.xp
    t[k]=v
end
function ns.LabelJourney(mode)
    if mode~="quest" and mode~="grind" and mode~="mixed" then return end
    local r=ns.journey.active
    if not r or InCombatLockdown() then return end
    r.kind=mode
    return true
end
function ns.FieldReview()
    local list=ns.JourneyRows()
    local value,cap,level=ns.XPProgress()
    local out={level=level,rows=list}
    local r=ns.journey.active
    if r then out.level=r.level end
    local pool={}
    for _,x in ipairs(list) do
        if x.active then out.route=x end
        if x.level==out.level then
            weight(pool,x.kind or "mixed",x)
            if x.ready and (not out.best or x.rate>out.best.rate) then out.best=x end
        end
    end
    out.quest,out.grind=rate(pool.quest),rate(pool.grind)
    local a=out.route
    out.rate=rate(a)
    if not r and ns.XPRate() and ns.XPRate()>0 then out.rate=ns.XPRate() out.session=true end
    if cap and value and cap>value and level==out.level then
        out.remaining=cap-value
        if out.rate then out.eta=3600*out.remaining/out.rate end
    end
    if not a then return out end
    local largest=0
    for _,k in ipairs({"dead","rest","travel","other"}) do
        if a[k]>largest then largest,out.loss=a[k],k end
    end
    if a.ready and largest>0 then out.share=100*largest/a.seconds end
    -- Estimate the time and XP of another pull at this route's best measured
    -- level. Use observed recovery cost only when actual rests were recorded.
    if r.kills>=5 and a.best and a.ready and a.combat>0 then
        local b=r.bands[a.best]
        if b and b.n>=5 then
            out.pullXP,out.pullTime=b.xp/b.n,b.dt/b.n
            local fraction=ns.ApexHealth("player")
            local cost=r.rests and r.rests>0 and a.rest/r.rests
            if cost and fraction and fraction>=.75 and a.deaths==0 and not InCombatLockdown()
                and b.fresh and b.fresh>=5 and b.timed>b.recovery then
                -- A measured cycle already includes its return gap. Remove
                -- only the rest attributed to this exact band before adding one rest.
                out.rest=cost
                out.pullTime=(b.timed-b.recovery)/b.fresh
                out.pullXP=b.reward/b.fresh
                out.immediate=out.pullXP*3600/out.pullTime
                out.afterRest=out.pullXP*3600/(out.pullTime+cost)
            end
        end
    end
    return out
end
function ns.FieldText(f)
    if not f.rate then return "Collect XP for 3 minutes on this route." end
    return fmt("%.0f XP/h   /   %s",f.rate,f.eta and fmt("%dh %02dm to level",math.floor(f.eta/3600),math.floor(f.eta/60)%60) or "Level ETA unavailable")
end
local compact
function ns.ShowField()
    if not ns.db or not ns.db.fieldHUD or InCombatLockdown() or not ns.db.enabled or not ns.journey.active or ns.journey.dead or ns.journey.combat then
        if compact then compact:Hide() end
        return
    end
    if not compact then
        compact=CreateFrame("Frame",nil,UIParent)
        compact:SetSize(276,48)
        compact:EnableMouse(false)
        compact:SetClampedToScreen(true)
        local bg=compact:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints(compact) bg:SetColorTexture(.06,.04,.11,.84)
        compact.title=compact:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        compact.title:SetPoint("TOPLEFT",compact,"TOPLEFT",8,-7)
        compact.label=compact:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        compact.label:SetPoint("BOTTOMLEFT",compact,"BOTTOMLEFT",8,7)
        ns.fieldHUD=compact
    end
    local f=ns.FieldReview()
    local a=f.route
    if not a then compact:Hide() return end
    compact:ClearAllPoints()
    compact:SetPoint("CENTER",UIParent,"CENTER",ns.db.x,ns.db.y-110)
    compact.title:SetText("Tempo   /   "..a.name.."   /   "..(a.low and fmt("Lv %d–%d",a.low,a.high) or a.kind))
    compact.label:SetText(ns.FieldText(f))
    compact:Show()
end

-- Anchors are detached, out-of-combat handles. No binding or action buttons.
local _,ns=...
local floor,min,max=math.floor,math.min,math.max
local positions={{"queue",106,2},{"note",106,-36},{"bar",106,39},{"badge",106,68},{"swing",106,-66}}
local function clamp(n) return max(-500,min(500,floor(n+.5))) end
local function start(f)
    if InCombatLockdown() then return end
    ns.HideHelp(f)
    f.x,f.y=f:GetCenter()
    if f.x and f.y then f:StartMoving() end
end
local function stop(f)
    if not f.x then return end
    f:StopMovingOrSizing()
    local x,y=f:GetCenter()
    local dx,dy=f.x,f.y
    f.x,f.y=nil,nil
    if InCombatLockdown() or not x or not y then return end
    local v,k=ns.db.stage,f.group
    ns.StageEdit(("%s %d %d"):format(k,clamp(v[k.."X"]+x-dx),clamp(v[k.."Y"]+y-dy)))
    ns.Arrange(true)
end
function ns.EndArrange()
    if not ns.arranging then return end
    ns.arranging=nil
    for _,f in ipairs(ns.handles) do
        if f.x then f:StopMovingOrSizing() f.x,f.y=nil,nil end
        f:Hide()
    end
end
function ns.Arrange(refresh)
    if InCombatLockdown() then return end
    if not refresh and ns.arranging then return ns.EndArrange() end
    ns.CloseStudio()
    local d=ns.db
    local side=d.maestro.side=="left" and -1 or d.maestro.side=="right" and 1 or d.x>0 and -1 or 1
    ns.handles=ns.handles or {}
    ns.arranging=true
    for j=1,#positions+1 do
        local item=positions[j]
        local f=ns.handles[j]
        if not f then
            f=CreateFrame("Button",nil,UIParent)
            f:SetFrameStrata("DIALOG")
            f:SetSize(108,23)
            f:SetClampedToScreen(true)
            f:EnableMouse(true)
            local tex=f:CreateTexture(nil,"BACKGROUND")
            tex:SetAllPoints(f)
            tex:SetColorTexture(.24,.15,.41,.96)
            local label=f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
            label:SetPoint("CENTER")
            if item then
                f.group=item[1]
                label:SetText("Move  /  "..f.group)
                f:SetMovable(true)
                f:RegisterForDrag("LeftButton")
                f:SetScript("OnDragStart",start)
                f:SetScript("OnDragStop",stop)
            else label:SetText("Done") f:SetScript("OnClick",ns.EndArrange) end
            ns.AttachHelp(f)
            f.hint=ns.L.controlHelp.fields[f.group or "done"]
            ns.handles[j]=f
        end
        f:ClearAllPoints()
        if item then
            local v,k=d.stage,item[1]
            f:SetPoint("CENTER",UIParent,"CENTER",d.x+side*(item[2]+d.size/2)*d.scale/100+v[k.."X"],d.y+item[3]*d.scale/100+v[k.."Y"])
        else f:SetPoint("TOP",UIParent,"TOP",0,-70) end
        f:Show()
    end
    return true
end
function ns.ScenePreset(mode)
    if InCombatLockdown() then return end
    local preset=({level="normal",dungeon="pack",raid="boss"})[mode]
    local p=ns.ProfileSnapshot(ns.db)
    if not p or not preset then return end
    p.preset,p.fight,p.goal=preset,mode=="level" and "level" or "long",mode=="level" and "xp" or "dps"
    p.adaptive,p.prediction,p.keyhints,p.survival=true,true,true,true
    p.layoutMode=mode=="raid" and "advanced" or "momentum"
    if mode=="level" then p.levelStrategy="balanced"
    elseif mode=="dungeon" then p.packStrategy="cleave"
    else p.bossStrategy="balanced" end
    return ns.ApplyProfile(p)
end
local bars
local function update(f)
    local now,active=GetTime()
    for j=1,2 do
        local t=f[j]
        if t.due and t.due>now then
            active=true
            local w=ns.db.motion and floor((1-(t.due-now)/t.period)*f.width) or f.width
            w=max(1,min(w,f.width))
            if t.w~=w then t.fill:SetWidth(w) t.w=w end
        else t.fill:Hide() t.due=nil end
    end
    if not active then ns.HideSwingBars() end
end
function ns.HideSwingBars()
    if bars then bars:SetScript("OnUpdate",nil) bars:Hide() end
end
function ns.ShowSwingBars(parent,s,side,factor)
    local v=ns.db.stage
    if not v.swings or not s.model or s.melee~=true or s.ccRisk or s.controlled
        or not (s.swingDelay or s.offDelay) then return ns.HideSwingBars() end
    if not bars then
        bars=CreateFrame("Frame",nil,parent)
        bars:EnableMouse(false)
        ns.swingHUD=bars
        for j=1,2 do
            local t=bars:CreateTexture(nil,"ARTWORK")
            t:SetPoint("TOPLEFT",bars,"TOPLEFT",0,-(j-1)*5)
            t:SetHeight(3)
            if j==1 then t:SetColorTexture(1,.8,.46,.98) else t:SetColorTexture(.57,.8,1,.95) end
            bars[j]={fill=t}
        end
    end
    bars.width=floor(161*factor)
    bars:SetSize(bars.width,9)
    bars:ClearAllPoints()
    bars:SetPoint(side==1 and "LEFT" or "RIGHT",parent,side==1 and "RIGHT" or "LEFT",side*30*factor+v.swingX,-66*factor+v.swingY)
    for j=1,2 do
        local t=bars[j]
        local dt,period=s.swingDelay,s.model.speed
        if j==2 then dt,period=s.offDelay,s.model.offSpeed end
        t.due=nil
        if dt and dt>0 and period and period>=dt then
            t.due,t.period=GetTime()+dt,period
            t.fill:Show()
        end
    end
    bars:Show()
    bars:SetScript("OnUpdate",update)
    update(bars)
end

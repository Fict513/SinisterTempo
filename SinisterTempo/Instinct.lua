local _,ns=...
local lessons={
    BUILD="Build a combo point",SPEND="Spend your points",HASTE="Use the damage window",
    REFRESH="Keep Slice and Dice active",BURST="Use the cooldown window",ENERGY="Recover Energy",
    PREPARE="Keep Energy for Kick",INTERRUPT="Stop this cast",SWITCH="Check the casting target",
    WAIT="Pool for the next move",SAVE="Save Energy for the next pull",CONFIRM="Wait for a resource update",
    DEFEND="Protect yourself first",RANGE="Move into melee range",CONTROL="Wait for control",
    GUIDE="Check the spell yourself",CLIENT="Client suggestion",OPENER="Strike from stealth"
}
local offensive={BUILD=true,SPEND=true,HASTE=true,BURST=true,ENERGY=true}
local function advice(s,reason,detail)
    if s.threatWarning then return ns.L.aggro end
    if s.crescendoCue then return s.crescendoCue end
    if s.jointClose and reason=="SAVE" then return "Both swings due · check health" end
    if s.momentumWake then return "Check after the next swing" end
    if s.pooling then return "Keep Energy for a likely Kick" end
    if reason=="SPEND" and s.cp==5 then return "Spend before wasting points" end
    if reason=="BUILD" and s.maximum and s.energy and s.energy==s.maximum then return "Spend Energy before the next tick" end
    if reason=="WAIT" and s.waitNeeded then return ("Pool %d more Energy"):format(s.waitNeeded) end
    if detail=="ENCOUNTER_BUILD" then return "Cheaper builder fits the fight" end
    if reason=="INTERRUPT" and s.healing then return "Stop the heal" end
    if reason=="INTERRUPT" and s.dangerCast then return "Stop the control cast" end
    return lessons[reason] or ns.L[reason] or "Check the target"
end

-- Attach the explanation to the actual displayed decision, never a rejected route.
function ns.ReadDecision(s,key,reason,detail,now)
    if ns.CurrentPull() then ns.TrackSetup(s,now or GetTime()) end
    local p=s.encounterPlan
    local label="Guidance"
    s.nextMove,s.previewPlan,s.shadowNext=nil,nil,nil
    if offensive[reason] and s.valid and s.melee and s.model and not (s.interruptible or s.switchLeft
        or s.rearBlocked or s.utility or s.recheck or s.askKick or s.raidCue or s.confirmEnergy or s.controlled or s.defense or s.threatWarning or s.ccRisk or s.mechanic or s.actionDeadline or s.stealth or s.busy or s.pooling) then
        -- A single unbranched trace cannot support a follow-up cue.
        if p and not p.limited and p.steps and p.steps[1]==key then
            label=p.stable and p.complete and (p.count or 0)>1 and "Stable" or "Estimate"
            local nextKey=p.steps[2]
            if (p.safeCount or 1)>=2 and not p.pressure and p.stable~=false and nextKey and ns.book.icons[nextKey] and s.known[nextKey] then
                if (ns.VirtuosoTrust and not ns.VirtuosoTrust(nextKey)) or (ns.MaestroTrust and not ns.MaestroTrust()) then
                    s.shadowNext=nextKey
                    label="Rechecking"
                else
                    s.previewPlan,s.nextMove=p,ns.book.labels[nextKey] or nextKey
                    if ns.db.layoutMode~="minimal" then ns.FundingTrace(s,p) end
                end
            end
        end
    elseif reason=="INTERRUPT" or reason=="DEFEND" or reason=="SWITCH" then label="Priority" end
    s.confidence=label
    if s.model and ns.SettlePreview then ns.SettlePreview(s,now or GetTime()) label=s.confidence end
    if label=="Guidance" and reason=="BUILD" and not detail and not s.threatWarning and not s.crescendoCue
        and not s.momentumWake and not s.pooling and s.energy~=s.maximum then
        s.insight="Guidance  ·  Build a combo point"
        return
    end
    s.insight=label.."  ·  "..advice(s,reason,detail)
end

-- All elements inherit the main frame's fade/visibility. No scripts or hit targets.
local hud
local function create(parent)
    local root=CreateFrame("Frame",nil,parent)
    root:EnableMouse(false)
    root:SetAllPoints(parent)
    local h={root=root}
    local function caption(f)
        local label=f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        label:SetTextColor(.91,.82,1)
        return label
    end
    h.note=caption(root)
    h.badge=caption(root)
    h.track=root:CreateTexture(nil,"BACKGROUND")
    h.track:SetColorTexture(.18,.13,.25,.92)
    h.pulse=root:CreateTexture(nil,"ARTWORK")
    h.pulse:SetColorTexture(.35,.87,.68,.96)
    for i=1,4 do
        local tile=CreateFrame("Frame",nil,root)
        tile:EnableMouse(false)
        local edge=tile:CreateTexture(nil,"BACKGROUND")
        edge:SetAllPoints(tile)
        edge:SetColorTexture(.46,.33,.69,.85)
        local icon=tile:CreateTexture(nil,"ARTWORK")
        icon:SetPoint("TOPLEFT",tile,"TOPLEFT",2,-2)
        icon:SetPoint("BOTTOMRIGHT",tile,"BOTTOMRIGHT",-2,2)
        icon:SetDesaturated(true)
        icon:SetAlpha(.78)
        local label=caption(tile)
        label:SetPoint("TOP",tile,"BOTTOM",0,-2)
        h[i]={tile=tile,icon=icon,label=label}
    end
    ns.forecastHUD=h
    return h
end
local function animate(root)
    local left=hud.due-GetTime()
    if left<=0 then
        root:SetScript("OnUpdate",nil)
        hud.pulse:Hide()
        hud.track:Hide()
        hud.due=nil
        return
    end
    local px=ns.db.motion and math.max(1,math.floor((1-left/hud.period)*hud.width)) or hud.width
    if px~=hud.filled then hud.pulse:SetWidth(px) hud.filled=px end
end
local function momentum(h,s,side,factor,parent)
    local near,far=side==1 and "LEFT" or "RIGHT",side==1 and "RIGHT" or "LEFT"
    local danger=s.threatWarning or s.confidence=="Priority"
    local label=danger and (s.confidence=="Priority" and "PRIORITY" or "THREAT")
        or (s.pooling and "KICK RESERVE" or s.ccRisk and "HOLD CLEAVE"
            or s.saveForNext and "SAVE BURST" or s.cleaveWindow and "CLEAVE WINDOW" or s.confidence)
    if not danger and s.cp then label=label..("    %d CP"):format(s.cp) end
    h.badge:SetText(label)
    h.badge:SetTextColor(1,danger and .49 or .82,danger and .32 or .64)
    local v=ns.db.stage
    if h.layoutScale~=factor or h.layoutSide~=side or h.stage~=v then
        h.stage=v
        h.layoutSide,h.layoutScale=side,factor
        h.badge:ClearAllPoints()
        h.badge:SetPoint(near,parent,far,side*30*factor+v.badgeX,53*factor+v.badgeY)
        h.badge:SetFont(STANDARD_TEXT_FONT,math.floor(12*factor+.5),"OUTLINE")
        h.width=math.floor(161*factor)
        h.track:ClearAllPoints()
        h.track:SetSize(h.width,4*factor)
        h.track:SetPoint(near,parent,far,side*30*factor+v.barX,39*factor+v.barY)
        h.pulse:ClearAllPoints()
        h.pulse:SetPoint("LEFT",h.track,"LEFT",0,0)
        h.pulse:SetHeight(4*factor)
    end
    local m=s.model
    if m and m.tickDelay and m.tickPeriod and m.tickDelay>0 and m.tickDelay<=m.tickPeriod then
        h.due,h.period,h.filled=GetTime()+m.tickDelay,m.tickPeriod,nil
        h.track:Show()
        h.pulse:Show()
        h.root:SetScript("OnUpdate",animate)
        animate(h.root)
    end
end
function ns.HideInstinct()
    if ns.HideSwingBars then ns.HideSwingBars() end
    if hud then hud.root:SetScript("OnUpdate",nil) hud.root:Hide() end
end
function ns.ShowInstinct(parent,s)
    local mode=ns.db.layoutMode
    local p=s.previewPlan
    local custom,urgent
    if ns.db.contextHUD and mode~="minimal" then
        custom,urgent=ns.ContextCue(s)
        if s.raidCue and not s.defense then custom,urgent=s.raidCue,true end
    end
    if custom then mode="training"
    elseif mode=="apex" or mode=="compact" then
        custom,urgent=ns.ApexLabel(s)
        if custom then mode="training"
        elseif mode=="apex" and p and (s.confidence~="Stable" or (s.cp or 0)>=3 or s.cleaveWindow or s.pace=="closing") then
            mode="momentum"
        else mode="minimal" end
    end
    if mode=="minimal" or (mode~="training" and mode~="momentum" and not p) then return ns.HideInstinct() end
    if not hud then hud=create(parent) end
    local factor=ns.db.scale/100
    local settings=ns.db.maestro
    local side=settings and (settings.side=="left" and -1 or settings.side=="right" and 1) or ns.db.x>0 and -1 or 1
    local near,far=side==1 and "LEFT" or "RIGHT",side==1 and "RIGHT" or "LEFT"
    local v=ns.db.stage
    local fit=4
    if ns.db.contextHUD then side,fit=ns.FitQueue(UIParent:GetWidth(),ns.db.x,ns.db.size,factor,v,settings and settings.side) end
    if hud.scale~=factor or hud.side~=side or hud.size~=ns.db.size or hud.queueStage~=v then
        hud.queueStage=v
        hud.scale,hud.side,hud.size=factor,side,ns.db.size
        local size=math.max(24,math.floor(ns.db.size*(v.compact and .47 or .58)))*factor
        hud.note:ClearAllPoints()
        hud.note:SetPoint(near,parent,far,side*24*factor+v.noteX,v.noteY)
        hud.note:SetFont(STANDARD_TEXT_FONT,math.floor(13*factor+.5),"OUTLINE")
        for i=1,4 do
            local t=hud[i]
            t.tile:SetSize(size,size)
            t.tile:ClearAllPoints()
            local dx=v.vertical and 0 or (i-1)*math.max((v.compact and 70 or 84)*factor,size+12)
            local dy=v.vertical and (i-1)*(size+23*factor) or 0
            t.tile:SetPoint(near,parent,far,side*(37*factor+dx)+v.queueX,3*factor-dy+v.queueY)
            t.label:SetFont(STANDARD_TEXT_FONT,math.floor(11*factor+.5),"OUTLINE")
        end
    end
    hud.root:SetScript("OnUpdate",nil)
    hud.track:Hide()
    hud.pulse:Hide()
    hud.badge:SetShown(mode=="momentum")
    if mode=="momentum" then momentum(hud,s,side,factor,parent) end
    hud.note:SetShown(mode=="training")
    if mode=="training" then
        if ns.db.vTheme=="accessible" and urgent then hud.note:SetTextColor(1,.96,.25)
        elseif urgent then hud.note:SetTextColor(1,.55,.32) else hud.note:SetTextColor(.91,.82,1) end
        hud.note:SetText(custom or s.insight or "")
    end
    local count=(mode=="advanced" or mode=="momentum") and 4 or mode=="predictive" and 1 or 0
    count=math.min(count,fit,settings and settings.limit or 2,p and (p.safeCount or 1)-1 or 0)
    for i=1,4 do
        local t=hud[i]
        local k=i<=count and p and p.steps[i+1]
        if k and s.known[k] and ns.book.icons[k] and (i==1 or not ns.VirtuosoTrust or ns.VirtuosoTrust(k)) then
            ns.StageMotion(t.tile,t.texture~=ns.book.icons[k])
            if t.texture~=ns.book.icons[k] then t.texture=ns.book.icons[k] t.icon:SetTexture(t.texture) end
            local time=(p.timedCount or 1)>=i+1 and p.times and p.times[i+1]
            local cost=s.model[k.."Cost"] or (s.cost and s.cost[k])
            local text=i==1 and "Next" or "Then"
            if mode=="advanced" or mode=="momentum" then
                if time then text=("+%.1fs"):format(time) end
                local a=p.funding and p.funding[i+1]
                if a and settings.limit>2 then text=text..("  >%dE"):format(a.energy)
                elseif cost and cost>0 then text=text..("  %dE"):format(cost) end
            end
            t.label:SetText(text)
            t.tile:Show()
        else
            count=0
            t.tile:Hide()
        end
    end
    if mode=="momentum" or mode=="advanced" then ns.ShowSwingBars(parent,s,side,factor) else ns.HideSwingBars() end
    hud.root:Show()
end

local lastCheck,warning
local function itemCount(id)
    if not C_Item or not C_Item.GetItemCount then return end
    local ok,n=pcall(C_Item.GetItemCount,id)
    if ok and issecretvalue and not issecretvalue(n) and canaccessvalue and canaccessvalue(n)
        and type(n)=="number" and n>=0 and n<1000000 and n%1==0 then return n end
end
function ns.FoodCommand(arg)
    if InCombatLockdown() then return end
    local id=tonumber(arg)
    if arg=="off" then ns.db.foodID=nil
    elseif arg:match("^%d+$") and id and id>0 and id<10000000 then ns.db.foodID=id
    elseif arg~="" then return print("/stempo food ITEMID or /stempo food off") end
    warning,lastCheck=nil,nil
    print(ns.db.foodID and ("Food #%d   %s in bags"):format(ns.db.foodID,itemCount(ns.db.foodID) or "unknown")
        or "Select your food with /stempo food ITEMID")
end
function ns.SupplyReport(arg)
    if InCombatLockdown() then return end
    if arg=="on" or arg=="off" then
        ns.db.supplyAlerts=arg=="on"
        lastCheck,warning=nil,nil
    elseif arg~="" then return print("/stempo supplies on/off") end
    local tea,potion=itemCount(7676),itemCount(13446)
    print(("Bags   Thistle Tea %s   Major Healing Potion %s   Reminders %s"):format(
        tea or "unknown",potion or "unknown",ns.db.supplyAlerts and "on" or "off"))
    if ns.db.foodID then print(("Food #%d   %s in bags"):format(ns.db.foodID,itemCount(ns.db.foodID) or "unknown")) end
    ns.CheckPoisons(true)
end
function ns.RemindSupplies()
    if not ns.db or not ns.db.enabled or ns.db.supplyAlerts~=true or InCombatLockdown() then return end
    local now=GetTime()
    if lastCheck and now-lastCheck<60 then return end
    lastCheck=now
    local tea,potion=itemCount(7676),itemCount(13446)
    local missing=tea==0 and (potion==0 and "Thistle Tea and Major Healing Potion" or "Thistle Tea")
        or (potion==0 and "Major Healing Potion" or nil)
    if ns.db.foodID and itemCount(ns.db.foodID)==0 then
        missing=(missing and missing..", " or "").."Food #"..ns.db.foodID
    end
    if missing and missing~=warning then print("Sinister Tempo   None in bags   "..missing) end
    warning=missing
end

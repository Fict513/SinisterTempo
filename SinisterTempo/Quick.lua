local _,ns=...
local ui,L=ns.ui,ns.L

function ns.DrawQuick()
    local p,db=ns.quick,ns.db
    ui.begin(p)
    ui.rect(p,0,0,272,390,"amber")
    ui.rect(p,1,1,270,388,"ink")
    ui.text(p,14,10,210,"Sinister Tempo","gold",19,30)
    ui.button(p,"close",230,9,30,"X",function() p:Hide() end,false,"gold",nil,30)
    ui.enabled(p,12,49,248)
    for i,key in ipairs({"level","boss","pack","resume"}) do
        ui.button(p,key,12+(i-1)%2*127,88+math.floor((i-1)/2)*38,121,L[key] or "Resume",
            key,ui.activeMode()==key,nil,L[key.."Tip"] or L.normalTip)
    end
    local change,hint,detail=ui.effectiveStrategy()
    ui.button(p,"strategy",12,164,248,"Strategy   "..L["strategy_"..ns.RotationConfig().strategy],change,false,nil,hint).hintDetail=detail
    ui.button(p,"burst",12,202,121,db.burst and "Burst on" or "Burst off",db.burst and "burst off" or "burst on",false,db.burst and "green",L.burstTip)
    local name,action=ui.kick()
    ui.button(p,"kick",139,202,121,"Kick   "..name,action,false,nil,L.kickTip)
    name,action=ui.hold()
    ui.button(p,"hold",12,240,248,"Hold   "..name,action,false,nil,"Temporary hold. Clears on reload.")
    ui.rect(p,12,284,248,1,"line")
    ui.button(p,"insights",12,296,121,"Insights","panel insights")
    ui.button(p,"unlocked",139,296,121,db.unlocked and "Lock HUD" or "Unlock HUD",function()
        p:Hide()
        ns.Command(db.unlocked and "lock" or "unlock")
    end)
    ui.button(p,"panel",12,337,121,"Open panel","panel",false,"gold")
    ui.button(p,"hide",139,337,121,"Hide button","minimap hide",false,"muted","Restore with /stempo minimap show")
    ui.finish(p)
end

function ns.ToggleQuick()
    if InCombatLockdown() then return end
    if ns.panel then ns.panel:Hide() end
    if not ns.quick then
        ns.quick=ui.window("SinisterTempoQuick",272,390)
        ns.quick:SetScript("OnHide",ns.HideWindowHelp)
    end
    local p=ns.quick
    if p:IsShown() then return p:Hide() end
    p:ClearAllPoints()
    -- Anchor to UIParent, so a minimap skin cannot drag an open window
    -- with it. Choose the roomier side and let the frame clamp vertically.
    local x,y=ns.minimap:GetCenter()
    local scale=ns.minimap:GetEffectiveScale()
    local base=UIParent:GetEffectiveScale()
    local safe=true
    for _,v in ipairs({x,y,scale,base}) do
        if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then safe=false break end
    end
    if safe and x and y and scale and base and base>0 then
        x,y=x*scale/base,y*scale/base
        local left=x>UIParent:GetWidth()/2
        p:SetPoint(left and "TOPRIGHT" or "TOPLEFT",UIParent,"BOTTOMLEFT",x+(left and -24 or 24),y+20)
    else
        p:SetPoint("CENTER",UIParent,"CENTER",0,0)
    end
    p:Show()
    ns.DrawQuick()
end

local _,ns=...
local ui,L=ns.ui,ns.L

local width,height=256,284
function ns.DrawQuick()
    local p=ns.quick
    ui.begin(p)
    ui.rect(p,0,0,width,height,"edge")
    ui.rect(p,1,1,width-2,height-2,"ink")
    ui.text(p,16,10,188,"Sinister Tempo","gold",18,30)
    ui.button(p,"close",width-44,10,30,"X",function() p:Hide() end,false,"gold",nil,30)
    for i,key in ipairs({"normal","boss","pack"}) do
        ui.encounter(p,key,14,52+(i-1)*40,width-28,34)
    end
    ui.rect(p,14,182,width-28,1,"line")
    ui.enabled(p,14,196,width-28)
    ui.button(p,"panel",14,236,width-28,L.homeUI.panel,function() ns.OpenPanel() end,false,"gold",L.homeUI.panelTip)
    ui.finish(p)
end

function ns.ToggleQuick()
    if InCombatLockdown() then return end
    if ns.panel then ns.panel:Hide() end
    if not ns.quick then
        ns.quick=ui.window("SinisterTempoQuick",width,height)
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

local _,ns=...
local ui,L=ns.ui,ns.L
local text,rect,button,heading,toggle=ui.text,ui.rect,ui.button,ui.heading,ui.toggle
local pages,H=ui.pages,L.homeUI
local homeWidth,homeHeight=504,312
local fullWidth,fullHeight=720,500
local spells={"evis","strike","slice","kick","blade","rush","cold","backstab","riposte","shank","cheap","garrote","ambush"}

local function sample(p)
    -- Only the resource illustration is synthetic. Never substitute an
    -- addon texture or the name of a different rank for a missing spell.
    local book=ns.book
    rect(p,495,249,195,211,"line")
    rect(p,496,250,193,209,"ink")
    local chosen,reason,points,energy=ns.PreviewSample()
    if chosen then
        local mode=ui.activeMode()
        local phase=mode=="pack" and L[reason] or L[reason].." · "..L[mode]
        if ns.db.unlocked then phase=reason=="TEST" and L.TEST or L.TEST.." · "..L[reason] end
        text(p,498,258,189,phase,ns.db.contrast and reason=="SPEND" and "blue" or "gold",14,24,"CENTER")
        rect(p,555,288,74,74,"amber")
        ui.icon(p,556,289,72,book.icons[chosen])
        if ns.db.style=="ornate" then ui.icon(p,549,282,86,"Interface\\AddOns\\SinisterTempo\\Media\\Frame.tga") end
        if ns.db.resources then
            for i=0,4 do rect(p,523+i*28,371,26,9,i>=points and "dark" or i==4 and "last" or "point") end
            rect(p,523,385,138,9,"dark")
            rect(p,524,386,136*energy/100,7,"energy")
        end
        text(p,501,396,183,book.labels[chosen],"white",15,23,"CENTER")
    else
        text(p,506,286,173,"Waiting for learned spell icons.","muted",14,80,"CENTER")
    end
    button(p,"unlocked",503,421,85,ns.db.unlocked and "Lock" or "Unlock",ns.db.unlocked and "lock" or "unlock",false,nil,L.unlockedTip)
    button(p,"reset",596,421,86,"Reset",function() ns.SetPosition(0,-90) end,false,nil,"Reset only the HUD position.")
end

function pages.overview(p)
    local db,cfg,mode=ns.db,ns.RotationConfig(),ui.activeMode()
    heading(p,127,"Encounter")
    local x=185
    for i,key in ipairs({"level","boss","pack","resume"}) do
        local w=({104,88,182,104})[i]
        button(p,key,x,167,w,L[key] or H.resume,key,mode==key,nil,L[key.."Tip"] or L.normalTip)
        x=x+w+9
    end
    local summary=mode=="pack" and ("Maintain Slice and Dice. Blade Flurry "..((cfg.blade and "allowed.") or "held or disabled."))
        or mode=="boss" and "Maintain Slice and Dice. Save Blade Flurry."
        or L[mode.."Tip"]
    text(p,185,201,505,summary,"muted",14,42)
    heading(p,251,"Quick controls",292)
    local function row(key,y,title,value,action,hint,color)
        text(p,185,y+4,104,title)
        button(p,key,291,y,186,value,action,false,color,hint)
    end
    local change,hint,detail=ui.effectiveStrategy()
    row("strategy",290,"Strategy",L["strategy_"..cfg.strategy],change,hint)
    p.controls.strategy.hintDetail=detail
    row("burst",332,"Burst",db.burst and L.ON or L.OFF,db.burst and "burst off" or "burst on",L.burstTip,db.burst and "green")
    local kick,cycleKick=ui.kick()
    row("kick",374,"Kick",kick,cycleKick,L.kickTip)
    local hold,cycleHold=ui.hold()
    row("hold",416,"Hold",hold,cycleHold,"Cycle through all major cooldowns, Burst only and Off. Clears on reload.")
    sample(p)
end

function pages.rotation(p)
    local db=ns.db
    for i,key in ipairs({"strategy","levelStrategy","bossStrategy","packStrategy"}) do
        local y=127+(i-1)*37
        text(p,185,y+4,246,L[key])
        local hint,detail=ui.cycleHint(key,ns.choices[key])
        button(p,key,450,y,240,L["strategy_"..db[key]],ui.cycle(key,ns.choices[key]),false,nil,hint).hintDetail=detail
    end
    ui.step(p,"threshold",185,278,505,L.threshold,1," CP")
    ui.step(p,"margin",185,317,505,"Reaction margin",0.1,"s")
    toggle(p,"levelDirect",185,356,505,L.levelDirect)
    toggle(p,"dagger",185,395,245,L.dagger)
    toggle(p,"cleave",439,395,251,L.cleave)
    text(p,185,438,238,"Usual fight type")
    local hint,detail=ui.cycleHint("fight",ns.choices.fight)
    button(p,"fight",450,434,240,L[db.fight],ui.cycle("fight",ns.choices.fight),false,nil,hint).hintDetail=detail
end

function pages.cooldowns(p)
    for i,key in ipairs({"burst","blade","rush","cold"}) do toggle(p,key,185,128+(i-1)*42,505,L[key]) end
    text(p,185,306,255,L.kick)
    local name,action=ui.kick()
    button(p,"kick",450,302,240,name,action,false,nil,L.kickTip)
    text(p,185,348,255,"Temporary hold")
    name,action=ui.hold()
    button(p,"hold",450,344,240,name,action)
    local cfg=ns.RotationConfig()
    toggle(p,"healSound",185,386,245,L.healSound)
    toggle(p,"survival",445,386,245,"Leveling survival")
    text(p,185,430,505,cfg.held and (cfg.burstOnly and "Rush and Cold Blood are on hold." or "All major cooldowns are on hold.")
        or cfg.kickHeals and "Heals saves Energy for Kick. Switch targets manually when a nearby healer is shown."
        or H.cooldowns, "muted",14,42)
end

function pages.appearance(p)
    local db=ns.db
    text(p,185,131,115,"Frame")
    local hint,detail=ui.cycleHint("style",ns.choices.style)
    button(p,"style",310,127,120,L[db.style],ui.cycle("style",ns.choices.style),false,nil,hint).hintDetail=detail
    button(p,"minimap",445,127,245,db.minimapHidden and "Show minimap button" or "Hide minimap button",db.minimapHidden and "minimap show" or "minimap hide")
    ui.step(p,"size",185,169,245,"Icon size",2)
    ui.step(p,"scale",445,169,245,"Scale",5,"%")
    ui.step(p,"opacity",185,211,245,"Combat",5,"%")
    ui.step(p,"idleopacity",445,211,245,"Idle",5,"%")
    local labels={"Resources","Motion","Smoothing","Highlights","Cost marker","Timers","Energy estimate","CP warning","Alt. colors","Kick urgency","Keyboard hints"}
    for i,key in ipairs({"resources","motion","smooth","highlights","marker","timers","prediction","warning","contrast","urgency","keyhints"}) do
        toggle(p,key,185+((i-1)%2)*260,248+math.floor((i-1)/2)*35,245,labels[i])
    end
    if db.unlocked then
        button(p,"preview",445,421,131,"Next preview","preview next",false,nil,L.previewHelp)
        button(p,"lock",586,421,104,"Lock HUD","lock")
    else
        button(p,"preview",445,421,245,"Preview next spell","preview next",false,nil,L.previewHelp)
    end
end

local function profileAction(p,action)
    local name=p.nameBox:GetText():lower():match("^%s*(.-)%s*$")
    local saved=type(ns.db.profiles)=="table" and ns.db.profiles~=ns.db and ns.db.profiles[name]~=nil
    if not name:match("^[a-z0-9_-]+$") or #name>24 then
        p.pending=nil
        p.profileNotice="Enter a valid profile name first."
        return ns.RefreshPanel()
    end
    p.profileNotice=nil
    if action=="save" and saved then action="overwrite" end
    local token=action.." "..name
    if saved and (action=="delete" or action=="overwrite") and p.pending~=token then
        p.pending=token
        return ns.RefreshPanel()
    end
    p.pending=nil
    p.nameBox:ClearFocus()
    ns.Command("profile "..token)
end
function pages.profiles(p)
    heading(p,126,"Character profiles")
    rect(p,185,170,505,34,"edge")
    rect(p,186,171,503,32,"ink")
    p.nameBox:Show()
    for i,key in ipairs({"save","load","delete"}) do
        local caption=({"Save","Load","Delete"})[i]
        local confirm=p.pending and ((key=="save" and p.pending:match("^overwrite ")) or (key=="delete" and p.pending:match("^delete ")))
        if confirm then caption=key=="save" and "Confirm replace" or "Confirm delete" end
        button(p,key,185+(i-1)*172,215,160,caption,function() profileAction(p,key) end,false,confirm and "red" or nil)
    end
    local hint=p.pending and ("Click again to confirm "..p.pending..".") or "Use 1–24 letters, digits, underscores or hyphens."
    text(p,185,256,505,p.profileNotice or hint,p.profileNotice and "red" or p.pending and "gold" or "muted")
    local names=ns.ProfileNames(ns.db.profiles)
    local count=math.max(1,math.ceil(#names/6))
    local index=math.min(p.listPage or 1,count)
    text(p,185,296,308,#names==0 and "No saved profiles" or ("Saved profiles     "..index.." / "..count),"gold")
    local function move(step)
        return function() p.listPage=(index-1+step)%count+1 ns.RefreshPanel() end
    end
    if count>1 then
        button(p,"previous",500,292,90,"Previous",move(-1))
        button(p,"next",600,292,90,"Next",move(1))
    end
    for i=1,6 do
        local name=names[(index-1)*6+i]
        if name then
            button(p,"profile"..i,185+(i-1)%2*260,336+math.floor((i-1)/2)*43,245,name,function()
                p.nameBox:SetText(name)
                p.nameBox:ClearFocus()
                p.pending,p.profileNotice=nil,nil
                ns.RefreshPanel()
            end)
        end
    end
end

function pages.diagnostics(p)
    local book=ns.book
    local known={}
    for _,key in ipairs(spells) do
        if book and book.known[key] then known[#known+1]=book.labels[key] or ("#"..book.known[key]) end
    end
    heading(p,126,"Detected abilities")
    text(p,185,157,505,#known>0 and table.concat(known,"   ·   ") or "No learned abilities detected.","muted",14,62)
    text(p,185,215,505,ns.PanelReadings(),"gold",13)
    for i,key in ipairs({"assist","summary","coach","saveHistory","trainer"}) do toggle(p,key,185,244+(i-1)*37,505,L[key]) end
    for i,key in ipairs({"check","restrictions","availability"}) do
        button(p,key,185+(i-1)*172,438,161,({"Health check","API restrictions","Last fight"})[i],key)
    end
end

-- The compact view and the full panel share one movable window and one
-- Escape target. Neither visiting a page nor going back changes the setup.
function pages.home(p)
    local db=ns.db
    rect(p,0,0,homeWidth,homeHeight,"edge")
    rect(p,1,1,homeWidth-2,homeHeight-2,"ink")
    rect(p,4,4,homeWidth-8,54,"dark")
    rect(p,4,58,homeWidth-8,1,"line")
    ui.icon(p,15,11,40,"Interface\\AddOns\\SinisterTempo\\Media\\Badge.tga")
    text(p,65,11,280,"Sinister Tempo","gold",21,40)
    button(p,"close",454,15,32,"X",function() p:Hide() end,false,"gold")
    text(p,24,75,300,H.encounter,"gold",16)
    ui.encounter(p,"normal",24,108,130,38)
    ui.encounter(p,"boss",162,108,120,38)
    ui.encounter(p,"pack",290,108,190,38)
    local description=H[db.preset]
    if db.preset=="normal" then
        if db.autoMode and db.adaptive and db.fight~="short" and not ns.RotationConfig().held then description=H.auto end
        local hint,detail,nextFight=ui.cycleHint("fight",ns.choices.fight)
        text(p,24,193,236,H.usual)
        button(p,"fight",290,189,190,H.switchFight:format(nextFight),ui.cycle("fight",ns.choices.fight),false,nil,hint).hintDetail=detail
    else
        if db.preset=="pack" then
            if not db.blade then description=H.bladeOff
            elseif not ns.RotationConfig().blade then description=H.bladeHeld end
        end
        text(p,24,190,456,H.saved:format(L[db.fight]),"muted",14,30)
    end
    text(p,24,150,456,description,"muted",14,34)
    rect(p,24,236,456,1,"line")
    ui.enabled(p,24,256,140)
    if db.enabled or db.unlocked then
        button(p,"unlocked",172,256,128,db.unlocked and H.lock or H.move,db.unlocked and "lock" or "unlock")
    end
    button(p,"more",316,256,164,H.advanced,"panel overview",false,"gold",H.advancedTip)
    if db.unlocked then text(p,24,289,456,H.drag,"gold",12,20,"CENTER") end
end

local function stopMove(p)
    if not p.dragging then return end
    p.dragging=nil
    p:StopMovingOrSizing()
    p:SetUserPlaced(false)
    local x,y=p:GetCenter()
    local cx,cy=UIParent:GetCenter()
    local scale=p:GetScale()
    for _,v in ipairs({x,y,cx,cy,scale}) do
        if (issecretvalue and issecretvalue(v)) or (canaccessvalue and not canaccessvalue(v)) then return end
    end
    if x and y and cx and cy and scale>0 then
        ns.db.panelX,ns.db.panelY=x*scale-cx,y*scale-cy
        p:ClearAllPoints()
        p:SetPoint("CENTER",UIParent,"CENTER",ns.db.panelX/scale,ns.db.panelY/scale)
    end
end
local function validOffset(v)
    return type(v)=="number" and math.abs(v)<8192
end

-- Make room for the HUD on wide screens. Persist moves in UIParent units
-- and refit after a scale change without modifying the saved HUD anchor.
local function fit(p)
    if p.dragging then return end
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    if not width or not height or width<=24 or height<=24 then return end
    local home=p.page=="home"
    if width==p.lastWidth and height==p.lastHeight and p.compact==home then return end
    local w,h=home and homeWidth or fullWidth,home and homeHeight or fullHeight
    p.lastWidth,p.lastHeight,p.compact=width,height,home
    p:SetSize(w,h)
    p.art:SetShown(not home)
    for _,tab in pairs(p.tabs) do tab:SetShown(not home) end
    local scale=math.min(1,(width-24)/w,(height-24)/h)
    local x,y=ns.db.panelX,ns.db.panelY
    if width>=1200 then scale=math.min(scale,(width/2-80)/w) end
    if not validOffset(x) or not validOffset(y) then
        x,y=0,0
        if width>=1200 then
            x=(ns.db.x>=0 and -1 or 1)*(w/2*scale+66)
        end
    end
    p:SetScale(scale)
    p:ClearAllPoints()
    p:SetPoint("CENTER",UIParent,"CENTER",x/scale,y/scale)
end
local function create()
    local p=ui.window("SinisterTempoPanel",fullWidth,fullHeight)
    p.tabs={}
    p.version=C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("SinisterTempo","Version")
    local art=p:CreateTexture(nil,"BACKGROUND")
    p.art=art
    art:SetAllPoints(p)
    art:SetTexture("Interface\\AddOns\\SinisterTempo\\Media\\Panel.tga")
    p:SetMovable(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart",function()
        if not InCombatLockdown() then ns.HideWindowHelp(p) p.dragging=true p:StartMoving() end
    end)
    p:SetScript("OnDragStop",stopMove)
    local box=CreateFrame("EditBox",nil,p)
    p.nameBox=box
    box:SetFont(STANDARD_TEXT_FONT,15,"")
    box:SetMaxLetters(24)
    box:SetAutoFocus(false)
    box:EnableMouse(true)
    ns.AttachHelp(box,p)
    box.hint,box.hintTitle=L.controlHelp.fields.profileName,L.panelTabs[7]
    box:SetTextColor(.97,.93,.85)
    box:SetSize(480,32)
    box:SetPoint("TOPLEFT",p,"TOPLEFT",197,-171)
    box:SetScript("OnTextChanged",function()
        if p.pending or p.profileNotice then
            p.pending,p.profileNotice=nil,nil
            ns.RefreshPanel()
        end
    end)
    box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    p:SetScript("OnHide",function()
        ns.HideWindowHelp(p)
        stopMove(p)
        if p.reviewing and ns.replayStep and not InCombatLockdown() then ns.ReplayCommand("off") end
        p.reviewing=nil
        box:ClearFocus()
        p.pending=nil
    end)
    for i,name in ipairs(L.panelTabs) do ui.tab(p,name:lower(),i,name) end
    return p
end
function ns.RefreshPanel()
    if ns.quick and ns.quick:IsShown() then ns.DrawQuick() end
    local p=ns.panel
    if not p or not p:IsShown() then return end
    ui.begin(p)
    fit(p)
    if p.page~="profiles" then p.nameBox:ClearFocus() p.nameBox:Hide() end
    if p.compact then
        pages.home(p)
        return ui.finish(p)
    end
    text(p,68,12,201,"Sinister Tempo","gold",22,40)
    button(p,"simple",280,15,87,H.back,function() ns.OpenPanel() end,false,"muted",H.backTip)
    button(p,"dashboard",376,15,154,L.dashboard,"dashboard",false,"gold")
    if p.version then text(p,537,21,110,p.version,"muted",13,24,"RIGHT") end
    button(p,"close",667,15,32,"X",function() p:Hide() end,false,"gold")
    text(p,24,451,125,"WoW Forever","muted",13)
    for i,title in ipairs(L.panelTabs) do
        local active=p.page==title:lower()
        p.tabs[title:lower()].update(active)
        if active then text(p,184,77,350,title,"white",22,36) end
    end
    ui.enabled(p,546,80,144)
    pages[p.page](p)
    ui.finish(p)
end
function ns.OpenPanel(page)
    if InCombatLockdown() then return end
    ns.CloseStudio()
    if ns.quick then ns.quick:Hide() end
    ns.panel=ns.panel or create()
    local p=ns.panel
    if p.reviewing and ns.replayStep and page~="replay" then ns.ReplayCommand("off") end
    if page=="reset" then ns.db.panelX,ns.db.panelY,p.lastWidth=nil,nil,nil end
    if page=="advanced" then page="overview" end
    p.page,p.pending,p.profileNotice=pages[page] and page or "home",nil,nil
    if p.page=="insights" then p.reportFilter="" end
    p:Show()
    ns.RefreshPanel()
end

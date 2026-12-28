local _, ns = ...
local L = ns.L
local frame, icon, rim, title, name, detail, energy, resources
local media = "Interface\\AddOns\\SinisterTempo\\Media\\"
local metal, leftWing, rightWing, pointTrack, energyTrack
local marker, markerLine, tickX
local halo, flat, ticking, pulse, steady, highlight
local priorCP, priorEnergy, priorMax
local glints, flashes = {}, {}
local pips, dragging = {}, false
local refit, textScale
local lastID, lastTitle, lastName, lastDetail, lastColor, lastAlpha, lastFormat
local clock,clockText,castTrack,castFill,castLine
local castUntil,castCutoff,castColor,clockTick,shownTenth,shownWidth,shownTint
local clockAnchor,clockBar,barWidth
local badge,binding,lastHint,settle,markerFunded
local drill,drillPhase,drillEnergy,drillWait

local gold = {1, 0.81, 0.31}
local teal = {0.35, 0.94, 0.83}
local pale = {0.83, 0.84, 0.96}
local actionColors = {
    SWITCH={0.45,0.92,1},
    DEFEND={0.44,0.72,1},
    CONTROL={0.70,0.80,0.90},
    HEAL={0.23,1,0.63},
    SAVING={0.38,0.88,0.60},
    INTERRUPT={1, 0.24, 0.12}, BURST={1, 0.90, 0.35},
    SPEND={1, 0.64, 0.20}, REFRESH=teal, ENERGY={0.30, 1, 0.56}, TEST=teal,
    PARRY={1, 0.48, 0.35}, CLIENT={0.4, 0.8, 1}, GUIDE=pale,
    WAIT={0.88, 0.79, 0.63}, RANGE={1, 0.46, 0.38},
}
actionColors.POOL = actionColors.WAIT
actionColors.SAVE = actionColors.WAIT
actionColors.PREPARE = actionColors.WAIT
actionColors.CONFIRM = actionColors.WAIT
local alternative={INTERRUPT={1,0.96,0.16},SPEND={0.38,0.79,1},REFRESH={1,1,1},
    ENERGY={0.36,1,0.96},POOL={0.87,0.69,1},WAIT={1,0.83,0.61}}
alternative.PREPARE=alternative.WAIT
alternative.HEAL={0.4,1,1}
alternative.SAVING={0.57,0.83,1}
local themes={
    dawn={BUILD={1,.81,.51},SPEND={1,.48,.5},REFRESH={.42,.93,.91},BURST={1,.96,.72},ENERGY={1,.77,.34}},
    jade={BUILD={.39,.96,.76},SPEND={1,.89,.48},REFRESH={.4,.78,1},BURST={1,.71,.39},ENERGY={.46,1,.8}},
    orchid={BUILD={.8,.64,1},SPEND={1,.58,.77},REFRESH={.66,.86,1},BURST={1,.84,.61},ENERGY={.82,.74,1}},
    frost={BUILD={.53,.89,1},SPEND={.88,.77,1},REFRESH={.45,1,.92},BURST={.98,.98,1},ENERGY={.53,.81,1}},
    ember={BUILD={1,.7,.37},SPEND={1,.47,.26},REFRESH={1,.89,.58},BURST={1,.98,.85},ENERGY={1,.78,.51}},
    accessible={BUILD={.42,.86,1},SPEND={1,.78,.12},REFRESH={1,1,1},HEAL={1,.95,.27},SAVING={.75,.64,1},
        DEFEND={1,.72,.11},INTERRUPT={1,.94,.05},SWITCH={.62,.92,1},ENERGY={.46,.87,1},WAIT={.94,.85,1}}
}
local function tint(reason)
    local t=themes[ns.db.vTheme]
    return (t and t[reason]) or (ns.db.contrast and alternative[reason]) or actionColors[reason] or gold
end

-- A single contextual detail, updated only while the observed deadline exists.
local deadline, formatTime, nextTick
local function countdown(now)
    if not deadline then return end
    local left=deadline-now
    if left<=0 then
        deadline=nil
        if formatTime==L.kickEstimate then return L.checkEnergy end
        return
    end
    nextTick=now+0.095
    return formatTime:format(math.max(1,math.ceil(left*10-0.00001))/10)
end

local function clearHighlight()
    pulse,highlight=nil,nil
    halo:Hide()
end

-- This clock has its own text. It must never replace a healer's name,
-- a switch instruction or the estimate for a pending Energy gain.
local function stopClock()
    castUntil,shownTenth,shownWidth,shownTint=nil,nil,nil,nil
    if clock then clock:Hide() end
end

local function drawClock(left)
    local tenth=math.max(1,math.ceil(left*10-0.00001))
    if shownTenth~=tenth then
        clockText:SetText((clockBar and "%.1fs" or L.castTime):format(tenth/10))
        shownTenth=tenth
    end
    if clockBar then
        -- Fixed two-second scale, also valid when only the end is public.
        local pixels=math.max(1,math.floor(barWidth*math.min(left/2,1)+0.5))
        if shownWidth~=pixels then castFill:SetWidth(pixels) shownWidth=pixels end
    end
    local color=left<=castCutoff+0.25 and gold or castColor
    if shownTint~=color then
        clockText:SetTextColor(unpack(color))
        castFill:SetVertexColor(unpack(color))
        shownTint=color
    end
end

local function startClock(reason,healing,ends,hasDetail,preview)
    local cfg=ns.db
    local now=GetTime()
    if not ends or not (ends>now and ends<math.huge) or not (preview=="timed" or cfg.urgency or
        (cfg.timers and (reason=="SWITCH" or reason=="PREPARE"))) then
        if castUntil or clock:IsShown() then stopClock() end
        return
    end
    local anchor=hasDetail and detail or name
    local cutoff=cfg.margin+(reason=="SWITCH" and ns.switchTime or 0)
    if anchor~=clockAnchor or clockBar~=cfg.urgency or castCutoff~=cutoff then
        clockAnchor,clockBar,castCutoff=anchor,cfg.urgency,cutoff
        clock:ClearAllPoints()
        clock:SetPoint("TOP",anchor,"BOTTOM",0,-math.ceil(3*textScale))
        clockText:ClearAllPoints()
        clockText:SetPoint(clockBar and "RIGHT" or "CENTER",clock,clockBar and "RIGHT" or "CENTER")
        clockText:SetWidth(clockBar and clock:GetWidth()-barWidth or clock:GetWidth())
        clockText:SetJustifyH(clockBar and "RIGHT" or "CENTER")
        castLine:ClearAllPoints()
        castLine:SetPoint("CENTER",castTrack,"LEFT",math.floor(barWidth*cutoff/2+0.5),0)
        castTrack:SetShown(clockBar)
        castFill:SetShown(clockBar)
        castLine:SetShown(clockBar)
        shownTenth=nil
    end
    castColor=tint(reason=="SWITCH" and "SWITCH" or healing and "HEAL" or "INTERRUPT")
    if not preview then castUntil=ends end
    clockTick=now
    drawClock(ends-now)
    clock:Show()
end

local function tick()
    local now=GetTime()
    if now<nextTick and now<deadline then return end
    local text=countdown(now)
    if text~=lastDetail then
        detail:SetText(text or "")
        detail:SetShown(text~=nil)
        lastDetail=text
        if not text and highlight=="INTERRUPT" then clearHighlight() end
    end
end

-- Custom art is decorative. The only ARTWORK layer on the HUD is the
-- live ability, using the file ID resolved from the player's spellbook.
local function art(parent, layer, index, texture)
    local t = parent:CreateTexture(nil, layer, nil, index)
    t:SetTexture(media .. texture .. ".tga")
    return t
end

local function label(template)
    local font = frame:CreateFontString(nil, "OVERLAY", template)
    font:SetShadowColor(0, 0, 0, 1)
    font:SetShadowOffset(1, -1)
    font:SetJustifyH("CENTER")
    if font.SetWordWrap then font:SetWordWrap(false) end
    return font
end

local function typeSize(font, height)
    local path, current, flags = font:GetFont()
    if path and (current~=height or flags~="OUTLINE") then
        font:SetFont(path, height, "OUTLINE")
    end
end

local function bar(parent, texture, r, g, b)
    local f = CreateFrame("StatusBar", nil, parent)
    f:EnableMouse(false)
    f:SetStatusBarTexture(media .. texture .. ".tga")
    f:SetStatusBarColor(r, g, b)
    return f
end

-- The brief flashes share one driver. It detaches as soon as the last
-- effect ends. No recommendations, spell scans or power reads on frames.
local pointDuration, pulseDuration = 0.22, 0.36
local settleDuration=0.12
local function settleName(seconds)
    settle=seconds
    name:SetAlpha(seconds and (1-0.28*(seconds/settleDuration)^2) or 1)
end

function ns.HideKeyHint()
    if badge then badge:Hide() end
    lastHint=nil
end

local function showKeyHint(key,reason)
    local hint=ns.db.keyhints and reason~="SWITCH" and reason~="CONTROL" and reason~="CONFIRM"
        and reason~="GUIDE" and reason~="RANGE" and reason~="POOL" and reason~="SAVE" and ns.KeyHint(key)
    if not hint then
        if lastHint then ns.HideKeyHint() end
    elseif lastHint~=hint then
        lastHint=hint
        binding:SetText(hint)
        local width=binding.GetStringWidth and binding:GetStringWidth() or #hint*8*textScale
        width=math.ceil(math.max(17*textScale,width+8*textScale))
        badge:SetWidth(width)
        -- Very small icons must still be recognizable with a modifier key.
        badge:ClearAllPoints()
        badge:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",math.max(0,width-frame:GetWidth()*0.68),0)
        badge:Show()
    end
end

local function animate(self, elapsed)
    if deadline then tick() end
    if castUntil then
        local now=GetTime()
        if now>=castUntil then
            stopClock()
            clearHighlight()
        elseif now>=clockTick then
            drawClock(castUntil-now)
            clockTick=now+(clockBar and ns.db.motion and 0.025 or 0.095)
        end
    end
    local active = false
    if settle then
        settleName(settle>elapsed and settle-elapsed or nil)
        if settle then active=true end
    end
    if pulse then
        pulse = pulse - elapsed
        if pulse<=0 then
            pulse=nil
            halo:SetAlpha(steady)
        else
            local t = pulse/pulseDuration
            local peak=highlight=="SAVING" and 0.52 or 1
            halo:SetAlpha(steady+(peak-steady)*t*t)
            active=true
        end
    end
    for i=1,5 do
        if flashes[i] then
            local remaining = flashes[i]-elapsed
            if remaining<=0 then
                flashes[i]=nil
                glints[i]:Hide()
            else
                flashes[i]=remaining
                glints[i]:SetAlpha(0.76*(remaining/pointDuration)^2)
                active=true
            end
        end
    end
    if not active and not deadline and not castUntil then
        self:SetScript("OnUpdate",nil)
        ticking=false
    end
end

local function place(t, point, target, anchor, x, y)
    t:ClearAllPoints()
    t:SetPoint(point,target,anchor,x,y)
end

-- The cue sits above the heading, clear of the resource bars, the action
-- clock and the left/right forecast. It has no mouse or keyboard handlers.
local utilityBar
local function showUtility(key)
    if not key then
        if utilityBar then utilityBar:Hide() end
        return
    end
    if not utilityBar then
        local panel=CreateFrame("Frame",nil,frame)
        panel:EnableMouse(false)
        local bg=panel:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints(panel)
        bg:SetColorTexture(.035,.046,.067,.94)
        panel.rule=panel:CreateTexture(nil,"BORDER")
        panel.rule:SetPoint("LEFT",panel,"LEFT",0,0)
        panel.image=panel:CreateTexture(nil,"ARTWORK")
        panel.image:SetTexCoord(.07,.93,.07,.93)
        panel.text=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        panel.text:SetJustifyH("LEFT")
        utilityBar=panel
    end
    local t=utilityBar
    local hint=ns.KeyHint(key)
    local line=L[key.."Cue"].."  ·  "..ns.book.labels[key]..(hint and "  ["..hint.."]" or "")
    if t.line~=line or t.scale~=textScale or t.file~=ns.book.icons[key] then
        t.line,t.scale,t.file=line,textScale,ns.book.icons[key]
        local scale=t.scale
        local size=math.floor(scale*22+.5)
        local height=math.max(11,math.floor(13*scale+.5))
        local r,g,b=1,.79,.35
        if key=="feint" then r,g,b=.38,.92,.84 end
        t.text:SetTextColor(r,g,b)
        t.rule:SetColorTexture(r,g,b,1)
        t.rule:SetSize(math.max(2,2*scale),size+6*scale)
        t.image:SetTexture(t.file)
        t.image:SetSize(size,size)
        place(t.image,"LEFT",t,"LEFT",5*scale,0)
        place(t.text,"LEFT",t.image,"RIGHT",7*scale,0)
        t.text:SetWidth(0)
        t.text:SetFont(STANDARD_TEXT_FONT,height,"OUTLINE")
        t.text:SetText(line)
        local width=t.text.GetStringWidth and t.text:GetStringWidth() or #line*height*.58
        local limit=math.min(300*scale,UIParent:GetWidth()-52*scale)
        if width>limit then
            height=math.max(10,math.floor(height*limit/width))
            t.text:SetFont(STANDARD_TEXT_FONT,height,"OUTLINE")
            width=t.text.GetStringWidth and t.text:GetStringWidth() or limit
        end
        t:SetSize(math.ceil(width+size+22*scale),size+6*scale)
        place(t,"BOTTOM",title,"TOP",0,6*scale)
    end
    t:Show()
end

local function resetEffects()
    ns.HideHelp(frame)
    frame.hint=nil
    showUtility()
    ns.HideInstinct()
    if drill then
        drill,drillPhase,drillEnergy,drillWait=nil,nil,nil,nil
        frame:SetScript("OnMouseDown",nil)
        frame:EnableMouse(false)
    end
    deadline=nil
    ns.HideKeyHint()
    if settle then settleName(nil) end
    stopClock()
    if ticking then frame:SetScript("OnUpdate",nil) end
    ticking,priorCP,priorEnergy,priorMax=false,nil,nil,nil
    marker:Hide()
    markerLine:Hide()
    clearHighlight()
    for i=1,5 do
        flashes[i]=nil
        glints[i]:Hide()
    end
end

local function showEffects(s,reason,texture)
    local cfg = ns.db
    -- Never read a bar back. Use only values already filtered by Snapshot.
    local points, power, maximum = s.cp, s.energy, s.maximum
    local active = false
    if cfg.motion and cfg.smooth and (reason=="BUILD" or reason=="SPEND" or reason=="REFRESH" or reason=="WAIT" and s.veto)
        and power and priorEnergy and maximum==priorMax and frame:IsShown() then
        if lastID~=texture then settleName(settleDuration) end
        if settle then active=true end
    elseif settle then settleName(nil) end
    if cfg.resources then
        local ease
        if cfg.motion and cfg.smooth and power and priorEnergy and power>=priorEnergy
            and maximum and maximum==priorMax and Enum.StatusBarInterpolation then
            ease=Enum.StatusBarInterpolation.ExponentialEaseOut
        end
        -- An unchanged public CP count needs no native bar writes. Opaque
        -- readings always use the direct widget path and clear this cache.
        local same=points~=nil and points==priorCP and not s.switchOnly
        local cpShown,energyShown=ns.DrawResources(pips,energy,ease,s.switchOnly,same,power,maximum)
        if not same then pointTrack:SetShown(cpShown and cfg.style=="ornate") end
        if not cpShown then points=nil end
        if not energyShown then power=nil end
        if cfg.motion and (not same or flashes[1] or flashes[2] or flashes[3] or flashes[4] or flashes[5]) then
            for i=1,5 do
                if not points or i>points then
                    if flashes[i] then
                        flashes[i]=nil
                        glints[i]:Hide()
                    end
                elseif priorCP and priorCP<i then
                    flashes[i]=pointDuration
                    glints[i]:SetAlpha(0.76)
                    glints[i]:Show()
                end
                if flashes[i] then active=true end
            end
        end
        priorCP,priorEnergy,priorMax=points,power,maximum
    end
    local kind=cfg.highlights and (reason=="SPEND" or reason=="INTERRUPT") and reason or nil
    if cfg.highlights and reason=="PREPARE" and s.healing then kind="SAVING" end
    if kind=="INTERRUPT" and cfg.timers and s.castEnd and not deadline and not castUntil then kind=nil end
    if kind~=highlight then
        highlight=kind
        if kind then
            steady=kind=="INTERRUPT" and 0.68 or kind=="SAVING" and 0.24 or 0.42
            pulse=cfg.motion and pulseDuration or nil
            halo:SetAlpha(pulse and (kind=="SAVING" and 0.52 or 1) or steady)
            halo:Show()
        else
            clearHighlight()
        end
    end
    active=active or pulse~=nil or deadline~=nil or castUntil~=nil
    if ticking~=active then
        frame:SetScript("OnUpdate",active and animate or nil)
        ticking=active
    end
end

local function stopDrag()
    if not dragging then return end
    dragging = false
    frame:StopMovingOrSizing()
    frame:SetUserPlaced(false)
    if not ns.db.unlocked or InCombatLockdown() then return end
    local x, y = frame:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if x and cx then ns.SetPosition(x - cx, y - cy) end
end

function ns.CreateDisplay()
    if frame then return end
    frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    ns.AttachHelp(frame)
    frame:SetScript("OnDragStart", function()
        if ns.db.unlocked and not InCombatLockdown() then
            ns.HideHelp(frame)
            dragging = true
            frame:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", stopDrag)
    halo = art(frame,"BACKGROUND",0,"Halo")
    halo:SetPoint("CENTER",frame,"CENTER")
    halo:SetBlendMode("ADD")
    flat = frame:CreateTexture(nil,"BORDER")
    flat:SetPoint("CENTER",frame,"CENTER")
    flat:SetColorTexture(1,1,1,1)
    icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(frame)
    icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)
    metal = art(frame,"OVERLAY",1,"Frame")
    metal:SetPoint("CENTER", frame, "CENTER")
    rim = art(frame,"OVERLAY",2,"Edge")
    rim:SetAllPoints(metal)

    title = label("GameFontNormalSmall")
    name = label("GameFontHighlight")
    name:SetTextColor(1,0.94,0.82)
    detail = label("GameFontHighlightSmall")
    detail:SetTextColor(1, 0.84, 0.48)
    clock=CreateFrame("Frame",nil,frame)
    clock:EnableMouse(false)
    clockText=clock:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    clockText:SetShadowColor(0,0,0,1)
    clockText:SetShadowOffset(1,-1)
    if clockText.SetWordWrap then clockText:SetWordWrap(false) end
    castTrack=clock:CreateTexture(nil,"BACKGROUND")
    castTrack:SetColorTexture(0.035,0.028,0.023,0.94)
    castTrack:SetPoint("LEFT",clock,"LEFT")
    castFill=clock:CreateTexture(nil,"ARTWORK")
    castFill:SetColorTexture(1,1,1,1)
    castFill:SetPoint("LEFT",castTrack,"LEFT")
    castLine=clock:CreateTexture(nil,"OVERLAY")
    castLine:SetColorTexture(1,0.96,0.82,1)
    badge=CreateFrame("Frame",nil,frame)
    badge:EnableMouse(false)
    local edge=badge:CreateTexture(nil,"BACKGROUND")
    edge:SetAllPoints(badge)
    edge:SetColorTexture(0.68,0.47,0.19,0.98)
    local ink=badge:CreateTexture(nil,"BORDER")
    ink:SetPoint("TOPLEFT",badge,"TOPLEFT",1,-1)
    ink:SetPoint("BOTTOMRIGHT",badge,"BOTTOMRIGHT",-1,1)
    ink:SetColorTexture(0.05,0.04,0.03,1)
    binding=badge:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    binding:SetPoint("CENTER",badge,"CENTER",0,0)
    binding:SetTextColor(1,0.94,0.78)
    if binding.SetWordWrap then binding:SetWordWrap(false) end
    leftWing = art(frame,"OVERLAY",1,"Wing")
    rightWing = art(frame,"OVERLAY",1,"Wing")
    rightWing:SetTexCoord(1,0,0,1)

    resources = CreateFrame("Frame", nil, frame)
    resources:EnableMouse(false)
    pointTrack = art(resources,"BACKGROUND",0,"Track")
    energyTrack = art(resources,"BACKGROUND",0,"Track")
    for i = 1, 5 do
        local p = bar(resources,"Point",1,i==5 and 0.46 or 1,i==5 and 0.55 or 1)
        local well = p:CreateTexture(nil,"BACKGROUND")
        well:SetAllPoints(p)
        well:SetColorTexture(0.22,0.15,0.09,0.68)
        p:SetMinMaxValues(i-1, i)
        local glint = art(p,"OVERLAY",1,"Point")
        glint:SetAllPoints(p)
        glint:SetBlendMode("ADD")
        glints[i] = glint
        pips[i] = p
    end
    energy = bar(resources,"Energy",1,1,1)
    local well=energy:CreateTexture(nil,"BACKGROUND")
    well:SetColorTexture(0.035,0.05,0.047,0.92)
    well:SetAllPoints(energy)
    marker=energy:CreateTexture(nil,"OVERLAY",nil,1)
    marker:SetColorTexture(0.06,0.04,0.02,0.9)
    markerLine=energy:CreateTexture(nil,"OVERLAY",nil,2)
    markerLine:SetColorTexture(1,0.94,0.72,1)
    markerLine:SetPoint("CENTER",marker,"CENTER")
    energy:SetPoint("BOTTOM", resources, "BOTTOM")
    ns.Layout()
end

local coatingX,coatingY,coatingGap
function ns.CoatingAnchor()
    return coatingX,coatingY,coatingGap
end

function ns.Layout()
    if not frame then return end
    resetEffects()
    local db = ns.db
    local factor = db.scale/100
    textScale,refit = factor,true
    -- Scale the geometry in UIParent units so the saved center and drag
    -- coordinates are unchanged across HUD scales and client UI scales.
    local function px(n) return math.floor(n*factor+0.5) end
    local size = px(db.size)
    local ornate = db.style=="ornate"
    if dragging and not db.unlocked then stopDrag() end
    frame:EnableMouse(db.unlocked and not InCombatLockdown())
    frame:SetSize(size,size)
    local outer = size + 2*math.floor(size/16+0.5)
    metal:SetSize(outer,outer)
    metal:SetShown(ornate)
    rim:SetShown(ornate)
    flat:SetSize(size+2*px(2),size+2*px(2))
    flat:SetShown(not ornate)
    local diameter = math.floor((ornate and outer or size+2*px(2))*84/72+0.5)
    halo:SetSize(diameter,diameter)
    local limitX = math.max(0, UIParent:GetWidth()/2-px(180))
    local limitY = math.max(0, UIParent:GetHeight()/2-outer/2-px(110))
    if not dragging then
        place(frame,"CENTER",UIParent,"CENTER",math.min(limitX,math.max(-limitX,db.x)),
            math.min(limitY,math.max(-limitY,db.y)))
    end
    local width=px(math.max(86,db.size*116/64))
    local ph=px(math.max(8,db.size*10/64))
    local eh=px(math.max(6,db.size*7/64))
    local gap=px(2)
    local height=ph+eh+2*gap+px(3)
    local clearance=math.max(px(5),math.ceil((diameter-outer)/2)+px(1))
    local below=clearance+gap
    resources:SetSize(width,height)
    place(resources,"TOP",metal,"BOTTOM",0,-below)
    pointTrack:SetSize(width+px(6),ph+2*gap)
    energyTrack:SetSize(width+px(6),eh+2*gap)
    place(pointTrack,"TOP",resources,"TOP",0,gap)
    place(energyTrack,"BOTTOM",resources,"BOTTOM",0,-gap)
    pointTrack:SetShown(ornate)
    energyTrack:SetShown(ornate)
    local step = (width+gap)/5
    for i,pip in ipairs(pips) do
        local x = math.floor((i-1)*step+0.5)
        pip:SetSize(math.floor(i*step+0.5)-x-gap,ph)
        place(pip,"TOPLEFT",resources,"TOPLEFT",x,0)
    end
    energy:SetSize(width,eh)
    local line=math.max(1,px(1))
    marker:SetSize(line+2,eh+2)
    markerLine:SetSize(line,eh+2)
    tickX=nil
    resources:SetShown(db.resources)
    typeSize(title,math.max(11,px(13)))
    typeSize(name,px(16))
    typeSize(detail,math.max(10,px(12)))
    clockAnchor=nil
    barWidth=math.max(width,px(91))
    clock:SetSize(barWidth+px(48),px(16))
    castTrack:SetSize(barWidth,px(7))
    castFill:SetHeight(math.max(2,px(5)))
    castLine:SetSize(math.max(1,px(1)),px(9))
    typeSize(clockText,math.max(10,px(12)))
    local keySize=math.max(10,px(db.stage and db.stage.large and 16 or 11))
    badge:SetHeight(keySize+math.max(4,px(5)))
    typeSize(binding,keySize)
    coatingX=math.min(limitX,math.max(-limitX,db.x))
    coatingY=math.min(limitY,math.max(-limitY,db.y))
    coatingGap=outer/2+clearance+math.max(11,px(13))+px(9)
    if ns.RefreshCoatings then ns.RefreshCoatings() end
    place(title,"BOTTOM",metal,"TOP",0,clearance)
    place(detail,"TOP",name,"BOTTOM",0,-px(3))
    leftWing:SetSize(px(17),px(10))
    rightWing:SetSize(px(17),px(10))
    place(leftWing,"RIGHT",name,"LEFT",-px(4),0)
    place(rightWing,"LEFT",name,"RIGHT",px(4),0)
    leftWing:SetShown(ornate)
    rightWing:SetShown(ornate)
    place(name,"TOP",metal,"BOTTOM",0,db.resources and -(below+height+gap+px(5)) or -clearance)
end

function ns.ModeLabel(short)
    local cfg = ns.db
    if cfg.preset ~= "normal" then return L[cfg.preset] end
    local mode = cfg.cleave and L.CLEAVE or L.ST
    if cfg.fight == "level" then
        mode = mode .. " · " .. L.level
        if ns.book then
            if short==nil then short=ns.ShortFight(cfg,ns.book) end
            mode=mode.." · "..(short and L.SHORT or L.LONG)
        end
    elseif cfg.fight == "short" then
        mode = mode .. " · " .. L.SHORT
    end
    return mode
end

function ns.Hide()
    if frame then resetEffects() frame:Hide() end
end

-- Measure only when the text or layout changes. Leave space for the
-- mirrored ornaments and keep the full mode description in /stempo status.
local function fit(font,base,room,compact)
    if not font.GetStringWidth then return end
    font:SetWidth(0)
    local height=math.max(font==detail and 10 or 11,math.floor(base*textScale+0.5))
    typeSize(font,height)
    local width=font:GetStringWidth()
    if width>room and compact then
        font:SetText(compact)
        width=font:GetStringWidth()
    end
    if width>room then
        typeSize(font,math.max(10,math.floor(height*room/width)))
        if font:GetStringWidth()>room then font:SetWidth(room) end
    end
end

-- Reserve a stable left edge for the prefix, including across 10.0 -> 9.9.
-- Only the digits change on ticks. Ordinary footers remain centered.
local function showDetail(text)
    local fmt=deadline and formatTime
    if not refit and text==lastDetail and fmt==lastFormat then return end
    if fmt then
        if refit or fmt~=lastFormat then
            detail:SetJustifyH("LEFT")
            detail:SetWidth(0)
            typeSize(detail,math.max(10,math.floor(12*textScale+0.5)))
            if detail.GetStringWidth then
                detail:SetText(fmt:format(deadline-GetTime()>=99.9 and 8888.8 or 88.8))
                local reserve=detail:GetStringWidth()
                detail:SetWidth(math.ceil(reserve+4*textScale))
            end
        end
        detail:SetText(text)
    elseif text then
        detail:SetJustifyH("CENTER")
        detail:SetText(text)
        fit(detail,12,math.min(260*textScale,UIParent:GetWidth()-32*textScale))
    else
        detail:SetText("")
    end
    detail:SetShown(text~=nil)
    lastDetail,lastFormat=text,fmt
end

-- Default Auto palette. Every cue still has literal action text.
local palette={
    gold=gold, green={.29,1,.63}, blue={.42,.76,1}, purple={.82,.61,1},
    red={1,.34,.29}, grey={.76,.80,.85},
}
local muted={SAVE=true,CONFIRM=true,CONTROL=true,GUIDE=true,RANGE=true,WAIT=true,POOL=true,PREPARE=true,SWITCH=true}
function ns.ForesightTint(s,reason)
    if not s.autoScene or ns.db.layoutMode~="minimal" or ns.db.contrast or themes[ns.db.vTheme] then return end
    if reason=="INTERRUPT" or reason=="SWITCH" then return palette.green end
    if reason=="DEFEND" then return palette.blue end
    if reason=="CONTROL" or reason=="CONFIRM" then return palette.grey end
    if s.askKick or s.focusRisk or (s.castLocked and s.enemySpell) or s.enemyPhase=="danger"
        or (s.danger or 0)>=3 then return palette.red end
    if muted[reason] then return palette.grey end
    return (reason=="BURST" or reason=="HASTE") and palette.purple or palette.gold
end
local lastDesaturated
local function paint(texture, reason, heading, caption, extra, healing, shade)
    if not texture and reason ~= 'TEST' then ns.Hide() return end
    local color = shade or tint(healing and (reason=="PREPARE" and "SAVING" or "HEAL") or reason)
    if not texture then
        icon:SetColorTexture(0.08, 0.09, 0.10, 0.96)
        lastID = nil
    elseif texture ~= lastID then
        icon:SetTexture(texture)
        lastID = texture
    end
    if lastColor ~= color then
        halo:SetVertexColor(unpack(color))
        rim:SetVertexColor(unpack(color))
        flat:SetVertexColor(unpack(color))
        title:SetTextColor(unpack(color))
        lastColor = color
    end
    local dim=muted[reason] or false
    if dim~=lastDesaturated then
        icon:SetDesaturated(dim)
        lastDesaturated=dim
    end
    if refit or lastTitle ~= heading then
        title:SetText(heading)
        local compact
        if not healing and not ns.practice and not ns.replayStep and not ns.db.unlocked and ns.db.fight=="level" and ns.db.preset=="normal" and reason~="TEST" then
            compact=L[reason].." · "..L.level
        end
        fit(title,13,math.max(170,220*textScale),compact)
        lastTitle=heading
    end
    if refit or lastName ~= caption then
        name:SetText(caption)
        fit(name,16,math.min(300*textScale,UIParent:GetWidth()-48*textScale))
        lastName=caption
    end
    showDetail(extra)
    refit=false
    local alpha=(InCombatLockdown() and ns.db.opacity or ns.db.idleopacity)/100
    if lastAlpha~=alpha then
        frame:SetAlpha(alpha)
        lastAlpha=alpha
    end
    frame:Show()
end

local samples={"strike","evis","slice","kick","backstab","shank","blade","rush","riposte","cold","cheap","garrote","ambush"}

-- Demonstrations are local to this UI session. Their values never enter
-- Snapshot, Choose, saved profiles or fight observations.
local scenes = {
    {"build","strike","BUILD",2,62},
    {"wait","evis","WAIT",5,34},
    {"finish","evis","SPEND",5,35},
    {"pool","slice","POOL",3,42},
    {"refresh","slice","REFRESH",3,80},
    {"prepare","kick","PREPARE",2,23},
    {"interrupt","kick","INTERRUPT",2,70},
}
local selected

function ns.SelectPreview(arg)
    if arg=="off" then selected=nil return true end
    for i=1,#scenes do
        local n=((selected or 0)+i-1)%#scenes+1
        local row=scenes[n]
        if (arg=="" or arg=="next" or arg==row[1]) and ns.book
            and ns.book.icons[row[2]] and ns.book.labels[row[2]] then
            selected=n
            return true
        end
    end
    print(L.previewHelp)
    return false
end

-- Keep the control panel's preview synchronized with /stempo preview. The
-- icon key, reason and sample resources come from one demonstration.
function ns.PreviewSample()
    local book=ns.book
    if not book then return end
    local row=ns.db.unlocked and scenes[selected]
    if row and book.icons[row[2]] and book.labels[row[2]] then
        return row[2],row[3],row[4],row[5]
    end
    if not ns.db.unlocked and book.icons.evis and book.labels.evis then
        return "evis","SPEND",5,70
    end
    for _,key in ipairs(samples) do
        if book.icons[key] and book.labels[key] then
            return key,(not ns.db.unlocked and key=="strike") and "BUILD" or "TEST",3,70
        end
    end
end

local function demo()
    local row=scenes[selected]
    local key,reason=row[2],row[3]
    local book=ns.book
    if not book.icons[key] or not book.labels[key] then
        selected=nil
        return false
    end
    if ns.db.resources then
        for _,p in ipairs(pips) do p:Show() p:SetValue(row[4]) end
        energy:Show()
        energy:SetMinMaxValues(0,100)
        energy:SetValue(row[5])
    end
    if ns.db.highlights and (reason=="SPEND" or reason=="INTERRUPT") then
        halo:SetAlpha(reason=="SPEND" and 0.42 or 0.68)
        halo:Show()
    end
    -- Static examples use the same wording as live hints, under a Preview heading.
    local cfg,extra=ns.db,"/stempo lock"
    if reason=="PREPARE" then
        extra=L.kickEstimate:format(0.2)
    elseif reason=="WAIT" and cfg.prediction then
        extra=L.estimate:format(1,0.1)
    elseif reason=="INTERRUPT" and cfg.timers and not cfg.urgency then
        extra=L.castTime:format(0.8)
    elseif reason=="SPEND" and cfg.warning then
        extra=L.capped
    elseif cfg.timers and (reason=="REFRESH" or reason=="POOL" or reason=="SPEND") then
        extra=L.sliceTime:format(reason=="SPEND" and 8.4 or 0.8)
    end
    paint(book.icons[key], reason,L.TEST.." · "..L[reason],book.labels[key],extra)
    if key=="kick" then startClock(reason,false,GetTime()+0.8,true,true) end
    return true
end

function ns.Preview()
    resetEffects()
    frame.hint=L.controlHelp.fields.position
    if selected and demo() then return end
    local book = ns.book
    if ns.db.resources then
        for i, p in ipairs(pips) do p:Show() p:SetValue(3) end
        energy:Show()
        energy:SetMinMaxValues(0, 100)
        energy:SetValue(70)
    end
    local texture
    for _,key in ipairs(samples) do
        texture=book.icons[key]
        if texture then break end
    end
    paint(texture, "TEST", L.TEST, L.MOVE, "/stempo lock")
end

local function showCost(cost,maximum,available)
    local show=ns.db.marker and ns.db.resources and cost and maximum
        and cost>0 and cost<=maximum and available~=nil
    if show then
        local funded=cost<=available
        if funded~=markerFunded then
            markerFunded=funded
            if funded then markerLine:SetColorTexture(0.48,1,0.68,1)
            else markerLine:SetColorTexture(1,0.94,0.72,1) end
        end
        local width=energy:GetWidth()
        local x=math.max(1,math.min(width-1,math.floor(width*cost/maximum+0.5)))
        if tickX~=x then
            place(marker,"CENTER",energy,"LEFT",x,0)
            tickX=x
        end
    end
    marker:SetShown(not not show)
    markerLine:SetShown(not not show)
end

-- Practice and replay use assigned resources. Neither reads current power.
local function staticResources(row)
    resetEffects()
    if ns.db.resources then
        local points=row.points~=nil
        local power=row.energy~=nil and row.maximum and row.maximum>0 or false
        pointTrack:SetShown(points and ns.db.style=="ornate")
        energyTrack:SetShown(power and ns.db.style=="ornate")
        for _,p in ipairs(pips) do
            p:SetShown(points)
            if points then p:SetValue(row.points) end
        end
        energy:SetShown(power)
        if power then
            energy:SetMinMaxValues(0,row.maximum)
            energy:SetValue(row.energy)
        end
    end
end

local function drillClick(_,button)
    if not drill or ns.practice~=drill or InCombatLockdown() then return end
    ns.HideHelp(frame)
    if button=="LeftButton" then ns.PracticeResponse()
    elseif button=="RightButton" then ns.PracticeCommand("off") end
end

-- The existing frame accepts mouse input only for this explicit exercise.
-- Repaint the text and art on phase changes. Tick just the clocks and bar.
function ns.RenderTimedPractice(r,now)
    if drill~=r then
        staticResources(r)
        drill=r
        frame.hint=L.controlHelp.fields.practice
        frame:EnableMouse(true)
        frame:SetScript("OnMouseDown",drillClick)
        if r.phase~="start" then
            ticking=true
            frame:SetScript("OnUpdate",ns.PracticeTick)
        end
    end
    local changed=r.phase~=drillPhase
    if r.phase=="start" then
        drillPhase=r.phase
        return paint(ns.book.icons.kick,"TEST",L.practiceTitle:format(L.practiceModes[r.mode]),L.practiceStart,L.practiceExit)
    end
    if changed then
        drillPhase,drillWait=r.phase,nil
        clearHighlight()
        if r.phase=="feedback" then
            stopClock()
            showCost(nil)
            r.lesson=r.feedback
            return paint(ns.book.icons.kick,"WAIT",L.practiceRound:format(r.index,r.total,L.practiceModes[r.mode]),
                r.feedback,L.practiceNext)
        end
        if ns.db.resources then for _,pip in ipairs(pips) do pip:SetValue(r.points) end end
        startClock(r.reason,r.healing,r.deadline,true,"timed")
        if ns.db.highlights and (r.phase=="kick" or (r.phase=="wait" and r.healing)) then
            halo:SetAlpha(r.phase=="kick" and 0.68 or 0.24)
            halo:Show()
        end
    elseif r.phase=="feedback" then return
    elseif r.left>0 then drawClock(r.left) end
    if changed or drillEnergy~=r.energy then
        drillEnergy=r.energy
        if ns.db.resources then energy:SetValue(r.energy) end
        showCost(r.phase~="switch" and 25 or nil,r.maximum,r.energy)
    end
    local wait=r.phase=="wait" and math.max(1,math.ceil((r.energyAt-now)*10-1e-5)) or nil
    if not changed and drillWait==wait then return end
    drillWait=wait
    local action=r.phase=="switch" and L.practiceSwitch or wait and L.practiceWait:format(wait/10) or L.practiceKick
    local spell=r.nearby and (r.cast.." / "..r.nearby) or r.cast
    r.lesson=spell.." · "..action
    local label=r.phase=="switch" and L.SWITCH or wait and L.PREPARE or ns.book.labels.kick or "Kick"
    paint(ns.book.icons.kick,r.reason,L.practiceRound:format(r.index,r.total,label),spell,action,
        r.healing and r.phase~="switch")
end

function ns.RenderPractice(row)
    staticResources(row)
    local label=row.detail=="HEAL" and row.reason=="INTERRUPT" and "Kick heal" or L[row.reason]
    local name=row.reason=="SWITCH" and "Practice healer" or row.spell
    paint(row.texture,row.reason,"Practice · "..label,name,"/stempo practice next   ·   off",row.detail=="HEAL" and row.reason=="INTERRUPT")
end

function ns.RenderReplay(row,index,count)
    staticResources(row)
    local heading=type(index)=="string" and ("Replay · "..(row.dropIndex and ("Before drop "..row.dropIndex) or L.highlightsReplay[index]))
        or string.format("Replay %d/%d · %s",index,count,L[row.reason])
    local footer=string.format("+%.1fs · %s",row.time,ns.ReportModeLabel(row.mode))
    if type(index)=="string" then footer=footer.." · "..L[row.reason] end
    if row.delay then footer=footer..string.format(" · Cast +%.2fs",row.delay) end
    paint(row.texture,row.reason,heading,row.spell,footer,row.detail=="HEAL" and row.reason=="INTERRUPT")
end

function ns.Render(s, key, reason, threshold)
    local book = ns.book
    if not key or not book.icons[key] then ns.Hide() return end
    -- A repeated plain builder changes only the native resource widgets.
    -- Leave time-based effects running. All dynamic text takes the full path.
    if s.sameBuilder and not refit and not deadline and not castUntil and lastID==book.icons[key]
        and (not s.autoScene or lastColor==ns.ForesightTint(s,reason))
        and not lastDetail and frame:IsShown() and ns.db.layoutMode=="minimal" and not ns.db.timers
        and not ns.db.warning and not ns.db.marker and not ns.db.keyhints and not ns.db.utility then
        return showEffects(s,reason,lastID)
    end
    local heading = L[reason] .. " · " .. (L[s.autoScene] or ns.ModeLabel(s.short))
    if s.enemyID and not s.autoScene and ns.db.layoutMode=="minimal" and ns.db.preset=="normal"
        and ns.db.fight=="level" and not InCombatLockdown() then
        heading=L[reason].." · "..L.level
    end
    local caption = book.labels[key] or ""
    deadline=nil
    local cfg=ns.db
    local extra, cost
    if reason == "GUIDE" then
        if threshold then caption = threshold .. "+ " .. L.CP .. "   " .. caption end
        if key == "slice" and s.cp == 5 and s.sliceLeft == nil then caption = L.CHECK_SLICE end
    elseif reason == "RANGE" then
        heading, caption = ns.ModeLabel(), L.RANGE
    elseif reason == "WAIT" then
        heading = L.WAIT .. " · " .. L.ENERGY
        if s.config.preset ~= "normal" then heading = heading .. " · " .. ns.ModeLabel() end
        local needed=s.waitNeeded
        cost=s.waitCost
        if needed then
            local seconds=cfg.prediction and s.waitDelay
            extra=seconds and L.estimate:format(needed,math.ceil(seconds*10)/10) or L.MISSING:format(needed)
        end
    elseif reason=="SAVE" then
        heading,caption,extra=L.SAVE,L.saveCaption,L.saveTip
        if s.pooling then caption,extra=L.poolKick,L.poolBrief end
        if s.momentumWake then caption,extra="Next pull","Check after the swing" end
    elseif reason=="CONFIRM" then
        if s.actionDeadline then heading,caption=L.WAIT,L.pointSync
        else heading,caption=L.WAIT.." · "..L.ENERGY,L.afterKick end
    elseif reason=="SWITCH" then
        heading,caption,extra="Switch · Heal",s.switchName,"Check Kick after switching"
    elseif reason=="CONTROL" then
        if s.damageImmune then
            heading,caption="Hold attacks",s.damageImmune==9438 and "Move clear" or "Wait for immunity"
            extra=s.enemySpell and (s.enemySpell.warning:match("^(.-) · ") or s.enemySpell.warning)
        elseif s.targetControl then heading,caption=L.controlTitle,L.controlCaption
        else heading,caption=L.holdGouge,L.avoidDamage end
    elseif reason=="DEFEND" then
        heading=key=="sprint" and "Escape · Low health" or "Defend · Low health"
        if s.crowdCheck then heading=L.crowdHeader end
        if key=="gouge" then extra="Target must face you" end
    elseif reason=="PREPARE" then
        local remaining=s.kickRemaining or s.kickDelay
        if (cfg.timers or cfg.urgency) and s.kickWake and s.kickWake>0 then
            -- This clock only draws the estimate. The scheduled snapshot
            -- remains the sole way to promote an unchanged forecast.
            deadline,formatTime=s.kickWake-ns.energyGrace,L.kickEstimate
            extra=countdown(GetTime())
        else
            extra=L.kickEstimate:format(math.max(1,math.ceil(remaining*10-1e-5))/10)
        end
    elseif reason=="INTERRUPT" then
        if cfg.timers and not cfg.urgency and s.castEnd then
            deadline,formatTime=s.castEnd,L.castTime
            extra=countdown(GetTime())
        end
    elseif reason=="CLIENT" then
        if cfg.warning and s.cp==nil and not s.stealth then extra=L.checkPoints end
    else
        if cfg.warning and s.cp and ((key=="shank" and s.boot and s.cp>=4) or
           (s.cp==5 and (key=="strike" or key=="backstab" or key=="riposte"))) then
            extra=L.overflow
        elseif cfg.timers and s.sliceLeft and s.sliceLeft>0 then
            local now=GetTime()
            deadline,formatTime=now+s.sliceLeft,L.sliceTime
            extra=countdown(now)
        elseif cfg.warning and s.cp==5 and reason=="SPEND" then
            extra=L.capped
        end
    end
    if ns.HuntCue and (s.enemySpell or s.fleeRisk) then
        local alert=ns.HuntCue(s,reason)
        if alert then extra,deadline=alert,nil end
    end
    if s.autoScene then
        local cue=ns.ForesightCue(s,reason)
        if cue then extra,deadline=cue,nil end
    end
    if s.rearBlocked and not extra and (reason=="BUILD" or reason=="OPENER") then extra=L.flankHint end
    startClock(reason,s.healing,key=="kick" and s.castEnd,extra~=nil)
    showEffects(s,reason,book.icons[key])
    showKeyHint(key,reason)
    if cfg.marker and cfg.resources and priorEnergy then cost=ns.MarkerCost(s,key,reason) end
    showCost(cost,s.maximum,priorEnergy)
    local heal=key=="kick" and s.healing
    if key=="blade" and s.cleaveWindow and reason=="HASTE" then heading=L.cleavePair end
    if heal and reason~="SWITCH" then heading=L[reason].." · Heal" end
    if key=="kick" and s.dangerCast and reason~="SWITCH" then heading=L[reason].." · "..L.controlHeading end
    if ns.db.vTheme=="accessible" then
        local mark=reason=="INTERRUPT" and "[!] " or reason=="DEFEND" and "[+] " or reason=="SPEND" and "[F] "
            or reason=="BUILD" and "[B] " or reason=="SWITCH" and "[>] "
        if mark then heading=mark..(heading or "") end
    end
    paint(book.icons[key], reason, heading, caption, extra,heal and reason~="SWITCH",ns.ForesightTint(s,reason))
    showUtility(s.utility)
    if s.targetControl or s.damageImmune then ns.HideInstinct() else ns.ShowInstinct(frame,s) end
end

-- Two independent, out-of-combat item buttons. The rotation frame must stay
-- movable and hideable in combat, so neither button anchors to it or its children.
local _,ns=...
local L=ns.L
L.coatingChoiceInvalid="Right-click to choose a valid poison"
L.coatingRetry="No change verified. Check this weapon before retrying."
L.coatingWait="Waiting for a weapon update · up to %ds"
L.coatingSelect="Right-click to choose a poison"
L.coatingApply="Left-click once to apply to this hand"
L.coatingExpired="Timer expired. Check this weapon before applying."
L.coatingChanged="Weapon or vial changed. Check the new details and click again."
L.coatingBusy="Finish your current action and clear the cursor first."
L.coatingModifier="Release modifier keys before applying."
local ranks=ns.coatingRanks
local keys={[16]="coatingMain",[17]="coatingOff"}
local defaults={[16]="instant",[17]="crippling"}
local order={"instant","crippling","deadly","mind"}
local names={instant="Instant",crippling="Crippling",deadly="Deadly",mind="Mind-numbing",
    wound="Wound",unknown="Unknown coating",none="No poison"}
local icons={instant="Ability_Poisons",crippling="Ability_PoisonSting",deadly="Ability_Rogue_DualWeild",
    mind="Spell_Nature_NullifyDisease"}
local hot={1,.53,.25}
local green={.35,.94,.83}
local dim={.78,.76,.75}
local gold={1,.81,.31}
local buttons,menu
local function public(fn,...)
    if not (fn and issecretvalue and canaccessvalue) then return end
    local ok,value=pcall(fn,...)
    if ok and not issecretvalue(value) and canaccessvalue(value) then return value,true end
end

-- Some legacy cursor queries return nil for idle. Keep a successful nil
-- distinct from a failed call or an inaccessible return value.
local function occupied(fn,...)
    if not fn then return false end
    local value,ok=public(fn,...)
    return not ok or value
end
local function clickBlock()
    if occupied(IsModifierKeyDown) then return L.coatingModifier end
    if occupied(SpellIsTargeting) or occupied(SpellCanTargetItem) or occupied(SpellCanTargetItemID)
        or occupied(CursorHasItem) or occupied(GetCursorInfo)
        or occupied(UnitCastingInfo,"player") or occupied(UnitChannelInfo,"player") then
        return L.coatingBusy
    end
end

local function eligibility()
    local db=ns.db
    if not (db and db.enabled and db.poisonButtons and not db.unlocked and C_Item and C_Item.GetItemCount
        and C_Item.IsUsableItem and RegisterStateDriver and UnregisterStateDriver)
        or public(UnitAffectingCombat,"player")~=false or public(UnitIsDeadOrGhost,"player")~=false
        or public(ns.IsRogue)~=true or public(C_SpellBook and C_SpellBook.IsSpellKnown,2842)~=true then return end
    local level=public(UnitLevel,"player")
    if type(level)=="number" and level>=20 and level%1==0 then return level end
end

-- Pass explicit false flags. A banked vial or a charge on a weapon must
-- never count as a carried application. Only search the chosen family.
local function stock(kind,level)
    local list=ranks[kind]
    local unusable=false
    for i=#list,1,-1 do
        local row=list[i]
        if level>=row[2] then
            local id=row[1]
            local n=public(C_Item.GetItemCount,id,false,false,false,false)
            if type(n)~="number" or not (n>=0 and n%1==0) then return nil,nil,"Stock unavailable" end
            if n>0 then
                local ok=public(C_Item.IsUsableItem,id)
                if ok==true then return i,n end
                if ok~=false then return nil,nil,"Usability unavailable" end
                unusable=true
            end
        end
    end
    if level<list[1][2] then return nil,0,"Requires level "..list[1][2] end
    return nil,0,unusable and "No usable rank" or "Out of stock"
end

local function weapon(slot)
    local actual=ns.EquippedCoating(slot)
    -- Two identical weapons can trade places without changing their item
    -- IDs. When available, use the item instance only for this UI session.
    local instance,err
    if actual and ItemLocation and ItemLocation.CreateFromEquipmentSlot and C_Item.GetItemGUID then
        local location=public(ItemLocation.CreateFromEquipmentSlot,ItemLocation,slot)
        if type(location)=="table" and canaccesstable and canaccesstable(location) then
            instance=public(C_Item.GetItemGUID,location)
        end
        if type(instance)~="string" or instance=="" then err="Check weapon identity" instance=nil end
    end
    if not actual then err="Check weapon and coating"
    elseif actual.kind=="unknown" or actual.kind=="wound" then err="Existing coating protected" end
    return actual,instance,err
end

-- Read on demand for a hovered bottle or the enemy report. Neither this
-- result nor the advisory ranking below it can arm a secure button.
function ns.AvailableCoatings()
    if public(InCombatLockdown)~=false then return end
    local level=eligibility()
    if not level then return end
    local hands,bag={},{}
    for slot=16,17 do
        local actual,_,blocked=weapon(slot)
        if not blocked and not (buttons and buttons[slot].info and buttons[slot].info.expired) then
            hands[slot]=actual
        end
    end
    for _,kind in ipairs(order) do
        local rank,count=stock(kind,level)
        if rank then bag[kind]=count end
    end
    return hands,bag
end

local function snapshot(slot,level)
    local choice=ns.db[keys[slot]]
    local kind=ranks[choice] and choice or defaults[slot]
    local rank,count,err=stock(kind,level)
    local actual,instance,blocked=weapon(slot)
    if choice~=nil and choice~=kind then err=L.coatingChoiceInvalid end
    err=blocked or err
    return {actual=actual,instance=instance,kind=kind,rank=rank,count=count,blocked=err,
        item=rank and ranks[kind][rank][1],expires=actual and actual.ms and GetTime()+actual.ms/1000}
end

local function hand(slot)
    return slot==16 and L.poisonMain or L.poisonOff
end
local function remaining(info)
    if info.expires then return math.max(0,math.ceil(info.expires-GetTime())) end
end
local function leave(b)
    if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
end
local function tooltip(b)
    local info=b.info
    if not info or InCombatLockdown() then return end
    local t=GameTooltip
    local actual=info.actual
    t:SetOwner(b,"ANCHOR_RIGHT")
    t:AddLine(hand(b.slot).."  ·  "..names[info.kind].." Poison",unpack(gold))
    if info.rank then
        t:AddLine(("Rank %d  ·  %d in bags"):format(info.rank,info.count),unpack(info.count<=2 and hot or dim))
        if info.count<=2 then t:AddLine("Low stock",unpack(hot)) end
    end
    if actual then
        local line="On weapon  ·  "..names[actual.kind]
        if actual.rank then line=line.." "..actual.rank end
        t:AddLine(line,1,1,1)
        local seconds=remaining(info)
        if seconds and seconds>0 then
            t:AddLine(("%d min %02d sec left"):format(math.floor(seconds/60),seconds%60),unpack(seconds<=300 and hot or dim))
            if actual.charges then
                t:AddLine(actual.charges.." charges",unpack(actual.charges<=10 and hot or dim))
            end
        end
    end
    if b.confirmed then t:AddLine("Verified on "..hand(b.slot):lower(),unpack(green))
    elseif b.awaiting then
        t:AddLine(L.coatingWait:format(math.max(0,math.ceil(b.awaiting.untilTime-GetTime()))),unpack(gold))
    elseif b.unverified then t:AddLine(L.coatingRetry,unpack(hot)) end
    local block=info.blocked or not b.awaiting and clickBlock()
    if block then t:AddLine(block,unpack(hot))
    elseif not b.awaiting then
        if b.changed and b.changed>GetTime() then t:AddLine(L.coatingChanged,unpack(gold)) end
        t:AddLine(L.coatingApply,unpack(green))
    end
    if actual and actual.kind~="none" and not info.blocked then t:AddLine("Confirm any replacement in game",unpack(gold)) end
    t:AddLine(L.coatingSelect,unpack(dim))
    local tip=public(ns.PoisonSuggestion,b.slot)
    if type(tip)=="string" and tip~="" then t:AddLine(tip,.8,.72,1,true) end
    t:Show()
end

local function label(parent,point,relative,x,y)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    t:SetFont(STANDARD_TEXT_FONT,11,"OUTLINE")
    t:SetPoint(point,parent,relative,x,y)
    t:SetTextColor(1,.94,.82)
    return t
end
local function solid(parent,layer,r,g,b)
    local t=parent:CreateTexture(nil,layer)
    t:SetAllPoints(parent)
    t:SetColorTexture(r,g,b,.96)
    return t
end
local function close()
    if menu then menu:Hide() menu.slot=nil end
end
local function choose(row)
    if public(InCombatLockdown)~=false or not eligibility() or not menu.slot then return end
    ns.db[keys[menu.slot]]=row.kindKey
    close()
    ns.RefreshCoatings()
end
local effects={
    instant="Adds immediate damage on a successful proc.",
    crippling="Can slow movement. Useful against enemies that flee.",
    deadly="Deals damage over time. Check nearby crowd control.",
    mind="Can slow casting. Useful against susceptible casters.",
}
local function rowEnter(row)
    row.fill:SetColorTexture(.24,.19,.36,1)
    if InCombatLockdown() or not menu.slot then return end
    local tip=GameTooltip
    tip:SetOwner(row,"ANCHOR_RIGHT")
    tip:AddLine(names[row.kindKey].." Poison",unpack(gold))
    tip:AddLine(effects[row.kindKey],.95,.92,.83,true)
    tip:AddLine("Select for "..hand(menu.slot):lower()..". Click the bottle to apply.",.65,.9,.85,true)
    tip:Show()
end
local function rowLeave(row)
    row.fill:SetColorTexture(.09,.09,.13,1)
    leave(row)
end
local function createMenu()
    local m=CreateFrame("Frame",nil,UIParent)
    m:SetFrameStrata("DIALOG")
    m:SetSize(194,128)
    m:SetClampedToScreen(true)
    solid(m,"BACKGROUND",.04,.04,.07)
    m.heading=label(m,"TOPLEFT","TOPLEFT",9,-7)
    m.heading:SetTextColor(unpack(gold))
    local dismiss=CreateFrame("Button",nil,m)
    dismiss:SetPoint("TOPRIGHT",m,"TOPRIGHT",0,0)
    dismiss:SetSize(23,23)
    label(dismiss,"CENTER","CENTER",0,0):SetText("×")
    dismiss:SetScript("OnClick",close)
    m:RegisterEvent("PLAYER_REGEN_DISABLED")
    m:SetScript("OnEvent",close)
    for i,kind in ipairs(order) do
        local row=CreateFrame("Button",nil,m)
        row:SetSize(184,23)
        row:SetPoint("TOPLEFT",m,"TOPLEFT",5,-24-(i-1)*25)
        row.kindKey=kind
        row.fill=solid(row,"BACKGROUND",.09,.09,.13)
        row.text=label(row,"LEFT","LEFT",5,0)
        row.stock=label(row,"RIGHT","RIGHT",-5,0)
        row:SetScript("OnClick",choose)
        row:SetScript("OnEnter",rowEnter)
        row:SetScript("OnLeave",rowLeave)
        row:SetScript("OnHide",rowLeave)
        m[i]=row
    end
    ns.coatingMenu=m
    return m
end
local function drawMenu(b,level)
    menu.slot=b.slot
    menu.heading:SetText(hand(b.slot).."  ·  Choose poison")
    for i,kind in ipairs(order) do
        local row=menu[i]
        local rank,n,err=stock(kind,level)
        row.text:SetText(names[kind]..(rank and " "..rank or ""))
        row.text:SetTextColor(unpack(kind==b.info.kind and green or dim))
        row.stock:SetText(rank and n.." in bags" or (level<ranks[kind][1][2] and "Lv "..ranks[kind][1][2])
            or (err=="Out of stock" and "Empty") or "Unavailable")
        row.stock:SetTextColor(unpack(n and n>2 and dim or hot))
    end
    menu:ClearAllPoints()
    local top=b.y+b.side+21*b.factor
    if top+menu:GetHeight()>UIParent:GetHeight()/2 then
        local dir=b.x>0 and -1 or 1
        menu:SetPoint("CENTER",UIParent,"CENTER",b.x+dir*(menu:GetWidth()/2+b.side*2+36),b.y)
    else
        menu:SetPoint("BOTTOM",UIParent,"CENTER",b.x,top)
    end
    menu:Show()
    leave(b)
end
local function showMenu(b)
    if menu and menu.slot==b.slot then return close() end
    local level=eligibility()
    if not level then return end
    menu=menu or createMenu()
    drawMenu(b,level)
end

-- This observation can only affect feedback. It never queues an item use.
-- A matching enchant already present before a click is not proof of refresh.
-- Ignore small fluctuations in the millisecond timer for the same rank.
local function renewed(actual,before)
    return actual.ms and before.ms and actual.ms>before.ms+1000
        or actual.charges and before.charges and actual.charges>before.charges
end
local function sameWeapon(i,j)
    return i and j and i.actual and j.actual and i.instance==j.instance
        and i.actual.weaponID==j.actual.weaponID and i.actual.enchantID==j.actual.enchantID
end
local function verify(b,actual)
    local a=b.awaiting
    if not a then return end
    if not actual or actual.weaponID~=a.weaponID or b.info.instance~=a.instance
        or b.info.kind~=a.kind or actual.kind=="unknown"
        or actual.enchantID and actual.enchantID~=a.expected and actual.enchantID~=a.before then
        b.awaiting=nil
        return
    end
    if GetTime()>=a.untilTime then
        b.awaiting,b.unverified=nil,true
    elseif actual.enchantID==a.expected and (actual.enchantID~=a.before or renewed(actual,a)) then
        b.awaiting,b.confirmed=nil,GetTime()+3
    end
end
local function redraw(b)
    local i=b.info
    local now=GetTime()
    if b.confirmed and now>=b.confirmed then b.confirmed=nil end
    local seconds=remaining(i)
    local a=i.actual
    local warn=seconds and seconds<=300 or a and a.charges and a.charges<=10
    local color=i.blocked and dim or warn and hot or (a.kind~=i.kind or i.count<=2) and gold or green
    local text
    if b.confirmed then text="OK"
    elseif b.awaiting then text="..."
    elseif not a or a.kind=="unknown" or i.expired then text="?"
    elseif seconds then text=seconds>=60 and math.ceil(seconds/60).."m" or seconds.."s"
    else text="!" end
    b.timer:SetText(text)
    b.timer:SetTextColor(unpack(color))
    b.edge:SetVertexColor(unpack(color))
    b.rim:SetVertexColor(unpack(color))
    if GameTooltip:IsOwned(b) and GameTooltip:IsShown() then tooltip(b) end
end

local function tick(b,elapsed)
    b.elapsed=b.elapsed+elapsed
    if b.elapsed<1 or public(InCombatLockdown)~=false then return end
    b.elapsed=0
    -- An enchant or bag event may arrive before the server's weapon update,
    -- or never arrive. Poll only during the bounded observation or on expiry.
    local info=b.info
    local seconds=remaining(info)
    local check=seconds and (seconds<=300 and not info.warned or seconds==0 and not info.expired)
    if check then info.warned=true end
    if b.awaiting or seconds==0 and not info.expired then
        ns.RefreshCoatings()
    else
        redraw(b)
    end
    if check and ns.db.poisonReminder then ns.CheckPoisons() end
end

local function disarm(b)
    if not b.armed then return end
    b:SetAttribute("type1",nil)
    b:SetAttribute("target-slot1",nil)
    b:SetAttribute("item1",nil)
    b.armed=nil
end

-- The template retains Blizzard's own OnClick. PreClick only arms the exact
-- left-button attributes for this release. Never pass a bare numeric item
-- string (the secure item parser would interpret it as an equipment slot).
local function before(b,key,down)
    if public(InCombatLockdown)~=false then return end
    disarm(b)
    if key~="LeftButton" or down then return end
    close()
    local level=eligibility()
    if not level or clickBlock() then return end
    local prev=b.info
    local nextInfo=snapshot(b.slot,level)
    if not sameWeapon(prev,nextInfo) or prev.blocked or nextInfo.blocked or prev.item~=nextInfo.item
        or renewed(nextInfo.actual,prev.actual) or remaining(prev)==0 then
        b.changed=GetTime()+4
        ns.RefreshCoatings()
        return
    end
    -- A repeated click while the same vial is being verified must not
    -- start a second use. An explicit change of hand or item is independent.
    if b.awaiting and b.awaiting.expected==ranks[nextInfo.kind][nextInfo.rank][3] then
        ns.RefreshCoatings()
        return
    end
    b.armed=nextInfo
    b:SetAttribute("item1","item:"..nextInfo.item)
    b:SetAttribute("target-slot1",b.slot)
    b:SetAttribute("type1","item")
end
local function after(b,key,down)
    if public(InCombatLockdown)~=false then return end
    local i=b.armed
    disarm(b)
    if down then return end
    if key=="RightButton" then return showMenu(b) end
    if key~="LeftButton" or not i then return end
    local a=i.actual
    b.confirmed,b.unverified,b.changed=nil,nil,nil
    b.awaiting={weaponID=a.weaponID,instance=i.instance,kind=i.kind,before=a.enchantID,ms=a.ms,charges=a.charges,
        expected=ranks[i.kind][i.rank][3],untilTime=GetTime()+15}
    ns.RefreshCoatings()
end

local function createButton(slot)
    local b=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
    b:Hide()
    b.slot,b.elapsed=slot,0
    b:SetFrameStrata("MEDIUM")
    b:EnableMouse(true)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetAttribute("useOnKeyDown",false)
    b:SetScript("PreClick",before)
    b:SetScript("PostClick",after)
    b:SetScript("OnEnter",tooltip)
    b:SetScript("OnLeave",leave)
    b:SetScript("OnHide",function(self)
        self.awaiting,self.confirmed,self.unverified,self.changed=nil,nil,nil,nil
        leave(self)
    end)
    b:SetScript("OnUpdate",tick)
    b.edge=solid(b,"BACKGROUND",1,1,1)
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2)
    b.icon:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-2,2)
    b.icon:SetTexCoord(.06,.94,.06,.94)
    b.metal=b:CreateTexture(nil,"OVERLAY",nil,1)
    b.metal:SetAllPoints(b)
    b.metal:SetTexture("Interface\\AddOns\\SinisterTempo\\Media\\Frame.tga")
    b.rim=b:CreateTexture(nil,"OVERLAY",nil,2)
    b.rim:SetAllPoints(b)
    b.rim:SetTexture("Interface\\AddOns\\SinisterTempo\\Media\\Edge.tga")
    b.tag=label(b,"BOTTOM","TOP",0,2)
    b.tag:SetText(slot==16 and "MH" or "OH")
    b.shade=b:CreateTexture(nil,"ARTWORK",nil,1)
    b.shade:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",2,2)
    b.shade:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-2,2)
    b.shade:SetColorTexture(.04,.03,.08,.77)
    b.timer=label(b,"BOTTOM","BOTTOM",0,2)
    b.count=label(b,slot==16 and "RIGHT" or "LEFT",slot==16 and "LEFT" or "RIGHT",slot==16 and -4 or 4,0)
    return b
end

local function paint(b,level,x,y)
    local info=snapshot(b.slot,level)
    local old=b.info
    local same=sameWeapon(old,info) and not renewed(info.actual,old.actual)
    if not same or old.kind~=info.kind then
        b.confirmed,b.unverified=nil,nil
    end
    if same and info.expires then
        -- A bag event can return the same stale timer. Do not restart a
        -- countdown on that evidence, or poll forever after it hits zero.
        if old.actual.ms==info.actual.ms then info.expires=old.expires end
        if remaining(info)==0 then info.expired,info.blocked=true,L.coatingExpired end
        info.warned=old.warned
    end
    b.info,b.elapsed=info,0
    verify(b,info.actual)
    local factor=ns.db.scale/100
    local side=math.max(24,math.floor(math.min(35,math.max(28,ns.db.size*.47))*factor+.5))
    x=x+(b.slot==16 and -1 or 1)*(side/2+4*factor)
    if b.x~=x or b.y~=y or b.side~=side or b.factor~=factor then
        b.x,b.y,b.side,b.factor=x,y,side,factor
        b:ClearAllPoints()
        b:SetPoint("BOTTOM",UIParent,"CENTER",x,y)
        b:SetSize(side,side)
        local font=math.max(10,math.floor(11*factor+.5))
        b.shade:SetHeight(font+1)
        for _,t in ipairs({b.timer,b.tag,b.count}) do t:SetFont(STANDARD_TEXT_FONT,font,"OUTLINE") end
    end
    local icon=public(C_Item.GetItemIconByID,info.item or ranks[info.kind][1][1])
    b.icon:SetTexture(type(icon)=="number" and icon>0 and icon or "Interface\\Icons\\"..icons[info.kind])
    b.icon:SetDesaturated(info.blocked~=nil)
    b.metal:SetShown(ns.db.style=="ornate")
    b.rim:SetShown(ns.db.style=="ornate")
    b.count:SetText(info.count and tostring(info.count) or "?")
    b.count:SetTextColor(unpack((not info.count or info.count<=2) and hot or dim))
    b:SetAlpha(ns.db.idleopacity/100)
    redraw(b)
    if not b.driver then
        RegisterStateDriver(b,"visibility","[combat] hide; show")
        b.driver=true
    end
    b:Show()
end

function ns.RefreshCoatings()
    if public(InCombatLockdown)~=false then return end
    local level=eligibility()
    if not level then
        close()
        if buttons then
            for slot=16,17 do
                local b=buttons[slot]
                disarm(b)
                if b.driver then UnregisterStateDriver(b,"visibility") b.driver=nil end
                b.awaiting,b.confirmed,b.unverified=nil,nil,nil
                b:Hide()
            end
        end
        return
    end
    if not buttons then
        buttons={[16]=createButton(16),[17]=createButton(17)}
        ns.coatingButtons=buttons
    end
    local x,y,offset=ns.CoatingAnchor()
    for slot=16,17 do
        local b=buttons[slot]
        disarm(b)
        paint(b,level,x,y+offset)
    end
    if menu and menu.slot then drawMenu(buttons[menu.slot],level) end
end

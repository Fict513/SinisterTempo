-- The mock observes what Blizzard's template would see between PreClick and
-- PostClick. It never simulates a cast, a prompt, or a successful application.
local function configure(w,e)
    w.engaged,w.target,w.level=false,false,60
    w.learned[2842]=true
    w.gear={[16]=101,[17]=102}
    w.loc={[101]="INVTYPE_WEAPONMAINHAND",[102]="INVTYPE_WEAPON"}
    w.stock={[8928]=8,[3776]=2,[2892]=5,[5237]=1}
    w.unusable={}
    w.coatRows={
        [0]={{hasEnchant=true,enchantType=2,enchantID=625,timeLeft=1440000,charges=90}},
        [1]={{hasEnchant=true,enchantType=3,enchantID=603,timeLeft=180000,charges=8}},
    }
    w.actions={}
    e.Enum.WeaponSlot={MainHand=0,OffHand=1}
    e.Enum.ItemEnchantType={Permanent=1,Temporary=2,Imbue=3}
    e.UnitLevel=function() return w.level end
    e.SpellIsTargeting=function() return w.targeting or false end
    e.CursorHasItem=function() return w.dragging or false end
    e.GetInventoryItemID=function(unit,slot)
        assert(unit=="player")
        return w.gear[slot]
    end
    local function forbidden() w.forbiddenCalls=w.forbiddenCalls+1 error("direct item use") end
    e.UseInventoryItem,e.ReplaceEnchant,e.SpellTargetItem=forbidden,forbidden,forbidden
    e.C_Item={
        GetItemInfoInstant=function(id) return id,nil,nil,w.loc[id] end,
        GetWeaponEnchantInfo=function(slot) return w.coatRows[slot] end,
        GetItemCount=function(id,bank,uses,reagent,account)
            if bank or uses or reagent or account then error("unexpected bank lookup") end
            return w.stock[id] or 0
        end,
        GetItemIconByID=function(id) return 7000000+id end,
        IsUsableItem=function(id)
            if w.unusable[id]==w.secret then return w.secret end
            return not w.unusable[id]
        end,
        UseItemByName=forbidden,
    }
    local frame=e.CreateFrame
    e.CreateFrame=function(kind,name,parent,template)
        local b=frame(kind,name,parent,template)
        if template~="SecureActionButtonTemplate" then return b end
        assert(not w.combat and kind=="Button" and parent==e.UIParent)
        b.attrs={}
        function b:SetAttribute(key,val)
            assert(not w.combat)
            self.attrs[key]=val
        end
        -- Catch accidental protected writes even if the state driver has
        -- already hidden the button.
        for _,key in ipairs({"SetPoint","ClearAllPoints","SetSize","Show","Hide","SetAlpha","SetScript"}) do
            local method=b[key]
            b[key]=function(self,...)
                assert(not w.combat and not (key=="SetScript" and (...)=="OnClick"))
                return method(self,...)
            end
        end
        b.scripts.OnClick=function(self,key)
            self.scripts.PreClick(self,key,false)
            local a=self.attrs
            if a.type1 then
                assert(key=="LeftButton" and a.type1=="item" and a.useOnKeyDown==false)
                assert(a.item1:match("^item:%d+$") and a["target-slot1"]==self.slot)
                w.actions[#w.actions+1]={item=a.item1,slot=a["target-slot1"]}
            end
            self.scripts.PostClick(self,key,false)
            assert(not a.type1 and not a.item1 and not a["target-slot1"] and not a.type2 and not a["target-slot"])
        end
        return b
    end
    e.RegisterStateDriver=function(b,state,condition)
        assert(not w.combat and state=="visibility" and condition=="[combat] hide; show")
        b.secureVisibility=true
    end
    e.UnregisterStateDriver=function(b,state)
        assert(not w.combat and state=="visibility")
        b.secureVisibility=nil
    end
end
if ...=="preview" then return configure end

local create=dofile("tests/client.lua")
local w=create("ROGUE",{poisonReminder=false},nil,configure)
local e,ns=w.env,w.ns
w.login()
local mh,oh=ns.coatingButtons[16],ns.coatingButtons[17]
assert(mh:IsVisible() and oh:IsVisible() and not w.hud:IsVisible())
assert(mh.mouse and oh.mouse and mh.secureVisibility and oh.secureVisibility)
assert(mh.point[2]==e.UIParent and oh.point[2]==e.UIParent and mh.side>0 and oh.x-mh.x>mh.side)
assert(mh.y==oh.y and mh.y>w.hud.point[5]+w.hud.height/2)
assert(mh.timer.text=="24m" and mh.count.text=="8" and oh.timer.text=="3m" and oh.count.text=="2")
assert(ns.EquippedCoating(16).kind=="instant" and ns.EquippedCoating(17).kind=="crippling")
assert(ns.EquippedCoating(17).charges==8 and not ns.EquippedCoating(18))
local function tip(b,part)
    b.scripts.OnEnter(b)
    assert(table.concat(e.GameTooltip.lines,"\n"):find(part,1,true),part)
    b.scripts.OnLeave(b)
end
tip(oh,"Low stock")
tip(oh,"8 charges")
tip(mh,"24 min")
w.click(oh,"RightButton")
for _,row in ipairs(ns.coatingMenu) do
    tip(row,"Select for off hand")
end
w.click(oh,"RightButton")
local suggest=ns.PoisonSuggestion
ns.PoisonSuggestion=function(slot) assert(slot==16) return "Use a slowing poison" end
tip(mh,"Use a slowing poison")
ns.PoisonSuggestion=suggest
local function click(b,expected)
    local n=#w.actions
    w.click(b)
    if expected then
        assert(#w.actions==n+1)
        local action=w.actions[n+1]
        assert(action.slot==b.slot and action.item=="item:"..expected)
    else assert(#w.actions==n) end
end
local function selectKind(b,index)
    local n=#w.actions
    w.click(b,"RightButton")
    assert(ns.coatingMenu:IsVisible())
    w.click(ns.coatingMenu[index])
    assert(not ns.coatingMenu:IsVisible() and #w.actions==n)
end
click(mh,8928)
assert(mh.awaiting and not mh.confirmed)
w.coatRows[1][1].timeLeft=1800000
w.event("WEAPON_ENCHANT_CHANGED")
assert(mh.awaiting and not mh.confirmed)
w.coatRows[0][1].timeLeft=1800000
w.event("WEAPON_ENCHANT_CHANGED")
assert(mh.confirmed and not mh.awaiting and not oh.confirmed)
click(oh,3776)
w.step(16)
w.update(16)
assert(not oh.awaiting and not oh.confirmed)
selectKind(oh,3)
assert(ns.db.coatingOff=="deadly" and oh.info.actual.kind=="crippling" and mh.info.kind=="instant")
click(oh,2892)
w.coatRows[1][1].enchantID=7
w.event("WEAPON_ENCHANT_CHANGED")
assert(oh.confirmed and not mh.confirmed)
local saved=create("ROGUE",e.SinisterTempoDB,nil,configure)
saved.login()
assert(saved.ns.coatingButtons[17].info.kind=="deadly")
selectKind(oh,4)
assert(not oh.confirmed)
click(oh,5237)
selectKind(oh,1)
click(oh,8928)
selectKind(oh,2)

-- Each family, level threshold, highest carried rank and usability fallback.
local cases={
    {{6947,20},{6949,28},{6950,36},{8926,44},{8927,52},{8928,60}},
    {{3775,20},{3776,50}},{{2892,30},{2893,38},{8984,46},{8985,54},{20844,60}},
    {{5237,24},{6951,38},{9186,52}},
}
for _,family in ipairs(cases) do for _,r in ipairs(family) do w.stock[r[1]]=3 end end
for index,family in ipairs(cases) do
    selectKind(mh,index)
    for rank,r in ipairs(family) do
        w.level=r[2]
        w.event("BAG_UPDATE_DELAYED")
        click(mh,r[1])
        w.unusable[r[1]]=true
        w.event("BAG_UPDATE_DELAYED")
        click(mh,rank>1 and family[rank-1][1])
        w.unusable[r[1]]=nil
    end
end
w.level=60
selectKind(mh,1)
w.stock[8928]=0
click(mh) -- stale display, no silent downgrade on this click
click(mh,8927)
w.stock={}
w.event("BAG_UPDATE_DELAYED")
click(mh)
tip(mh,"Out of stock")
w.stock={[8928]=1}
w.event("BAG_UPDATE_DELAYED")
w.unusable[8928]=w.secret
w.event("BAG_UPDATE_DELAYED")
click(mh)
w.unusable[8928]=nil
for _,v in ipairs({w.secret,w.denied}) do
    w.stock[8928]=v
    w.event("BAG_UPDATE_DELAYED")
    click(mh)
    w.stock[8928]=1
    w.coatRows[0][1].enchantID=v
    w.event("WEAPON_ENCHANT_CHANGED")
    click(mh)
    w.coatRows[0][1].enchantID=625
    w.coatRows[0][1].charges=v
    assert(ns.EquippedCoating(16).charges==nil)
end
w.coatRows[0]={{hasEnchant=true,enchantType=2,enchantID=25}}
w.event("WEAPON_ENCHANT_CHANGED")
assert(mh.info.actual.kind=="unknown")
click(mh)
w.coatRows[0][2]={hasEnchant=true,enchantType=2,enchantID=625,timeLeft=5000}
w.event("WEAPON_ENCHANT_CHANGED")
click(mh)
w.coatRows[0][1].enchantType=1
w.event("WEAPON_ENCHANT_CHANGED")
assert(mh.info.actual.kind=="instant")
w.coatRows[0][2].enchantID=703
w.event("WEAPON_ENCHANT_CHANGED")
assert(mh.info.actual.kind=="wound")
click(mh)
w.coatRows[0][2].enchantID=625
w.event("WEAPON_ENCHANT_CHANGED")
w.gear[16]=102
click(mh)
w.loc[102]="INVTYPE_HOLDABLE"
w.event("WEAPON_SLOT_CHANGED")
click(mh)
click(oh)
w.gear[16]=101
w.coatRows[0]={}
w.event("WEAPON_SLOT_CHANGED")
w.targeting=true
click(mh)
w.targeting,w.dragging=false,true
click(mh)
w.dragging=false
e.SpellIsTargeting=function() return w.secret end
click(mh)
e.SpellIsTargeting=function() return nil end
click(mh,8928)
-- Same item ID, different item instance. No stale approval or false success.
local guid="A"
e.ItemLocation={CreateFromEquipmentSlot=function(_,slot) return {slot=slot} end}
e.C_Item.GetItemGUID=function(loc) return loc.slot==16 and guid or "B" end
w.event("WEAPON_SLOT_CHANGED")
guid="C"
click(mh)
click(mh,8928)
guid="D"
w.coatRows[0]={{hasEnchant=true,enchantType=2,enchantID=625,timeLeft=1800000,charges=20}}
w.event("WEAPON_ENCHANT_CHANGED")
assert(not mh.confirmed and not mh.awaiting)
guid=w.secret
w.event("WEAPON_SLOT_CHANGED")
click(mh)
guid="D"
w.event("WEAPON_SLOT_CHANGED")
click(mh,8928)
local n=#w.actions
w.click(mh,"RightButton")
assert(ns.coatingMenu:IsVisible())
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
ns.coatingMenu.scripts.OnEvent(ns.coatingMenu,"PLAYER_REGEN_DISABLED")
assert(not ns.coatingMenu:IsVisible())
ns.RefreshCoatings()
w.event("BAG_UPDATE_DELAYED")
mh.scripts.PreClick(mh,"LeftButton")
mh.scripts.PostClick(mh,"RightButton")
assert(not ns.coatingMenu:IsVisible())
assert(not mh.attrs.type1)
w.combat=false
w.event("PLAYER_REGEN_ENABLED")
assert(#w.actions==n and mh:IsVisible())
for _,factor in ipairs({75,100,150}) do
    ns.db.scale,ns.db.size,ns.db.x,ns.db.y=factor,100,7000,7000
    ns.Layout()
    assert(mh.x<oh.x and mh.y+mh.side+18*factor/100<e.UIParent.height/2)
    assert((mh.x+oh.x)/2==w.hud.point[4])
    w.click(mh,"RightButton")
    assert(ns.coatingMenu.point[1]=="CENTER")
    w.click(mh,"RightButton")
end
for _,flag in ipairs({"dead","engaged"}) do
    w[flag]=true
    ns.RefreshCoatings()
    assert(not mh:IsVisible())
    w[flag]=false
end
for _,key in ipairs({"poisonButtons","enabled","unlocked"}) do
    ns.db[key]=key=="unlocked"
    ns.RefreshCoatings()
    assert(not mh:IsVisible() and not mh.secureVisibility and not oh.secureVisibility)
    ns.db[key]=not ns.db[key]
    ns.RefreshCoatings()
    assert(mh:IsVisible() and oh:IsVisible())
end
w.learned[2842]=nil
ns.RefreshCoatings()
assert(not mh:IsVisible() and not oh:IsVisible())
assert(w.protectedOps+w.forbiddenCalls==0 and #w.actions==n)
print("Smart Poisons OK   16 ranks, hands, picker, stock, warnings, stale clicks, verified updates and combat locks")

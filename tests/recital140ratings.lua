local w,ns,m=dofile("tests/maestro130client.lua")()
local e=w.env
w.gear()
e.GetInventoryItemLink=function(_,slot) return "old"..slot end
e.UnitLevel=function() return 60 end
e.C_Item.GetItemStats=function(link)
    if link:match("^old") then return {ITEM_MOD_AGILITY_SHORT=6} end
    return {ITEM_MOD_AGILITY_SHORT=35,ITEM_MOD_STRENGTH_SHORT=2,ITEM_MOD_ATTACK_POWER_SHORT=25,ITEM_MOD_HIT_RATING_SHORT=4,ITEM_MOD_CRIT_RATING_SHORT=7}
end
for _,bad in ipairs({w.secret,w.denied}) do
    e.C_Item.GetItemStats=function() return {ITEM_MOD_AGILITY_SHORT=bad} end
    assert(not ns.OutfitDelta("item",16))
    e.C_Item.GetItemStats=function() return bad end
    assert(not ns.OutfitDelta("item",16))
    e.GetInventoryItemLink=function() return bad end
    assert(not ns.OutfitDelta("item",16))
end
assert(not m.itemError)
w.clean() print("Recital ratings passed.")

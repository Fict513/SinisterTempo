local w,ns,m=dofile("tests/maestro130client.lua")()
local e=w.env
w.gear()
e.GetInventoryItemLink=function(_,slot) return "old"..slot end
e.UnitLevel=function() return 60 end
e.C_Item.GetItemStats=function(link)
    if link:match("^old") then return {ITEM_MOD_AGILITY_SHORT=6} end
    return {ITEM_MOD_AGILITY_SHORT=35,ITEM_MOD_STRENGTH_SHORT=2,ITEM_MOD_ATTACK_POWER_SHORT=25,ITEM_MOD_HIT_RATING_SHORT=4,ITEM_MOD_CRIT_RATING_SHORT=7}
end
e.C_Item.GetItemInfoInstant=function() return 555,nil,nil,"INVTYPE_FINGER",nil,4,0 end
assert(w.hover()==4 and w.lines[4]:match("Partial stats") and m.candidates[11] and m.candidates[12])
w.command("loadout add 12")
assert(ns.OutfitResult().slots[1].slot==12)
e.C_Item.GetItemInfoInstant=function() return 556,nil,nil,"INVTYPE_CHEST",nil,4,4 end
assert(w.hover()==0 and not m.candidates[5])
w.clean() print("Recital armor passed.")

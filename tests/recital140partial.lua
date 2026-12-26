local w,ns,m=dofile("tests/maestro130client.lua")()
local e=w.env
w.gear()
e.GetInventoryItemLink=function(_,slot) return "old"..slot end
e.UnitLevel=function() return 60 end
e.C_Item.GetItemStats=function(link)
    if link:match("^old") then return {ITEM_MOD_AGILITY_SHORT=6} end
    return {ITEM_MOD_AGILITY_SHORT=35,ITEM_MOD_STRENGTH_SHORT=2,ITEM_MOD_ATTACK_POWER_SHORT=25,ITEM_MOD_HIT_RATING_SHORT=4,ITEM_MOD_CRIT_RATING_SHORT=7}
end
assert(w.hover()==5 and m.armory.stats.partial and not m.armory.significant)
assert(ns.OutfitEdit("add 16"))
local r=ns.OutfitResult()
assert(r.stats.partial and r.stats.agi==29 and r.stats.critPct==0)
e.UnitLevel=function() return 24 end
w.link="400" w.hover()
assert(m.armory.stats.agiCrit==0 and m.armory.stats.partial)
w.clean() print("Recital partial passed.")

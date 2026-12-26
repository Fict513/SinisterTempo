local w,ns,m=dofile("tests/maestro130client.lua")()
local e=w.env
w.gear()
e.GetInventoryItemLink=function(_,slot) return "old"..slot end
e.UnitLevel=function() return 60 end
e.C_Item.GetItemStats=function(link)
    if link:match("^old") then return {ITEM_MOD_AGILITY_SHORT=6} end
    return {ITEM_MOD_AGILITY_SHORT=35,ITEM_MOD_STRENGTH_SHORT=2,ITEM_MOD_ATTACK_POWER_SHORT=25,ITEM_MOD_HIT_RATING_SHORT=4,ITEM_MOD_CRIT_RATING_SHORT=7}
end
e.CR_HIT_MELEE=1 e.CR_CRIT_MELEE=2
e.GetCombatRatingBonusForCombatRatingValue=function(_,n) return n*.5 end
assert(w.hover()==5 and w.lines[4]:match("Agi"))
local d=m.armory.stats
assert(d.agi==29 and d.agiCrit==1 and d.ap==25 and d.str==2 and d.hitPct==2 and d.critPct==3.5 and not d.partial)
assert(ns.OutfitEdit("add 16"))
local u=ns.OutfitResult()
assert(math.abs(u.b.crit-.145)<.001 and math.abs(u.b.avoid-.06)<.001 and u.b.main>u.a.main)
w.clean() print("Recital gear passed.")

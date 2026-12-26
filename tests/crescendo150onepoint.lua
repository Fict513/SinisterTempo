local make=dofile("tests/crescendo150client.lua")
-- Synthetic close-priced ranks exercise the bottom of the auto search,
-- not the actual damage or relative power of any in-game rank.
local w=make(7,nil,function(_,e)
    local old=e.C_Spell.GetSpellDescription
    e.C_Spell.GetSpellDescription=function(id)
        if id~=2098 then return old(id) end
        return "1 point: 159 damage 2 points: 160 damage 3 points: 200 damage 4 points: 230 damage 5 points: 345 damage"
    end
end)
w.command("crescendo shadow")
for i=1,4 do
    local s=w.mid(1)
    assert(w.key=="strike" and s.dynamicFinish==5)
    w.complete(i%2==1 and 2098 or 1752,i%2==1 and 10 or 14)
end
w.replay(24)
w.command("crescendo on")
for i=1,4 do
    local s=w.mid(1)
    if i<4 then assert(w.key=="strike" and not s.crescendoKey)
    else
        assert(w.key=="evis" and w.reason=="SPEND" and s.crescendoKey=="evis",w.status().why)
        assert(s.dynamicFinish==1 and w.ns.db.threshold==3 and s.planSuperseded)
    end
    w.complete(2098,10)
end
print("The auto search can choose a one-point spend with close projections and enough independent evidence.")

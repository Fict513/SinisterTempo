local w=dofile("tests/client.lua")("ROGUE",{})
w.login()
local ns=w.ns
w.command("lab demo")
local input=ns.apex.options
local baseline=ns.LabRun(input)
local result=assert(ns.Arsenal("weapon 92 2.6 38 1.6 dagger"))
assert(result.rows[1].data.dps==baseline.dps and result.rows[2].data.dps~=baseline.dps)
assert(#ns.Arsenal("poisons").rows==5 and #ns.Arsenal("talents").rows==4)
assert(#ns.Arsenal("enchant").rows==4 and #ns.Arsenal("enchant 4 2 .03").rows==2)
assert(#ns.Arsenal("talents 2 5 3").rows==2 and #ns.Arsenal("gear").rows==3)
for _,bad in ipairs({"weapon 5 .1 1 0 dagger","weapon 0 1 0 1 dagger","enchant 0 2 -9","enchant red 1 .2",
    "talents 5 5 1","talents 1 2 .1","enchants","talents 2","weapon 60 2 40 1.5 x"}) do
    assert(not ns.Arsenal(bad),bad)
end
for i=1,5 do
    local plans=assert(ns.ChainLab(tostring(i)))
    assert(plans.pulls==i and #plans.rows==(i==1 and 5 or 6))
    for _,r in ipairs(plans.rows) do
        local t=r.data
        assert(t.kills<=i+1e-6 and t.energy<=100 and t.risk+t.clear<1.00001)
        if r.name=="Burst on pull 2" then assert(t.first~="blade" and t.first~="rush" and t.first~="cold") end
    end
end
assert(not ns.ChainLab("9") and not ns.ChainLab("1.5"))
assert(ns.apex.options==input and input.pulls==2 and not input.upgrade and not input.burstFrom)
assert(ns.LabRun(input).dps==baseline.dps and not ns.db.vTiming and not ns.db.combatTrials)
print("Arsenal passed weapon, enchant, coating and talent comparisons, five chain lengths and baseline isolation.")

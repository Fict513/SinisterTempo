local make=dofile("tests/crescendo150client.lua")
for _,risk in ipairs({"health","recovery","equal"}) do
    local w=make()
    w.command("crescendo survivor")
    w.seed(function(x,i,fast)
        x.seconds=fast and 14 or 10
        if risk=="recovery" and fast then x.gap=8 end
        if risk=="equal" then x.loss=8 end
    end)
    w.mid()
    local t=w.status()
    assert(t.objective=="Survivor" and t.evidence:find("health loss"))
    if risk=="health" then assert(t.confidence=="Strong" and t.why:find("Shadow only"))
    elseif risk=="recovery" then assert(t.why:find("recovery"))
    else assert(t.confidence=="Unclear") end
    w.finish()
end
print("Survivor selects lower health loss while checking comparable downtime and retaining ambiguous results.")

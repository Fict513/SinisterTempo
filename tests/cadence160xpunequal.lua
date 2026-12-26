local make=dofile("tests/cadence160client.lua")
for _,issue in ipairs({"mixed","one-sided","sparse"}) do
    local w=make("velocity")
    w.seed(function(x,i,fast)
        if issue=="mixed" then x.xp=fast and 200 or 100
        elseif issue=="one-sided" then x.xp=fast and 100 or nil
        elseif i~=12 then x.xp=100 end
    end)
    local s=w.mid()
    local t=w.report()
    assert(s.crescendoObservation.metric==1 and t.metric=="cycle time proxy")
    assert(t.evidence:find("16.0 vs 12.0s",1,true) and t.source:find("Time proxy"))
    w.finish()
end
print("Unequal, one-sided and insufficient rewards use a labelled cycle proxy with no invented XP rate.")

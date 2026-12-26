local make=dofile("tests/cadence160client.lua")
for _,loss in ipairs({13,19}) do
    local w=make("survivor")
    w.seed(function(x,i,fast)
        x.loss=fast and loss or 10
        x.gap=fast and 1.5 or 8
    end)
    local s=w.mid()
    assert(w.report().metric=="health loss" and not s.crescendoObservation.shadow)
    assert(not s.crescendoKey and w.report().confidence=="Unclear")
    w.finish()
end
print("A shorter return never breaks a health difference larger than two percentage points.")

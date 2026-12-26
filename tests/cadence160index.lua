local make=dofile("tests/cadence160client.lua")
for _,field in ipairs({"family","level","pack","enemy"}) do
    local w=make()
    w.seed(function(x,i)
        if i>24 then x[field]=({family=4,level=30,pack=1,enemy="555/26/field"})[field] end
    end,210)
    local s=w.mid()
    assert(w.report().scanned==24 and s.crescendoObservation.result.n==12,field)
    assert(s.crescendoObservation.shadow and w.report().confidence=="Strong")
    w.finish()
end
print("Unrelated weapon families, enemy levels, adds and NPCs cannot evict the matching live window.")

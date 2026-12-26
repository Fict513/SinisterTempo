local make=dofile("tests/crescendo150client.lua")
for _,kind in ipairs({"cycle","missing","slower"}) do
    local w=make()
    w.command("crescendo velocity")
    w.seed(function(x,i,fast)
        if kind=="missing" then x.gap=nil end
        if kind=="slower" and fast then x.gap=12 end
    end)
    w.mid()
    local t=w.status()
    assert(t.objective=="Velocity" and t.evidence:find("cycle time"))
    if kind=="cycle" then assert(t.confidence=="Strong" and t.why:find("Shadow only"))
    elseif kind=="missing" then assert(t.confidence=="Learning" and t.why:find("30 seconds"))
    else assert(t.why:find("support the normal choice")) end
    w.finish()
end
print("Velocity charges the entire measured return gap. Faster kills cannot replace missing or slower cycle results.")

local make=dofile("tests/crescendo150client.lua")
for _,issue in ipairs({"tooFew","overlap","low","health","ordered"}) do
    local w=make()
    w.seed(function(x,i,fast)
        if issue=="overlap" and fast and i%4==1 then x.seconds=17 end
        if issue=="low" and fast then x.seconds=13.5 end
        if issue=="health" and fast then x.loss=24 end
    end,issue=="tooFew" and 23 or 24)
    if issue=="ordered" then
        table.sort(w.ns.db.playbook.rows,function(a,b) return a.seconds<b.seconds end)
        w.ns.InitPlaybook()
    end
    w.command("crescendo on")
    local s=w.mid()
    local t=w.status()
    assert(t.confidence~="Strong" and not s.crescendoKey and not s.crescendoObservation.shadow,issue)
    if issue=="ordered" then assert(t.why:find("two switches")) end
    if issue=="health" then assert(t.why:find("too much health")) end
    if issue=="low" then assert(t.why:find("Small lead")) end
    w.finish()
end
print("Underpowered, overlapping, small, risky and one-switch comparisons remain observational.")

local make=dofile("tests/crescendo150client.lua")
for _,hasMeter in ipairs({false,true}) do
    local w=make()
    w.command("crescendo assassin")
    w.seed(function(x,i,fast) if hasMeter then x.dps=fast and 190 or 130 end end)
    w.command("crescendo on")
    local s=w.mid()
    assert(w.status().evidence:find("personal DPS"))
    if hasMeter then
        assert(w.status().why:find("Shadow only") and w.status().confidence=="Strong")
        for i=1,3 do
            w.complete(1752,10,5)
            local x=w.ns.db.playbook.rows[#w.ns.db.playbook.rows]
            w.ns.PlaybookMeter(x.enemy,w.start,x.seconds,190*x.seconds)
            assert(x.dps==190)
            s=w.mid()
        end
        assert(s.crescendoKey=="strike" and s.crescendoReason:find("DPS"),w.status().why)
    else assert(w.status().why:find("damage meter") and not s.crescendoKey) end
    w.finish()
end
print("Assassin needs personal meter coverage through the actual matched shadow checks. Kill time is insufficient.")

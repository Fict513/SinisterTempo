local make=dofile("tests/crescendo150client.lua")
local w=make()
w.command("crescendo shadow")
for cp=1,5 do
    local s=w.mid(cp)
    if cp<5 then assert(s.crescendoObservation and s.crescendoObservation.cp==cp) end
    if cp==5 then assert(w.key=="evis" and not s.crescendoKey) end
    local x=w.complete(2098,12,5)
    assert(x.cp==cp and x.spender=="evis")
    if cp<5 then
        local slot=x["choice"..cp]
        assert(slot and math.floor(slot/10)%10==3)
    end
end
local details=w.status().finishers
for cp=1,5 do
    local row=details[cp]
    assert(row.cp==cp and row.evis==1 and row.slice==0 and math.abs(row.seconds-12)<.001)
    assert(row.cycles==(cp<5 and 1 or 0))
end
local at=#w.logs
w.command("crescendo list")
local text=table.concat(w.logs," ",at+1)
assert(text:find("1 CP · Eviscerate 1") and text:find("5 CP · Eviscerate 1"))
local v=make()
v.qualified()
v.command("finishers locked")
assert(not v.ns.db.autoFinish and v.ns.PlaybookSummary().kills==0)
for cp=1,5 do
    local s=v.mid(cp)
    assert(not s.crescendoKey and v.ns.FinishAt(s)==3)
    assert(v.key==(cp>=3 and "evis" or "strike"))
    v.complete(cp>=3 and 2098 or 1752,12,5)
end
print("All five CP outcomes are identified independently. Locked finishers never move off the configured threshold.")

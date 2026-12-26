local make=dofile("tests/crescendo150client.lua")
for kind,name in pairs({[7]="Sword",[4]="Mace",[13]="Fist weapon"}) do
    local w=make(kind)
    w.qualified()
    assert(w.status().weapon==name)
    assert(w.mid().crescendoKey=="strike" and not w.last.hasDagger)
    w.complete(1752,10,5)
    local other=kind==7 and 4 or 7
    w.family=other
    w.event("PLAYER_EQUIPMENT_CHANGED",16)
    assert(w.status().confidence=="Stale" and w.status().checks==0)
    assert(w.ns.PlaybookSummary().kills==0 and w.ns.PlaybookSummary().stored==28)
    assert(not w.mid().crescendoKey and w.status().scanned<=128)
    w.complete(1752,10,5)
    assert(w.ns.PlaybookSummary().builds==2 and w.ns.PlaybookSummary().kills==1)
end
print("Sword, mace and fist advice works independently, even when the fixture reuses an item ID.")

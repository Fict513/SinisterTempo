local start=dofile("tests/playbook130client.lua")
local w=start()
w.command("playbook on")
local n=0
local function skip(fn)
    w.begin()
    if fn then fn() end
    local t=w.finish()
    n=n+1
    assert(t.kills==0 and t.rejected==n and t.lastReason,t.lastReason or t.detail)
end
skip()
skip(function() w.command("playbook reset") assert(w.ns.PlaybookSummary().enabled) w.event("PLAYER_DEAD") end)
skip(function() w.event("PLAYER_TARGET_CHANGED") end)
skip(function() w.event("PLAYER_EQUIPMENT_CHANGED",16) end)
skip(function() w.event("PLAYER_TALENT_UPDATE") end)
skip(function() w.event("ADDON_RESTRICTION_STATE_CHANGED") end)
skip(function() w.event("UNIT_MAXHEALTH","player") end)
skip(function() w.event("UNIT_MAXPOWER","player") end)
skip(function() w.cast(1000) end)
skip(function() w.cast(2098) end)
skip(function() w.step(3) w.cast(1752) end)
w.private=true
skip()
w.private,w.startHP=false,800
skip()
w.startHP,w.group=1000,true
skip()
w.group=w.secret
skip()
w.group,w.shared=false,w.secret
skip()
w.shared,w.enemy=false,w.secret
skip()
w.enemy,w.secretPowers=26,true
skip()
w.secretPowers,w.clock=false,w.secret
skip()
w.clock=nil
w.command("adaptive off")
skip()
w.command("adaptive on")
w.command("hold on")
skip()
w.command("hold off")
assert(w.protectedOps+w.forbiddenCalls==0)
assert(w.kill().kills==1)
w.enemy=27
assert(w.kill().situations==2)
w.kind="elite"
assert(w.kill().situations==3)
w.mob=511
local data=w.kill()
assert(data.situations==4 and #data.enemies==4)
assert(data.enemies[1].situation:find("511") and data.enemies[1].selected)
assert(data.enemies[1].count==1 and data.enemies[1].median==8 and data.enemies[1].returns==0)
w.check("list","#510 L26")
for _,x in ipairs(w.ns.db.playbook.rows) do assert(not x.gap and not x.dps) end
print("Playbook eligibility passed partial, unreadable, restricted, switched, shared, held and different encounters.")

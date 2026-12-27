local create=dofile("tests/client.lua")
local w=create("ROGUE",{dagger=true,fight="short",kick=true})
local e,ns=w.env,w.ns
e.SPELL_FAILED_NOT_BEHIND="Position incorrecte"
for id,cost in pairs({[53]=60,[1766]=25,[8676]=60,[1833]=60,[703]=50}) do
    w.learned[id],w.cost[id]=true,cost
end
local function expect(id)
    assert(w.icon()==id,("Got %s expected %s"):format(tostring(w.icon()),id))
    assert(w.protectedOps+w.forbiddenCalls==0)
end
local function miss()
    w.event("UI_ERROR_MESSAGE",23,e.SPELL_FAILED_NOT_BEHIND)
end
w.login()
expect(53)
for _,other in ipairs({"unknown","position incorrecte","Position incorrecte!",w.secret,w.denied}) do
    w.event("UI_ERROR_MESSAGE",23,other)
    expect(53)
end
-- WoW can deliver a spell failure before the localized error in the same frame.
w.fire("UNIT_SPELLCAST_FAILED","player","cast",53)
miss()
expect(1752)
local s=ns.Snapshot()
assert(s.rearBlocked and not s.usable.backstab and ns.Builder(s)=="strike")
assert(not ns.AcceptClient(s,"backstab") and not ns.OpenerAllowed(s,"garrote"))
assert(w.labels[3].text==ns.L.flankHint)
w.command("why")
assert(w.logs[#w.logs]:find("rear attack"))
w.step(1.99) expect(1752)
w.step(.02) expect(53)
miss()
w.step(2.1) expect(1752)
w.step(3) expect(53)
miss() expect(1752)
w.event("UNIT_SPELLCAST_SUCCEEDED","player","cast",w.secret)
expect(1752)
w.event("UNIT_SPELLCAST_SUCCEEDED","player","cast",53)
assert(not ns.Snapshot().rearBlocked)
w.step(1)
expect(53)
miss() expect(1752)
w.event("PLAYER_TARGET_CHANGED") expect(53)
miss() expect(1752)
w.command("flank off") expect(53)
miss() expect(53)
w.command("flank on")
miss() expect(1752)
w.event("ADDON_RESTRICTION_STATE_CHANGED")
expect(53)
w.stealth=true
w.command("opener ambush")
expect(8676)
miss() expect(1833)
w.event("PLAYER_TARGET_CHANGED") expect(8676)
w.command("opener garrote")
expect(703)
miss() expect(1833)
w.step(2.1) expect(703)
-- Coalescing a swap with a late failure must not suppress the next opener.
w.fire("PLAYER_TARGET_CHANGED")
w.event("UI_ERROR_MESSAGE",23,e.SPELL_FAILED_NOT_BEHIND)
expect(703)
assert(ns.db.dagger and ns.db.opener=="garrote")
-- No fallback move is known. Even an empty HUD must wake when the hold expires.
w=create("ROGUE",{dagger=true,fight="short"})
e,ns=w.env,w.ns
e.SPELL_FAILED_NOT_BEHIND="Behind"
w.learned[1752],w.learned[53],w.cost[53]=nil,true,60
w.login()
expect(53)
miss()
assert(w.icon()~=53)
w.step(2.1)
expect(53)
print("Rear recovery passed exact localized errors, escalation, fallback, expiry, resets, stealth and late events.")

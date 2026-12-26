local make=dofile("tests/crescendo150client.lua")
local w=make()
w.qualified()
w.command("crescendo shadow")
local s=w.mid()
w.ns.db.playbook.crescendo="live"
for _,f in ipairs({
    function(on) w.hiddenCD=on end,
    function(on) w.badCD=on and w.denied end,
    function(on) w.badCD=on and {isActive=w.secret,isEnabled=true} end,
    function(on) w.cooling[1752]=on end,
    function(on) w.cooling[2098]=on end,
    function(on) w.inRange=on and w.secret or true end,
    function(on) w.group=on and w.secret end,
    function(on) w.shared=on and w.secret end,
    function(on) w.enemy=on and w.secret or 26 end,
    function(on) w.private=on end,
    function(on) w.clock=on and w.secret or nil end,
    function(on) w.ns.book.rankTrusted.evis=not on end,
    function(on) w.ns.book.rankTrusted.strike=not on end,
}) do
    f(true)
    local k,r=w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
    assert(k=="evis" and r=="SPEND" and not s.crescendoKey)
    f(false)
end
assert(w.status().changes==0 and w.protectedOps+w.forbiddenCalls+w.sentToBars==0)
w.finish()
print("Unknown cooldowns, range, rank, ownership, clock and protected readings preserve the engine choice.")

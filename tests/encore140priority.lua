local make=dofile("tests/encore140client.lua")
local w=make()
w.seed()
w.command("encore on")
w.begin()
assert(w.last.encoreKey)
w.targetCast,w.noKick,w.castID="Heal",false,2054
w.castStarted,w.castEndMs=w.time*1000,(w.time+1)*1000
w.event("UNIT_SPELLCAST_START","target")
assert(w.icon()==1766 and not w.last.encoreKey and not w.last.playbookCue)
w.finish()
for _,configure in ipairs({
    function(w) w.hiddenCD=true end,
    function(w) w.cooling[1752]=true end,
    function(w) w.startEnergy=50 end,
    function(w) w.blocked=true end,
    function(w) w.group=true end,
    function(w) w.shared=true end,
    function(w) w.shared=w.secret end,
    function(w) w.startHP=800 end,
    function(w) w.inRange=false end,
    function(w) w.unreadable=1752 end,
    function(w) w.secretCP=true end,
    function(w) w.enemy=27 end,
    function(w) w.mob=511 end,
    function(w) w.command("hold on") end,
    function(w) w.command("strategy finish") end,
    function(w) w.command("dagger off") end,
    function(w) w.ns.book.rankTrusted.strike=false end,
    function(w) w.ns.MaestroTrust=function() return false end end,
    function(w) w.ns.VirtuosoTrust=function() return false end end,
    function(w) w.badCD={isEnabled=true,isActive=w.secret} end,
    function(w) w.badCD=w.denied end,
}) do
    local v=make()
    v.seed()
    v.command("encore on")
    configure(v)
    v.begin()
    assert(v.ns.EncoreSummary().changes==0 and not v.last.encoreKey)
    v.finish()
end
print("Encore respects priority, cost, access, dagger, strategy, cooldown, target and group vetoes.")

local w=dofile("tests/encore140client.lua")(nil,100)
w.command("playbook on")
for i=1,7 do
    local s=w.close(3,36)
    local f=s.playbookFinish
    assert(w.icon()==2098 and w.reason=="SPEND" and f)
    assert(f.moves.evis.low==120 and f.moves.evis.overkill==84 and f.moves.evis.left==65)
    assert(f.moves.strike.overkill==6 and f.moves.strike.left==60 and not f.moves.strike.eligible)
    assert(f.moves.backstab.overkill==27 and f.moves.backstab.left==40 and not f.moves.backstab.eligible)
    if i<=6 then assert(not s.playbookCue) else
        assert(s.playbookReason:find("84 overkill") and s.playbookReason:find("priority") and s.playbookReason:find("reserve"))
        assert(s.playbookCue:find("65E") and s.playbookCue:find("6/6"))
    end
    w.cast(2098)
    w.hit(0,.3)
    assert(w.finish().kills==i)
end
local s=w.close(2,36)
assert(w.icon()~=2098 and not s.playbookFinish.moves.evis and s.playbookFinish.detail:find("held to 3 CP"))
w.finish()
s=w.close(4,36)
assert(w.icon()==2098 and not s.playbookCue)
w.finish()
print("Closing comparisons preserve CP and spend priority and track separate low rolls at each rank.")

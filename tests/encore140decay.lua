local make=dofile("tests/encore140client.lua")
local w=make()
local ns=w.ns
local t=w.seed()
assert(t.recent==24 and t.rows[1].strongGoal)
local base=w.env.GetServerTime()
w.clock=base+8*86400
t=ns.PlaybookSummary()
assert(t.stored==24 and t.recent==0 and not t.rows[1].winner and t.rows[1].needA==3)
w.command("encore on")
w.begin()
assert(not w.last.encoreKey and w.icon()==53)
w.finish()
w.clock=base+22*86400
assert(ns.PlaybookSummary().stored==0)
w.kill()
assert(#ns.db.playbook.rows==1)
-- A dozen recent pairs outweigh two-week-old results in the opposite
-- direction. Counts report actual pulls, not replicated quantiles.
w=make()
t=w.seed(48,function(x,i,back)
    if i<=24 then
        x.date=x.date-16*86400
        x.seconds=back and 10 or 14
    end
end)
local pair=t.rows[1]
assert(t.stored==48 and t.recent==24 and pair.countA==24 and pair.recentA==12)
assert(pair.winner=="strike" and pair.strongGoal)
print("Playbook expiry, real denominators, weekly decay and recent validation passed.")

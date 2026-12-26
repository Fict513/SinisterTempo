local make=dofile("tests/encore140client.lua")
for _,n in ipairs({10,12,22,23,24}) do
    local w=make()
    w.seed(n)
    w.command("encore on")
    w.begin()
    assert((w.last.encoreKey~=nil)==(n==24))
    w.finish()
end
-- Two controlled groups of the same starting setup disagree about the
-- opening. A later spend has not been observed yet, so neither may win.
local w=make()
local t=w.seed(48,function(x,i,back)
    x.loss=8
    if i>24 then
        x.spender,x.cp="evis",3
        x.seconds=back and 10 or 14
    end
end)
assert(#t.rows==2 and t.rows[1].winner~=t.rows[2].winner)
w.command("encore on")
w.begin()
assert(w.icon()==53 and not w.last.encoreKey and w.ns.EncoreSummary().why:find("disagree"))
w.finish()
w=make()
w.seed(24,function(x,i,back) x.seconds=back and 10 or 14 x.loss=8 end)
w.command("encore on")
w.regen=7
w.begin()
assert(w.last.plan.byFirst.strike>w.last.plan.byFirst.backstab*1.025)
assert(w.icon()==1752 and not w.last.encoreKey and w.ns.EncoreSummary().why:find("2.5",1,true))
w.finish()
print("Encore rejects insufficient samples, contradictory comparisons and decisive projections.")

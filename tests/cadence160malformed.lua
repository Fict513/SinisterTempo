local make=dofile("tests/cadence160client.lua")
local w=make()
local invalid={false,0,-1,.5,math.huge,0/0,{},"100",1e14}
local rows=w.seed(function(x,i)
    if i<=#invalid then x.xp,x.contextchoice3=invalid[i],invalid[i]
    else x.xp=100 end
end)
assert(#rows==24)
for i=1,#invalid do
    assert(not rows[i].xp and not rows[i].contextchoice3 and rows[i].choice3)
end
assert(w.report().xpSamples==24-#invalid)
assert(w.mid().crescendoObservation.result.n<12)
w.finish()
print("Corrupt optional XP and context fields are stripped without losing valid base observations.")

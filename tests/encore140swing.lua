local w=dofile("tests/encore140client.lua")(nil,100)
local ns=w.ns
w.command("playbook on")
for i=1,7 do
    w.close()
    w.cast(1752)
    w.hit(0,.3)
    w.finish()
end
w.startEnergy=70
local s=w.close(nil,18)
assert(w.reason=="SAVE" and not s.playbookCue)
local function recheck(delay)
    s.swingDelay=delay
    ns.PlaybookDecision(s,w.key,w.reason,w.time)
    return s.playbookCue
end
assert(recheck(.1) and s.playbookFinish.swing==30 and s.playbookFinish.reserve>0)
assert(s.playbookFinish.gaps.n==7 and s.playbookReason:find("reserve"))
s.tickUncertain=true
assert(not recheck(.1))
s.tickUncertain,s.swingError=false,.2
assert(not recheck(.1))
s.swingError,s.networkDelay=nil,1.5
assert(not recheck(.1))
s.networkDelay=0
assert(not recheck(.8))
s.energy=90
s.model.tickDelay,s.model.tickGain=.05,20
assert(not recheck(.1))
w.finish()
w.startEnergy=100
s=w.close()
assert(s.playbookCue)
s.networkDelay=1.5
assert(not recheck(nil))
assert(ns.PlaybookSummary().finish:find("before this attack"))
w.finish()
print("Closing advice checked swing timing, reserve, delayed response and Energy-cap risk.")

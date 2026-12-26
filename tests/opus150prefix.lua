local w,ns,m=dofile("tests/maestro130client.lua")()
local s={maximum=100,energy=90,model={tickDelay=.5,tickPeriod=2,tickGain=20,speed=1.5,offSpeed=1,strikeCost=40,evisCost=35},swingDelay=1,offDelay=.5}
local p={steps={"strike","evis","strike","strike","evis"},times={0,1,3,7,11},safeCount=5,timedCount=5}
p.safeCount=2
assert(#ns.FundingTrace(s,p)==2)
p.safeCount=5 p.timedCount=3
assert(#ns.FundingTrace(s,p)==3)
p.steps[2]="rush"
assert(#ns.FundingTrace(s,p)==1)
w.clean() print("Opus prefix passed.")

local w,ns,m=dofile("tests/maestro130client.lua")()
local s={maximum=100,energy=90,model={tickDelay=.5,tickPeriod=2,tickGain=20,speed=1.5,offSpeed=1,strikeCost=40,evisCost=35},swingDelay=1,offDelay=.5}
local p={steps={"strike","evis","strike","strike","evis"},times={0,1,3,7,11},safeCount=5,timedCount=5}
s.energy=30
assert(#ns.FundingTrace(s,p)==0)
s.energy=100 p.times[2]=-.1
assert(#ns.FundingTrace(s,p)==1)
p.times[2]=1 s.model.evisCost=nil
assert(#ns.FundingTrace(s,p)==1)
w.clean() print("Opus deficit passed.")

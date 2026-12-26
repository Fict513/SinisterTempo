local w,ns,m=dofile("tests/maestro130client.lua")()
local s={maximum=100,energy=90,model={tickDelay=.5,tickPeriod=2,tickGain=20,speed=1.5,offSpeed=1,strikeCost=40,evisCost=35},swingDelay=1,offDelay=.5}
local p={steps={"strike","evis","strike","strike","evis"},times={0,1,3,7,11},safeCount=5,timedCount=5}
assert(ns.FundingAt(s,0,.499)==0 and ns.FundingAt(s,0,.5)==20 and ns.FundingAt(s,0,2.5)==40)
s.model.tickDelay=nil s.regen=10
assert(ns.FundingAt(s,0,2.5)==25)
w.clean() print("Opus ticks passed.")

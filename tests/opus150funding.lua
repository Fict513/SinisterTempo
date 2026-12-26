local w,ns,m=dofile("tests/maestro130client.lua")()
local s={maximum=100,energy=90,model={tickDelay=.5,tickPeriod=2,tickGain=20,speed=1.5,offSpeed=1,strikeCost=40,evisCost=35},swingDelay=1,offDelay=.5}
local p={steps={"strike","evis","strike","strike","evis"},times={0,1,3,7,11},safeCount=5,timedCount=5}
local a=ns.FundingTrace(s,p)
assert(#a==5 and a[1].energy==50 and a[2].energy==35 and a[3].energy==15)
assert(a[5].main==7 and a[5].off==11)
w.clean() print("Opus funding passed.")

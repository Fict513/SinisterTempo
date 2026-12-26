local w,ns,m=dofile("tests/maestro130client.lua")()
local s={config={adaptive=true},model={tickDelay=.2,tickPeriod=2,tickGain=20,speed=2.2,offSpeed=1.3},swingDelay=.25,offDelay=.6,energy=90,maximum=100,networkDelay=.3,cp=2,melee=true}
ns.ResponseBudget=function() return .2 end
local d=ns.monitor
s.recheck="DODGE" s.valid=true s.known={strike=true}
s.encounterPlan={steps={"strike","strike"},safeCount=2,stable=true,complete=true,count=2}
ns.ReadDecision(s,"strike","BUILD",nil,10)
assert(not s.previewPlan and not s.nextMove and not s.shadowNext)
w.clean() print("Cadence recover passed.")

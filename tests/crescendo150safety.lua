local make=dofile("tests/crescendo150client.lua")
local w=make()
w.qualified()
w.command("crescendo shadow")
local s=w.mid()
w.ns.db.playbook.crescendo="live"
local function reject()
    local k,r=w.ns.CrescendoChoice(s,"evis","SPEND",nil,w.time)
    assert(k=="evis" and r=="SPEND" and not s.crescendoKey)
end
s.model.budget=1
reject()
s.model.budget=0
s.model.reserve=80
reject()
s.model.reserve=nil
s.plan.limited=true
reject()
s.plan.limited=nil
s.plan.finish=true
reject()
s.plan.finish=nil
s.plan.damage=s.plan.damage*2
reject()
s.plan.damage=s.plan.damage/2
s.networkDelay=.8
reject()
s.networkDelay=nil
s.planExpiry=w.time-.1
reject()
s.planExpiry=nil
local old=w.ns.MaestroTrust
w.ns.MaestroTrust=function() return false end
reject()
w.ns.MaestroTrust=old
w.ns.VirtuosoTrust=function() return false end
reject()
assert(w.status().changes==0)
w.finish()
print("Forecast accuracy, solver budgets, projected disadvantage, reserves, latency and expired plans all veto changes.")

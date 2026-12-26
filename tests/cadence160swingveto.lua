local make=dofile("tests/cadence160client.lua")
local w=make("velocity",7,{fight="level",threshold=3,autoFinish=false,levelDirect=true},function(w) w.maximum=100 end)
w.cadence("shadow")
w.gap=.5
for i=1,8 do
    w.begin()
    w.cast(1752)
    w.cp,w.energy=1,60
    w.hit(80,1)
    w.hit(60,1)
    w.hit(18,1)
    local s=w.last
    s.swingDelay=.2
    local key,action=w.ns.CrescendoChoice(s,"strike","BUILD","ADAPT_CLOSE",w.time)
    w.ns.PlaybookDecision(s,key,action,w.time)
    if i>=7 then
        assert(s.crescendoObservation.slot=="swingChoice")
        if i==8 then
            s.threatCost=25
            key,action=w.ns.CrescendoChoice(s,"strike","BUILD","ADAPT_CLOSE",w.time)
            assert(not s.crescendoObservation)
            w.ns.PlaybookDecision(s,key,action,w.time)
        end
    end
    w.hit(0,.2)
    w.finish()
end
local rows=w.ns.db.playbook.rows
assert(rows[7].swingChoice and not rows[8].swingChoice and not rows[8].swingCP)
print("A new reserve before a swing cancels the previous observation and its potential shadow credit.")

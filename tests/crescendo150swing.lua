local make=dofile("tests/crescendo150client.lua")
local w=make(7,{fight="level",threshold=3,autoFinish=false,levelDirect=true},function(w) w.maximum=100 end)
w.command("crescendo shadow")
w.gap=.5
local function swing(spend,live)
    w.begin()
    w.cast(1752)
    w.cp,w.energy=1,60
    w.hit(80,1)
    w.hit(60,1)
    w.hit(18,1)
    local s=w.last
    assert(w.reason=="BUILD")
    -- Supply the confirmed timing normally furnished by Momentum.
    s.swingDelay=.2
    local key,reason=w.ns.CrescendoChoice(s,w.key,w.reason,"ADAPT_CLOSE",w.time)
    w.ns.PlaybookDecision(s,key,reason,w.time)
    if live then
        assert(reason=="SAVE" and key=="strike" and s.momentumWake<.3,w.status().why)
        assert(s.crescendoReason:find("overkill") and s.crescendoReason:find("35 Energy"))
        assert(not s.plan and not s.encounterPlan)
    else assert(reason=="BUILD") end
    if spend then w.cast(1752) end
    w.hit(0,.2)
    local t=w.finish()
    return w.ns.db.playbook.rows[t.kills]
end
for i=1,8 do
    local x=swing(i%2==0)
    if i>=7 then assert(x.swingChoice and math.floor(x.swingChoice/10)%10==(i==7 and 5 or 1)) end
end
w.replay(24,function(x,i,fast) x.gap=fast and .5 or 1.5 end)
w.command("crescendo on")
for i=1,4 do swing(false,i==4) end
print("A short hold needs both a plausible low swing and observed reserve benefits over another funded builder.")

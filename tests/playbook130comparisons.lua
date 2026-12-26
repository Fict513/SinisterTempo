-- Replay validated saved observations under a real setup. No combat API
-- is used to manufacture damage data. Live meter coverage is tested separately.
local start=dofile("tests/playbook130client.lua")
local w=start({fight="level",autoFinish=true,dagger=true,burst=true,cleave=true},function(w)
    for _,id in ipairs({13877,13750,1833,703}) do w.learned[id]=true w.cost[id]=25 end
end)
w.command("playbook on")
local ns=w.ns
local function seed()
    local t=w.kill()
    local x=ns.db.playbook.rows[#ns.db.playbook.rows]
    assert(x,t.lastReason)
    return x
end
local template=seed()
local function run(axis,change,n)
    local rows={}
    for i=1,n or 12 do
        local left=i%2==1
        local x={}
        for k,v in pairs(template) do x[k]=v end
        x.startCD=3
        x.seconds=left and 7 or 10
        x.dps=left and 100 or 150
        x.gap=left and 2 or 3
        if axis=="builder" then x.builder=left and "backstab" or "strike"
        elseif axis=="spender" then x.spender=left and "evis" or "slice" x.cp=3
        elseif axis=="opener" then x.opener=left and "cheap" or "garrote"
        elseif axis=="timing" then x.timing=left and "early" or "late" x.cooldown=2
        elseif axis=="policy" then x.policy=left and "reserve" or "spend"
        elseif axis=="style" then
            x.style=left and "cleave" or "single"
            x.pack,x.cooldown,x.timing=1,left and 1 or 0,left and "early" or "none"
        end
        if change then change(x,i,left) end
        rows[#rows+1]=x
    end
    ns.db.playbook.rows=rows
    ns.InitPlaybook()
    local t=ns.PlaybookSummary()
    return t.rows[1],t
end
for axis,expected in pairs({builder="backstab",spender="evis",opener="cheap",timing="early",policy="reserve",style="cleave"}) do
    local r,t=run(axis)
    assert(r and r.name==axis and r.winner==expected,axis.." "..t.headline.." "..t.detail)
    assert(r.metric=="cycle" and r.n==6 and r.countA==6 and r.countB==6 and r.metrics:find("DPS"))
    assert(r.confidence=="Moderate" and not r.control and t.detail:find("510") and t.nextStep:find("Retest"))
    assert(not run(axis,nil,11).winner)
end
local function mix(f)
    return run("builder",function(x,i,left) if left then f(x) end end)
end
assert(not mix(function(x) x.pack=1 end))
assert(not mix(function(x) x.level=28 end))
assert(not mix(function(x) x.enemy="510/26/elite" end))
assert(not mix(function(x) x.energy=2 end))
assert(not mix(function(x) x.spender="slice" x.cp=1 end))
assert(not mix(function(x) x.opener="cheap" end))
assert(not mix(function(x) x.max=110 end))
assert(not mix(function(x) x.startCD=0 end))
assert(not mix(function(x) x.health=5 end))
assert(not mix(function(x) x.loss=30 end).winner)
assert(not run("builder",function(x,i) x.builder=i<=6 and "strike" or "backstab" end).winner)
assert(not run("builder",function(x,i) if i==3 or i==5 then x.seconds=19 end end).winner)
assert(not run("builder",function(x,i,left) x.seconds=30 x.gap=left and 2 or 3 end).winner)
assert(not run("policy",function(x) x.gap=nil end).winner)
assert(run("builder",nil,24).confidence=="Strong")
assert(run("builder",function(x,i,left) x.gap=left and 12 or 2 end).winner=="strike")
w.command("goal dps")
template=seed()
assert(run("builder").winner=="strike")
local r=run("builder",function(x) x.dps=nil end)
assert(r.metric=="seconds" and r.winner=="backstab" and r.metrics:find("0/0"))
assert(not run("style",function(x) x.dps=nil end).winner)
w.command("goal safe")
template=seed()
assert(not run("builder").winner)
assert(mix(function(x) x.loss=5 end).winner=="backstab")
w.command("finishers locked")
template=seed()
assert(not run("spender").winner)
w.command("strategy finish")
template=seed()
assert(not run("builder").winner)
assert(ns.db.strategy=="finish")
print("Playbook controlled comparisons passed six axes, conflicting goals, order, uncertainty, health and lock checks.")

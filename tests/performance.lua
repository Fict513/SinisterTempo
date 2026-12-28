-- Offline Lua 5.1 benchmark only. Includes the simulated event loop and UI.
-- GC is paused for short batches to measure transient allocation per update.
local create=dofile("tests/client.lua")
local w=create("ROGUE",{preset="pack",burst=true,dagger=true})
for _,id in ipairs({53,13877,14251,14177,13750,1329549,1766}) do
    w.learned[id],w.cooling[id]=true,true
end
w.cost[53],w.cost[13877],w.cost[14251]=60,25,10
-- At 11s the new two-builder plan correctly changes between builders
-- as Energy crosses the threshold. Use 14s for the steady-state test.
w.cp,w.expires,w.energy=2,w.time+14,80
local lookups=0
local cost=w.env.C_Spell.GetSpellPowerCost
w.env.C_Spell.GetSpellPowerCost=function(id)
    lookups=lookups+1
    return cost(id)
end
w.login()
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
local firstScans, firstPaints=w.scans,w.paints
local function tick(i)
    w.energy=70+i%20
    for j=1,5 do w.fire("UNIT_POWER_UPDATE","player","ENERGY") end
    assert(#w.pending==1)
    w.flush()
    assert(w.icon()==53)
end
local count, batch=12000,300
local function run()
    for i=1,count do tick(i) end
end
local function sample()
    collectgarbage("collect")
    local start=os.clock()
    run()
    return (os.clock()-start)*1000000/count
end
local times={sample(),sample(),sample()}
table.sort(times)
collectgarbage("collect")
local before=collectgarbage("count")
collectgarbage("stop")
lookups=0
for i=1,batch do tick(i) end
local allocated=(collectgarbage("count")-before)*1024/batch
collectgarbage("restart")
collectgarbage("collect")
local retained=collectgarbage("count")-before
assert(w.paints==firstPaints and w.scans==firstScans and w.forbiddenCalls+w.protectedOps==0)
print(("%s offline Lua 5.1: 3 x %d updates, median %.2f us/update, %.0f bytes/update, %.2f KiB retained over %d, %.1f cost queries/update, no extra texture changes or book scans"):format(
    w.version,count,times[2],allocated,retained,batch,lookups/batch))

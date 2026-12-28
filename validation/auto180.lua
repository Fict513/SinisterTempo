-- Same mock event burst as tests/performance.lua with a live Auto fixture.
local fixture=assert(loadfile("tests/hunt170.lua"))("preview")
local w,n=fixture(589)
w.start()
local lookups=0
local cost=w.env.C_Spell.GetSpellPowerCost
w.env.C_Spell.GetSpellPowerCost=function(id)
    lookups=lookups+1
    return cost(id)
end
local firstScans, firstPaints=w.scans,w.paints
local function tick(i)
    w.energy=70+i%20
    for j=1,5 do w.fire("UNIT_POWER_UPDATE","player","ENERGY") end
    assert(#w.pending==1)
    w.flush()
    assert(w.icon() and w.snap.autoScene=='autoSingle')
end
local count, batch=3000,300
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

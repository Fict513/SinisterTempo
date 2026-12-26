local w,ns,m=dofile("tests/maestro130client.lua")()
local ready={cold=false,blade=false,shank=false,rush=false,riposte=false}
for cp=1,3 do for energy=30,100,2 do for _,rate in ipairs({9,10,12.8,30}) do
    for _,left in ipairs({2.01,4,7.4,9.5,12.8,15}) do
        local function scenario(cache)
            return {valid=true,cp=cp,sliceLeft=left,energy=energy,maximum=100,regen=rate,melee=true,
                usable={strike=true,backstab=true,slice=true,evis=true},known={strike=1,backstab=2,slice=3,evis=4},
                config={strategy="balanced",dagger=true,margin=.3},cost={backstab=60,strike=40,slice=25,evis=35},ready=ready,
                low={},snapshotBuilder="backstab",memoPlan=cache,planThreshold=cache and 4 or nil}
        end
        local a,b=scenario(true),scenario(false)
        local k,r,d=ns.Choose(a)
        local x,y,z=ns.Choose(b)
        assert(k==x and r==y and d==z)
        assert(ns.NextBoundary(a,k,r,d)==ns.NextBoundary(b,x,y,z))
    end
end end end
w.clean() print("Recital equivalence passed.")

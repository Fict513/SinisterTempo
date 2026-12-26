-- Compare the optimized sustained builder branch with independent, stepwise funding.
local w,ns=dofile("tests/maestro130client.lua")()
local function state(cp,e,r,margin,c,left,cache)
    return {valid=true,cp=cp,sliceLeft=left,energy=e,maximum=100,regen=r,melee=true,
        usable={strike=true,backstab=true,slice=true,evis=true},known={strike=1,backstab=2,slice=3,evis=4},
        config={strategy="balanced",dagger=true,margin=margin},cost=c,ready={},low={},snapshotBuilder="backstab",
        memoPlan=cache,planThreshold=cache and 4 or nil}
end
local hits,n=0,0
for _,c in ipairs({{backstab=55,strike=42,slice=25,evis=35},{backstab=60,strike=45,slice=20,evis=40},{backstab=60,strike=40,slice=15,evis=20}}) do
    for cp=1,3 do for e=40,100,3 do for _,r in ipairs({7.5,10,12,21}) do for _,margin in ipairs({.1,.3,.6}) do
        for _,left in ipairs({2.2,3,4.75,5,7,10,12.05,14,18,25}) do
            local a,b=state(cp,e,r,margin,c,left,true),state(cp,e,r,margin,c,left,false)
            local k,v,d=ns.Choose(a)
            local x,y,z=ns.Choose(b)
            assert(x==k and y==v and z==d)
            local first,second=ns.NextBoundary(a,k,v,d),ns.NextBoundary(b,x,y,z)
            assert(first==second or math.abs(first-second)<1e-6)
            if a.buildBoundary then hits=hits+1 end
            n=n+1
        end
    end end end end
end
assert(hits>1000)
w.clean() print(n.." sustained comparisons passed, "..hits.." on the combined path.")

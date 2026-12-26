local w,ns,m=dofile("tests/maestro130client.lua")()
local v={queueX=45}
local side,n=ns.FitQueue(680,0,90,1.5,v,"auto")
assert(n==1 and side==1)
v.vertical=true assert(select(2,ns.FitQueue(680,0,90,1.5,v,"auto"))==4)
w.clean() print("Cadence narrow passed.")

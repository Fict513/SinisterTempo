local w,ns,m=dofile("tests/maestro130client.lua")()
for _,x in ipairs({-1470,0,1470}) do
    local side,n=ns.FitQueue(3440,x,100,1.5,{},"auto")
    assert(n==4 and side==(x>0 and -1 or 1))
end
w.clean() print("Cadence ultrawide passed.")

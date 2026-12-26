local w,ns,m=dofile("tests/maestro130client.lua")(nil,"frFR",true)
w.gear()
assert(w.hooks==1 and w.hover()==4)
w.callback({},w.data)
assert(#w.lines==4)
w.env.C_TooltipInfo=nil
assert(w.hover()==0)
w.clean()
print("Maestro legacy checks passed.")

local w,ns,m=dofile("tests/maestro130client.lua")()
local tile={SetAlpha=function(self,x) self.a=x end,SetScript=function(self,k,f) self.f=f end}
ns.db.motion=true
ns.StageMotion(tile,true)
assert(tile.a==.5 and tile.f)
tile:f(.08)
assert(tile.a>.5 and tile.a<1)
tile:f(.09)
assert(tile.a==1 and tile.f==nil)
ns.db.motion=false ns.StageMotion(tile,true) assert(not tile.f)
w.clean() print("Recital animation passed.")

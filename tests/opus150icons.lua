local w,ns,m=dofile("tests/maestro130client.lua")()
ns.db.layoutMode="advanced" m.db.limit=4
local s={model={strikeCost=40},known={strike=1},previewPlan={steps={"strike","strike","strike","strike","strike"},safeCount=5,timedCount=5,times={0,1,2,3,4}}}
ns.ShowInstinct(w.env.UIParent,s)
local h=ns.forecastHUD
assert(h[4].tile:IsVisible())
s.previewPlan.safeCount=2 ns.ShowInstinct(w.env.UIParent,s)
assert(h[1].tile:IsVisible() and not h[2].tile:IsShown() and not h[4].tile:IsShown())
w.clean() print("Opus icons passed.")

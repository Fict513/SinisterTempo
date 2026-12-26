local w,ns,m=dofile("tests/maestro130client.lua")()
for _,key in ipairs({"maestro","playbook","pathfinder","armory","rehearsal","validation","composer","editor","onboarding"}) do
    w.command(key)
    local p=ns.studio
    assert(p:IsVisible() and p.page==ns.MaestroViews[key])
    for k,b in pairs(p.controls) do
        local _,f,_,x,y=b:GetPoint()
        assert(f==p and b:IsVisible() and x>=0 and y<=0 and x+b:GetWidth()<=p:GetWidth() and b:GetHeight()-y<=p:GetHeight(),k)
    end
end
w.clickKey("finishSetup")
w.clickKey("go1")
w.clickKey("bookToggle")
assert(ns.PlaybookSummary().enabled)
w.clickKey("bookToggle")
assert(not ns.PlaybookSummary().enabled)
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
for _,cmd in ipairs({"audio on","armory on","playbook on","queue left","companion right","pathfinder east","onboarding","composer"}) do w.command(cmd) end
assert(not ns.studio:IsVisible() and not m.db.audio and not m.db.hover and not m.db.route and not ns.PlaybookSummary().enabled)
w.clean()
print("Maestro tour checks passed.")

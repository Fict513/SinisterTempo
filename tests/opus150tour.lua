local w,ns,m=dofile("tests/maestro130client.lua")()
for _,name in ipairs({"crescendo","scrub","field","raidplan","workshop","meter","monte","design"}) do
    w.command(name)
    local p=ns.studio
    assert(p:IsVisible() and p.page==ns.AtriumViews[name],name)
    for k,b in pairs(p.controls) do
        local _,_,_,x,y=b:GetPoint()
        assert(x>=0 and y<=0 and x+b:GetWidth()<=706 and b:GetHeight()-y<=486,k)
    end
end
w.clean() print("Opus tour passed.")

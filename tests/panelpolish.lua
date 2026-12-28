local create=dofile("tests/client.lua")
local w=create("ROGUE",{fight="level",panelX="bad",panelY={},minimapAngle=0/0})
w.learned[1766],w.names[1766]=true,"Kick"
w.login()
local ns,db=w.ns,w.ns.db
local function press(key)
    local c=ns.panel.controls[key]
    assert(c,key)
    w.click(c)
end
local function idle()
    assert(not ns.minimap.scripts.OnUpdate)
    assert(not ns.panel.scripts.OnUpdate)
    if ns.quick then assert(not ns.quick.scripts.OnUpdate) end
    assert(w.forbiddenCalls+w.protectedOps==0)
end
assert(not ns.panel and not ns.quick and db.minimapAngle==315)
w.command("panel overview")
local p=ns.panel
assert(p:GetScale()==1 and p.point[4]+360<0)
assert(p.pool.art[1].texture==7002098)
assert(ns.PanelReadings():find("readable",1,true))
w.command("preview interrupt")
assert(db.unlocked and w.icon()==1766 and p.pool.art[1].texture==7001766)
w.command("preview pool")
assert(w.icon()==5171 and p.pool.art[1].texture==7005171)
w.command("panel appearance")
press("lock")
assert(not db.unlocked and not w.hud.mouse)
w.env.UIParent:SetSize(1280,720)
w.event("UI_SCALE_CHANGED")
local scale=p:GetScale()
assert(scale>0.7 and scale<1 and (p.point[4]+360)*scale<=-65)
p.scripts.OnDragStart(p)
p.cx,p.cy=(640+100)/scale,(360-25)/scale
p.scripts.OnDragStop(p)
assert(math.abs(db.panelX-100)<0.01 and math.abs(db.panelY+25)<0.01)
w.env.UIParent:SetSize(1920,1080)
w.event("UI_SCALE_CHANGED")
assert(p:GetScale()==1 and math.abs(p.point[4]-100)<0.01)
w.command("panel reset")
assert(db.panelX==nil and p.page=="home" and p.point[4]+p.width/2<0)
w.env.UIParent:SetSize(640,440)
w.event("UI_SCALE_CHANGED")
assert(p:GetHeight()*p:GetScale()<=440 and p:GetWidth()*p:GetScale()<=640)
w.command("panel profiles")
p.nameBox:SetText("invalid profile")
press("save")
assert(not db.profiles and p.profileNotice)
w.command("panel rotation")
for i=1,7 do press("thresholdPlus") press("marginPlus") end
assert(db.threshold==4 and db.margin==0.6)
for i=1,7 do press("thresholdMinus") press("marginMinus") end
assert(db.threshold==2 and db.margin==0.1)
w.command("panel appearance")
for i=1,20 do press("scalePlus") press("sizePlus") end
assert(db.scale==150 and db.size==100)
w.command("panel overview")
press("reset")
assert(db.x==0 and db.y==-90 and db.size==100 and db.scale==150)
w.click(ns.minimap,"RightButton")
local q=ns.quick
assert(q:IsShown())
w.click(q.controls.panel)
-- Populate every pool before the repeated-open stress run.
local function visit()
    press("more")
    for _,title in ipairs(ns.L.panelTabs) do w.click(p.tabs[title:lower()]) end
    w.click(ns.minimap,"RightButton")
    w.click(q.controls.panel)
    idle()
end
visit()
local frames,textures,labels,scans,reads,timers=#w.frames,#w.textures,#w.labels,w.scans,w.queries,w.timersCreated
for i=1,100 do visit() end
assert(#w.frames==frames and #w.textures==textures and #w.labels==labels)
assert(scans==w.scans and reads==w.queries and timers==w.timersCreated)
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
assert(not p:IsShown() and not q:IsShown())
w.event("PLAYER_LEAVING_WORLD")
idle()
print("Panel fit, learned preview, bounds and 100 navigation cycles passed with stable widget, query and timer counts")

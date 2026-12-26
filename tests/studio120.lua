-- Tour all 12.0 windows with a clean character and simulated combat.
local w=dofile("tests/client.lua")("ROGUE",{fight="level",levelDirect=true})
w.login()
local ns=w.ns
local v=ns.virtuoso
local function show(cmd,page)
    w.command(cmd)
    local p=ns.studio
    assert(p and p:IsVisible() and p.page==page,cmd.." "..tostring(p and p.page))
    for k,b in pairs(p.controls) do
        local a,t,anchor,x,y=b:GetPoint()
        assert(t==p and b:IsVisible() and x>=0 and y<=0 and x+b:GetWidth()<=p:GetWidth() and b:GetHeight()-y<=p:GetHeight(),k)
    end
end
local function click(k)
    w.click((assert(ns.studio.controls[k],k)))
    w.flush()
end
for i=1,2 do
    for k,page in pairs(ns.VirtuosoViews) do show(k,page) end
end
show("virtuoso","virtuosoView")
click("pairs")
assert(not ns.TrialSummary().configured)
click("toggle")
assert(ns.TrialSummary().enabled)
click("toggle")
assert(not ns.TrialSummary().enabled)
click("home")
click("memory")
assert(ns.db.keepTiming)
click("memory")
assert(not ns.db.keepTiming)
click("styles")
for _,name in ipairs({"accessible","ember","frost","classic"}) do
    click(name)
    assert(ns.db.vTheme==name)
end
local before=ns.db.motion
click("motion")
assert(ns.db.motion~=before)
w.command("theme arbitrary")
assert(ns.db.vTheme=="classic")
for i=1,15 do
    ns.VirtuosoFight({elapsed=12,rows={{key="strike",at=.1,energy=75,cp=1,reason="BUILD",actual="strike"},
        {key="evis",at=2,energy=40,cp=2,reason="SPEND",actual="strike"},{key="kick",at=4,reason="PREPARE"}}})
end
assert(#v.fights==15 and v.fights[1].matches==1 and v.fights[1].pooled==8)
show("timeline 1","timelineView")
click("cue2")
assert(v.index==2)
click("next")
click("pair")
assert(v.index==3 and v.pair==2)
click("previous")
assert(v.index==2)
show("encounters","bossView")
for i=1,24 do click("next") end
assert(v.bossPage.page==22)
show("upgrades","arsenalView")
for _,k in ipairs({"ench","poisons","ranks","gear"}) do click(k) end
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
assert(not ns.studio:IsVisible())
for k in pairs(ns.VirtuosoViews) do w.command(k) end
assert(not ns.studio:IsVisible())
w.event("ADDON_RESTRICTION_STATE_CHANGED")
assert(#ns.virtuoso.fights==0 and w.forbiddenCalls==0 and w.protectedOps==0)
print("Virtuoso studio passed all page tours, settings, trial buttons, timeline selection and combat locks.")

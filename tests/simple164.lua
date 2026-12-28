-- Exercise the real recycled controls with a character saved before 16.4.
local create=dofile("tests/client.lua")
local function checkLayout(p,expected)
    local seen={}
    for _,b in pairs(p.controls) do
        assert(b:IsVisible() and b.action and b.hint and #b.hint>18)
        local _,parent,_,x,y=b:GetPoint()
        local r={x,-y,x+b.width,-y+b.height}
        assert(parent==p and x>=0 and y<=0 and r[3]<=p.width and r[4]<=p.height)
        for _,s in ipairs(seen) do
            assert(r[3]<=s[1] or r[1]>=s[3] or r[4]<=s[2] or r[2]>=s[4],"overlap")
        end
        seen[#seen+1]=r
    end
    assert(#seen==expected and #seen==p.pool.button.used,#seen)
    for _,tab in pairs(p.tabs or {}) do assert(not tab:IsVisible()) end
    for j=expected+1,#p.pool.button do
        local b=p.pool.button[j]
        assert(not b:IsShown() and not b.action and not b.hint)
    end
    assert(p.controls.pack.caption:GetText()=="Multiple enemies" and p.controls.pack.width>=145)
end
local function label(w,p,text)
    for _,t in ipairs(w.labels) do
        if t.parent==p and t:IsVisible() and t:GetText()==text then return true end
    end
end
local saved={fight="level",preset="pack",packStrategy="finish",autoMode=true,burst=true}
local w=create("ROGUE",saved)
w.login()
local n=w.ns
local db=n.db
assert(w.version=="17.0.0" and n.ReportModeLabel("Pack")=="Multiple enemies")
assert(w.env.BINDING_NAME_SINISTERTEMPO_PACK=="Multiple enemies preset")
w.click(n.minimap)
local p=n.panel
local function click(key) assert(p.controls[key],key) w.click(p.controls[key]) end
assert(p.page=="home" and not p.art:IsVisible() and not p.nameBox:IsVisible())
checkLayout(p,7)
local function checkSaved(view,name,selected)
    local b=view.controls.resume
    assert(b.caption:GetText()==name and b.hintTitle==name and b.action=="resume")
    assert(b.active==selected and b.hint:find(name,1,true) and not b.hint:find("Normal",1,true))
    if view.page=="home" and not selected then assert(label(w,view,n.L.homeUI.saved:format(name))) end
end
assert(p.controls.pack.active and db.preset=="pack" and n.RotationConfig().strategy=="finish")
checkSaved(p,"Leveling",false)
click("resume")
assert(db.preset=="normal" and db.fight=="level" and db.autoMode and db.burst)
checkSaved(p,"Leveling",true)
assert(w.logs[#w.logs]:find("Leveling",1,true))
checkLayout(p,8)
for _,f in ipairs({"long","short","level"}) do
    assert(p.controls.fight.caption:GetText()=="Switch to "..n.L[f])
    assert(p.controls.fight.hintDetail:find(n.L[f],1,true))
    click("fight")
    assert(db.fight==f)
    checkSaved(p,n.L[f],true)
    click("boss")
    checkSaved(p,n.L[f],false)
    click("resume")
    checkSaved(p,n.L[f],true)
end
click("boss")
assert(db.preset=="boss" and not p.controls.fight and db.fight=="level")
click("pack")
assert(db.preset=="pack" and db.packStrategy=="finish" and db.autoMode)
w.command("hold on")
assert(label(w,p,n.L.homeUI.bladeHeld))
w.command("hold off")
w.command("blade off")
assert(label(w,p,n.L.homeUI.bladeOff))
w.command("blade on")
click("unlocked")
assert(db.unlocked and label(w,p,n.L.homeUI.drag))
click("unlocked")
assert(not db.unlocked)
click("enabled")
checkLayout(p,6)
assert(not db.enabled and not p.controls.unlocked)
click("enabled")
click("more")
assert(p.page=="overview" and p.art:IsVisible() and p.controls.pack.active)
for _,tab in pairs(p.tabs) do assert(tab:IsVisible()) end
w.click(p.tabs.insights)
assert(p.controls.filterPack.caption:GetText()==n.L.pack)
w.click(p.tabs.profiles)
assert(p.nameBox:IsVisible())
p.nameBox:SetText("pack")
click("save")
assert(db.profiles.pack.preset=="pack")
click("simple")
assert(p.page=="home" and not p.nameBox:IsVisible())
checkLayout(p,7)
w.click(n.minimap,"RightButton")
local q=n.quick
assert(q:IsShown() and not p:IsShown())
checkLayout(q,6)
checkSaved(q,"Leveling",false)
for _,f in ipairs({"short","long"}) do
    w.command(f)
    checkSaved(q,n.L[f],true)
    w.click(q.controls.pack)
    checkSaved(q,n.L[f],false)
    w.click(q.controls.resume)
    assert(db.fight==f and db.preset=="normal")
end
w.command("profile load pack")
checkSaved(q,"Leveling",false)
w.click(q.controls.resume)
assert(db.preset=="normal" and db.fight=="level")
w.click(q.controls.boss)
assert(db.preset=="boss")
w.click(q.controls.pack)
assert(db.preset=="pack" and q.controls.pack.active)
w.click(q.controls.panel)
assert(p:IsShown() and p.page=="home" and not q:IsShown())
w.env.UIParent:SetSize(448,320)
w.event("UI_SCALE_CHANGED")
for _,cmd in ipairs({"panel advanced","panel","panel diagnostics","ui"}) do
    w.command(cmd)
    assert(p:GetWidth()*p:GetScale()<=448 and p:GetHeight()*p:GetScale()<=320)
end
assert(p.page=="home")
w.command("resume")
w.command("pack")
assert(n.ModeLabel()=="Multiple enemies" and db.preset=="pack")
local tip=w.env.GameTooltip
p.controls.pack.scripts.OnEnter(p.controls.pack)
assert(tip:IsShown())
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
assert(not p:IsShown() and not q:IsShown() and not tip:IsShown())
assert(w.protectedOps+w.forbiddenCalls==0)
local again=create("ROGUE",db)
again.login()
again.command("panel")
assert(again.ns.panel.controls.pack.active and again.ns.db.packStrategy=="finish")
assert(again.ns.panel.controls.resume.caption:GetText()=="Leveling")
assert(again.ns.db.profiles.pack.preset=="pack")
print("Simple panel, Quick settings, Multiple enemies, legacy profiles, combat and navigation passed.")

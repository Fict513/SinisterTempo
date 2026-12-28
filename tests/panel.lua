-- Exercise the actual widget scripts and slash commands through the offline client.
local create=dofile("tests/client.lua")
local function login(config)
    local w=create("ROGUE",config)
    w.learned[1766],w.names[1766],w.cost[1766]=true,"Kick",25
    w.login()
    return w
end
local function visible(frame) return frame and frame:IsVisible() end
local function combat(w,active)
    w.combat=active
    w.event(active and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
local function safe(w) assert(w.protectedOps+w.forbiddenCalls==0) end
local function layout(window)
    -- All interactive controls use TOPLEFT offsets in the window's coordinate space.
    for key,button in pairs(window.controls) do
        local point,parent,anchor,x,y=button:GetPoint()
        assert(visible(button) and parent==window and point=="TOPLEFT" and anchor=="TOPLEFT",key)
        assert(x>=0 and y<=0 and x+button.width<=window.width and button.height-y<=window.height,key)
    end
end

local other=create("WARLOCK")
other.login()
assert(not other.ns.minimap and not other.ns.panel and not other.ns.quick)
local absent=create()
absent.env.Minimap=nil
absent.login()
absent.command("minimap reset")
assert(not absent.ns.minimap and absent.icon()==1752)
safe(absent)

local w=login({minimapHidden="bad",minimapAngle={}})
local ns,map=w.ns,w.env.Minimap
local b,db=ns.minimap,ns.db
assert(visible(b) and not visible(ns.panel) and not visible(ns.quick))
local original=db.minimapAngle
assert(original==315 and not db.minimapHidden)
b.scripts.OnEnter(b)
assert(visible(w.env.GameTooltip) and w.env.GameTooltip:IsOwned(b))
assert(w.env.GameTooltip.lines[1]=="Sinister Tempo")
b.scripts.OnLeave(b)
assert(not visible(w.env.GameTooltip))

-- Screen coordinates must be converted to the scaled map's coordinates.
map:SetScale(0.8)
local x,y=map:GetCenter()
w.cursorX,w.cursorY=(x+100)*map:GetEffectiveScale(),y*map:GetEffectiveScale()
assert(b.dragButtons[1]=="LeftButton")
b.scripts.OnDragStart(b,"LeftButton")
w.update(0.1)
assert(b.point[4]>0 and math.abs(b.point[5])<0.01)
w.cursorX=w.secret
w.update(0.1)
assert(db.minimapAngle==0)
w.cursorX,w.cursorY=x*map:GetEffectiveScale(),(y+100)*map:GetEffectiveScale()
w.update(0.1)
b.scripts.OnDragStop(b)
assert(not b.scripts.OnUpdate and math.abs(b.point[4])<0.01 and b.point[5]>0)
assert(math.abs(db.minimapAngle-90)<0.01)
w.command("minimap hide")
assert(not visible(b) and db.minimapHidden)
safe(w)
local saved=login(db)
assert(not visible(saved.ns.minimap) and saved.ns.db.minimapAngle==90)
saved.command("minimap show")
assert(visible(saved.ns.minimap) and not saved.ns.db.minimapHidden)
saved.env.GetMinimapShape=function() return "SQUARE" end
saved.command("minimap reset")
assert(saved.ns.db.minimapAngle==original)
local sb=saved.ns.minimap
assert(math.abs(sb.point[4]-76)<0.01 and math.abs(sb.point[5]+76)<0.01)
sb.scripts.OnDragStart(sb,"LeftButton")
assert(sb.scripts.OnUpdate)
combat(saved,true)
assert(not sb.scripts.OnUpdate)
sb.scripts.OnDragStart(sb,"LeftButton")
assert(not sb.scripts.OnUpdate)
safe(saved)

w=login()
ns,b,db=w.ns,w.ns.minimap,w.ns.db
w.shift=true
w.click(b)
assert(not db.enabled and not visible(w.hud) and not visible(ns.panel))
w.click(b)
assert(db.enabled and w.icon()==1752)
w.shift=false
w.click(b)
local p=ns.panel
assert(visible(p) and p.page=="home")
w.click(p.controls.more)
assert(visible(p) and p.page=="overview")
local function press(key)
    assert(p.controls[key],p.page.." missing "..key)
    w.click(p.controls[key])
end
local function tab(key)
    w.click(p.tabs[key])
    assert(visible(p) and p.page==key and p.tabs[key].active,key)
    layout(p)
end
local function pageText()
    local values={}
    for _,label in ipairs(w.labels) do
        if label.parent==p and visible(label) then values[#values+1]=label:GetText() end
    end
    return table.concat(values," ")
end
assert(w.env.SinisterTempoPanel==p and w.env.UISpecialFrames[1]=="SinisterTempoPanel")
p.scripts.OnDragStart(p,"LeftButton")
assert(p.moving)
p.cx,p.cy=1005,480
p.scripts.OnDragStop(p)
assert(not p.moving and db.panelX==45 and db.panelY==-60)
assert(p.point[4]==45 and p.point[5]==-60 and db.x==0 and db.y==-90)
local pages={"rotation","cooldowns","appearance","insights","replay","profiles","diagnostics","overview"}
for _,key in ipairs(pages) do tab(key) end
local count=#w.frames
for _,key in ipairs(pages) do tab(key) end
assert(#w.frames==count,"revisiting tabs allocated new frames")
tab("cooldowns")
assert(db.survival and pageText():find("Leveling survival",1,true))
press("survival")
assert(not db.survival)
press("survival")
assert(db.survival)
tab("overview")
w.command("strategy pack finish")
press("pack")
assert(db.preset=="pack" and p.controls.pack.active)
assert(p.controls.strategy.caption:GetText()==ns.L.strategy_finish)
press("strategy")
assert(db.packStrategy=="balanced" and db.strategy=="balanced")
press("strategy")
assert(db.packStrategy=="cleave" and db.strategy=="balanced")
press("boss")
assert(db.preset=="boss" and p.controls.strategy.caption:GetText()==ns.L.strategy_balanced)
press("strategy")
assert(db.bossStrategy=="inherit" and db.strategy=="cleave")
press("resume")
assert(db.preset=="normal")
press("burst")
assert(db.burst)
press("kick")
assert(db.kick)
press("hold")
assert(ns.RotationConfig().held and not db.held)
w.command("hold off")
press("unlocked")
assert(db.unlocked and w.hud.mouse)
combat(w,true)
assert(not visible(p) and not db.unlocked and not w.hud.mouse)
w.click(b)
w.click(b,"RightButton")
w.command("panel rotation")
w.command("minimap hide")
assert(not visible(p) and not visible(ns.quick) and visible(b))
combat(w,false)

w.command("panel rotation")
assert(visible(p) and p.page=="rotation")
press("thresholdPlus")
assert(db.threshold==4)
press("marginMinus")
assert(db.margin==0.2)
tab("appearance")
for _,setting in ipairs({"urgency","keyhints"}) do
    assert(not db[setting])
    press(setting)
    assert(db[setting])
    press(setting)
    assert(not db[setting])
end
press("sizePlus")
assert(db.size==66 and w.hud.width==66)
press("style")
assert(db.style=="clean" and visible(w.hud.regions.BORDER))
press("resources")
assert(not db.resources and not visible(w.bars[6]))
press("minimap")
assert(not visible(b) and db.minimapHidden)
press("minimap")
assert(visible(b) and not db.minimapHidden)
tab("profiles")
local box=p.nameBox
assert(visible(box) and not box.autoFocus)
box:SetText("Trial")
press("save")
assert(db.profiles.trial.threshold==4)
w.command("threshold 2")
assert(db.threshold==2)
box:SetText("trial")
press("load")
assert(db.threshold==4)
w.command("threshold 3")
press("save")
assert(p.pending=="overwrite trial" and db.profiles.trial.threshold==4)
press("save")
assert(not p.pending and db.profiles.trial.threshold==3)
press("delete")
assert(p.pending=="delete trial" and db.profiles.trial)
tab("overview")
assert(not p.pending and not visible(box))
tab("profiles")
press("profile1")
assert(box:GetText()=="trial")
press("delete")
assert(db.profiles.trial)
press("delete")
assert(not p.pending and not db.profiles.trial and not p.controls.profile1)
for i=1,7 do
    box:SetText("alpha"..i)
    press("save")
end
press("next")
press("profile1")
assert(box:GetText()=="alpha7" and not p.controls.profile2)
press("previous")
press("profile6")
assert(box:GetText()=="alpha6")

w.click(b,"RightButton")
local q=ns.quick
assert(visible(q) and not visible(p))
layout(q)
w.click(q.controls.pack)
assert(db.preset=="pack" and q.controls.pack.active)
assert(not q.controls.strategy and db.packStrategy=="cleave" and db.strategy=="cleave")
w.click(q.controls.enabled)
assert(not db.enabled and not visible(w.hud))
w.click(q.controls.enabled)
assert(db.enabled and visible(w.hud))
w.click(q.controls.panel)
assert(not visible(q) and p.page=="home")
press("more")
press("strategy")
assert(db.packStrategy=="finish" and db.strategy=="cleave")
tab("appearance")
press("minimap")
assert(not visible(q) and not visible(b))
w.command("minimap show")
tab("insights")
assert(not visible(q) and visible(p) and p.page=="insights")
w.click(b,"RightButton")
w.click(q.controls.panel)
assert(visible(p) and not visible(q))
w.click(b,"RightButton")
assert(visible(q) and not visible(p))
combat(w,true)
assert(not visible(q))
combat(w,false)
safe(w)

-- Session covers all modes, including unreadable data and mixed setups.
w=login({preset="boss",saveHistory=true})
ns=w.ns
w.command("panel insights")
p=ns.panel
assert(pageText():find("No comparable fights",1,true))
press("filterSession")
assert(pageText():find("No completed fights",1,true))
for i=1,12 do
    w.energy,w.cp,w.expires=100,1,w.time+60
    w.secretPowers,w.hiddenBuff=i==12,i==12
    combat(w,true)
    w.step(5)
    if i==11 then w.command("pack") end
    w.energy=70
    w.event("UNIT_POWER_UPDATE","player")
    w.step(45)
    combat(w,false)
end
w.secretPowers,w.hiddenBuff=false,false
w.command("panel insights")
local powers,queries=w.powers,w.queries
press("filterSession")
assert(pageText():find("Latest 10 of 12 fights",1,true))
assert(pageText():find("Mixed",1,true) and pageText():find("—",1,true))
press("filterBoss")
assert(p.controls.filterBoss.active and pageText():find("10.0%",1,true))
local logs=#w.logs
press("report")
assert(#w.logs>logs and table.concat(w.logs," ",logs+1):find("Boss",1,true))
press("filterLeveling")
assert(not p.controls.report and pageText():find("No comparable fights",1,true))
press("filterCurrent")
assert(ns.db.preset=="pack" and w.powers==powers and w.queries==queries)
press("filterSession")
w.command("clear")
assert(pageText():find("No completed fights",1,true))
tab("diagnostics")
assert(pageText():find("Sinister Strike",1,true))
w.learned={}
w.event("SPELLS_CHANGED")
assert(not pageText():find("Sinister Strike",1,true))
tab("overview")
assert(pageText():find("Waiting for learned spell icons",1,true))
w.learned[1752]=true
w.event("SPELLS_CHANGED")
assert(pageText():find("Sinister Strike",1,true) and p.pool.art[1].texture==7001752)
safe(w)

-- Record a real pull in the simulator so the replay buttons have data.
w=login({preset="boss",kick=true})
ns=w.ns
w.expires,w.cp,w.energy=w.time+50,1,100
combat(w,true)
w.step(2)
w.expires,w.energy=nil,70
w.event("UNIT_AURA","player")
w.step(1)
combat(w,false)
w.command("panel replay")
p=ns.panel
assert(visible(p) and p.page=="replay")
layout(p)
press("step1")
assert(ns.replayStep==1)
press("cap")
assert(ns.replayStep=="cap" and w.bars[6].value==100)
press("drop1")
assert(ns.replayStep=="drop 1")
combat(w,true)
assert(not ns.replayStep and not visible(p))
safe(w)

-- Pool first, then interrupt an enemy cast before the fight ends.
w=login({preset="boss",kick=true})
ns=w.ns
w.expires,w.cp,w.energy=w.time+6.5,5,35
combat(w,true)
w.step(3)
w.targetCast,w.noKick,w.castEndMs="Heal",false,(w.time+1)*1000
w.event("UNIT_SPELLCAST_START","target")
w.step(1.1)
w.targetCast,w.expires=nil,w.time+50
w.event("UNIT_SPELLCAST_STOP","target")
combat(w,false)
w.command("panel replay")
p=ns.panel
layout(p)
press("pool")
assert(ns.replayStep=="pool" and w.icon()==5171)
press("kick")
assert(ns.replayStep=="kick" and w.icon()==1766)
press("off")
assert(not ns.replayStep)
safe(w)
print("Minimap, panel navigation, quick actions, combat, profiles and replay controls passed")

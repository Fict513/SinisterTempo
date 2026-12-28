-- Drive the real UI scripts. Hover must be informative, passive and scoped to
-- the current owner even if the window reuses a button for another purpose.
local create=dofile("tests/client.lua")
local total=0
local function tour(locale,full)
    local w=create("ROGUE",{},nil,function(_,e) e.GetLocale=function() return locale end end)
    w.learned[1766],w.names[1766],w.cost[1766]=true,"Kick",25
    w.login()
    local ns,tip=w.ns,w.env.GameTooltip
    local views,distinct={},{}
    local function hover(b,key,keep)
        assert(b and b:IsVisible(),key)
        assert(b.hint and #b.hint>18 and b.hint~=b.hintTitle,key.." needs a description")
        local q,t,f,p=w.queries,w.timersCreated,#w.frames,w.powers
        b.scripts.OnEnter(b)
        assert(tip:IsShown() and tip:IsOwned(b) and tip.anchor=="ANCHOR_RIGHT",key)
        local text=table.concat(tip.lines," ")
        assert(text:find(b.hint,1,true) and not text:find("%%[ds]"),text)
        if b.hintDetail then assert(text:find(b.hintDetail,1,true),text) end
        assert(w.queries==q and w.timersCreated==t and #w.frames==f and w.powers==p)
        if not keep then b.scripts.OnLeave(b) assert(not tip:IsShown(),key) end
        distinct[b.hint]=true
        total=total+1
        return text
    end
    local function inspect(p)
        local page=p.page or "quick"
        for k,b in pairs(p.controls) do hover(b,page.."/"..k) end
        for k,b in pairs(p.tabs or {}) do if b:IsVisible() then hover(b,"tab/"..k) end end
        for j=p.pool.button.used+1,#p.pool.button do
            local b=p.pool.button[j]
            assert(not b:IsShown() and not b.action and not b.hint and not b.hintTitle and not b.hintDetail)
        end
        local box=p.nameBox or p.box
        if box and box:IsVisible() then hover(box,page.."/box") end
    end
    ns.OpenPanel()
    inspect(ns.panel)
    w.click(ns.panel.controls.pack)
    inspect(ns.panel)
    w.click(ns.panel.controls.resume)
    ns.ToggleQuick()
    inspect(ns.quick)
    hover(ns.quick.controls.panel,"quick",true)
    ns.ToggleQuick()
    assert(not tip:IsShown())
    for _,name in ipairs(ns.L.panelTabs) do
        ns.OpenPanel(name:lower())
        inspect(ns.panel)
    end
    ns.OpenStudio("dashboard")
    local p=ns.studio
    local count=0
    local function open(view)
        if views[view] then return end
        views[view]=true
        count=count+1
        p.page,p.draft,p.notice,p.preview=view,nil,nil,nil
        ns.RefreshStudio()
        inspect(p)
    end
    for _,k in ipairs({"sessionView","reviewView","gearView","setupView","shareView","apexView","labView","ghostView","reportView"}) do open(k) end
    for _,group in ipairs({ns.VirtuosoViews,ns.MaestroViews,ns.EncoreViews,ns.AtriumViews,ns.DeckViews}) do
        for _,view in pairs(group) do open(view) end
    end
    assert(count==54,count)
    local n=0
    for _ in pairs(distinct) do n=n+1 end
    assert(n>220,n)
    assert(w.protectedOps+w.forbiddenCalls==0)
    if not full then return end

    ns.OpenStudio("wizard")
    local previous
    for j=1,4 do
        inspect(p)
        local text=hover(p.controls.pick1,"wizard")
        assert(text~=previous)
        previous=text
        if j<4 then w.click(p.controls.forward) end
    end
    assert(hover(p.controls.forward,"apply"):find("Normal"))
    ns.OpenStudio("composer")
    for j=1,3 do inspect(p) w.click(p.controls.mixPage) end
    ns.OpenStudio("export")
    assert(hover(p.box,"profile",true):find("paste"))
    ns.OpenStudio("reportcode")
    assert(not tip:IsShown() and hover(p.box,"report"):find("report"))
    ns.OpenStudio("export")
    w.click(p.controls.validate)
    assert(hover(p.controls.apply,"import"):find("icon position"))
    ns.OpenStudio("sounds")
    assert(hover(p.controls.listenrisk,"muted"):find("Enable"))
    w.click(p.controls.sMaster)
    assert(hover(p.controls.listenrisk,"audible"):find("Play"))
    ns.OpenStudio("armory")
    assert(hover(p.controls.tipToggle,"item"):find("item"))
    w.click(p.controls.tipToggle)
    assert(hover(p.controls.tipToggle,"item off"):find("clear"))
    ns.OpenStudio("dashboard")
    w.click(p.controls.reviewView)
    assert(hover(p.controls.save,"history"):find("summaries"))
    ns.OpenPanel("profiles")
    p=ns.panel
    for i=1,7 do p.nameBox:SetText("sample"..i) w.click(p.controls.save) end
    inspect(p)
    w.click(p.controls.profile1)
    assert(hover(p.controls.save,"save"):find("Save"))
    w.click(p.controls.save)
    assert(hover(p.controls.save,"confirm"):find("again"))
    w.click(p.controls.delete)
    assert(hover(p.controls.delete,"confirm"):find("permanently"))
    assert(ns.db.profiles.sample1)
    local recycled=p.controls.delete
    hover(recycled,"old",true)
    ns.OpenPanel("rotation")
    assert(not tip:IsShown())
    assert(hover(p.controls.thresholdPlus,"plus"):find("4 CP"))
    w.click(p.controls.thresholdPlus)
    assert(hover(p.controls.thresholdPlus,"maximum"):find("maximum"))
    local first=hover(p.controls.strategy,"strategy")
    w.click(p.controls.strategy)
    assert(hover(p.controls.strategy,"strategy")~=first)
    local b=p.controls.marginPlus
    hover(b,"other owner",true)
    tip:SetOwner(ns.minimap,"ANCHOR_LEFT") tip:Show()
    b.scripts.OnLeave(b)
    assert(tip:IsShown() and tip:IsOwned(ns.minimap))
    tip:Hide()
    w.env.GameTooltip=nil
    b.scripts.OnEnter(b) b.scripts.OnLeave(b)
    w.env.GameTooltip=tip
    for _,v in ipairs({true,w.secret,w.denied}) do
        tip.IsForbidden=function() return v end
        b.scripts.OnEnter(b) assert(not tip:IsShown()) b.scripts.OnLeave(b)
    end
    tip.IsForbidden=nil
    hover(b,"close",true)
    p:Hide() assert(not tip:IsShown())
    w.command("arrange")
    for _,handle in ipairs(ns.handles) do hover(handle,"arrange") end
    ns.EndArrange()
    w.command("unlock") hover(w.hud,"drag",true)
    w.command("lock") assert(not tip:IsShown() and not w.hud.mouse and not w.hud.hint)
    w.command("practice timing")
    assert(hover(w.hud,"practice",true):find("Right%-click"))
    w.hud.scripts.OnMouseDown(w.hud,"RightButton")
    assert(not tip:IsShown() and not w.hud.mouse)
    ns.OpenStudio("cadence")
    hover(ns.studio.controls.cadShadow,"combat",true)
    w.combat=true w.event("PLAYER_REGEN_DISABLED")
    assert(not tip:IsShown() and not ns.studio:IsShown() and not w.hud.mouse)
    assert(w.protectedOps+w.forbiddenCalls==0)
end
for _,locale in ipairs({"enUS","frFR","deDE","nbNO"}) do tour(locale,locale=="enUS") end
print("Interface help passed "..total.." hover checks across simple and Quick settings, eight tabs and 54 Studio pages in four locales.")

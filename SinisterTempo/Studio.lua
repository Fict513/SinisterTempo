local _,ns=...
local L,ui=ns.L,ns.ui
local fmt=string.format
-- Optional locale packs register overrides before Studio.lua. Missing keys
-- use the default label. Never translate slash tokens or exported data.
local locale=GetLocale and GetLocale() or "enUS"
local labels={virtuosoView="Virtuoso",apexView="Apex",dashboard="Dashboard",sessionView="Session",reviewView="Training",gearView="Equipment",setupView="Setup",
    shareView="Profiles",focusView="Next practice",closeView="Close",applyView="Apply",prevView="Back",nextView="Next"}
local translations={
    deDE={dashboard="Übersicht",sessionView="Sitzung",reviewView="Training",gearView="Ausrüstung",setupView="Einrichtung",
        shareView="Profile",focusView="Nächste Übung",applyView="Übernehmen",prevView="Zurück",nextView="Weiter"},
    frFR={dashboard="Tableau de bord",sessionView="Session",reviewView="Entraînement",gearView="Équipement",
        setupView="Réglages",shareView="Profils",applyView="Appliquer",prevView="Retour",nextView="Suite"}
}
for k,v in pairs(labels) do L[k]=translations[locale] and translations[locale][k] or v end
if ns.locales and ns.locales[locale] then
    for k,v in pairs(ns.locales[locale]) do if type(L[k])=="string" and type(v)=="string" then L[k]=v end end
end

-- Fixed-order, data-only profile. All fields pass the same validation as
-- a local profile. No Lua, names, history, bindings or character identity.
local bits={"cleave","burst","dagger","assist","resources","blade","rush","cold","kick","summary",
    "poisonReminder","adaptive","autoFinish","levelDirect","coach","trainer","motion","smooth","highlights","marker",
    "timers","urgency","keyhints","prediction","kickPredict","healSound","survival","warning","contrast"}
local enums={"preset","fight","strategy","bossStrategy","packStrategy","levelStrategy","layoutMode","goal","opener","style","levelKick"}
local numbers={"threshold","margin","opacity","idleopacity","scale","size","x","y"}
function ns.ExportSettings()
    local v=ns.ProfileSnapshot(ns.db)
    if not v then return end
    local a={"st10"}
    local b={}
    for i,k in ipairs(bits) do b[i]=v[k] and "1" or "0" end
    a[2]=table.concat(b)
    for _,k in ipairs(enums) do a[#a+1]=v[k]:lower() end
    for _,k in ipairs(numbers) do a[#a+1]=k=="margin" and math.floor(v[k]*10+.5) or v[k] end
    return table.concat(a,".")
end
function ns.ReadSettings(code)
    if type(code)~="string" or #code>240 or code:find("[^%w%.%-]") or code:find("%.%.") or code:sub(-1)=="." then return end
    local a,v={},{}
    for x in code:gmatch("[^.]+") do a[#a+1]=x end
    if #a~=2+#enums+#numbers or a[1]~="st10" or code:sub(1,5)~="st10." or #a[2]~=#bits or a[2]:find("[^01]") then return end
    for i,k in ipairs(bits) do v[k]=a[2]:sub(i,i)=="1" end
    for i,k in ipairs(enums) do
        local item=a[i+2]
        for _,value in ipairs(ns.choices[k]) do if value:lower()==item then v[k]=value end end
        if not v[k] then return end
    end
    for i,k in ipairs(numbers) do
        local str=a[i+2+#enums]
        if #str>5 or not str:match("^%-?%d+$") then return end
        v[k]=tonumber(str)/(k=="margin" and 10 or 1)
    end
    return ns.ProfileSnapshot(v)
end

local function pct(n,d) return ns.Percent(n,d) end
local function mean(n,d) return d>0 and fmt("%.2fs",n/d) or "—" end
local text,rect,button=ui.text,ui.rect,ui.button
local pages={}
local tabs={"virtuosoView","sessionView","reviewView","gearView","apexView","setupView","shareView"}
local function tile(p,i,title,big,note,n,d)
    local x=24+((i-1)%3)*226
    local y=i>3 and 230 or 125
    rect(p,x,y,214,94,"dark")
    rect(p,x,y,3,94,i==1 and "amber" or "edge")
    text(p,x+15,y+7,190,title,"muted",13)
    text(p,x+15,y+28,184,big,"white",24,32)
    text(p,x+15,y+59,192,note,"gold",12)
    if n and d and d>0 then
        rect(p,x+15,y+84,184,3,"line")
        rect(p,x+15,y+84,math.min(184,math.floor(n*184/d+.5)),3,i==3 and "blue" or "green")
    end
end
local function focus(p,r)
    text(p,25,338,653,L.focusView,"gold",15)
    text(p,25,365,655,ns.ScoreTip(r),"white",14,40)
end
local function events(n,d) return fmt("%d / %d",n,d) end
function pages.sessionView(p)
    local r,c=ns.ScoreSnapshot(),ns.CycleStats()
    tile(p,1,"Matched suggestions",pct(r.followed,r.casts),events(r.followed,r.casts).." casts",r.followed,r.casts)
    tile(p,2,"Next cue agreement",pct(r.agreed,r.tested),events(r.agreed,r.tested).." confirmed",r.agreed,r.tested)
    tile(p,3,"Forecast coverage",pct(r.shown,r.available),events(r.shown,r.available).." modeled casts",r.shown,r.available)
    tile(p,4,"Average kill",mean(r.killTime,r.kills),r.kills.." complete kills")
    tile(p,5,"Between pulls",mean(c.gap,c.returns),c.returns.." quick returns")
    tile(p,6,"Kick responses",pct(r.kicks,r.ready),events(r.kicks,r.ready).." ready cues",r.kicks,r.ready)
    focus(p,r)
    button(p,"detail",24,428,156,"Two pulls","momentum")
    button(p,"trials",190,428,156,"Compare","trials")
    button(p,"xp",356,428,156,"XP pace","xp")
    button(p,"check",522,428,159,"Diagnostics","diagnostics")
end
function pages.reviewView(p)
    local r=ns.ScoreSnapshot()
    tile(p,1,"Response time",mean(r.react,r.samples),r.samples.." timed matches")
    tile(p,2,"Energy below cap",pct(math.max(0,r.seen-r.cap),r.seen),fmt("%.1fs capped mid-fight",r.cap))
    tile(p,3,"Builders at 5 CP",tostring(r.overcap),r.builders.." observed builders")
    tile(p,4,"Delay estimate",r.late>0 and fmt("~%.0f dmg",r.lost) or "—",r.late.." late capped attacks")
    tile(p,5,"Wasted Energy estimate",r.late>0 and fmt("~%.1f",r.avoidable) or "—","Late capped attacks only")
    tile(p,6,"Time in fights",fmt("%.1fs",r.time),r.fights.." completed fights")
    focus(p,r)
    button(p,"replay",24,428,156,"Replay",function() p:Hide() ns.Command("replay") end)
    button(p,"practice",190,428,156,"Kick practice",function() p:Hide() ns.Command("practice") end)
    button(p,"scores",356,428,156,"Details","scores")
    button(p,"save",522,428,159,ns.db.saveHistory and "History on" or "History off",
        function() ns.SetHistorySaving(not ns.db.saveHistory) ns.RefreshStudio() end,ns.db.saveHistory,
        nil,"Store up to 60 Momentum summaries and 30 fight summaries per character.")
end
function pages.gearView(p)
    local b=ns.book or {}
    local a,old=ns.ScoreHistory()
    local poison,total,n=ns.PoisonTotals()
    tile(p,1,"Main hand",b.weaponID and "#"..b.weaponID or "—",
        b.hasDagger==nil and "Unknown" or b.hasDagger and "Dagger" or "Non-dagger")
    tile(p,2,"Off hand",b.offhandID and "#"..b.offhandID or "—",b.flash and "Flash of Steel "..b.flash or "Flash rank unknown")
    tile(p,3,"Poison share",pct(poison,total),n.." matched meter fights")
    tile(p,4,"Previous five",old.fights==5 and pct(old.followed,old.casts) or "—",old.fights.." saved fights")
    tile(p,5,"Latest five",a.fights==5 and pct(a.followed,a.casts) or "—",a.fights.." saved fights")
    tile(p,6,"Gear response",a.samples>=4 and mean(a.react,a.samples) or "—",a.samples.." recent samples")
    text(p,24,341,646,"Equipment history","gold",15)
    text(p,24,368,660,"Recent cast matches for this weapon pair and learned ranks. Poison share uses recognized damage in eligible meter fights since the last gear or talent reset.","muted",14,41)
    button(p,"tactics",24,428,156,"Upgrades","upgrades")
    button(p,"poisons",190,428,156,"Poisons","poisons")
    button(p,"supplies",356,428,156,"Bags","supplies")
    button(p,"outcomes",522,428,159,"Calibration","outcomes")
end
local steps={
    {"fight","Choose your usual encounter",{{"level","Leveling"},{"long","Dungeons"}},"Leveling uses direct damage. Dungeons plan for longer pulls."},
    {"dagger","Choose your builder",{{false,"Sinister Strike"},{true,"Dagger"}},"Check your main hand before choosing Backstab."},
    {"goal","Choose your goal",{{"xp","Leveling speed"},{"dps","Damage"},{"safe","Survival"}},"Your goal changes how the planner values recovery and reserves."},
    {"layoutMode","Choose your display",{{"minimal","Minimal"},{"predictive","Predictive"},{"advanced","Advanced"},{"training","Training"},{"momentum","Momentum"},{"apex","Apex"},{"compact","Compact"}},"Apex highlights changes and urgent cues. Compact shows brief warnings and XP pace."}
}
local function startWizard(p)
    p.stage=1
    p.draft=ns.ProfileSnapshot(ns.db)
    p.draft.fight=ns.db.fight=="level" and "level" or "long"
end
function pages.setupView(p)
    if not p.draft then startWizard(p) end
    local step=steps[p.stage]
    local d=p.draft
    for i=1,#steps do rect(p,24+(i-1)*166,131,157,4,i<=p.stage and "amber" or "line") end
    text(p,24,157,660,p.stage.." / 4     "..step[2],"white",21,36)
    local width=math.floor(664/#step[3])
    for i,choice in ipairs(step[3]) do
        local value=choice[1]
        button(p,"pick"..i,24+(i-1)*width,211,width-8,choice[2],function()
            d[step[1]]=value
            ns.RefreshStudio()
        end,d[step[1]]==value,nil,nil,40)
    end
    text(p,24,259,655,step[4],"muted",14,43)
    text(p,24,316,650,fmt("%s    ·    %s    ·    %s    ·    %s",d.fight=="level" and "Leveling" or "Dungeons",
        d.dagger and "Dagger" or "Strike",d.goal:upper(),L[d.layoutMode]),"gold",16)
    text(p,24,350,661,"Returns to Normal single target. Finisher threshold and cooldown permissions stay unchanged.","muted",14,45)
    if p.stage>1 then button(p,"back",24,428,151,L.prevView,function() p.stage=p.stage-1 ns.RefreshStudio() end) end
    button(p,"forward",501,428,180,p.stage==4 and L.applyView or L.nextView,function()
        if p.stage<4 then p.stage=p.stage+1 ns.RefreshStudio() return end
        local fresh=ns.ProfileSnapshot(ns.db)
        for _,k in ipairs({"dagger","fight","goal","layoutMode"}) do fresh[k]=d[k] end
        fresh.levelDirect,fresh.cleave,fresh.preset=d.fight=="level",false,"normal"
        if ns.ApplyProfile(fresh) then ns.OpenStudio("dashboard") end
    end,true)
end
local function validate(p)
    p.code=p.box:GetText()
    p.preview,p.pendingStage=ns.ReadStage(p.code)
    p.notice=p.preview and fmt("%s  ·  %s  ·  %d CP  ·  %s  ·  Burst %s  ·  Kick %s",
        p.preview.fight,p.preview.goal,p.preview.threshold,L[p.preview.layoutMode],
        p.preview.burst and "on" or "off",p.preview.fight=="level" and p.preview.preset=="normal" and p.preview.levelKick~="inherit" and p.preview.levelKick or ns.KickMode(p.preview)) or "Invalid code. Your settings are unchanged."
    if p.pendingStage then p.notice=p.notice.."   /   HUD + "..p.pendingStage.theme end
    ns.RefreshStudio()
end
function pages.shareView(p)
    text(p,24,135,640,"Share a profile","white",21,35)
    text(p,24,178,650,"Copy the code or paste one from another Rogue. Only rotation and display preferences travel with it.","muted",14,42)
    rect(p,24,236,657,46,"dark")
    p.box:Show()
    text(p,24,298,660,p.notice or "Check a code to preview it before applying.","gold",14,44)
    text(p,24,353,655,"Applying replaces the active preferences, including icon position. Your saved profiles and history are preserved.","muted",14,45)
    button(p,"export",24,428,156,"Copy from box",function()
        p.box:SetText(ns.ExportSettings() or "")
        if p.box.SetFocus and p.box.HighlightText then p.box:SetFocus() p.box:HighlightText() end
        p.preview,p.notice=nil,"Use Ctrl+C to copy the selected code."
        ns.RefreshStudio()
    end)
    button(p,"validate",190,428,156,"Check code",function() validate(p) end)
    button(p,"hudExport",356,428,156,"Include HUD",function()
        p.box:SetText(ns.StageExport() or "")
        if p.box.SetFocus and p.box.HighlightText then p.box:SetFocus() p.box:HighlightText() end
        p.preview,p.notice=nil,"Ctrl+C copies the profile, theme and queue layout. No recordings or sound preferences."
        ns.RefreshStudio()
    end)
    if p.preview then
        button(p,"apply",522,428,159,L.applyView,function()
            if p.code~=p.box:GetText() then return validate(p) end
            if ns.ApplyProfile(p.preview) then ns.ApplyStage(p.pendingStage) ns.OpenStudio("dashboard") end
        end,true)
    end
end
ns.ApexPages(pages,tile)
ns.VirtuosoPages(pages,tile)
ns.MaestroPages(pages,tile)
ns.ConcertPages(pages)
ns.AtriumPages(pages)
ns.DeckPages(pages)
local function show(p)
    if not p:IsShown() or InCombatLockdown() then return end
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if w and h and w>8 and h>8 then p:SetScale(math.min(1,(w-8)/706,(h-8)/486)) end
    ui.begin(p)
    ui.icon(p,24,12,44,"Interface\\AddOns\\SinisterTempo\\Media\\Badge.tga")
    text(p,79,15,199,"Sinister Tempo","gold",21,37)
    button(p,"maestroHome",241,18,81,"Maestro","maestro",p.page=="maestroView")
    button(p,"close",613,18,68,L.closeView,function() p:Hide() end)
    button(p,"encoreHome",327,18,75,"Encore","encore",p.page=="encoreView")
    button(p,"crescendoHome",407,18,98,"Crescendo","crescendo",p.page=="crescendoView","point")
    button(p,"cadenceHome",510,18,98,"Cadence","cadence",p.page=="cadenceView","gold")
    for i,k in ipairs(tabs) do
        local tab=k
        button(p,k,24+(i-1)*95,68,87,L[k],function()
            p.page,p.draft,p.notice,p.preview=tab,nil,nil,nil
            if tab=="shareView" then p.box:SetText(ns.ExportSettings() or "") end
            show(p)
        end,p.page==k)
    end
    p.box.hint=L.controlHelp.fields[p.page]
    if p.page~="shareView" and p.page~="reportView" then p.box:ClearFocus() p.box:Hide() end
    pages[p.page](p)
    ui.finish(p)
end
function ns.CloseStudio()
    if ns.studio then ns.studio:Hide() end
end
function ns.RefreshStudio()
    if ns.studio then show(ns.studio) end
end
function ns.OpenStudio(cmd,code)
    if InCombatLockdown() then return end
    if ns.CloseControls then ns.CloseControls() end
    if not ns.studio then
        local p=ui.window("SinisterTempoMomentum",706,486)
        local bg=p:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints(p)
        bg:SetColorTexture(.059,.05,.11,.99)
        p:SetPoint("CENTER",UIParent,"CENTER",0,0)
        p:SetMovable(true)
        p:RegisterForDrag("LeftButton")
        p:SetScript("OnDragStart",function() if not InCombatLockdown() then ns.HideWindowHelp(p) p:StartMoving() end end)
        p:SetScript("OnDragStop",function() p:StopMovingOrSizing() end)
        p.box=CreateFrame("EditBox",nil,p)
        p.box:SetPoint("TOPLEFT",p,"TOPLEFT",37,-242)
        p.box:SetSize(625,33)
        p.box:SetAutoFocus(false)
        p.box:SetMaxLetters(360)
        p.box:SetFont(STANDARD_TEXT_FONT,14,"")
        p.box:SetTextColor(.94,.92,1)
        p.box:EnableMouse(true)
        ns.AttachHelp(p.box,p)
        p.box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        p.box:SetScript("OnEnterPressed",function(self) self:ClearFocus() if p.page=="shareView" then validate(p) end end)
        p:SetScript("OnHide",function() ns.HideWindowHelp(p) p.box:ClearFocus() p:StopMovingOrSizing() p.preview,p.draft,p.code=nil,nil,nil end)
        ns.studio=p
    end
    local p=ns.studio
    p.page=ns.DeckViews[cmd] or ns.AtriumViews[cmd] or ns.EncoreViews[cmd] or ns.MaestroViews[cmd] or ns.VirtuosoViews[cmd] or cmd=="apex" and "apexView" or cmd=="lab" and "labView" or cmd=="ghost" and "ghostView" or cmd=="reportcode" and "reportView" or cmd=="wizard" and "setupView" or (cmd=="import" or cmd=="export") and "shareView" or "sessionView"
    p.notice,p.preview,p.draft=nil,nil,nil
    if p.page=="shareView" then p.box:SetText(cmd=="export" and ns.ExportSettings() or code or "") end
    p:Show()
    if cmd=="import" and code and code~="" then validate(p) else show(p) end
end

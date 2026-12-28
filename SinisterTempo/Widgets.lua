-- Native, unprotected controls. Each window retains only the largest page
-- it has displayed, and never allocates frames on a combat update.
local _,ns=...
local ui={pages={}}
ns.ui=ui
local colors={
    white={.96,.96,1}, gold={.83,.69,1}, muted={.76,.73,.86}, green={.52,.86,.61},
    line={.31,.23,.43}, edge={.48,.37,.66}, ink={.059,.05,.11}, dark={.15,.12,.22},
    selected={.24,.13,.39}, amber={.81,.58,.26}, hover={.235,.19,.345}, red={1,.53,.38},
    energy={.12,.74,.38}, point={1,.74,.28}, last={.95,.38,.11}, blue={.33,.71,1},
}

local function place(region,parent,x,y,w,h)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    region:SetSize(w,h)
    region:Show()
    return region
end
local function label(parent)
    return parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
end
local function write(t,value,size,color,align)
    t:SetFont(STANDARD_TEXT_FONT,size or 14,"")
    t:SetJustifyH(align or "LEFT")
    t:SetTextColor(unpack(colors[color or "white"]))
    t:SetText(value)
end
local function leave(b)
    ns.HideHelp(b)
    b.fill:SetColorTexture(unpack(colors[b.active and "selected" or b.tab and "ink" or "dark"]))
end
local function enter(b)
    b.fill:SetColorTexture(unpack(colors.hover))
    ns.ShowHelp(b)
end
local function button(parent)
    local b=CreateFrame("Button",nil,parent)
    b.helpWindow=parent
    b.edge=b:CreateTexture(nil,"BACKGROUND")
    b.edge:SetAllPoints(b)
    b.fill=b:CreateTexture(nil,"BORDER")
    b.fill:SetPoint("TOPLEFT",b,"TOPLEFT",1,-1)
    b.fill:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-1,1)
    b.caption=label(b)
    b:SetScript("OnEnter",enter)
    b:SetScript("OnLeave",leave)
    b:SetScript("OnHide",leave)
    b:SetScript("OnClick",function(self)
        if InCombatLockdown() or not self.action then return end
        leave(self)
        local action=self.action
        if type(action)=="string" then ns.Command(action) else action() end
    end)
    return b
end
local function style(b,name,active,color,tab)
    b.active=active
    b.edge:SetColorTexture(unpack(colors[active and "amber" or "edge"]))
    leave(b)
    local offset=tab and 12 or 4
    place(b.caption,b,offset,0,b:GetWidth()-offset-4,b:GetHeight())
    write(b.caption,name,14,active and "gold" or color,tab and "LEFT" or "CENTER")
end

local constructors={
    text=label,button=button,
    bar=function(p) return p:CreateTexture(nil,"BORDER") end,
    art=function(p) return p:CreateTexture(nil,"ARTWORK") end,
}
local function take(p,kind,x,y,w,h)
    local list=p.pool[kind]
    local n=list.used+1
    list.used=n
    if not list[n] then list[n]=constructors[kind](p) end
    return place(list[n],p,x,y,w,h)
end
function ui.window(name,w,h)
    local p=CreateFrame("Frame",name,UIParent)
    p:Hide()
    p:EnableMouse(true)
    p:SetClampedToScreen(true)
    p:SetSize(w,h)
    p:SetFrameStrata("DIALOG")
    p.controls,p.pool={},{}
    for key in pairs(constructors) do p.pool[key]={used=0} end
    if UISpecialFrames then table.insert(UISpecialFrames,name) end
    return p
end
function ui.begin(p)
    ns.HideWindowHelp(p)
    for _,list in pairs(p.pool) do list.used=0 end
    for key in pairs(p.controls) do p.controls[key]=nil end
end
function ui.finish(p)
    for key,list in pairs(p.pool) do
        for i=list.used+1,#list do
            if key=="button" then
                local b=list[i]
                b.action,b.hint,b.hintTitle,b.hintDetail=nil,nil,nil,nil
            end
            list[i]:Hide()
        end
    end
end
function ui.text(p,x,y,w,value,color,size,h,align)
    local t=take(p,"text",x,y,w,h or 24)
    write(t,value,size,color,align)
    return t
end
function ui.rect(p,x,y,w,h,color)
    if w<=0 or h<=0 then return end
    local r=take(p,"bar",x,y,w,h)
    r:SetColorTexture(unpack(colors[color]))
end
function ui.icon(p,x,y,size,texture)
    take(p,"art",x,y,size,size):SetTexture(texture)
end
function ui.button(p,key,x,y,w,name,action,active,color,hint,h)
    local b=take(p,"button",x,y,w,h or 32)
    p.controls[key]=b
    b.action,b.hintTitle=action,name
    b.hint,b.hintDetail=ns.ControlHint(p,key,action,hint,active)
    if b.icon then b.icon:Hide() end
    style(b,name,active,color)
    return b
end
function ui.spellButton(p,key,x,y,row,slot,selected,action)
    local b=ui.button(p,key,x,y,57,"",action,selected,nil,
        string.format("+%.1fs   %s   %s",row.time,row.spell,ns.L[row.reason] or ns.L.UNKNOWN),56)
    b.hintTitle=row.spell
    b.icon=b.icon or b:CreateTexture(nil,"ARTWORK")
    place(b.icon,b,5,5,47,46)
    b.icon:SetTexture(row.texture)
    place(b.caption,b,3,25,49,28)
    b.caption:SetJustifyH("RIGHT")
    b.caption:SetFont(STANDARD_TEXT_FONT,14,"OUTLINE")
    b.caption:SetText(tostring(slot))
end
function ui.tab(p,key,index,title)
    local b=place(button(p),p,12,81+(index-1)*41,142,35)
    b.tab=true
    b.hintTitle,b.hint=title,ns.L.controlHelp.tabs[key]
    local stripe=b:CreateTexture(nil,"ARTWORK")
    place(stripe,b,0,0,3,35)
    stripe:SetColorTexture(unpack(colors.gold))
    b.action=function() ns.OpenPanel(key) end
    p.tabs[key]=b
    b.update=function(active)
        style(b,"•   "..title,active,"muted",true)
        stripe:SetShown(active)
        if not active then
            b.edge:SetColorTexture(0,0,0,0)
            b.fill:SetColorTexture(unpack(colors.ink))
        end
    end
end
function ui.heading(p,y,title,w)
    ui.text(p,185,y,w or 505,title,"gold",15)
    ui.rect(p,185,y+26,w or 505,1,"line")
end
function ui.toggle(p,key,x,y,width,title)
    local on=ns.db[key]
    ui.text(p,x,y+4,width-76,title)
    local b=ui.button(p,key,x+width-68,y,68,on and ns.L.ON or ns.L.OFF,
        function() ns.SetOption(key,not on) end,false,on and "green" or "muted",ns.L[key.."Tip"])
    b.hintTitle=title
    b.hintDetail=ns.L.controlHelp.detail.nextValue:format(on and ns.L.OFF or ns.L.ON)
end
function ui.step(p,key,x,y,width,title,step,suffix)
    local value=ns.db[key]
    local range=ns.ranges[key]
    ui.text(p,x,y+4,width-142,title)
    local function change(x,direction)
        local lower=direction<0
        local n=math.min(range[2],math.max(range[1],value+direction*step))
        local limit=math.abs(n-value)<.00001
        local b=ui.button(p,key..(lower and "Minus" or "Plus"),x,y,32,lower and "-" or "+",
            function() ns.SetOption(key,n) end,false,limit and "muted" or "gold",ns.L[key.."Tip"])
        local d=ns.L.controlHelp.detail
        b.hintTitle=title
        b.hintDetail=limit and d.limit:format(lower and d.min or d.max)
            or d.value:format(title,key=="margin" and string.format("%.1f",n) or tostring(n),suffix or "")
    end
    local left=x+width-132
    change(left,-1)
    local str=key=="margin" and string.format("%.1f",value) or tostring(value)
    ui.text(p,left+32,y,68,str..(suffix or ""),nil,14,32,"CENTER")
    change(left+100,1)
end
local function nextOption(key,values)
    for i,v in ipairs(values) do
        if v==ns.db[key] then return values[i%#values+1] end
    end
end
function ui.cycle(key,values)
    return function()
        local nextValue=nextOption(key,values)
        if nextValue~=nil then return ns.SetOption(key,nextValue) end
    end
end
function ui.cycleHint(key,values)
    local value=nextOption(key,values)
    if not value then return ns.L[key.."Tip"] end
    local id=(key=="strategy" or key:match("Strategy$")) and "strategy_"..value or value
    local nextLabel=ns.L[id] or value
    local detail=ns.L.controlHelp.detail.nextValue:format(nextLabel)
    local current=(key=="strategy" or key:match("Strategy$")) and "strategy_"..ns.db[key] or ns.db[key]
    local meaning=ns.L[current.."Tip"]
    local scope=ns.L[key.."Tip"]
    return meaning and scope.." "..meaning or scope,detail,nextLabel
end
function ui.activeMode()
    return ns.db.preset=="normal" and ns.db.fight or ns.db.preset
end
function ui.effectiveStrategy()
    local key=ui.activeMode().."Strategy"
    if not ns.db[key] or ns.db[key]=="inherit" then key="strategy" end
    return ui.cycle(key,ns.choices.strategy),ui.cycleHint(key,ns.choices.strategy)
end
function ui.hold()
    local cfg=ns.RotationConfig()
    if cfg.burstOnly then return "Burst only","hold off" end
    if cfg.held then return "All major","hold burst" end
    return "Off","hold on"
end
function ui.kick()
    local db=ns.RotationConfig()
    if db.preset=="normal" and db.fight=="level" then
        return ns.KickMode(db),not db.kick and "kick ready" or db.kickHeals and "kick predictive"
            or db.kickPredict and "kick off" or "kick heals"
    end
    return ns.KickMode(db),not db.kick and "kick ready" or db.kickPredict and "kick off" or "kick predictive"
end
-- Display names may change, but preset values and macro commands are stable.
function ui.encounter(p,key,x,y,width,height)
    local L,db=ns.L,ns.db
    local active=db.preset==key
    if key=="normal" then
        -- Keep the return destination visible even during a preset or Auto override.
        local name=L[db.fight]
        local hint=active and L.homeUI.currentTip or L.homeUI.resumeTip
        return ui.button(p,"resume",x,y,width,name,"resume",active,nil,hint:format(name),height)
    end
    return ui.button(p,key,x,y,width,L[key],key,active,nil,L[key.."Tip"],height)
end
function ui.enabled(p,x,y,w)
    local on=ns.db.enabled
    ui.button(p,"enabled",x,y,w,on and ns.L.hudOn or ns.L.hudOff,on and "off" or "on",false,on and "green" or "muted",ns.L.enabledTip)
end

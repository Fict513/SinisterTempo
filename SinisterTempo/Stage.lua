-- Queue geometry and optional sound categories. Share only visual settings.
local _,ns=...
local positions={"queueX","queueY","noteX","noteY","badgeX","badgeY","barX","barY"}
local groups={queue=true,note=true,badge=true,bar=true,swing=true}
local types={interrupt=true,risk=true,finish=true}
local themes={classic=true,ember=true,frost=true,accessible=true,jade=true,orchid=true,dawn=true}
local function offset(x) return type(x)=="number" and x>=-500 and x<=500 and x%1==0 end
local function validated(v)
    local a={swingX=offset(v.swingX) and v.swingX or 0,swingY=offset(v.swingY) and v.swingY or 0,
        large=v.large==true,swings=v.swings==true,soft=v.soft==true,vertical=v.vertical==true,compact=v.compact==true}
    for k in pairs(types) do a[k]=v[k]~=false end
    for _,k in ipairs(positions) do a[k]=offset(v[k]) and v[k] or 0 end
    return a
end
function ns.InitStage(reset)
    ns.db.stage=validated(not reset and type(ns.db.stage)=="table" and ns.db.stage or {})
end
function ns.StageEdit(arg)
    if InCombatLockdown() then return end
    local next=validated(ns.db.stage)
    local k,x,y=arg:match("^(%a+) +(%-?%d+) +(%-?%d+)$")
    if groups[k] and offset(tonumber(x)) and offset(tonumber(y)) then
        next[k.."X"],next[k.."Y"]=tonumber(x),tonumber(y)
    elseif arg=="reset" then
        next=validated({})
        for name in pairs(types) do next[name]=ns.db.stage[name] end
    elseif arg=="vertical" or arg=="horizontal" then next.vertical=arg=="vertical"
    elseif arg=="compact" or arg=="normal" then next.compact=arg=="compact"
    elseif arg=="swings" or arg=="large" or arg=="soft" then next[arg]=not next[arg]
    elseif types[arg] then next[arg]=not next[arg]
    elseif themes[arg] then ns.db.vTheme=arg
    else return end
    ns.db.stage=next
    ns.SettingsChanged("stage")
    return true
end
function ns.StageExport()
    local d=ns.db
    local v=validated(d.stage)
    local base=ns.ExportSettings()
    if not base then return end
    local list={"st14",d.vTheme,d.maestro.side,d.maestro.limit,v.vertical and 1 or 0,v.compact and 1 or 0}
    for _,k in ipairs(positions) do list[#list+1]=v[k] end
    list[#list+1]=base
    local code=table.concat(list,".")
    if v.large or v.swings or v.swingX~=0 or v.swingY~=0 or d.maestro.limit>2 or d.vTheme=="dawn" then
        return ("st15.%d.%d.%d.%d."):format(v.swingX,v.swingY,v.large and 1 or 0,v.swings and 1 or 0)..code
    end
    return code
end
function ns.ReadStage(code)
    if type(code)~="string" or #code>360 then return end
    local x,y,large,swings
    if code:sub(1,5)=="st15." then
        x,y,large,swings,code=code:match("^st15%.(%-?%d+)%.(%-?%d+)%.([01])%.([01])%.(st14%..+)$")
        if not code or #x>4 or #y>4 or not offset(tonumber(x)) or not offset(tonumber(y)) then return end
    end
    if code:sub(1,5)~="st14." then return ns.ReadSettings(code) end
    local header,base=code:match("^(st14%.[%w.%-]+)%.(st10%..+)$")
    if not base or header:find("%.%.") or header:sub(-1)=="." then return end
    local list={}
    for s in header:gmatch("[^.]+") do list[#list+1]=s end
    local _,theme,side,n,axis,scale=unpack(list,1,6)
    if #list~=14 or not themes[theme] or (side~="left" and side~="right" and side~="auto")
        or not n:match("^[0-4]$") or not axis:match("^[01]$") or not scale:match("^[01]$") then return end
    local v={swingX=tonumber(x),swingY=tonumber(y),large=large=="1",swings=swings=="1",vertical=axis=="1",compact=scale=="1"}
    for j,k in ipairs(positions) do
        local raw=list[6+j]
        if #raw>4 or not raw:match("^%-?%d+$") or not offset(tonumber(raw)) then return end
        v[k]=tonumber(raw)
    end
    local p=ns.ReadSettings(base)
    if p then return p,{theme=theme,side=side,limit=tonumber(n),stage=v} end
end
function ns.ApplyStage(extra)
    if not extra or InCombatLockdown() then return end
    local d=ns.db
    local v=validated(extra.stage)
    v.soft=d.stage.soft
    for k in pairs(types) do v[k]=d.stage[k] end
    d.stage,d.vTheme,d.maestro.side,d.maestro.limit=v,extra.theme,extra.side,extra.limit
    ns.SettingsChanged("stage")
end
local function fade(t,dt)
    t.fade=t.fade+dt
    local a=math.min(1,t.fade/.16)
    t:SetAlpha(1-.50*(1-a)^2)
    if a==1 then t:SetScript("OnUpdate",nil) t.fade=nil end
end
function ns.StageMotion(tile,changed)
    if ns.db.motion and changed and tile.SetAlpha then
        tile.fade=0
        tile:SetAlpha(.5)
        tile:SetScript("OnUpdate",fade)
    elseif tile.fade and not ns.db.motion then
        tile:SetScript("OnUpdate",nil)
        tile.fade=nil
        tile:SetAlpha(1)
    end
end

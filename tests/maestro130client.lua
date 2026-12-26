local create=dofile("tests/client.lua")
return function(settings,locale,legacy)
    local w=create("ROGUE",settings or {fight="level",levelDirect=true,threshold=2,adaptive=true},nil,function(_,env) env.GetLocale=function() return locale or "enUS" end end)
    local e=w.env
    local function lines(d,s)
        return {lines={{leftText="Sword"},{leftText=d or "80 - 110 Damage",rightText=s or "Speed 2.60"}}}
    end
    e.GetInventoryItemID=function(_,slot) if slot==16 then return w.mh or 101 end return 102 end
    e.Enum.ItemClass,e.Enum.ItemWeaponSubclass={Weapon=2},{Dagger=15}
    e.Enum.TooltipDataType={Item=0}
    e.C_Item={GetItemInfoInstant=function(link)
        return tonumber(link) or 301,nil,nil,w.loc or "INVTYPE_WEAPON",nil,2,w.sub or 7
    end}
    e.C_TooltipInfo={GetInventoryItem=function(_,slot)
        if w.locked then return w.secret end
        if slot==16 then return lines("40 - 60 Damage","Speed 2.50") end
        return lines("20 - 40 Damage","Speed 1.60")
    end,GetHyperlink=function(link) return w.data end}
    w.lines,w.sounds,w.hooks={}, {},0
    local function register(_,cb) w.hooks=w.hooks+1 w.callback=cb end
    e.GameTooltip={IsShown=function() return false end,IsOwned=function() return false end,GetItem=function() return "Weapon",w.link or "item" end,AddLine=function(_,s) w.lines[#w.lines+1]=s end,
        HookScript=function(_,event,cb) assert(event=="OnTooltipSetItem") register(event,cb) end,Hide=function() end}
    if not legacy then e.TooltipDataProcessor={AddTooltipPostCall=register} end
    e.PlaySoundFile=function(path,channel) assert(channel=="SFX") w.sounds[#w.sounds+1]=path end
    w.login()
    local ns=w.ns
    ns.book.level=24
    function w.clickKey(k)
        w.click((assert(ns.studio.controls[k],k)))
        w.flush()
    end
    function w.gear()
        w.command("armory on")
        ns.apex.sample={pair="101/102",main=81,off=24,speed=2.5,offSpeed=1.6,hp=1200,strike=90,known={slice=true},cp=1}
    end
    function w.hover(d,s)
        w.lines={}
        w.data=lines(d,s)
        if not legacy then w.callback(e.GameTooltip,w.data) else w.callback(e.GameTooltip) end
        return #w.lines
    end
    function w.pair(name,key,gap,rest,xp)
        w.ns.db.maestro.route=name
        w.ns.VirtuosoReturn({key=key,route=name,area="Field",xp=xp or 120,dt=10,level=24},key,gap,rest,"Field")
    end
    function w.clean()
        assert(w.forbiddenCalls+w.protectedOps==0)
    end
    return w,ns,ns.maestro
end

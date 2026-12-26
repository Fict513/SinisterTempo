-- Item tooltip enrichment. Read public numeric weapon lines only. No inventory
-- scan, hidden tooltip, gear mutation, requests for uncached items or polling.
local _,ns=...
local fmt,abs=string.format,math.abs
local function public(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end
local function object(t)
    return public(t) and type(t)=="table" and canaccesstable and canaccesstable(t)
end
local function positive(n)
    return public(n) and type(n)=="number" and n>0 and n<1e6
end
local function numeric(s)
    return tonumber((s:gsub(",",".")))
end
local function stats(t)
    if not object(t) or not object(t.lines) then return end
    local damage,speed
    for i=1,math.min(48,#t.lines) do
        local line=t.lines[i]
        if not object(line) then return end
        local l,r=line.leftText,line.rightText
        if not public(l) or not public(r) then return end
        if type(l)=="string" and type(r)=="string" then
            local lo,hi,unit=l:match("^%s*(%d+)%s*%-%s*(%d+)%s+([^%d]+)$")
            if unit and (unit:match("^Damage%s*$") or unit:match("^Schaden%s*$") or unit:match("^dégâts%s*$")) then
                local label,num=r:match("^%s*(%S+)%s+(%d+[.,]%d%d?)%s*$")
                if damage or (label~="Speed" and label~="Tempo" and label~="Vitesse") then return end
                lo,hi,speed=tonumber(lo),tonumber(hi),numeric(num)
                if not positive(lo) or not positive(hi) or hi<lo or not positive(speed) or speed<.5 or speed>5 then return end
                damage=(lo+hi)/2
            end
        end
    end
    return damage,speed
end
local types={[4]=true,[7]=true,[13]=true,[15]=true}
local function identify(link)
    local id,_,_,loc,_,class,sub=C_Item.GetItemInfoInstant(link)
    if positive(id) and public(loc) and public(class) and public(sub) and class==2 and types[sub] then
        return id,loc,sub
    end
end
local function clone(t)
    local out={}
    for k,v in pairs(t) do out[k]=v end
    return out
end
-- Hold all nonweapon stats constant. Scale the residual (attack power) by
-- weapon speed. Off-hand basis assumes the standard half-damage penalty.
local function forSlot(i,slot,damage,speed,old,oldSpeed,sub,extra,id)
    local main=slot==16
    local hit=main and i.main or i.off
    local delay=main and i.speed or i.offSpeed
    if not positive(hit) or not positive(delay) or not positive(old) then return end
    local penalty=main and 1 or .5
    local change=damage*penalty+(hit-old*penalty)*speed/oldSpeed-hit
    local item=clone(i)
    item.pulls,item.burstFrom,item.pack,item.seconds,item.first=1,1,1,30,nil
    item.cp,item.energy=0,i.maximum or 100
    item.poisonHit=i.poisonHit or i.main*.25
    local nextItem=clone(item)
    if main then
        nextItem.main,nextItem.speed=hit+change,delay*speed/oldSpeed
        nextItem.strike=(i.strike or 1.2*i.main)+change
        nextItem.backstab=(i.backstab or 1.75*i.main)+1.5*change
        nextItem.dagger=i.dagger and sub==15 or false
    else nextItem.off,nextItem.offSpeed=hit+change,delay*speed/oldSpeed end
    ns.AddOutfitStats(nextItem,extra)
    local base,alt=ns.LabRun(item),ns.LabRun(nextItem)
    if not base or not alt then return end
    local seconds=base.clear>.999 and alt.clear>.999 and alt.seconds-base.seconds or nil
    -- Repeat at high target HP for a fixed 30 second comparison.
    item.hp,nextItem.hp=1e8,1e8
    item.incoming,nextItem.incoming=0,0
    base,alt=ns.LabRun(item),ns.LabRun(nextItem)
    if not base or not alt then return end
    local delta=alt.dps-base.dps
    -- Normalized Instant Poison opportunity from unmodified swings alone.
    -- Keep it separate from the weapon DPS result and any real coating.
    local rate=60*(oldSpeed/speed-1)/delay
    ns.RecordPiece(slot,id,extra,change,main and nextItem.speed or nextItem.offSpeed,sub)
    return {stats=extra,slot=main and "Main hand" or "Off hand",dps=delta,base=base.dps,strike=(nextItem.strike or 1.2*nextItem.main)-(i.strike or 1.2*i.main),
        seconds=seconds,rate=rate,instant=rate*(1-(i.avoid or .08))*.20,confidence=extra and extra.partial and "Partial" or seconds and "Estimate" or "Limited",
        significant=not (extra and extra.partial) and abs(delta)>math.max(1,.02*base.dps)}
end
local function compare(link,data)
    if not ns.db.maestro.hover or InCombatLockdown() or not ns.db.enabled or not public(link) or type(link)~="string"
        or #link>1024 or not C_Item or not C_Item.GetItemInfoInstant or not C_TooltipInfo or not GetInventoryItemID then return end
    local i=ns.apex and ns.apex.sample
    if not i or not i.pair then return end
    local id,loc,sub=identify(link)
    if not id then return end
    local mh,oh=GetInventoryItemID("player",16),GetInventoryItemID("player",17)
    if not positive(mh) or not public(oh) or (oh~=nil and not positive(oh)) or i.pair~=mh.."/"..(oh or 0)
        or id==mh or id==oh then return end
    local damage,speed=stats(data)
    if not damage then return end
    local m=ns.maestro
    local old=m.armory
    if old and old.sample==i and old.link==link and old.id==id and old.damage==damage and old.speed==speed and GetTime()-old.at<3 then return old end
    local best
    for slot=16,17 do
        local equipped=slot==16 and mh or oh
        if equipped and (loc=="INVTYPE_WEAPON" or loc==(slot==16 and "INVTYPE_WEAPONMAINHAND" or "INVTYPE_WEAPONOFFHAND")) then
            local current=C_TooltipInfo.GetInventoryItem("player",slot)
            local value,delay=stats(current)
            if value then
                local h=forSlot(i,slot,damage,speed,value,delay,sub,ns.OutfitDelta(link,slot),id)
                if h and (not best or h.dps>best.dps) then best=h end
            end
        end
    end
    if best then
        best.link=link
        best.sample,best.id,best.damage,best.speed,best.at=i,id,damage,speed,GetTime()
        best.verdict=best.significant and (best.dps>0 and "Test "..best.slot:lower() or "Keep equipped") or "Too close to call"
        m.armory=best
        m.checks.item=true
    end
    return best
end
local registered,busy
local function draw(t,data)
    if not ns.db or not ns.db.maestro or not ns.db.maestro.hover or InCombatLockdown() then return end
    if not public(t) or t~=GameTooltip or not t.AddLine or (t.IsForbidden and t:IsForbidden()) then return end
    local link
    if object(data) then
        if not public(data.hyperlink) then return end
        link=data.hyperlink
    elseif not public(data) or data~=nil then return end
    if link==nil and t.GetItem then local _,item=t:GetItem() link=item end
    if not public(link) or type(link)~="string" then return end
    if not data and C_TooltipInfo and C_TooltipInfo.GetHyperlink then data=C_TooltipInfo.GetHyperlink(link) end
    local r=compare(link,data)
    if not r then
        if ns.db.enabled and #link<=1024 and C_Item and C_Item.GetItemInfoInstant then ns.OutfitArmor(t,link) end
        return
    end
    t:AddLine("Sinister Tempo   /   "..r.verdict,1,.79,.36)
    t:AddLine(fmt("%s   %+.1f DPS   %+.1f Strike",r.slot,r.dps,r.strike),.83,.85,1)
    t:AddLine(fmt("%s   ~%+.1f Instant procs/min",r.seconds and fmt("%+.2fs to kill",r.seconds) or "Kill time unknown",r.instant),.83,.85,1)
    local d=r.stats
    if d then
        t:AddLine(fmt("Agi %+.0f   Str %+.0f   AP %+.0f   Hit %+.0f   Crit %+.0f",d.agi,d.str,d.ap,d.hit,d.crit),.84,.86,1)
        t:AddLine(r.confidence.."   /   Instant example   /   /stempo loadout",.68,.69,.83)
    else t:AddLine(r.confidence.."   /   Weapon only, fixed stats, Instant example",.68,.69,.83) end
end
local function handler(...)
    if busy or not ns.db or not ns.db.maestro or not ns.db.maestro.hover then return end
    busy=true
    local ok=pcall(draw,...)
    busy=nil
    if not ok and ns.maestro then ns.maestro.itemError=true end
end
function ns.EnableArmory()
    if not registered then
        if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType and Enum.TooltipDataType.Item then
            registered=pcall(TooltipDataProcessor.AddTooltipPostCall,Enum.TooltipDataType.Item,handler)
        elseif GameTooltip and GameTooltip.HookScript then
            registered=pcall(GameTooltip.HookScript,GameTooltip,"OnTooltipSetItem",handler)
        end
    end
    ns.maestro.registered=registered==true
    return registered
end

-- Out-of-combat equipment worksheet. No inventory action, item requests,
-- external loadout or character state is needed to apply a hypothetical delta.
local _,ns=...
local abs,max,min,fmt=math.abs,math.max,math.min,string.format
local slots={INVTYPE_HEAD=1,INVTYPE_NECK=2,INVTYPE_SHOULDER=3,INVTYPE_CHEST=5,INVTYPE_ROBE=5,
    INVTYPE_WAIST=6,INVTYPE_LEGS=7,INVTYPE_FEET=8,INVTYPE_WRIST=9,INVTYPE_HAND=10,
    INVTYPE_FINGER=11,INVTYPE_TRINKET=13,INVTYPE_CLOAK=15,INVTYPE_RANGED=18,
    INVTYPE_RANGEDRIGHT=18,INVTYPE_THROWN=18}
local function plain(x)
    return issecretvalue and not issecretvalue(x) and canaccessvalue and canaccessvalue(x)
end
local function call(fn,...)
    if not fn then return end
    local ok,x=pcall(fn,...)
    if ok and plain(x) then return x end
end
local function rating(n,index)
    if n==0 then return 0 end
    if not index then return end
    local v=call(GetCombatRatingBonusForCombatRatingValue,index,n)
    if type(v)=="number" and v>=0 and v<=100 then return v end
end
local attrs={agi="AGILITY",str="STRENGTH",ap="ATTACK_POWER",hit="HIT_RATING",crit="CRIT_RATING"}
local function read(link)
    if not plain(link) or type(link)~="string" or not C_Item then return end
    local t=call(C_Item.GetItemStats,link)
    if type(t)~="table" or not canaccesstable or not canaccesstable(t) then return end
    local a={}
    for k,id in pairs(attrs) do
        local x=t["ITEM_MOD_"..id.."_SHORT"]
        if not plain(x) or (x~=nil and not (type(x)=="number" and x>=0 and x<1e5)) then return end
        a[k]=x or 0
    end
    return a
end
function ns.OutfitDelta(link,slot)
    local old=call(GetInventoryItemLink,"player",slot)
    local a,b=read(old),read(link)
    if not a or not b then return end
    local result={}
    for k in pairs(attrs) do result[k]=b[k]-a[k] end
    for _,k in ipairs({"hit","crit"}) do
        local idx=k=="hit" and CR_HIT_MELEE or k=="crit" and CR_CRIT_MELEE
        local x,y=rating(a[k],idx),rating(b[k],idx)
        if x and y then result[k.."Pct"]=y-x
        elseif result[k]==0 then result[k.."Pct"]=0
        else result.partial=true end
    end
    local level=call(UnitLevel,"player")
    if result.agi~=0 and level~=60 then result.partial=true end
    result.agiCrit=level==60 and result.agi/29 or 0
    return result
end
function ns.AddOutfitStats(i,d)
    if not d then return end
    local ap=(d.agi+d.str+d.ap)/14
    local mh=ap*i.speed
    local before=i.main
    i.strike=(i.strike or 1.2*before)+mh
    i.backstab=(i.backstab or 1.75*before)+1.5*mh
    i.main=before+mh
    if i.off and i.offSpeed and i.off>0 then i.off=i.off+.5*ap*i.offSpeed end
    i.crit=min(1,max(0,(i.crit or .10)+((d.critPct or 0)+(d.agiCrit or 0))*.01))
    i.avoid=min(1,max(0,(i.avoid or .08)-(d.hitPct or 0)*.01))
end
function ns.RecordPiece(slot,id,d,change,speed,sub)
    if not ns.maestro then return end
    ns.maestro.candidates[slot]={slot=slot,id=id,d=d,change=change,speed=speed,sub=sub}
    if ns.RememberPiece then ns.RememberPiece(ns.maestro.candidates[slot]) end
end
function ns.OutfitArmor(t,link)
    local ok,id,_,_,loc,_,class,sub=pcall(C_Item.GetItemInfoInstant,link)
    if not ok or not plain(loc) or not plain(class) or not plain(sub) or not plain(id) or type(id)~="number"
        or not (id>0 and id<1e7) then return end
    local slot=slots[loc]
    if not slot or (class~=4 and slot~=18) or (slot==18 and class~=2)
        or class==4 and (sub==3 or sub==4) then return end
    local delta=ns.OutfitDelta(link,slot)
    if not delta then return end
    ns.RecordPiece(slot,id,delta)
    if slot==11 or slot==13 then
        local alt=ns.OutfitDelta(link,slot+1)
        if alt then ns.RecordPiece(slot+1,id,alt) end
    end
    t:AddLine(fmt("Sinister Tempo   /   Slot %d    %s",slot,delta.partial and "Partial" or "Stat comparison"),1,.80,.42)
    t:AddLine(fmt("Agi %+.0f   Str %+.0f   AP %+.0f",delta.agi,delta.str,delta.ap),.84,.86,1)
    t:AddLine(fmt("Hit %+.0f   Crit %+.0f   /stempo loadout add %d",delta.hit,delta.crit,slot),.84,.86,1)
    local sample=ns.apex and ns.apex.sample
    if not sample or not sample.pair then return end
    local mh,oh=call(GetInventoryItemID,"player",16),call(GetInventoryItemID,"player",17)
    if type(mh)~="number" or oh and type(oh)~="number" or sample.pair~=mh.."/"..(oh or 0) then return end
    local a=ns.NormalizeMix(sample)
    a.hp,a.incoming,a.pulls,a.pack,a.burstFrom,a.seconds=1e8,0,1,1,1,30
    a.cp,a.energy=0,a.maximum or 100
    local b=ns.NormalizeMix(a)
    ns.AddOutfitStats(b,delta)
    local base,candidate=ns.LabRun(a),ns.LabRun(b)
    if base and candidate then
        local diff=candidate.dps-base.dps
        local note=delta.partial and "Partial stats" or abs(diff)<=max(1,.02*base.dps) and "Too close to call" or "Estimate"
        t:AddLine(fmt("%s    %+.1f DPS   /   30s, no item effects",note,diff),.72,.77,.94)
    end
end
local function copy(t)
    local r={}
    for k,v in pairs(t) do r[k]=type(v)=="table" and copy(v) or v end
    return r
end
function ns.ResetOutfit()
    if ns.InvalidatePortfolio then ns.InvalidatePortfolio() end
    ns.maestro.candidates,ns.maestro.outfit,ns.maestro.bonus={}, {},nil
    ns.maestro.armory,ns.maestro.pieces,ns.maestro.ranking=nil,nil,nil
end
function ns.OutfitEdit(arg)
    if InCombatLockdown() then return end
    local m=ns.maestro
    if ns.InvalidatePortfolio then ns.InvalidatePortfolio() end
    if arg=="clear" then ns.ResetOutfit() return true end
    local op,slot=arg:match("^(%a+) (%d+)$")
    slot=tonumber(slot)
    if op=="add" and m.candidates[slot] then
        local c=m.candidates[slot]
        m.outfit[slot]=copy(c)
        return true
    elseif op=="remove" and slot then m.outfit[slot]=nil return true end
    local v={}
    for n in arg:gmatch("%S+") do v[#v+1]=n end
    if #v==6 and v[1]=="stats" then
        local bonus={}
        for j,k in ipairs({"agi","str","ap","hitPct","critPct"}) do
            local n=tonumber(v[j+1])
            if not n or not (abs(n)<=(j>3 and 100 or 5000)) then return end
            bonus[k]=n
        end
        bonus.agiCrit=call(UnitLevel,"player")==60 and bonus.agi/29 or 0
        bonus.partial=bonus.agi~=0 and bonus.agiCrit==0
        m.bonus=bonus
        return true
    end
end
function ns.OutfitResult(selection)
    if InCombatLockdown() then return end
    local m=ns.maestro
    local raw=ns.apex.sample
    if not raw or not raw.pair then return nil,"A fresh combat model is required." end
    local mh,oh=call(GetInventoryItemID,"player",16),call(GetInventoryItemID,"player",17)
    if type(mh)~="number" or oh and type(oh)~="number" or raw.pair~=mh.."/"..(oh or 0) then return nil,"Equipped weapons changed." end
    local a=copy(raw)
    a.poisonHit=a.poisonHit or .25*a.main
    a.pulls,a.pack,a.seconds,a.first,a.burstFrom=1,1,60,nil,1
    local b=copy(a)
    local d={agi=0,str=0,ap=0,hitPct=0,critPct=0,agiCrit=0,hit=0,crit=0}
    local function sum(x)
        if not x then d.partial=true return end
        for k,v in pairs(x) do if type(v)=="number" and d[k] then d[k]=d[k]+v end end
        if x.partial then d.partial=true end
    end
    local list={}
    for j=1,18 do
        local p=(selection or m.outfit)[j]
        if p then
            list[#list+1]=p
            sum(p.d)
            if j==16 then
                b.main,b.speed=a.main+p.change,p.speed
                b.strike=(a.strike or 1.2*a.main)+p.change
                b.backstab=(a.backstab or 1.75*a.main)+p.change*1.5
                b.hasDagger=p.sub==15
                if not b.hasDagger then b.dagger=false end
            elseif j==17 then b.off,b.offSpeed=a.off+p.change,p.speed end
        end
    end
    if m.bonus then sum(m.bonus) end
    ns.AddOutfitStats(b,d)
    local u,why=ns.LabRun(a)
    local v,issue=ns.LabRun(b)
    if not u or not v then return nil,why or issue end
    return {a=a,b=b,base=u,candidate=v,slots=list,stats=d,delta=v.dps-u.dps}
end

local _,ns=...
local L=ns.L
L.immuneTarget="Select a living hostile NPC to check immunity notes."
L.immuneOnly="Current target only"
L.immuneSession="NPC type   Explicit marks saved"
L.immuneCount="Immune results seen %d. The game does not identify the responsible ability."
L.immuneMarks="Confirmed immunity   "
L.immuneNone="No confirmed immunities."
L.immuneSeen="Immune result observed. Use /stempo immune to review."
L.immuneNames={stun="Cheap Shot and Kidney Shot",bleed="Garrote and Rupture",poison="Poisons",gouge="Gouge",kick="Kick"}
L.immuneReset="Session and saved immunity notes cleared."

-- UNIT_COMBAT identifies the recipient but supplies neither caster nor
-- spell ID. An unattributed event must never disable a player's ability.
-- Only a player's explicit notes suppress recommendations. No GUIDs,
-- names or combat values are persisted. Keep at most 64 NPC types.
local notes,order,temporary,saved={}, {}, nil,{}
local function readable(v)
    return issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v)
end
local function read(fn,...)
    if not fn then return end
    local ok,value=pcall(fn,...)
    if ok and readable(value) then return value end
end
local function validID(id)
    return readable(id) and type(id)=="string" and #id<=10 and id:match("^[1-9]%d*$") and tonumber(id)<=2147483647
end
local function inspectable(t)
    return readable(t) and type(t)=="table" and canaccesstable and canaccesstable(t)
end
local function entry(unit,create)
    if not readable(unit) or type(unit)~="string" or read(UnitIsPlayer,unit)~=false
        or (UnitPlayerControlled and read(UnitPlayerControlled,unit)~=false) then return end
    local npc=ns.PublicCreatureID(unit)
    if not npc then
        if unit~="target" then return end
        if create and not temporary then temporary={count=0} end
        return temporary,false
    end
    local id=tostring(npc)
    if (create or saved[id]) and not notes[id] then
        if #order>=64 then notes[table.remove(order,1)]=nil end
        order[#order+1]=id
        notes[id]={count=0}
        if saved[id] then for k,v in pairs(saved[id]) do if k~="id" then notes[id][k]=v end end end
    end
    return notes[id],true,id
end

function ns.ResetImmuneTarget()
    temporary=nil
end

function ns.Immunity(unit)
    if not temporary and #order==0 and not next(saved) then return end
    return entry(unit,false)
end

function ns.NoteImmune(unit,kind)
    if not ns.db.enabled or not ns.IsTargetUnit(unit) or not readable(kind) or kind~="IMMUNE" then return end
    if not ns.ValidTarget() then return end
    local row=entry("target",true)
    if row then row.count=math.min(9999,row.count+1) end
end

local effects={"stun","bleed","poison","gouge","kick"}
-- Only explicit marks cross a login. Anonymous observations cannot
-- displace a saved mark, even when many other enemies return IMMUNE.
function ns.LoadImmunity()
    notes,order,temporary,saved={},{},nil,{}
    local old=ns.db.immuneMarks
    ns.db.immuneMarks={}
    if not inspectable(old) then return end
    for i=math.max(1,#old-63),#old do
        local m=old[i]
        if inspectable(m) and validID(m.id) and not saved[m.id] then
            local copy={id=m.id}
            for _,k in ipairs(effects) do
                if readable(m[k]) and m[k]==true then copy[k]=true saved[m.id]=copy end
            end
            if saved[m.id] then table.insert(ns.db.immuneMarks,copy) end
        end
    end
end
local function persist(id,row)
    if not id then return end
    local list=ns.db.immuneMarks
    if saved[id] then
        for i,m in ipairs(list) do if m.id==id then table.remove(list,i) break end end
        saved[id]=nil
    end
    local copy={id=id}
    for _,k in ipairs(effects) do if row[k] then copy[k]=true saved[id]=copy end end
    if saved[id] then
        if #list>=64 then saved[table.remove(list,1).id]=nil end
        list[#list+1]=copy
    end
end
function ns.ImmuneCommand(arg)
    if not readable(arg) or type(arg)~="string" then return end
    if arg=="poisons" then arg="poison" end
    if arg=="reset" then
        notes,order,temporary,saved,ns.db.immuneMarks={},{},nil,{},{}
        ns.SettingsChanged("immune")
        return print(L.immuneReset)
    end
    if arg~="" and arg~="clear" and not L.immuneNames[arg] then return print(L.immuneHelp) end
    if not ns.ValidTarget() or read(UnitIsPlayer,"target")~=false then return print(L.immuneTarget) end
    local row,shared,id=entry("target",arg~="" and arg~="clear")
    if shared==nil then return print(L.immuneTarget) end
    if row and arg~="" then
        if arg=="clear" then
            for _,effect in ipairs(effects) do row[effect]=nil end
            row.count=0
        else
            row[arg]=true
        end
        persist(id,row)
        ns.SettingsChanged("immune")
    end
    local list={}
    for _,effect in ipairs(effects) do
        if row and row[effect] then list[#list+1]=L.immuneNames[effect] end
    end
    print((shared and L.immuneSession or L.immuneOnly).."   "..L.immuneCount:format(row and row.count or 0))
    print(#list>0 and (L.immuneMarks..table.concat(list,", ")) or L.immuneNone)
end

-- Manual, out-of-combat comparisons. Reuse Lab's input validation and
-- hold the encounter constant for each row. No equipment or profile writes.
local _,ns=...
local fmt=string.format
local function copy(t)
    local r={}
    for k,v in pairs(t or {}) do r[k]=type(v)=="table" and copy(v) or v end
    return r
end
local function add(rows,name,r)
    if r then rows[#rows+1]={name=name,data=r} end
end
local function upgrade(i,change)
    local alt=copy(i)
    alt.first=nil
    alt.upgrade=change
    local r,err=ns.LabCompare(alt)
    if not r then return nil,err end
    return r.upgrade,r.upgradeError
end
local function words(arg)
    local t={}
    for w in arg:gmatch("%S+") do t[#t+1]=w end
    return t
end
function ns.Arsenal(arg)
    local w=words(arg)
    local mode=w[1] or "gear"
    if mode=="help" then
        print("/stempo upgrades weapon MAIN SPEED OFF SPEED strike|dagger")
        print("/stempo upgrades enchant MAIN_DELTA OFF_DELTA CRIT_DELTA   e.g. 5 0 0.01")
        print("/stempo upgrades talents 2 5 3   or   upgrades poisons   or   upgrades gear")
        print("Use mean hit damage after penalties. Crit is a fraction. Set the baseline with lab demo, lab live or lab gear.")
        return
    end
    local i,source=ns.LabSource()
    i.first=nil
    local rows={}
    local base,err=ns.LabRun(i)
    if not base then return nil,err end
    add(rows,"Baseline",base)
    local function candidate(name,change)
        local r,why=upgrade(i,change)
        if not r then return why or "Check the candidate values." end
        add(rows,name,r)
    end
    if mode=="weapon" and #w==6 and (w[6]=="strike" or w[6]=="dagger") then
        for j=2,5 do if not tonumber(w[j]) then return nil,"Enter numeric weapon values." end end
        if tonumber(w[5])<=0 or tonumber(w[5])>20 then return nil,"Invalid swing speed." end
        err=candidate(w[6]=="strike" and "Strike pair" or "Dagger pair",{main=tonumber(w[2]),speed=tonumber(w[3]),
            off=tonumber(w[4]),offSpeed=tonumber(w[5]),dagger=w[6]=="dagger",known={backstab=true}})
    elseif mode=="enchant" and (#w==4 or #w==1) then
        local m,o,c=tonumber(w[2] or "5"),tonumber(w[3] or "0"),tonumber(w[4] or "0")
        if not m or not o or not c or (o~=0 and (i.off or 0)<=0) then return nil,"Check damage deltas and the off-hand." end
        err=candidate(fmt("%+g / %+g / %+.1f%%",m,o,c*100),{main=i.main+m,off=(i.off or 0)+o,crit=(i.crit or .1)+c})
        if not err and #w==1 then
            err=candidate("+1% crit",{crit=(i.crit or .1)+.01})
            if (i.off or 0)>0 then err=err or candidate("+5 off-hand",{off=i.off+5}) end
        end
    elseif mode=="talents" and (#w==4 or #w==1) then
        if #w==4 then
            err=candidate("Custom ranks",{talents={efficient=tonumber(w[2]) or -1,lethality=tonumber(w[3]) or -1,sliceTalent=tonumber(w[4]) or -1}})
        else
            for _,spec in ipairs({{"Strike rank 2","efficient",2},{"Lethality 5","lethality",5},{"Slice rank 3","sliceTalent",3}}) do
                err=err or candidate(spec[1],{talents={[spec[2]]=spec[3]}})
            end
        end
    elseif mode=="poisons" and #w==1 then
        for _,a in ipairs({"instant","deadly"}) do
            for _,b in ipairs({"instant","deadly"}) do
                if (i.off or 0)>0 or b=="instant" then
                    err=err or candidate(a..((i.off or 0)>0 and " / "..b or ""),{poison=a,offPoison=b})
                end
            end
        end
    elseif mode=="gear" and #w<=1 then
        if i.upgrade then err=candidate("Lab candidate",i.upgrade) end
        -- Sensitivity checks, never suggestions to buy an unidentified item.
        err=err or candidate("Main hit +5%",{main=i.main*1.05})
        if (i.off or 0)>0 then err=err or candidate("Off hit +5%",{off=i.off*1.05}) end
    else return nil,"Use /stempo upgrades help." end
    if err then return nil,err end
    return {rows=rows,source=source,mode=mode,pack=i.pack or 1,pulls=i.pulls or 1}
end
function ns.ChainLab(arg)
    local i,source=ns.LabSource()
    local x=ns.virtuoso.chain
    local pulls=arg=="" and 3 or tonumber(arg)
    if not pulls or pulls<1 or pulls>5 or pulls%1~=0 then return nil,"Use /stempo chain 1 to 5." end
    i.first,i.pulls,i.upgrade=nil,pulls,nil
    if source=="Recent sample" and x.median and i.enemy==x.key then i.gap=x.median end
    local rows={}
    local base,err=ns.LabRun(i)
    if not base then return nil,err end
    add(rows,"Current plan",base)
    if i.cp and i.cp>0 then
        i.first="evis"
        add(rows,"Finish now",ns.LabRun(i))
    end
    i.first=i.dagger and "backstab" or "strike"
    add(rows,"Build first",ns.LabRun(i))
    i.first=nil
    for _,cp in ipairs({2,3,4}) do
        if cp~=(i.threshold or 3) then
            local t=copy(i)
            t.threshold=cp
            add(rows,cp.." CP",ns.LabRun(t))
        end
    end
    if pulls>=2 and i.known and (i.known.blade or i.known.cold or i.known.rush) then
        i.burstFrom=2
        add(rows,"Burst on pull 2",ns.LabRun(i))
    end
    return {rows=rows,source=source,mode="chain",pack=i.pack or 1,pulls=pulls,gap=i.gap or 2}
end

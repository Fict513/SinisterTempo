local _,ns=...
local matched,errorSum=0,0
-- Spell ranks that deal poison damage. Never classify anonymous damage
-- or enchant identifiers as a combat spell.
local poisons={[8680]=true,[8685]=true,[8689]=true,[11335]=true,[11336]=true,[11337]=true,
    [2818]=true,[2819]=true,[11353]=true,[11354]=true,[25349]=true,
    [13218]=true,[13222]=true,[13223]=true,[13224]=true}
local poisonDamage,meterDamage,meterFights=0,0,0
function ns.PoisonTotals() return poisonDamage,meterDamage,meterFights end
local L=ns.L
local min,max,abs=math.min,math.max,math.abs
local run,baseline,ratios,bonus,pending,generation,accepted,reason
local function readable(x)
    return issecretvalue and not issecretvalue(x) and canaccessvalue and canaccessvalue(x)
end
local function number(x)
    if readable(x) and type(x)=="number" and x>=0 and x<math.huge then return x end
end
local function plain(t)
    return readable(t) and type(t)=="table" and canaccesstable and canaccesstable(t)
end
local function query(f,...)
    if not f then return end
    local ok,v=pcall(f,...)
    if ok and readable(v) then return v end
end
local function outside()
    return C_DamageMeter and Enum and Enum.DamageMeterType and not InCombatLockdown()
        and query(UnitAffectingCombat,"player")==false and query(C_DamageMeter.IsDamageMeterAvailable)==true
end
-- Keep a set of IDs only in memory. A new, unique session with matching
-- duration is required before reading this player's spell totals.
local function sessions()
    if not outside() then return end
    local list=query(C_DamageMeter.GetAvailableCombatSessions)
    if not plain(list) or #list>256 then return end
    local seen={}
    for i=1,#list do
        local row=list[i]
        if not plain(row) then return end
        local id=number(row.sessionID)
        if not id or id<=0 or seen[id] then return end
        seen[id]=number(row.durationSeconds) or -1
    end
    return seen
end
local function spells(id)
    local kind=Enum.DamageMeterType.DamageDone
    if not number(kind) then return end
    local session=query(C_DamageMeter.GetCombatSessionFromID,id,kind)
    if not plain(session) or not plain(session.combatSources) or #session.combatSources>100 then return end
    local guid
    for _,v in ipairs(session.combatSources) do
        if not plain(v) or not readable(v.isLocalPlayer) then return end
        if v.isLocalPlayer==true then
            if guid or not readable(v.sourceGUID) or type(v.sourceGUID)~="string" or v.sourceGUID=="" then return end
            guid=v.sourceGUID
        end
    end
    if not guid then return end
    local data=query(C_DamageMeter.GetCombatSessionSourceFromID,id,kind,guid,nil)
    if not plain(data) or not plain(data.combatSpells) or #data.combatSpells>256 then return end
    local totals={}
    for _,row in ipairs(data.combatSpells) do
        if not plain(row) then return end
        local spell,total=number(row.spellID),number(row.totalAmount)
        if not spell or not total or totals[spell] then return end
        totals[spell]=total
    end
    return totals
end
local function collect(record,elapsed)
    local old=baseline
    baseline=sessions()
    if not baseline then reason="meter" return end
    if not old or not record or record.skip or not record.key or elapsed<1 then reason="coverage" return end
    local id
    for k,duration in pairs(baseline) do
        if not old[k] then
            if id or duration<=0 or abs(duration-elapsed)>max(1,elapsed*.15) then reason="ambiguous" return end
            id=k
        end
    end
    if not id then reason="ambiguous" return end
    local totals=spells(id)
    if not totals then reason="source" return end
    local used=false
    for spell,raw in pairs(record.amount) do
        local value=totals[spell]
        if value and raw>0 then
            local ratio=value/raw
            if ratio>=.25 and ratio<=2.5 then
                local expected=record.expected[spell]
                if expected and expected>0 then
                    matched,errorSum=matched+1,errorSum+math.abs(expected-value)/value
                    if ns.VirtuosoDamage and record.moves then ns.VirtuosoDamage(record.moves[spell],expected,value) end
                end
                local group=ratios[record.key]
                if not group then
                    if #ratios>=24 then ratios[table.remove(ratios,1)]=nil end
                    ratios[#ratios+1]=record.key
                    group={}
                    ratios[record.key]=group
                end
                local row=group[spell] or {}
                group[spell]=row
                if #row>=8 then table.remove(row,1) end
                row[#row+1]=ratio
                used=true
            end
        end
    end
    if used then
        accepted=accepted+1
        reason="ok"
        local total,poison=0,0
        for spell,damage in pairs(totals) do
            total=total+damage
            if poisons[spell] then poison=poison+damage end
        end
        if total>0 and total<1e12 then
            if ns.ApexPoison then ns.ApexPoison(record.key,poison,total) end
            if ns.PlaybookMeter then ns.PlaybookMeter(record.key,record.start,elapsed,total) end
            meterFights=meterFights+1
            poisonDamage,meterDamage=poisonDamage+poison,meterDamage+total
        end
    else reason="coverage" end
end
function ns.ResetOutcomes()
    matched,errorSum=0,0
    poisonDamage,meterDamage,meterFights=0,0,0
    generation=(generation or 0)+1
    run,baseline,ratios,bonus,pending,accepted,reason=nil,nil,{}, {},nil,0,"meter"
    if ns.db and ns.db.enabled and ns.db.adaptive then baseline=sessions() end
    if baseline then reason="coverage" end
end
function ns.OutcomeEvent(event)
    if event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_LEVEL_UP"
        or event=="PLAYER_TALENT_UPDATE" or event=="TRAIT_CONFIG_UPDATED" or event=="PLAYER_SPECIALIZATION_CHANGED" then
        ns.ResetOutcomes()
        ns.ResetShadow()
        ns.ResetTicks()
    elseif event=="PLAYER_LEAVING_WORLD" or event=="ADDON_RESTRICTION_STATE_CHANGED" or event=="PLAYER_DEAD" then
        generation=generation+1
        run,baseline,pending=nil,nil,nil
        ns.ResetTicks()
    elseif event=="PLAYER_TARGET_CHANGED" then
        pending=nil
        if run and run.key then run.skip=true end
    elseif event=="PLAYER_REGEN_DISABLED" then
        generation=generation+1
        pending=nil
        ns.ResetTicks()
        if ns.db.enabled and ns.db.adaptive and C_DamageMeter then
            run={start=GetTime(),amount={},expected={}}
        end
    elseif event=="PLAYER_REGEN_ENABLED" then
        pending=nil
        ns.ResetTicks()
        local record=run
        run=nil
        if record then
            local token,elapsed=generation,GetTime()-record.start
            C_Timer.NewTimer(.6,function()
                if generation==token and ns.db.enabled and ns.db.adaptive and not InCombatLockdown() then
                    collect(record,elapsed)
                end
            end)
        end
    end
end
-- Eligible casts only. Never assign UNIT_COMBAT feedback or another
-- player's damage to a particular action. Keep the unadjusted denominator.
function ns.NoteCast(id,s,now)
    pending=nil
    local k=s.known
    if not k or not s.config or not s.config.adaptive or not InCombatLockdown() then return end
    local move=id==k.strike and "strike" or id==k.backstab and "backstab" or id==k.evis and "evis" or id==k.shank and "shank"
    if id==k.shank or move=="strike" or move=="backstab" then
        if s.valid and s.cp and s.cp<=3 and s.usable[id==k.shank and "shank" or move] then
            pending={pull=ns.CurrentPull(),id=id,start=now,before=s.cp,shank=id==k.shank}
        end
    end
    if id==k.shank or id==k.rush then ns.ResetTicks() end
    if not run or not move then return end
    local a=ns.CurrentPull()
    if not a or not a.key or not s.model or not s.planAt or a~=s.observedPull
        or now-s.planAt>1.25 or not s.usable[move] or (run.key and run.key~=a.key) then run.skip=true return end
    local m=s.model
    local raw=m.raw or m
    local field=move=="shank" and "shankDamage" or move
    local value=raw[field]
    if move=="evis" then value=value and value[s.cp] end
    if not value or value<=0 then run.skip=true return end
    run.key=a.key
    run.moves=run.moves or {}
    run.moves[id]=move
    run.amount[id]=(run.amount[id] or 0)+value
    local expected=move=="evis" and m.evis[s.cp] or m[field]
    run.expected[id]=(run.expected[id] or 0)+expected
end
function ns.ObservePoints(s,now)
    if not pending then return end
    local p=pending
    if not p.pull or p.pull~=ns.CurrentPull() or not s.cp or not s.valid or now-p.start>.45 or s.cp<p.before then
        pending=nil return
    end
    if s.cp==p.before then return end
    pending=nil
    local gain=s.cp-p.before
    if gain>2 then return end
    local row=bonus[p.id] or {}
    bonus[p.id]=row
    if #row==24 then table.remove(row,1) end
    row[#row+1]=gain
end
function ns.BonusRate(id)
    local row=bonus[id]
    if not row or #row<6 then return end
    local n=0
    for _,v in ipairs(row) do if v==2 then n=n+1 end end
    return n/#row,#row
end
function ns.Calibrate(s,m)
    local current=ns.CurrentPull()
    local group=current and ratios[current.key]
    if not group then return end
    for _,key in ipairs({"strike","backstab","evis","shank"}) do
        local field=key=="shank" and "shankDamage" or key
        local data=group[s.known[key]]
        if data and #data>=3 and m[field] then
            local sum=0
            for _,v in ipairs(data) do sum=sum+v end
            -- Shrink noisy samples toward the weapon model. Conservative
            -- estimates only, with effects limited to this enemy and gear.
            local scale=min(1,max(.65,(sum+3)/(#data+3)))
            if ns.ApexCalibration then ns.ApexCalibration(current.key,key,scale,#data) end
            if scale<1 then
                if not m.raw then m.raw={strike=m.strike,backstab=m.backstab,evis=m.evis,shankDamage=m.shankDamage} end
                if key=="evis" then
                    local values={}
                    for cp,v in ipairs(m.evis) do values[cp]=v*scale end
                    m.evis=values
                else m[field]=m[field]*scale end
                if m.minimum and m.minimum[key] then
                    if key=="evis" then
                        local low={}
                        for cp,v in ipairs(m.minimum.evis) do low[cp]=v*scale end
                        m.minimum.evis=low
                    else m.minimum[key]=m.minimum[key]*scale end
                end
            end
        end
    end
end
L.outcomeStatus={meter="No readable completed meter session.",coverage="Waiting for a complete, single-target spell sample.",
    ambiguous="No unique new session with a matching duration.",source="Local player spell totals unavailable.",ok="Local player spell totals matched."}
L.outcomeLine="Personal damage   %d matched fights   %s"
L.outcomeBonus="%s   Two-point gains %.0f%% of %d observed gains"
L.outcomeScale="%s   %d matching fights   Estimated adjustment %.0f%%"
function ns.OutcomeReport()
    print(L.outcomeLine:format(accepted,L.outcomeStatus[reason]))
    if meterDamage>0 then print(("Recognized poison damage   %.0f   %.1f%% of matched spell totals"):format(poisonDamage,100*poisonDamage/meterDamage)) end
    if matched>0 then print(("Before adjustment   %.1f%% mean absolute error across %d matched spell totals"):format(100*errorSum/matched,matched)) end
    local a=ns.CurrentPull()
    local group=a and ratios[a.key]
    for _,key in ipairs({"strike","backstab","evis","shank"}) do
        local id=ns.book.known[key]
        if id then
            local chance,n=ns.BonusRate(id)
            if chance then print(L.outcomeBonus:format(ns.book.labels[key] or key,100*chance,n)) end
            local sample=group and group[id]
            if sample and #sample>=3 then
                local sum=0
                for _,v in ipairs(sample) do sum=sum+v end
                print(L.outcomeScale:format(ns.book.labels[key] or key,#sample,100*(min(1,max(.65,(sum+3)/(#sample+3)))-1)))
            end
        end
    end
end

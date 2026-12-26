-- Personal combat trials. Compare two manually selected Eviscerate thresholds.
-- Keep unmatched observations in memory. Persist only de-identified pairs.
local _,ns=...
local fmt,abs,min,max=string.format,math.abs,math.min,math.max
local limit,minimum,ttl=32,8,600
local trial,run,waiting,rejected,lastReason,xpWindow
local function number(n,lo,hi)
    return type(n)=="number" and n>=lo and n<=hi
end
local function threshold(n)
    return n==2 or n==3 or n==4
end
local function read(fn,...)
    if not fn then return end
    local ok,v=pcall(fn,...)
    if ok and issecretvalue and not issecretvalue(v) and canaccessvalue and canaccessvalue(v) then return v end
end
local function restore(p)
    if type(p)~="table" or not number(p.a,1,180) or not number(p.b,1,180)
        or type(p.firstA)~="boolean" then return end
    if (p.ca~=nil or p.cb~=nil) and not (number(p.ca,0,p.a+1.5) and number(p.cb,0,p.b+1.5)) then return end
    if (p.ha~=nil or p.hb~=nil) and not (number(p.ha,-100,100) and number(p.hb,-100,100)) then return end
    if p.xp~=nil and not (number(p.xp,1,1e8) and p.xp%1==0) then return end
    return {a=p.a,b=p.b,firstA=p.firstA,ca=p.ca,cb=p.cb,ha=p.ha,hb=p.hb,xp=p.xp}
end
function ns.InitTrials(reset)
    run,waiting,rejected,lastReason,xpWindow=nil,{},0,nil,nil
    local t=ns.db.combatTrials
    trial=nil
    if not reset and type(t)=="table" and t.version==1 and type(t.enabled)=="boolean"
        and threshold(t.a) and threshold(t.b) and t.a~=t.b and type(t.rows)=="table" then
        trial={version=1,enabled=t.enabled,a=t.a,b=t.b,rows={}}
        for i=max(1,#t.rows-limit+1),#t.rows do
            local pair=restore(t.rows[i])
            if pair then table.insert(trial.rows,pair) end
        end
    end
    ns.db.combatTrials=trial
end
local function reject(why)
    run=nil
    rejected,lastReason=rejected+1,why
end
local function setupIssue(c)
    if not c.enabled then return "Enable advice with /stempo on." end
    if c.preset~="normal" or c.fight~="level" then return "Choose Leveling with /stempo level." end
    if not c.adaptive then return "Enable pull tracking with /stempo adaptive on." end
    if c.autoFinish then return "Use /stempo finishers locked." end
    if not c.levelDirect then return "Choose direct damage with /stempo leveling direct." end
    if c.threshold~=trial.a and c.threshold~=trial.b then return "Choose /stempo threshold "..trial.a.." or "..trial.b.."." end
    if not ns.book or not ns.book.weaponID or not ns.book.known.evis then return "Check weapon and Eviscerate availability." end
end
local changes={PLAYER_LEVEL_UP=true,PLAYER_EQUIPMENT_CHANGED=true,PLAYER_TALENT_UPDATE=true,
    TRAIT_CONFIG_UPDATED=true,PLAYER_SPECIALIZATION_CHANGED=true,WEAPON_SLOT_CHANGED=true,
    WEAPON_ENCHANT_CHANGED=true,SPELLS_CHANGED=true,ADDON_RESTRICTION_STATE_CHANGED=true,
    PLAYER_ENTERING_WORLD=true,PLAYER_LEAVING_WORLD=true}
local function grouped()
    return IsInGroup and read(IsInGroup)~=false
end
function ns.TrialEvent(event)
    if not trial or not trial.enabled then return end
    if xpWindow and (changes[event] or event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_DEAD") then
        if GetTime()-xpWindow.kill<=1.2 then xpWindow.reward=nil end
        xpWindow=nil
    end
    if changes[event] then
        waiting={}
        if run then reject("Setup or access changed.") end
    elseif event=="PLAYER_REGEN_DISABLED" then
        local c=ns.RotationConfig()
        local issue=setupIssue(c)
        if issue then return reject(issue) end
        if grouped() then return reject("Solo field pulls only.") end
        run={arm=c.threshold,at=GetTime(),hp=ns.ApexHealth("player")}
    elseif run then
        if event=="PLAYER_TARGET_CHANGED" or event=="PLAYER_DEAD" or event=="UNIT_MAXHEALTH"
            or event=="UNIT_MAXPOWER" then
            reject("Target, life or resource limits changed.")
        elseif event=="UNIT_TARGET" or event=="NAME_PLATE_UNIT_REMOVED" then
            if ns.ExtraAttacker() then reject("Extra attacker observed.") end
        end
    end
end

-- Fieldbook already catches setup changes within an encounter. Freeze the
-- remaining conditions once, then compare across pulls without retaining a
-- reference to the mutable settings, book, or live decision after combat.
local fields={"weapon","offhand","lethality","efficient","sliceTalent","flash","boot",
    "strategy","goal","opener","dagger","kick","kickHeals","kickPredict","cleave","burst",
    "rush","blade","cold","held","burstOnly","margin","survival"}
local moves={"strike","backstab","shank","evis","slice","ambush","garrote","cheap"}
local function context(p,s)
    local level=read(UnitLevel,"target")
    local hp,raw=ns.ApexHealth("target")
    if not number(level,1,100) or level%1~=0 or not hp or hp<.90 or not p.setup.weapon then return end
    local id={p.key,level,math.floor(raw/hp+.5),s.maximum,s.cp}
    for _,k in ipairs(fields) do id[#id+1]=tostring(p.setup[k]) end
    for _,k in ipairs(moves) do id[#id+1]=s.known[k] or 0 end
    return table.concat(id,"/"),hp
end
function ns.TrialDecision(s,key,reason,now)
    local r=run
    if not r then return end
    local p=ns.CurrentPull()
    if r.kill or not p or not p.full or not p.key or not p.key:match("^%d+/%d+/field$")
        or p.mixed or not p.setup or (r.pull and p~=r.pull) or not s.valid or not s.short
        or not s.known or not s.known.evis or s.config.threshold~=r.arm or ns.FinishAt(s)~=r.arm
        or s.config.autoFinish or not s.config.adaptive or not s.config.levelDirect
        or not number(s.cp,0,5) or not number(s.maximum,1,1000) or not number(s.energy,0,s.maximum)
        or s.melee~=true or s.busy or s.stealth or s.switchOnly or s.switchLeft or s.defense
        or s.extraRisk or s.crowded or s.ccRisk or s.cleaveWindow or s.controlled or s.interruptible
        or reason=="CLIENT" or reason=="GUIDE" then return reject("Incomplete or mixed field pull.") end
    if not r.pull then
        if abs(p.time-r.at)>1 or now-p.time>1 or ns.ExtraAttacker()
            or (UnitIsTapDenied and read(UnitIsTapDenied,"target")~=false) then
            return reject("Late start or shared pull.")
        end
        r.context,r.targetStart=context(p,s)
        if not r.context then return reject("Need a fresh enemy with readable level and health.") end
        r.pull,r.energy=p,s.energy
    end
    r.cue=key=="evis" and reason=="SPEND" and s.usable.evis and s.cp==r.arm and now or nil
end
function ns.TrialCast(id,s,now)
    local r=run
    if not r then return end
    if not id or not s or not r.pull or r.pull~=ns.CurrentPull() or r.pull~=s.trialPull then
        return reject("Cast could not be matched to this pull.")
    end
    local k=s.known
    if id==k.evis and r.cue and number(now-r.cue,0,1.25) and s.cp==r.arm then
        r.spent=true
    elseif (id~=k.strike and id~=k.backstab and id~=k.shank) or not s.cp or s.cp>=r.arm then
        return reject("Different finisher, extra ability or cooldown.")
    end
    r.cue=nil
end
function ns.TrialKill(p,now)
    local r=run
    if not r then return end
    if p~=r.pull or p.mixed or r.kill or not r.spent or p.spend~="evis" or not p.opening
        or p.cooldown or p.firstThreat or grouped() or ns.ExtraAttacker()
        or not number(now-p.time,1,180) then return reject("Need one clean kill with the selected finisher.") end
    r.kill,r.seconds,r.opening=now,now-p.time,p.opening
    local hp=ns.ApexHealth("player")
    if hp and r.hp then r.loss=(r.hp-hp)*100 end
end
local function prune(now)
    for i=#waiting,1,-1 do
        if not number(now-waiting[i].at,0,ttl) then table.remove(waiting,i) end
    end
end
local function comparable(x,y)
    return x.arm~=y.arm and x.context==y.context and x.opening==y.opening and abs(x.energy-y.energy)<=5
        and abs(x.targetStart-y.targetStart)<=.025
        and (not x.hp and not y.hp or x.hp and y.hp and abs(x.hp-y.hp)<=.10)
end
local function match(row)
    prune(row.at)
    for i=#waiting,1,-1 do
        local prev=waiting[i]
        if comparable(prev,row) then
            table.remove(waiting,i)
            local x,y=prev,row
            if x.arm~=trial.a then x,y=y,x end
            local pair={a=x.seconds,b=y.seconds,firstA=x==prev}
            if x.cap and y.cap then pair.ca,pair.cb=x.cap,y.cap end
            if x.loss and y.loss then pair.ha,pair.hb=x.loss,y.loss end
            local rows=trial.rows
            if #rows>=limit then table.remove(rows,1) end
            rows[#rows+1]=pair
            -- Let Apex finish the full ambiguity window. Read a single equal
            -- XP increment per kill, never a quest/travel-inclusive session rate.
            if prev.reward and row.reward then
                C_Timer.NewTimer(1.25,function()
                    local a,b=prev.reward,row.reward
                    if trial and trial.enabled and trial.rows==rows and a and b and not a.ambiguous and not b.ambiguous
                        and number(a.xp,1,1e8) and a.xp%1==0 and a.xp==b.xp then pair.xp=a.xp end
                end)
            end
            return
        end
    end
    if #waiting>=12 then table.remove(waiting,1) end
    waiting[#waiting+1]=row
end
function ns.TrialEnd(last)
    local r=run
    run=nil
    if not r then return end
    local t=last and last.total
    if not r.kill or not t or last.partial or last.mixed or r.pull.mixed or setupIssue(ns.RotationConfig())
        or ns.db.threshold~=r.arm or not number(GetTime()-r.kill,0,1.5)
        or not number(t.duration,r.seconds-1,r.seconds+1.5) then
        return reject("Fight incomplete or combat extended past the kill.")
    end
    if number(t.energySeen,t.duration*.8,t.duration+.001) and number(t.midCap,0,t.energySeen) then r.cap=t.midCap end
    local reward=ns.apex and ns.apex.pending
    if reward and reward.at==r.kill and reward.key==r.pull.key then r.reward,xpWindow=reward,r end
    r.pull=nil
    match(r)
end

local function median(t)
    table.sort(t)
    local i=math.floor((#t+1)/2)
    return (t[i]+t[#t+1-i])/2
end
-- Exact two-sided sign test for decisive pairs. A tie is never a win.
-- This is a consistency screen for self-selected pulls, not a guarantee.
local function consistent(a,b)
    local n=a+b
    if n<minimum then return false end
    local term,tail=1,1
    for k=1,min(a,b) do
        term=term*(n+1-k)/k
        tail=tail+term
    end
    return 2*tail<=.05*2^n
end
local function results(out,rows)
    local a,b,deltas,savings={},{},{},{}
    local ca,cb,ha,hb,xp,ta,tb=0,0,0,0,0,0,0
    local ab,ba=0,0
    for i,p in ipairs(rows) do
        a[i],b[i]=p.a,p.b
        deltas[i],savings[i]=p.b-p.a,(p.b-p.a)/max(p.a,p.b)
        local sign=deltas[i]>=.25 and 1 or deltas[i]<=-.25 and -1 or 0
        if sign==1 then out.winsA=out.winsA+1 elseif sign==-1 then out.winsB=out.winsB+1 end
        if p.firstA then out.startsA,ab=out.startsA+1,ab+sign else out.startsB,ba=out.startsB+1,ba+sign end
        if p.ca then ca,cb,out.capPairs=ca+p.ca,cb+p.cb,out.capPairs+1 end
        if p.ha then ha,hb,out.hpPairs=ha+p.ha,hb+p.hb,out.hpPairs+1 end
        if p.xp then xp,ta,tb,out.xpPairs=xp+p.xp,ta+p.a,tb+p.b,out.xpPairs+1 end
    end
    out.timeA,out.timeB,out.delta=median(a),median(b),median(deltas)
    out.detail=fmt("Median kill   %d CP %.1fs   %d CP %.1fs   Wins %d / %d",out.a,out.timeA,out.b,out.timeB,out.winsA,out.winsB)
    local spread=math.floor(#rows/4)
    out.uncertainty=fmt("B minus A   Median %+.2fs   Middle range %+.2f to %+.2fs",out.delta,deltas[1+spread],deltas[#rows-spread])
    if out.capPairs>0 then
        out.capA,out.capB=ca/out.capPairs,cb/out.capPairs
        out.energy=fmt("Mid-fight Energy cap   %.1fs / %.1fs   %d pairs",out.capA,out.capB,out.capPairs)
    end
    if out.hpPairs>0 then
        out.hpA,out.hpB=ha/out.hpPairs,hb/out.hpPairs
        out.health=fmt("Net health loss   %.1f%% / %.1f%%   %d pairs",out.hpA,out.hpB,out.hpPairs)
    end
    if out.xpPairs>=3 then
        out.rateA,out.rateB=3600*xp/ta,3600*xp/tb
        out.xp=fmt("Combat XP/h   ~%.0f / ~%.0f   %d equal-reward pairs",out.rateA,out.rateB,out.xpPairs)
    end
    if #rows<minimum then return end
    if out.startsA<2 or out.startsB<2 then
        out.headline="Try both pull orders before choosing."
        return
    end
    local lead=out.winsA>out.winsB and 1 or -1
    if ab*lead<=0 or ba*lead<=0 or not consistent(out.winsA,out.winsB) or out.delta*lead<.35 or median(savings)*lead<.05 then
        out.headline="No consistent speed advantage yet."
    elseif out.hpPairs>=4 and (out.hpA-out.hpB)*lead>5 then
        out.headline="Faster kills cost more health. No clear choice."
    else
        out.winner=lead==1 and out.a or out.b
        out.headline=fmt("Favor %d CP for speed   %.2fs quicker per pair (median).",out.winner,abs(out.delta))
    end
end
function ns.TrialSummary()
    local out={enabled=false,configured=false,a=2,b=3,pairs=0,needed=minimum,minPairs=minimum,
        waiting=0,rejected=rejected or 0,lastReason=lastReason,winsA=0,winsB=0,startsA=0,startsB=0,
        capPairs=0,hpPairs=0,xpPairs=0,headline="Personal combat trials are off.",
        nextStep="Try /stempo trials start 2 3 to compare locked finishers.",
        detail="Match solo kills with the same enemy and setup.",energy="Energy cap   No matched readings.",
        health="Net health loss   No matched readings.",xp="Combat XP/h   Need 3 equal-reward pairs.",
        uncertainty="Aim for at least eight pairs. Alternate which threshold starts each pair."}
    if not trial then return out end
    prune(GetTime())
    out.configured,out.enabled,out.a,out.b=true,trial.enabled,trial.a,trial.b
    out.pairs,out.waiting=#trial.rows,#waiting
    out.headline=fmt("%d / %d matched pairs   Keep testing.",out.pairs,minimum)
    if out.pairs>0 then results(out,trial.rows) end
    local pending=waiting[#waiting]
    if pending then out.nextArm=pending.arm==out.a and out.b or out.a
    else out.nextArm=out.startsA<=out.startsB and out.a or out.b end
    if not trial.enabled then out.nextStep="Paused. Use /stempo trials resume to continue."
    elseif out.winner then
        out.nextStep=setupIssue(ns.RotationConfig()) or fmt("Try /stempo threshold %d. Keep the result with /stempo trials pause.",out.winner)
    else
        out.nextStep=setupIssue(ns.RotationConfig()) or fmt("%s   /stempo threshold %d   Use Eviscerate at %d CP.",
            pending and "Match last pull" or "Start next pair",out.nextArm,out.nextArm)
    end
    return out
end
local function report()
    local t=ns.TrialSummary()
    print("Personal trials   "..t.headline)
    if t.configured then
        print(fmt("A %d CP   B %d CP   %d pairs saved   %d waiting   %d skipped this session",t.a,t.b,t.pairs,t.waiting,t.rejected))
        if t.lastReason then print("Last skip   "..t.lastReason) end
        if t.pairs>0 then
            print(t.detail)
            print(t.uncertainty)
            print(t.energy)
            print(t.health)
            print(t.xp)
            print("Observed pairs only. Outside damage can affect results. Combat XP excludes downtime.")
        end
    end
    print(t.nextStep)
    return t
end
local function help()
    print("/stempo trials start 2 3   Use two different thresholds from 2 to 4 CP.")
    print("/stempo level   /stempo leveling direct   /stempo adaptive on   /stempo finishers locked")
    print("Change /stempo threshold manually. Alternate A then B, B then A on similar solo enemies.")
    print("Need 8 decisive pairs, both orders, consistent wins and a median lead of at least 5% and 0.35s.")
    print("/stempo trials status   pause   resume   reset   Reset removes all saved pairs.")
end
function ns.TrialCommand(arg)
    if InCombatLockdown() then return print("Wait until combat ends.") end
    arg=(arg or ""):lower():match("^%s*(.-)%s*$")
    if arg=="" then
        ns.TrialReport()
        return report()
    elseif arg=="status" then return report()
    elseif arg=="reset" then
        ns.InitTrials(true)
        return print("Personal combat trials cleared and turned off.")
    elseif arg=="pause" or arg=="resume" then
        if not trial then return help() end
        trial.enabled=arg=="resume"
        if not trial.enabled then
            if xpWindow then xpWindow.reward=nil end
            run,waiting,xpWindow=nil,{},nil
        end
        return report()
    end
    local a,b=arg:match("^start%s+([234])%s+([234])$")
    if not a or a==b then return help() end
    a,b=tonumber(a),tonumber(b)
    if trial and (trial.a~=a or trial.b~=b) then
        return print("Use /stempo trials reset before changing the trial thresholds.")
    end
    trial=trial or {version=1,a=a,b=b,rows={}}
    trial.enabled=true
    ns.db.combatTrials=trial
    print("Saving up to 32 pairs for this character. Your rotation settings stay unchanged.")
    return report()
end

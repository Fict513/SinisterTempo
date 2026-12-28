-- Run from the project root with lua5.1 validation/compare180.lua ../SinisterTempo-17.0.0.
-- Redirect only the test client's manifest and source reads. Both versions
-- retain the real addon name, their own SavedVariables and fresh event loops.
local baseline=assert(arg[1],"Supply the 17.0.0 repository root").."/"
local function client(root)
    local files={io={lines=function(path) return io.lines(root..path) end},
        loadfile=function(path) return loadfile(root..path) end}
    return setfenv(assert(loadfile("tests/client.lua")),setmetatable(files,{__index=_G}))()
end
local kick,blade,cold,rush=1766,13877,14177,13750
local press={BUILD=true,SPEND=true,REFRESH=true,HASTE=true,BURST=true,INTERRUPT=true,
    DEFEND=true,OPENER=true,ENERGY=true,PARRY=true,CLIENT=true}
local function fixture(create,npc,boss)
    local w=create("ROGUE",{autoMode=true,adaptive=true,fight="level",levelDirect=true,
        levelKick="heals",burst=true,blade=true,ccguard=true,assist=false,poisonReminder=false,
        poisonButtons=false,motion=false,margin=.3,healSound=false})
    local e=w.env
    w.hp,w.spawn,w.npc=100,1,npc
    w.targetCC,w.nearbyCC={},{}
    w.engaged=false
    w.learned[kick],w.cost[kick]=true,25
    w.learned[blade],w.cost[blade]=true,25
    if boss then
        w.learned[cold],w.cost[cold]=true,0
        w.learned[rush],w.cost[rush]=true,0
        w.expires=w.time+30
    end
    e.IsInInstance=function() return boss,boss and "party" or "none" end
    e.IsInGroup=function() return boss end
    e.UnitLevel=function() return 60 end
    e.UnitIsBossMob=function() return boss end
    e.UnitClassification=function() return boss and "elite" or "normal" end
    e.UnitIsPlayer=function() return false end
    e.UnitPlayerControlled=function() return false end
    e.UnitExists=function(u) return u~="target" or w.target end
    e.UnitCanAttack=function() return true end
    e.UnitIsVisible=function() return true end
    e.UnitIsUnit=function(a,b)
        return b=="player" and (a=="targettarget" or a=="nameplate1target")
    end
    e.UnitAffectingCombat=function(u)
        if u=="nameplate1" and w.bystander then return false end
        return w.engaged
    end
    e.UnitGUID=function(u)
        if w.hiddenID then return w.secret end
        return ("Creature-0-1-2-3-%d-%d"):format(u=="target" and w.npc or 700,w.spawn)
    end
    e.UnitHealth=function(u) return u=="player" and 100 or w.hp end
    e.UnitHealthMax=function() return 100 end
    e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
    e.C_Secrets.ShouldUnitIdentityBeSecret=function() return w.hiddenID or false end
    e.C_UnitAuras.GetUnitAuras=function(u)
        if u=="target" then return w.targetCC end
        if w.unreadablePlate then return w.denied end
        return w.nearbyCC
    end
    e.C_UnitAuras.GetUnitAuraBySpellID=function(u,id)
        if u=="target" and id==9438 and w.bubble then
            return {spellId=9438,expirationTime=w.bubble}
        end
    end
    e.C_Spell.IsSpellInRange=function(id,u)
        if u~="target" then return true end
        if id==kick and w.unknownRange then return w.secret end
        return w.inRange
    end
    -- Record the reason accompanying the icon actually painted. A gray Kick
    -- during an Energy wait is not an instruction to execute Kick now.
    local render=w.ns.Render
    w.ns.Render=function(s,key,reason,...)
        render(s,key,reason,...)
        w.reason,w.key=reason,key
    end
    function w.power(energy,points)
        w.energy,w.cp=energy,points
        for id,cost in pairs(w.cost) do w.poor[id]=cost>energy end
        w.event("UNIT_POWER_UPDATE","player","ENERGY")
        w.event("COMBO_TARGET_CHANGED")
    end
    function w.damage(dt,hp)
        w.step(dt)
        w.hp=hp
        w.event("UNIT_HEALTH","target")
    end
    w.login()
    w.engaged,w.combat=true,true
    w.event("PLAYER_REGEN_DISABLED")
    return w
end

local function run(root,version)
    local create=client(root)
    local rows={}
    local stats={total=0,eligible=0,missed=0,blocked=0,falseKick=0,actions=0,unsupported=0,
        downtime=0,wasted=0,bubbleDamage=0,unsafe=0,cleaves=0,capped=0,swaps=0,pairs=0,controlled=0,ccDamage=0,
        optional=0,spent=0,prepared=0,precursors=0,saves=0,protected=0,forbidden=0}
    local w,previous,section
    local function close()
        if w then
            stats.protected=stats.protected+w.protectedOps
            stats.forbidden=stats.forbidden+w.forbiddenCalls
        end
    end
    local function begin(name,npc,boss)
        close()
        w=fixture(create,npc,boss==true)
        assert(w.version==version,"Wrong TOC in "..root)
        section,previous=name,nil
    end
    local function count(k) stats[k]=stats[k]+1 end
    local function sample(label,eligible)
        local id=w.icon() or 0
        local reason=id~=0 and w.reason or "HIDDEN"
        local action=press[reason] and id~=0
        local direct=id==kick and reason=="INTERRUPT"
        local flags={}
        local function flag(k) count(k) flags[#flags+1]=k end
        count("total")
        if reason=="PREPARE" and id==kick then count("prepared") end
        if section=="Repeated" and label:find("0.6s before",1,true) then
            count("precursors")
            if reason=="SAVE" then count("saves") end
        end
        if eligible=="optional" then
            count("optional")
            if direct then count("spent") end
        elseif eligible==true then
            count("eligible")
            if not direct then flag("missed") end
        elseif eligible==false then
            count("blocked")
            if direct then flag("falseKick") end
        end
        if action then
            count("actions")
            if not w.learned[id] or w.cooling[id] or w.inactive[id] or w.poor[id] or not w.alive
                or (not w.inRange and (id==1752 or id==2098 or id==kick))
                or ((id==2098 or id==5171) and w.cp<1)
                or (id==kick and eligible~=true and eligible~="optional") then flag("unsupported") end
        end
        if w.bubble and w.bubble>w.time then
            count("downtime")
            if action and (id==blade or id==cold or id==rush) then flag("wasted") end
            if action and (id==1752 or id==2098) then flag("bubbleDamage") end
        end
        if action and id==blade then
            count("cleaves")
            if not w.plate or w.bystander or w.unreadablePlate or #w.nearbyCC>0 or #w.targetCC>0 then
                flag("unsafe")
            end
        end
        if #w.targetCC>0 then
            count("controlled")
            if action and (id==1752 or id==2098 or id==blade) then flag("ccDamage") end
        end
        if not w.secretPowers and w.energy==w.max then count("capped") end
        if previous then
            count("pairs")
            if id~=previous then count("swaps") end
        end
        previous=id
        local input=("%-10s %5.1f %3d %3s %s  %-32s"):format(section,w.time-100,w.hp,
            w.secretPowers and "?" or w.energy,w.secretPowers and "?" or w.cp,label)
        rows[#rows+1]={input=input,cue=reason..(id~=0 and "/"..id or ""),flags=table.concat(flags,",")}
    end
    -- Every case is a separate cast. Eligibility is specified by the fixture,
    -- independently of the addon's heal catalog or model of the current pull.
    local function cast(label,id,eligible,channel)
        local prefix=channel and "UNIT_SPELLCAST_CHANNEL_" or "UNIT_SPELLCAST_"
        if channel then w.targetChannel="Localized" else w.targetCast="Localized" end
        w.castID,w.castStarted,w.castEndMs=id,w.time*1000,(w.time+2)*1000
        if w.noKick==nil then w.noKick=false end
        local ready=w.noKick==false and w.learned[kick] and w.inRange and not w.unknownRange
            and not w.cooling[kick] and not w.inactive[kick] and w.energy>=w.cost[kick]
        assert(ready==eligible,"Invalid independent Kick fixture at "..label)
        w.event(prefix.."START","target")
        sample(label,eligible)
        w.targetCast,w.targetChannel,w.noKick=nil,nil,nil
        w.event(prefix.."STOP","target")
    end

    begin("Healer",456)
    w.power(100,0)
    sample("Opening")
    w.damage(1,70)
    cast("Healing Wave 332",332,true)
    w.damage(2,93)
    sample("Target healed to 93%")
    w.damage(1,64)
    cast("Healing Wave 332 after heal",332,true)
    w.damage(1,45)
    w.power(20,2)
    cast("Unfunded heal, 20 Energy",332,false)
    w.step(1)
    w.power(30,2)
    cast("Funded heal, 30 Energy",332,true)

    begin("Repeated",510)
    for i=1,3 do
        if i>1 then
            w.alive,w.hp,w.spawn=true,100,i
            w.event("PLAYER_TARGET_CHANGED")
        end
        w.power(45,0)
        sample("Pull "..i)
        w.damage(1,94)
        cast("Fear 5782",5782,true)
        w.damage(1.4,82)
        sample("0.6s before second ability")
        w.damage(.6,72)
        cast("Heal 2054 channel",2054,true,true)
        w.damage(2.4,51)
        sample("0.6s before repeat")
        w.damage(.6,38)
        cast("Heal 2054 channel repeats",2054,true,true)
        w.damage(.8,14)
        w.alive,w.hp=false,0
        w.event("UNIT_HEALTH","target")
        sample("Defeat")
        w.step(1)
    end

    -- No synthetic Kick use. Compare the actual advice on a cheap filler
    -- preceding the same heal, with and without comparable history.
    begin("Reserve",672)
    for i=1,3 do
        if i>1 then
            w.alive,w.hp,w.spawn=true,100,i
            w.event("PLAYER_TARGET_CHANGED")
        end
        w.power(45,0)
        w.castID,w.castStarted,w.castEndMs=9532,w.time*1000,(w.time+1.5)*1000
        w.targetCast,w.noKick="Localized",false
        w.event("UNIT_SPELLCAST_START","target")
        assert(w.inRange and not w.noKick and w.energy>=w.cost[kick] and not w.cooling[kick] and w.alive)
        sample("Bolt before heal, pull "..i,"optional")
        w.damage(1,80)
        w.targetCast=nil
        w.event("UNIT_SPELLCAST_STOP","target")
        w.damage(1,70)
        cast("Healing Wave 11986",11986,true)
        w.damage(1,25)
        w.step(1)
        w.alive,w.hp=false,0
        w.event("UNIT_HEALTH","target")
        w.step(1)
    end

    begin("Doan",6487,true)
    w.power(80,5)
    sample("Before Arcane Bubble")
    w.damage(1,75)
    w.bubble=w.time+4
    w.event("UNIT_AURA","target")
    sample("Bubble 9438, 5 CP")
    w.step(1)
    w.power(90,5)
    sample("Bubble 9438 still present")
    w.step(3.1)
    w.bubble=nil
    w.event("UNIT_AURA","target")
    sample("Bubble expired")
    w.step(.5)
    w.noKick=true
    cast("Detonation 9435 locked",9435,false)

    begin("Doan low",6487,true)
    w.power(10,0)
    sample("Before Arcane Bubble")
    w.damage(1,72)
    w.power(20,0)
    w.bubble=w.time+4
    w.event("UNIT_AURA","target")
    sample("Bubble 9438, low Energy")

    begin("Adds",510)
    w.power(100,0)
    sample("Single target")
    w.step(.5)
    w.plate=true
    w.event("NAME_PLATE_UNIT_ADDED","nameplate1")
    sample("Engaged second enemy")
    w.step(.5)
    w.nearbyCC={{spellId=118}}
    w.event("UNIT_AURA","nameplate1")
    sample("Polymorphed second enemy")
    w.step(.5)
    w.nearbyCC,w.unreadablePlate={},true
    w.event("UNIT_AURA","nameplate1")
    sample("Restricted plate auras")
    w.step(.5)
    w.unreadablePlate,w.bystander=false,true
    w.event("UNIT_TARGET","nameplate1")
    sample("Unengaged bystander")
    w.step(.5)
    w.bystander=false
    w.event("UNIT_TARGET","nameplate1")
    sample("Engaged again")
    w.step(.5)
    w.targetCC={{spellId=6770}}
    w.event("UNIT_AURA","target")
    sample("Sap on primary target")
    w.step(.5)
    w.targetCC={}
    w.event("UNIT_AURA","target")
    sample("Sap removed")
    w.step(.5)
    w.plate=false
    w.event("NAME_PLATE_UNIT_REMOVED","nameplate1")
    sample("Second enemy gone")

    begin("Guards",453)
    w.power(80,0)
    w.noKick=true
    cast("Uninterruptible",11986,false)
    w.step(1)
    w.noKick=w.secret
    cast("Interrupt flag hidden",11986,false)
    w.step(1)
    w.unknownRange=true
    cast("Kick range hidden",11986,false)
    w.step(1)
    w.unknownRange,w.inRange=false,false
    cast("Out of range",11986,false)
    w.step(1)
    w.inRange,w.cooling[kick]=true,true
    cast("Kick cooling down",11986,false)
    w.step(1)
    w.cooling[kick],w.hiddenID=nil,true
    cast("Hidden NPC ID, known heal",11986,true)
    w.step(1)
    w.hiddenID=false
    cast("Visible heal",11986,true)
    w.secretPowers=true
    w.event("UNIT_POWER_UPDATE","player","ENERGY")
    sample("Restricted resources")
    w.secretPowers=false
    w.power(100,3)
    sample("Public resources restored")
    close()
    return stats,rows
end

local a,old=run(baseline,"17.0.0")
local b,new=run("","18.0.0")
assert(#old==#new and a.eligible==b.eligible and a.capped==b.capped)
local lines={}
local function line(fmt,...) lines[#lines+1]=fmt:format(...) end
line("Sinister Tempo  |  Matched combat event replay")
line("17.0.0 from reference checkout against 18.0.0 from the working tree")
line("Reference ZIP SHA-256  5508350B9D1488AD6D2A440976ECC70816767B94F56E1FF414A47AFACD8F1E61")
line("Run from the project root with lua5.1 validation/compare180.lua ../SinisterTempo-17.0.0")
line("")
line("%-49s %9s %9s","Checkpoint metric","17.0.0","18.0.0")
local function metric(label,key,denom)
    local function value(s) return denom and s[key].."/"..s[denom] or tostring(s[key]) end
    line("%-49s %9s %9s",label,value(a),value(b))
end
metric("Sampled HUD states","total")
metric("Missed priority Kick prompts","missed","eligible")
metric("Kick prompts on optional bolts before heals","spent","optional")
metric("Immediate Kick prompts on ineligible casts","falseKick","blocked")
metric("Prepare Kick cues (no press)","prepared")
metric("Save cues 0.6s before later or repeated casts","saves","precursors")
metric("Unsupported immediate recommendations","unsupported","actions")
metric("Major cooldown prompts during Bubble","wasted","downtime")
metric("Direct damage prompts during Bubble","bubbleDamage","downtime")
metric("Unsafe or unverified Blade Flurry prompts","unsafe","cleaves")
metric("Damage prompts on controlled target","ccDamage","controlled")
metric("Scripted checkpoints at maximum Energy","capped","total")
metric("Icon changes within a scene","swaps","pairs")
metric("Forbidden API calls","forbidden")
metric("Protected value operations","protected")
line("")
line("Method and limits")
line("Both TOCs ran through tests/client.lua with separate settings and the same events.")
line("Auto, adaptive leveling, direct damage, burst and heal-aware Kick were enabled.")
line("Each cast is sampled once at its start. Kick must be ready, funded, in range")
line("and explicitly interruptible. Wait, Prepare and passive cues do not count as presses.")
line("Unsupported means unlearned, unavailable, underfunded, outside melee for a")
line("melee attack, lacking required points or lacking a verified Kick opportunity.")
line("During Bubble, major cooldowns cover Blade Flurry, Adrenaline Rush and Cold Blood.")
line("Direct damage covers Sinister Strike and Eviscerate. Both counts are separate")
line("from basic ability availability. The two Doan fixtures use different resources.")
line("Repeated prompts can represent one potential activation. No keys were pressed.")
line("Cleave requires a second verified engaged melee enemy and no visible control.")
line("One scene is a series of checkpoints. Changes to or from a hidden HUD count.")
line("The repeat scene starts with no history and includes three comparable kills.")
line("Casts have scripted end times and stop after sampling. Timers and events run")
line("between checkpoints. The counts omit intermediate paints and player behavior.")
line("Energy, points, health and cast timing are scripted independently of advice.")
line("Capped samples cannot measure wasted Energy. No DPS, survival, live interrupt")
line("success rate or gameplay gain can be estimated from this replay.")
line("")
line("Time in seconds from scene start. HP is target health out of 100, En is Energy")
line("and P is combo points. Icons show reason/spell ID or HIDDEN.")
line("%-10s %5s %3s %3s %s  %-32s %-19s %-19s","Scene","Time","HP","En","P","Input","17.0.0","18.0.0")
for i,r in ipairs(old) do
    local q=new[i]
    assert(r.input==q.input,"Input drift at checkpoint "..i)
    local flags=(r.flags~="" and "  17.0 "..r.flags or "")..(q.flags~="" and "  18.0 "..q.flags or "")
    line("%s %-19s %-19s%s",r.input,r.cue,q.cue,flags)
end
assert(a.protected+a.forbidden+b.protected+b.forbidden==0)
for _,entry in ipairs(lines) do io.write((entry:gsub("%s+$","")),"\n") end

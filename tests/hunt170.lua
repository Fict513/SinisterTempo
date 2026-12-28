-- Interaction tests and reusable live-TOC fixture for the local HUD preview.
local create=dofile("tests/client.lua")
local function fixture(mob,configure)
    local w=create("ROGUE",{autoMode=true,adaptive=true,fight="level",levelDirect=true,
        poisonReminder=false,levelKick="heals",motion=false,healSound=false,burst=true},nil,configure)
    local n,e=w.ns,w.env
    w.mob,w.hp,w.target,w.engaged,w.cp,w.energy=mob,100,true,false,1,78
    w.learned[1766],w.cost[1766],w.names[1766]=true,25,"Kick"
    w.learned[13877],w.cost[13877]=true,25
    w.zone=mob==639 and 36 or (mob==6487 or mob==3977) and 189 or 0
    e.GetInstanceInfo=function() return nil,nil,nil,nil,nil,nil,nil,w.zone end
    e.IsInInstance=function() return w.zone~=0,w.zone~=0 and "party" or "none" end
    e.UnitIsPlayer=function() return false end
    e.UnitLevel=function() return 60 end
    e.UnitGUID=function() return ("Creature-0-0-1-1-%d-01"):format(w.mob) end
    e.UnitIsBossMob=function() return w.zone~=0 end
    e.UnitClassification=function() return w.zone~=0 and "elite" or "normal" end
    e.UnitHealthMax=function() return 100 end
    e.UnitHealth=function(u) return u=="player" and 100 or w.hp end
    e.UnitIsUnit=function(u,t) return t=="player" and (u=="targettarget" or u=="nameplate1target") end
    e.UnitIsVisible=function() return true end
    e.UnitCanAttack=function() return true end
    e.UnitExists=function(u) return u~="target" or w.target end
    e.C_Spell.IsSpellInRange=function() return w.inRange end
    e.C_Secrets.ShouldUnitIdentityBeSecret=function() return w.private or false end
    e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
    e.C_UnitAuras.GetUnitAuras=function(u) return u=="target" and {} or w.cc or {} end
    e.C_UnitAuras.GetUnitAuraBySpellID=function(_,id)
        if id==w.aura then return {spellId=id,expirationTime=w.untilTime} end
    end
    e.Enum.TooltipDataType={Unit=2,Item=1}
    e.TooltipDataProcessor={AddTooltipPostCall=function(kind,fn) if kind==2 then w.hover=fn end end}
    function e.GameTooltip:GetUnit() return "Enemy",w.tooltipUnit or "target" end
    function w.lines()
        e.GameTooltip.lines={}
        w.hover(e.GameTooltip)
        return table.concat(e.GameTooltip.lines," ")
    end
    function w.start()
        w.combat,w.engaged=true,true
        w.event("PLAYER_REGEN_DISABLED")
    end
    function w.cast(id,blocked)
        w.targetCast,w.castID,w.noKick="Spell",id,blocked
        w.castStarted,w.castEndMs=w.time*1000,(w.time+1.5)*1000
        w.event("UNIT_SPELLCAST_START","target")
    end
    local render=n.Render
    n.Render=function(s,k,r,...)
        w.snap,w.move,w.reason=s,k,r
        return render(s,k,r,...)
    end
    w.login()
    return w,n
end
if ...=="preview" then return fixture end

local w,n=fixture(589)
assert(w.lines():find("Fireball") and n.PoisonSuggestion(17):find("Mind%-numbing"))
w.command("enemy")
assert(table.concat(w.logs," "):find("20793"))
w.tooltipUnit="mouseover"
assert(w.lines()=="")
w.tooltipUnit=w.secret
assert(w.lines()=="")
w.tooltipUnit=nil
w.command("immune poison")
assert(w.lines():find("Marked immune") and n.PoisonSuggestion(16):find("immunity"))
w.private=true
assert(w.lines()=="" and not n.PoisonSuggestion(17))
w.private=nil
w.mob=12345678
w.event("PLAYER_TARGET_CHANGED")
assert(w.lines()=="" and not n.Snapshot().enemy)
w.command("enemy")
assert(w.logs[#w.logs]:find("No verified profile"))
assert(w.protectedOps+w.forbiddenCalls==0)

w,n=fixture(3977)
assert(w.snap.enemy and w.snap.enemy.id==3977 and not n.CurrentPull())
w.start()
w.hp=80 w.event("UNIT_HEALTH","target")
w.hp=95 w.event("UNIT_HEALTH","target")
assert(w.lines()=="")
w.cast(12039,false)
assert(w.move=="kick" and w.snap.bossHeal and w.reason=="INTERRUPT")
w.cast(12039,true)
assert(w.move~="kick" and w.snap.castLocked and n.HuntCue(w.snap,w.reason):find("cannot interrupt"))
w.command("why")
assert(w.logs[#w.logs]:find("cannot be interrupted"))
w.step(1.6)
assert(not w.snap.enemySpell)

w,n=fixture(639)
w.start()
w.cast(5200,true)
assert(w.snap.enemyPhase=="adds" and not w.snap.safeAdds and not w.snap.ready.blade)
w.event("NAME_PLATE_UNIT_ADDED","nameplate1")
assert(w.snap.safeAdds and w.snap.ready.blade and not w.snap.ready.rush)
w.cc={{spellId=6770}} w.event("UNIT_AURA","nameplate1")
assert(not w.snap.safeAdds and w.move~="blade")
w.cc=nil
w.event("NAME_PLATE_UNIT_REMOVED","nameplate1")
assert(w.move~="blade")
assert(w.protectedOps+w.forbiddenCalls==0)

w,n=fixture(6487)
w.start()
w.aura,w.untilTime=9438,w.time+3
w.event("UNIT_AURA","target")
assert(w.move=="control" and w.reason=="CONTROL" and w.snap.damageImmune==9438)
w.command("why")
assert(w.logs[#w.logs]:find("Pause attacks"))
w.step(3.1)
assert(w.move~="control" and not w.snap.damageImmune)
w.untilTime=w.time+3
w.event("UNIT_AURA","target")
w.aura=nil
w.event("UNIT_AURA","target")
assert(w.move~="control")
assert(w.protectedOps+w.forbiddenCalls==0)
print("Predator integration passed pre-pull target tips, poisons, immunity, target loss, healing, locked casts and safe adds.")

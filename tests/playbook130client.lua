-- Shared public observations for the playbook tests. All hooks run from the real TOC.
local create=dofile("tests/client.lua")
local function start(options,configure)
    local w=create("ROGUE",options or {fight="level",levelDirect=true,threshold=3,dagger=true})
    local e=w.env
    w.engaged,w.hp,w.player,w.mob,w.level,w.enemy=false,1000,100,510,26,26
    w.weapon,w.off=999,1001
    w.learned[53],w.cost[53],w.learned[1766],w.cost[1766]=true,60,true,25
    e.UnitHealth=function(u) if u=="player" then return w.player end return w.hp end
    e.UnitHealthMax=function(u) return u=="player" and 100 or w.maximum or 1000 end
    e.C_Secrets.ShouldUnitHealthMaxBeSecret=function(u) return u=="player" and w.private or false end
    e.UnitLevel=function(u) if u=="player" then return w.level end return w.enemy end
    e.UnitIsPlayer=function() return false end
    e.UnitClassification=function() return w.kind or "normal" end
    e.UnitGUID=function() return "Creature-0-0-0-0-"..w.mob.."-abcdef" end
    e.IsInGroup=function() return w.group or false end
    e.UnitIsTapDenied=function() return w.shared or false end
    e.GetServerTime=function() return w.clock or 1700000000+math.floor(w.time) end
    e.Enum.ItemWeaponSubclass,e.Enum.ItemClass={Dagger=15},{Weapon=2}
    e.GetInventoryItemID=function(_,slot) if slot==16 then return w.weapon end return w.off end
    e.C_Item={GetItemInfoInstant=function(id) return id,"","","INVTYPE_WEAPON",1,2,15 end}
    if configure then configure(w,e) end
    w.login()
    local ns=w.ns
    local observed=ns.PlaybookDecision
    ns.PlaybookDecision=function(s,k,r,t)
        observed(s,k,r,t)
        w.last,w.key,w.reason=s,k,r
    end
    function w.begin()
        w.hp,w.player,w.alive,w.cp,w.energy=w.startHP or w.maximum or 1000,w.startPlayer or 100,true,0,w.startEnergy or 100
        w.event("PLAYER_TARGET_CHANGED")
        w.combat,w.engaged,w.start=true,true,w.time
        w.event("PLAYER_REGEN_DISABLED")
    end
    function w.hit(hp,dt)
        w.step(dt or .5)
        w.hp,w.alive=hp,hp>0
        w.event("UNIT_HEALTH","target")
    end
    function w.cast(id)
        w.event("UNIT_SPELLCAST_SUCCEEDED","player","manual",id)
    end
    function w.finish()
        w.combat,w.engaged=false,false
        w.event("PLAYER_REGEN_ENABLED")
        w.step(w.gap or 2)
        assert(w.protectedOps+w.forbiddenCalls==0)
        return ns.PlaybookSummary()
    end
    function w.kill(move,seconds)
        w.begin()
        w.step(.4)
        w.cast(move or 1752)
        w.hit(750,.4)
        w.player=85
        w.event("UNIT_HEALTH","player")
        w.hit(280,(seconds or 8)-1.3)
        w.hit(0,.5)
        return w.finish()
    end
    function w.check(cmd,text)
        local at=#w.logs
        w.command("playbook "..cmd)
        local output=table.concat(w.logs," ",at+1)
        assert(output:find(text,1,true),output)
    end
    return w
end
return start

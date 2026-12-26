-- The fixture runs the real TOC, engine and manual spell success events.
-- Only replay() supplies copied outcomes for large or conflicting histories.
local start=dofile("tests/crescendo150client.lua")
return function(objective,family,options,configure)
    local w=start(family,options,function(w,e)
        w.xp=10
        e.UnitXP=function() return w.xp end
        e.UnitXPMax=function() return 100000 end
        if configure then configure(w,e) end
    end)
    local ns=w.ns
    function w.cadence(arg) return ns.CadenceCommand(arg) end
    function w.report() return ns.CadenceSummary() end
    if objective then w.cadence(objective) end
    function w.earn(value)
        w.xp=w.xp+value
        w.event("PLAYER_XP_UPDATE","player")
    end
    function w.defeat(id,seconds,loss)
        w.cast(id or 1752)
        w.player=100-(loss or 10)
        w.hit(390,(seconds or 10)-(w.time-w.start)-.5)
        w.hit(0,.5)
    end
    function w.cycle(gain)
        w.mid()
        w.defeat()
        if gain then w.earn(gain) end
        w.finish()
        local rows=ns.db.playbook.rows
        return rows[#rows]
    end
    function w.quiet()
        assert(w.protectedOps+w.forbiddenCalls+w.sentToBars==0)
    end
    return w
end

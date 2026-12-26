-- Exercise the actual TOC and manual spell-success path. The optional
-- replay helper clones only rows that were first observed in this client.
local start=dofile("tests/playbook130client.lua")
local function make(family,opts,configure)
    family=family or 7
    opts=opts or {fight="level",levelDirect=true,threshold=3,autoFinish=true,dagger=family==15}
    local w=start(opts,function(w,e)
        w.family=family
        e.C_Item.GetItemInfoInstant=function(id) return id,"","","INVTYPE_WEAPON",1,2,w.family end
        e.C_Secrets.ShouldUnitStatsBeSecret=function() return w.blocked or false end
        e.UnitDamage=function() return 50,70 end
        e.UnitAttackSpeed=function() return 2 end
        e.C_Spell.GetSpellDescription=function(id)
            if id==1752 then return "20 damage in addition to your normal weapon damage." end
            if id==53 then return "150% weapon damage plus 30" end
            if id==2098 then return "1 point: 30-40 damage 2 points: 120-150 damage 3 points: 200-250 damage 4 points: 270-300 damage 5 points: 350-375 damage" end
        end
        if configure then configure(w,e) end
    end)
    local ns=w.ns
    function w.status() return ns.CrescendoSummary() end
    function w.refresh()
        w.event("UNIT_POWER_UPDATE","player","ENERGY")
        return w.last
    end
    function w.mid(cp)
        w.begin()
        w.cast(1752)
        w.cp=1
        w.hit(930,.8)
        for i=2,cp or 3 do
            w.cast(1752)
            w.cp=i
            w.hit(i==(cp or 3) and 800 or 900,.8)
        end
        w.event("UNIT_POWER_UPDATE","player","COMBO_POINTS")
        return w.last
    end
    function w.complete(move,seconds,loss)
        w.cast(move)
        w.player=100-(loss or 10)
        w.hit(350,seconds-(w.time-w.start)-.5)
        w.hit(0,.5)
        w.finish()
        local rows=ns.db.playbook.rows
        return rows[#rows]
    end
    function w.train(n)
        w.command("crescendo shadow")
        for i=1,n or 30 do
            w.mid()
            if i%2==1 then w.complete(1752,10,5) else w.complete(2098,14,15) end
        end
        return ns.db.playbook.rows
    end
    function w.replay(n,edit)
        local rows=ns.db.playbook.rows
        local source={rows[#rows-1],rows[#rows]}
        local out={}
        for i=1,n do
            local row={}
            for k,v in pairs(source[2-i%2]) do row[k]=v end
            row.gap=2
            if edit then edit(row,i,i%2==1) end
            out[i]=row
        end
        ns.db.playbook.rows=out
        ns.InitPlaybook()
        return ns.db.playbook.rows
    end
    function w.seed(edit,n)
        w.train(4)
        return w.replay(n or 24,edit)
    end
    function w.qualified()
        w.seed()
        for i=1,3 do
            w.mid()
            assert(w.status().checks==i-1 and not w.last.crescendoKey,w.status().why)
            w.complete(1752,10,5)
        end
        w.command("crescendo on")
    end
    return w
end
return make

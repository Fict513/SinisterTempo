-- Load the real TOC and all snapshot, event, optimizer and display code.
local start=dofile("tests/playbook130client.lua")
local function configure(w,e)
    e.C_Secrets.ShouldUnitStatsBeSecret=function() return w.blocked or false end
    e.UnitDamage=function() return 50,70 end
    e.UnitAttackSpeed=function() return 2 end
    e.C_Spell.GetSpellDescription=function(id)
        if id==1752 then return "20 damage in addition to your normal weapon damage." end
        if id==53 then return "150% weapon damage plus 30" end
        if id==2098 then return "1 point: 30-40 damage 2 points: 120-150 damage 3 points: 200-250 damage 4 points: 270-300 damage 5 points: 350-375 damage" end
    end
end

local function make(goal,maximum)
    local w=start({fight="level",levelDirect=true,threshold=3,dagger=true,goal=goal or "xp"},function(w,e)
        w.maximum=maximum
        configure(w,e)
    end)
    local ns=w.ns
    function w.seed(n,edit)
        w.command("playbook on")
        w.kill()
        local sample=ns.db.playbook.rows[1]
        local rows={}
        for i=1,n or 24 do
            local x={}
            for k,v in pairs(sample) do x[k]=v end
            local back=i%2==1
            x.builder=back and "backstab" or "strike"
            x.seconds=back and 14 or 10
            x.loss=back and 14 or 6
            x.dps=back and 100 or 150
            x.gap=2
            if edit then edit(x,i,back) end
            rows[i]=x
        end
        ns.db.playbook.rows=rows
        ns.InitPlaybook()
        return ns.PlaybookSummary()
    end
    function w.close(cp,hp)
        w.begin()
        if cp then
            w.cast(1752)
            w.cp=cp
            w.event("UNIT_POWER_UPDATE","player","COMBO_POINTS")
        end
        w.hit(80)
        w.hit(60)
        w.hit(hp or 36)
        return w.last
    end
    return w
end
return make

local start=dofile("tests/playbook130client.lua")
local w=start({fight="level",levelDirect=true,threshold=3,goal="dps"},function(w,e)
    e.C_Secrets.ShouldUnitStatsBeSecret=function() return false end
    e.UnitDamage=function() return 50,70 end
    e.UnitAttackSpeed=function() return 2 end
    e.C_Spell.GetSpellDescription=function(id)
        if id==1752 then return "20 damage in addition to your normal weapon damage." end
        if id==2098 then return "1 point: 30-40 damage 2 points: 120-150 damage 3 points: 200-250 damage 4 points: 270-300 damage 5 points: 350-375 damage" end
    end
    w.session=0
    e.Enum.DamageMeterType={DamageDone=0}
    e.C_DamageMeter={
        IsDamageMeterAvailable=function() assert(not w.combat) return true end,
        GetAvailableCombatSessions=function()
            assert(not w.combat)
            local all={}
            for i=1,w.session do all[i]={sessionID=i,durationSeconds=w.duration or 5} end
            return all
        end,
        GetCombatSessionFromID=function(id,kind)
            assert(not w.combat and id==w.session and kind==0)
            return {combatSources={{isLocalPlayer=false,sourceGUID=w.secret},{isLocalPlayer=true,sourceGUID=w.guid or "self"}}}
        end,
        GetCombatSessionSourceFromID=function(id,kind,guid)
            assert(not w.combat and id==w.session and kind==0 and guid=="self")
            return {combatSpells={{spellID=1752,totalAmount=80},{spellID=999,totalAmount=320},{spellID=8680,totalAmount=100}}}
        end
    }
end)
w.command("playbook on")
local rows=w.ns.db.playbook.rows
local function kill(count)
    w.begin()
    w.step(.4)
    w.cast(1752)
    w.hit(750,.5)
    w.hit(200,3.6)
    w.hit(0,.5)
    w.session=w.session+(count or 1)
    w.finish()
    return rows[#rows]
end
local p=kill()
assert(p and p.dps==100 and not p.gap,w.ns.PlaybookSummary().lastReason or tostring(p and p.dps))
w.guid=w.secret
local x=kill()
assert(p.gap==2 and not x.dps)
w.guid=nil
w.duration=17
assert(not kill().dps)
w.duration=nil
assert(not kill(2).dps)
w.gap=31
local far=kill()
assert(far.dps==100)
w.gap=2
w.mob=511
assert(kill().dps==100 and not far.gap)
w.ns.PlaybookMeter("511/26/field",w.time-5,5,12345)
assert(rows[#rows].dps==100)
assert(w.protectedOps+w.forbiddenCalls==0)
print("Playbook meter tests passed matched DPS, gaps, secret sources, overlapping sessions and stale meter data.")

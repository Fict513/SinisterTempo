local start=dofile("tests/playbook130client.lua")
local w=start(nil,function(w,e)
    w.maximum=100
    e.C_Secrets.ShouldUnitStatsBeSecret=function() return w.blocked or false end
    e.UnitDamage=function() return 50,70 end
    e.UnitAttackSpeed=function() return 2 end
    e.C_Spell.GetSpellDescription=function(id)
        if id==1752 then return "20 damage in addition to your normal weapon damage." end
        if id==53 then return "150% weapon damage plus 30" end
        if id==2098 then return "1 point: 30-40 damage 2 points: 120-150 damage 3 points: 200-250 damage 4 points: 270-300 damage 5 points: 350-375 damage" end
    end
end)
w.command("playbook on")
local function closing(hp)
    w.begin()
    w.hit(80)
    w.hit(60)
    w.hit(hp or 36)
end
for i=1,7 do
    closing()
    assert(w.icon()==1752,w.key)
    if i<=6 then assert(not w.last.playbookCue)
    else
        assert(w.last.playbookCue and w.last.playbookCue:find("6/6"),w.ns.PlaybookSummary().finish)
        assert(w.last.playbookCue:find("60E") and w.last.playbookReason:find("6 overkill"))
    end
    w.cast(1752)
    w.hit(0,.3)
    local t=w.finish()
    assert(t.kills==i,t.lastReason)
    assert(w.ns.db.playbook.rows[i].quick==true)
end
w.startEnergy=70
closing(18)
local s=w.last
assert(w.reason=="SAVE" and not s.swingDelay and not s.playbookCue)
-- Model the short confirmed main-hand timing supplied by Momentum. A late
-- swing or risk of capping invalidates the hint even with enough returns.
s.swingDelay=.1
w.ns.PlaybookDecision(s,w.key,w.reason,w.time)
assert(s.playbookCue:find("Save 70E") and s.playbookReason:find("7 returns"))
s.swingDelay=.9
w.ns.PlaybookDecision(s,w.key,w.reason,w.time)
assert(not s.playbookCue)
s.swingDelay,s.energy=.1,100
w.ns.PlaybookDecision(s,w.key,w.reason,w.time)
assert(not s.playbookCue)
w.finish()
w.startEnergy=100
closing(48)
assert(not w.last.playbookCue)
w.finish()
w.blocked=true
closing()
assert(not w.last.playbookCue)
w.finish()
w.blocked=false
closing()
assert(w.last.playbookCue)
w.targetCast,w.noKick,w.castID="Heal",false,2054
w.castStarted,w.castEndMs=w.time*1000,(w.time+1)*1000
w.event("UNIT_SPELLCAST_START","target")
assert(not w.last.playbookCue and w.icon()==1766)
w.targetCast=nil
w.event("UNIT_SPELLCAST_STOP","target")
w.finish()
w.mob=511
closing()
assert(not w.last.playbookCue)
w.finish()
w.mob=510
for i=1,2 do
    closing()
    w.cast(1752)
    w.hit(0,1.2)
    w.finish()
end
closing()
assert(not w.last.playbookCue)
w.finish()
assert(w.protectedOps+w.forbiddenCalls==0)
print("Playbook finishing checks passed calibrated overkill, Energy, support, late deaths, Kick and restricted stats.")

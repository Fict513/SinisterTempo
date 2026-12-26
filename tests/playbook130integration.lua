local start=dofile("tests/playbook130client.lua")
local w=start()
local ns=w.ns
assert(not ns.db.playbook and not ns.PlaybookSummary().enabled)
w.kill()
assert(not ns.db.playbook)
w.check("on","Playbook on")
local v
for i=1,6 do
    v=w.kill(1752,11)
    assert(v.kills==i*2-1,v.lastReason)
    assert(not v.rows[1] or not v.rows[1].winner)
    v=w.kill(53,8)
    assert(v.kills==i*2,v.lastReason)
end
assert(v.rows[1].winner=="backstab",v.headline)
assert(v.rows[1].countA==6 and v.rows[1].countB==6 and v.rows[1].metric=="seconds")
assert(v.nextStep:find("Backstab") and v.confidence=="Moderate",v.nextStep)
w.check("list","Middle 50%")
w.begin()
assert(w.last.playbookCue and w.last.playbookCue:find("6/6"),w.key)
assert(w.last.playbookReason:find("cycle"),w.last.playbookReason)
w.targetCast,w.noKick,w.castID="Heal",false,2054
w.castStarted,w.castEndMs=w.time*1000,(w.time+1)*1000
w.event("UNIT_SPELLCAST_START","target")
assert(w.icon()==1766 and not w.last.playbookCue)
w.targetCast=nil
w.event("UNIT_SPELLCAST_STOP","target")
w.finish()
assert(ns.PlaybookSummary().kills==12)
w.check("off","Playbook off")
w.kill()
assert(#ns.db.playbook.rows==12 and ns.db.dagger and ns.db.threshold==3 and not ns.db.autoFinish)
w.check("on","Playbook on")
assert(ns.PlaybookSummary().kills==12)
w.check("reset","cleared")
assert(not ns.db.playbook)
-- Classify actions from real spell events, including a pre-combat opener,
-- a verified second target, and a manual attack during the reserve cue.
local function sample(extra,timing,opener,spend)
    local w=start({fight="level",threshold=2,autoFinish=true,cleave=true},function(w,e)
        w.learned[13877],w.cost[13877]=true,25
        w.learned[1833],w.cost[1833]=true,60
        if extra then
            e.UnitIsUnit=function(a,b) return a=="nameplate1target" and b=="player" end
            e.UnitIsVisible=function() return true end
            e.UnitExists=function() return true end
            e.UnitCanAttack=function() return true end
            e.C_Spell.IsSpellInRange=function() return true end
        end
    end)
    w.command("playbook on")
    if extra then w.event("NAME_PLATE_UNIT_ADDED","nameplate1") end
    if opener then
        w.stealth=true
        w.energy=100
        w.event("PLAYER_TARGET_CHANGED")
        w.cast(1833)
        w.stealth,w.engaged,w.combat=false,true,true
        w.fire("UPDATE_STEALTH")
        w.event("PLAYER_REGEN_DISABLED")
    else w.begin() end
    if timing=="early" then w.cast(13877) end
    w.step(.5)
    w.cast(1752)
    w.cp=2
    w.event("UNIT_POWER_UPDATE","player","COMBO_POINTS")
    w.hit(880)
    if spend then w.cast(spend) end
    w.hit(690,2.5)
    if timing=="late" then w.event("UNIT_POWER_UPDATE","player","ENERGY") w.cast(13877) end
    w.hit(400,2.5)
    w.hit(0,1)
    local t=w.finish()
    local x=w.ns.db.playbook.rows[1]
    return assert(x,t.lastReason)
end
local opened=sample(false,nil,true,5171)
assert(opened.opener=="cheap" and opened.spender=="slice" and opened.cp==2)
local early=sample(false,"early",false,2098)
assert(early.timing=="early" and early.style=="none" and early.spender=="evis")
assert(sample(false,"late").timing=="late")
assert(sample(true,"early").style=="cleave" and sample(true,nil).style=="single")
local w=start()
w.command("playbook on")
w.kill()
for _,spend in ipairs({false,true}) do
    w.startEnergy=50
    w.begin()
    w.cast(1752)
    w.hit(800)
    w.hit(600)
    w.hit(100)
    assert(w.reason=="SAVE" and w.last.chain and w.last.lifetime<1)
    if spend then w.cast(1752) end
    w.hit(0,.2)
    local t=w.finish()
    local rows=w.ns.db.playbook.rows
    assert(rows[#rows].policy==(spend and "spend" or "reserve"),t.lastReason)
end
print("Playbook integration passed manual actions on six axes, live advice, Kick precedence, opt-in, pause and reset.")

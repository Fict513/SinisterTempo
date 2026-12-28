-- Real TOC and hand buttons, with mocked bag, equipment and secure-template
-- boundaries. Observing attributes does not simulate an actual item use.
local target=assert(loadfile("tests/hunt170.lua"))("preview")
local setup=assert(loadfile("tests/coatings170.lua"))("preview")
local w,n=target(589,setup)
local e=w.env
local mh,oh=n.coatingButtons[16],n.coatingButtons[17]
local function has(line,word)
    assert(line and line:find(word,1,true),tostring(line).." missing "..word)
end
local function advice(x,slot,word)
    has(n.VenomAdvice(x,slot),word)
end
local function hover(button,word)
    button.scripts.OnEnter(button)
    has(table.concat(e.GameTooltip.lines," "),word)
    button.scripts.OnLeave(button)
end
local function update(dt) w.step(dt) w.update(dt) end

-- The reference, hover and report see the same evidence. A recommendation
-- never changes a choice, even if the suggested vial is in the bags.
w.click(oh,"RightButton")
w.click(n.coatingMenu[2])
hover(oh,"Mind-numbing")
has(n.PoisonSuggestion(17),"Mind-numbing")
w.command("enemy")
has(table.concat(w.logs," "),"Off hand   Mind-numbing")
assert(oh.info.kind=="crippling" and n.db.coatingOff=="crippling" and #w.actions==0)
w.command("immune poison")
has(n.PoisonSuggestion(16),"immunity")
has(n.PoisonSuggestion(17),"immunity")
w.command("immune clear")
local count,s1,s2=0,1.4,2.6
e.C_Secrets.ShouldUnitStatsBeSecret=function() return false end
e.UnitAttackSpeed=function(unit)
    assert(unit=="player")
    count=count+1
    return s1,s2
end
has(n.PoisonSuggestion(16),"faster swings")
has(n.PoisonSuggestion(17),"Instant")
advice({runner=true},16,"Crippling")
advice({memory={spells={{kind="ability",count=2}}}},16,"repeated casts")
advice({memory={spells={{kind="ability",count=1}}}},16,"Instant")
advice({profile={spells={{phase="heal"}}}},16,"Mind-numbing")
advice({profile={spells={{phase="danger"}}}},16,"Instant")
advice({life=3},16,"short fights")
advice({kind="boss"},16,"Instant")
advice({life=15},16,"Deadly")
advice({life=15},17,"Instant")
advice({life=15,profile={spells={{phase="adds"}}}},16,"avoid periodic")
advice({life=15,profile={role="pack"}},16,"avoid periodic")
n.db.fight="short"
advice({life=15},16,"short fights")
n.db.fight="level"
s1,s2=2.6,1.4
advice({life=40},17,"faster swings")
advice({life=40},16,"Instant")
local calls=count
e.C_Secrets.ShouldUnitStatsBeSecret=function() return true end
advice({life=40},17,"Deadly")
assert(count==calls and not n.VenomAdvice({life=40},17):find("faster"))
e.C_Secrets.ShouldUnitStatsBeSecret=function() return false end
for _,v in ipairs({w.secret,w.denied}) do
    s1,s2=v,2
    assert(not n.VenomAdvice({runner=true},17):find("faster"))
    s1,s2=1,v
    assert(not n.VenomAdvice({runner=true},17):find("faster"))
end
s1,s2=2,1
-- Target and nearby plate control and unknown aura access all veto periodic
-- advice. The selected family must not influence these read-only suggestions.
w.event("NAME_PLATE_UNIT_ADDED","nameplate1")
w.cc={{spellId=6770}}
advice({life=40},17,"avoid periodic")
w.cc=nil
w.event("NAME_PLATE_UNIT_REMOVED","nameplate1")
local auras=e.C_UnitAuras.GetUnitAuras
for _,v in ipairs({w.secret,w.denied,{{spellId=1776}},{{spellId=w.secret}}}) do
    e.C_UnitAuras.GetUnitAuras=function() return v end
    advice({life=40},17,"avoid periodic")
end
e.C_UnitAuras.GetUnitAuras=auras
advice({life=40},17,"Deadly")
-- No advice from the bank, an unusable/rank-locked vial, a protected
-- weapon or an old stock snapshot. A single vial is budgeted once.
local bag=w.stock
w.stock={[8928]=1}
advice({runner=true},16,"Instant")
advice({runner=true},17,"reserve")
w.stock={[3776]=1}
advice({},16,"reserve")
advice({},17,"Crippling")
w.stock[5237]=1
advice({runner=true,profile={role="caster"}},16,"Mind-numbing")
advice({runner=true,profile={role="caster"}},17,"Crippling")
w.stock={[5237]=4}
w.unusable[5237]=true
has(n.PoisonSuggestion(17),"No suitable")
w.unusable[5237]=nil
local level=e.UnitLevel
e.UnitLevel=function() return 20 end
has(n.PoisonSuggestion(17),"No suitable")
e.UnitLevel=level
has(n.PoisonSuggestion(17),"Mind-numbing")
w.stock[5237]=w.secret
has(n.PoisonSuggestion(17),"No suitable")
w.stock=bag
w.gear[17]=nil
has(n.PoisonSuggestion(17),"Check the weapon")
has(n.PoisonSuggestion(16),"Mind-numbing")
w.gear[17]=102
w.coatRows[1][1].enchantID=703
has(n.PoisonSuggestion(17),"Check the weapon")
w.coatRows[1][1].enchantID=603
assert(n.db.coatingOff=="crippling" and #w.actions==0)

-- A current recommendation never becomes the click payload. Test transient
-- blockers, double clicks and a delayed result with no follow-up event.
for _,name in ipairs({"GetCursorInfo","SpellCanTargetItem","SpellCanTargetItemID","IsModifierKeyDown"}) do
    for _,v in ipairs({true,w.secret,w.denied}) do
        e[name]=function() return v end
        w.click(oh)
    end
    e[name]=nil
end
w.casting="Bandage" w.click(oh) w.casting=nil
w.channel="Another action" w.click(oh) w.channel=nil
oh.scripts.PreClick(oh,"LeftButton",true)
assert(not oh.armed and not oh.attrs.type1 and #w.actions==0)
w.click(oh)
w.click(oh)
assert(#w.actions==1 and w.actions[1].item=="item:3776" and w.actions[1].slot==17)
assert(oh.awaiting and not oh.confirmed)
hover(oh,"up to 15s")
w.coatRows[1][1].timeLeft=180001
update(1)
assert(oh.awaiting and not oh.confirmed)
w.coatRows[1][1].charges=75
update(1)
assert(oh.confirmed and not oh.awaiting and oh.timer.text=="OK")
update(3)
assert(not oh.confirmed and oh.timer.text=="3m")
-- An external refresh between paint and click cannot trigger a second dose.
w.coatRows[1][1].timeLeft=1800000
w.click(oh)
assert(#w.actions==1 and oh.timer.text=="30m" and not oh.awaiting)
hover(oh,"Weapon or vial changed")
w.click(oh)
assert(#w.actions==2 and oh.awaiting)
update(15)
assert(not oh.confirmed and not oh.awaiting)
hover(oh,"No change verified")
-- Unrelated enchant changes and combat hide invalidate pending evidence.
w.click(mh)
assert(mh.awaiting)
w.coatRows[0][1].enchantID=7
w.event("WEAPON_ENCHANT_CHANGED")
assert(not mh.awaiting and not mh.confirmed)
w.click(mh)
w.combat=true
mh.scripts.OnHide(mh)
assert(not mh.awaiting and not mh.confirmed)
update(3)
assert(#w.actions==4 and w.protectedOps+w.forbiddenCalls==0)

-- Five-minute reminders do not depend on receiving a weapon change at
-- exactly that instant. An old sample cannot reset an expired timer.
local c=dofile("tests/client.lua")("ROGUE",{poisonReminder=true},nil,setup)
c.coatRows[0][1].timeLeft=301000
c.coatRows[1][1].timeLeft=900000
c.login()
local hand=c.ns.coatingButtons[16]
local start=#c.logs
c.coatRows[0][1].timeLeft=300000
c.step(1) c.update(1)
has(c.logs[#c.logs],"Main hand - poison expires")
assert(#c.logs==start+1 and hand.timer.text=="5m")
c.step(1) c.update(1)
assert(#c.logs==start+1)
c.coatRows[0][1].timeLeft=3000
c.event("WEAPON_ENCHANT_CHANGED")
c.step(1) c.update(1)
c.event("BAG_UPDATE_DELAYED")
assert(hand.timer.text=="2s")
c.step(2) c.update(2)
assert(hand.timer.text=="?" and hand.info.blocked and hand.info.expired)
c.click(hand)
assert(#c.actions==0)
c.coatRows[0]={}
c.event("WEAPON_ENCHANT_CHANGED")
assert(hand.timer.text=="!" and not hand.info.expired)
local missing=#c.logs
c.event("WEAPON_SLOT_CHANGED")
assert(#c.logs==missing)
c.loc[333],c.gear[16]="INVTYPE_WEAPON",333
c.event("WEAPON_SLOT_CHANGED")
assert(#c.logs==missing+1)
has(c.logs[#c.logs],"Main hand - no poison")
c.ns.db.coatingMain="bad saved choice"
c.ns.RefreshCoatings()
c.click(hand)
assert(hand.info.blocked and #c.actions==0 and c.protectedOps+c.forbiddenCalls==0)
print("Foresight poisons passed stock, spell evidence, speed, control, single-use clicks, polling, expiry and combat checks.")

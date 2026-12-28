-- Exercise the actual TOC with readable, restricted and absent client APIs.
local w=dofile("tests/client.lua")("ROGUE",{adaptive=false,training=false})
local e,ns=w.env,w.ns
local npc,map,restricted,controlled,player=589,0,false,false,false
local guidReads,idReads,auras=0,0,0
e.UnitIsPlayer=function() return player end
e.UnitPlayerControlled=function() return controlled end
e.IsInInstance=function() return false,"none" end
e.GetInstanceInfo=function() return w.secret,nil,nil,nil,nil,nil,nil,map end
e.C_Secrets.ShouldUnitIdentityBeSecret=function(u) assert(u=="target") return restricted end
e.UnitCreatureID=function(u) idReads=idReads+1 assert(u=="target") return npc end
local guid="Creature-0-0-0-0-3977-00AB"
e.UnitGUID=function() guidReads=guidReads+1 return guid end
e.UnitHealth=function() return w.secret end
e.UnitHealthMax=function() return w.denied end
w.login()
local function match(expected,id)
    local b,n=ns.IdentifyEnemy()
    assert(n==id and b==(expected and ns.enemyProfiles[expected] or nil),tostring(expected))
end
match(589,589)
assert(not ns.db.adaptive and ns.Snapshot().enemy==ns.enemyProfiles[589])
local first=guidReads
for _,bad in ipairs({true,w.secret,w.denied,0}) do
    restricted=bad
    local before=idReads
    match(nil,nil)
    assert(idReads==before and guidReads==first)
end
restricted=false
for _,bad in ipairs({0,-1,2.5,math.huge,0/0,2147483648,"589",w.secret,w.denied}) do
    npc=bad
    match(nil,nil)
    assert(guidReads==first)
end
npc=999999
match(nil,npc)
local before=idReads
player=true match(nil,nil)
player=w.secret match(nil,nil)
player=false controlled=true match(nil,nil)
controlled=w.denied match(nil,nil)
controlled=false w.target=false match(nil,nil)
w.target=true w.hostile=false match(nil,nil)
w.hostile=true w.alive=false match(nil,nil)
w.alive=true
assert(idReads==before)
local direct=e.UnitCreatureID
e.UnitCreatureID=function() error("API unavailable") end
match(nil,nil)
assert(guidReads==first)
e.UnitCreatureID=nil
map=189 match(3977,3977)
restricted=true
before=guidReads
match(nil,nil)
assert(before==guidReads)
restricted=false
for _,bad in ipairs({"Player-0-0-0-0-3977-A","Pet-0-0-0-0-3977-A","Creature-0-0-0-0-3977-",
    "Creature-0-0-0-0-3977-A-extra","Creature-0-0-0-0-0-A",w.secret,w.denied}) do
    guid=bad match(nil,nil)
end
e.UnitCreatureID=direct
npc=3977
for _,bad in ipairs({36,"189",w.secret,w.denied}) do map=bad match(nil,3977) end
map=189 match(3977,3977)
npc=645 match(nil,645)
map=36 match(645,645)
map=0 npc=1725 match(1725,1725)
npc=589 match(589,589)
npc=12397 match(12397,12397)
npc=11502 map=409 match(11502,11502)
map=469 match(nil,11502)
e.GetInstanceInfo=nil
match(11502,11502)

local function cast(id,spell,stop,label)
    local s={boss=ns.enemyProfiles[id]}
    ns.BossCast(s,spell,label,stop or (w.time+2)*1000)
    assert(not s.interruptible and not s.cleaveWindow and not s.damageImmune)
    return s
end
assert(cast(3977,12039).bossHeal)
assert(cast(3977,9232).enemyPhase=="adds")
assert(cast(3977,9256).enemyPhase=="downtime")
assert(cast(3977,9481).bossObserved and not cast(3977,9481).bossHeal)
assert(cast(645,5174).castPriority=="heal")
assert(cast(589,20793).castPriority=="danger")
assert(cast(622,3605).enemyPhase=="adds")
assert(cast(639,5200).enemyPhase=="adds")
assert(not cast(639,3605).enemySpell)
assert(not cast(4292,99999).castPriority) -- estimated healer role alone
assert(not cast(6487,9438).enemySpell) -- aura only
assert(not cast(15727,26235).enemyPhase)
assert(not cast(3977,w.secret,nil,w.denied).enemySpell)
for _,bad in ipairs({w.time*1000,0,0/0,math.huge,w.denied,w.secret}) do
    assert(not cast(3977,12039,bad).planExpiry)
end

local active
e.C_UnitAuras.GetUnitAuraBySpellID=function(unit,id)
    auras=auras+1
    assert(unit=="target")
    if active and active.id==id then return active.value end
end
local function aura(id,spell,value)
    active={id=spell,value=value}
    local s={boss=ns.enemyProfiles[id]}
    ns.BossAuras(s)
    assert(not s.castPriority and not s.bossHeal and not s.interruptible)
    return s
end
local bubble={spellId=9438,expirationTime=w.time+5}
local s=aura(6487,9438,bubble)
assert(s.damageImmune==9438 and s.immuneEnd==w.time+5 and s.enemyPhase=="downtime")
assert(s.enemySource=="aura" and s.planExpiry==w.time+5)
-- No usable health, timing record or previous pull is needed to react.
ns.db.adaptive=true
npc=6487
local live=ns.Snapshot()
local move,reason,detail=ns.Choose(live)
assert(live.damageImmune==9438 and move=="control" and reason=="CONTROL" and detail=="DAMAGE_IMMUNE")
npc=3977
live=ns.Snapshot()
assert(live.enemy==ns.roster[3977] and not live.damageImmune and not live.enemyPhase)
restricted=true
live=ns.Snapshot()
assert(not live.enemyID and not live.enemy and not live.boss)
restricted=false
local both=cast(6487,9435)
ns.BossAuras(both)
assert(both.damageImmune==9438 and both.planExpiry==w.time+2 and both.immuneEnd==w.time+5)
assert(not aura(6487,9438,{spellId=9435,expirationTime=w.time+1}).enemyPhase)
for _,bad in ipairs({w.secret,w.denied,w.time,math.huge,0/0}) do
    assert(not aura(6487,9438,{spellId=9438,expirationTime=bad}).damageImmune)
end
for _,bad in ipairs({w.secret,w.denied}) do
    assert(not aura(6487,9438,bad).enemyPhase)
    assert(not aura(6487,9438,{spellId=bad,expirationTime=w.time+1}).enemyPhase)
end
w.hiddenBuff=true
before=auras
assert(not aura(6487,9438,bubble).enemyPhase and auras==before)
w.hiddenBuff=false
assert(not aura(11502,21107,{spellId=21107,expirationTime=w.time+1}).damageImmune)
assert(aura(11502,21859,{spellId=21859,expirationTime=w.time+1}).damageImmune==21859)
local vulnerable=aura(15727,26235,{spellId=26235,expirationTime=w.time+1})
assert(vulnerable.enemyPhase=="burst" and not vulnerable.mechanic and not vulnerable.holdBurst)

-- Keep the historical index intact. Check every pair, including the second
-- and third aura slot, and never treat a cast as proof that an aura landed.
local total,old,spells,effects,multi,covered=0,0,0,0,0,0
for id,b in pairs(ns.enemyProfiles) do
    npc=id match(id,id)
    total=total+1
    assert(b.id==id and b.name and b.hint and type(b.ordinary)=="boolean")
    if ns.roster[id] then old=old+1 assert(ns.roster[id]==b and b.zone) end
    local n=0
    for sid,row in pairs(b.spells or {}) do
        n=n+1 spells=spells+1
        local x=cast(id,sid)
        assert(row.id==sid and x.enemySpell==row and x.enemySource=="cast" and x.planExpiry==w.time+2)
        assert(x.castPriority==row.priority and x.enemyPhase==row.phase)
        assert((x.mechanic or x.bossObserved)==row.warning)
    end
    if n>1 then multi=multi+1 end
    if n>0 or b.auras then covered=covered+1 end
    local seen={}
    for _,row in ipairs(b.auras or {}) do
        assert(not seen[row.id]) seen[row.id]=true
        effects=effects+1
        local x=aura(id,row.id,{spellId=row.id,expirationTime=w.time+1})
        assert(x.enemySpell==row and x.enemySource=="aura" and x.enemyPhase==row.phase)
        assert((not not x.damageImmune)==(row.immune==true))
    end
end
assert(total>=404 and old==350 and spells>=275 and effects>=21 and multi>=89 and covered>=162)
assert(w.forbiddenCalls+w.protectedOps==0)
print("Predator profiles passed",total,spells,effects,multi,covered)

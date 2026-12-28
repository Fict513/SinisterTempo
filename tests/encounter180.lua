-- One independently selectable scenario suite per exact profile. Pass an
-- NPC ID, e.g. tests/encounter180.lua 3977, or no ID for the entire roster.
local fixture=assert(loadfile("tests/hunt170.lua"))("preview")
local w,n=fixture(589)
local chosen=tonumber(arg and arg[1])
local map={
    [209]=33,[491]=47,[717]=34,[718]=43,[719]=48,[721]=90,[722]=129,[796]=189,
    [1176]=209,[1337]=70,[1477]=109,[1581]=36,[1583]=229,[1584]=230,[1977]=309,
    [2017]=329,[2057]=289,[2100]=349,[2159]=249,[2557]=429,[2677]=469,
    [2437]=389,[2717]=409,[3428]=531,[3429]=509,[3456]=533,
}
local ids={}
for id,b in pairs(n.enemyProfiles) do
    if (not chosen or id==chosen) and ((b.spells and next(b.spells)) or (b.auras and #b.auras>0)) then
        ids[#ids+1]=id
    end
end
table.sort(ids)
local casts,auras=0,0
local function verify(id)
    local b=n.enemyProfiles[id]
    w.zone,w.mob,w.private,w.inRange=map[b.zone] or 0,id,false,true
    w.targetCast,w.aura,w.castID=nil,nil,nil
    w.event("PLAYER_TARGET_CHANGED")
    assert(w.snap.enemy==b and not w.snap.enemySpell and not w.snap.damageImmune)
    if w.zone~=0 then
        local zone=w.zone
        w.zone=9999
        assert(not n.IdentifyEnemy())
        w.zone=zone
    end
    w.start()
    for spell,row in pairs(b.spells or {}) do
        w.cast(spell,false)
        assert(w.snap.enemySpell==row and w.snap.enemySource=="cast" and w.snap.enemyPhase==row.phase)
        assert(w.reason=="INTERRUPT" and w.move=="kick")
        if row.priority=="heal" then assert(w.snap.healing) end
        if row.priority=="danger" or row.priority=="control" then assert(w.snap.dangerCast) end
        w.cast(spell,true)
        assert(w.snap.castLocked and w.snap.enemySpell==row and w.move~="kick")
        w.inRange=false
        w.cast(spell,false)
        assert(w.move~="kick")
        w.inRange=true
        w.cast(spell,w.secret)
        assert(w.move~="kick" and not w.snap.interruptible)
        w.cast(spell,true)
        w.castEndMs=w.time*1000
        w.event("UNIT_SPELLCAST_STOP","target")
        assert(not w.snap.enemySpell and w.move~="kick")
        casts=casts+1
    end
    w.cast(9876543,true)
    assert(not w.snap.enemySpell and w.move~="kick")
    w.targetCast,w.castID=nil,nil
    w.event("UNIT_SPELLCAST_STOP","target")
    for _,row in ipairs(b.auras or {}) do
        w.aura,w.untilTime=row.id,w.time+3
        w.event("UNIT_AURA","target")
        assert(w.snap.phaseAura==row and w.snap.enemySource=="aura")
        if row.immune then assert(w.snap.damageImmune==row.id and w.reason=="CONTROL") end
        w.hiddenBuff=true
        w.event("UNIT_AURA","target")
        assert(not w.snap.phaseAura and not w.snap.damageImmune)
        w.hiddenBuff,w.untilTime=false,w.time
        w.event("UNIT_AURA","target")
        assert(not w.snap.phaseAura and not w.snap.damageImmune)
        w.aura=nil
        auras=auras+1
    end
    w.private=true
    w.event("PLAYER_TARGET_CHANGED")
    assert(not w.snap.enemy and not w.snap.enemySpell and not w.snap.phaseHold)
    w.combat,w.engaged=false,false
    w.event("PLAYER_REGEN_ENABLED")
    assert(w.forbiddenCalls+w.protectedOps==0)
end
for _,id in ipairs(ids) do
    local ok,err=pcall(verify,id)
    assert(ok,("%d %s · %s"):format(id,n.enemyProfiles[id].name,tostring(err)))
end
assert(chosen and #ids==1 or not chosen and #ids>=400)
print(("%d NPC scenario suites passed, %d exact casts, %d exact auras"):format(#ids,casts,auras))

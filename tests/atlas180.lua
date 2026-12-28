-- Run the normal game TOC, then compare the prior directory independently.
local w=dofile("tests/client.lua")("ROGUE",{adaptive=true,training=false})
local ns,e=w.ns,w.env
local npc,map,private=881,0,false
e.UnitIsPlayer=function() return false end
e.UnitPlayerControlled=function() return false end
e.IsInInstance=function() return false,"none" end
e.GetInstanceInfo=function() return nil,nil,nil,nil,nil,nil,nil,map end
e.C_Secrets.ShouldUnitIdentityBeSecret=function() return private end
e.UnitCreatureID=function() assert(not private) return npc end
w.login()

local prior={}
assert(loadfile("SinisterTempo/Roster.lua"))("SinisterTempo",prior)
local function same(left,right)
    if type(left)~="table" then return left==right end
    if type(right)~="table" then return false end
    for k,v in pairs(left) do if not same(v,right[k]) then return false end end
    for k in pairs(right) do if left[k]==nil then return false end end
    return true
end
assert(same(prior.roster,ns.roster))
local old=0
for id,b in pairs(prior.enemyProfiles) do
    assert(same(b,ns.enemyProfiles[id]),"Overwrote profile "..id)
    old=old+1
end
assert(old==404 and not ns.enemyProfiles[510])
local dungeon={
    [209]=33,[491]=47,[718]=43,[719]=48,[721]=90,[722]=129,[796]=189,[1176]=209,
    [1337]=70,[1477]=109,[1581]=36,[1583]=229,[1584]=230,[2017]=329,[2057]=289,
    [2100]=349,[2437]=389,[2557]=429,
}
local levels,instances,bosses,links,secondary=0,0,0,0,0
local areas,unique={},{}
local function cast(b,id)
    local s={boss=b}
    ns.BossCast(s,id,nil,(w.time+1)*1000)
    return s
end
for id,b in pairs(ns.enemyProfiles) do
    if not prior.enemyProfiles[id] then
        assert(b.id==id and b.zone and b.name and b.strength and b.counter==b.hint and #b.hint>0)
        assert(not ns.roster[id] and b.spells and next(b.spells) and not b.auras and not b.heal)
        assert(b.ordinary==(b.role~="boss"))
        if not b.ordinary then assert(dungeon[b.zone]) bosses=bosses+1 end
        areas[b.zone]=true
        npc,map=id,0
        if dungeon[b.zone] then
            instances=instances+1
            local failed,readID=ns.IdentifyEnemy()
            assert(not failed and readID==id,"Wrong-map match "..id)
            map=dungeon[b.zone]
        else levels=levels+1 end
        assert(ns.IdentifyEnemy()==b)
        local canHeal=false
        for sid,r in pairs(b.spells) do
            assert(sid>0 and sid%1==0 and r.id==sid and r.warning:find(" · ",1,true))
            assert(r.priority==nil or r.priority=="heal" or r.priority=="danger" or r.priority=="control")
            assert(not unique[sid] or unique[sid]==r.warning:match("^(.-) · "))
            unique[sid]=r.warning:match("^(.-) · ")
            local s=cast(b,sid)
            assert(s.enemySpell==r and s.castPriority==r.priority and s.planExpiry==w.time+1)
            assert(not s.interruptible and not s.damageImmune and not s.safeAdds and not s.kickReserved)
            if r.priority=="heal" then canHeal=true end
            links=links+1
        end
        local bolt=b.spells[9532]
        if bolt and not bolt.priority then
            assert(canHeal and not bolt.phase)
            secondary=secondary+1
        end
    end
end
local function count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end
assert(levels==550 and instances==208 and bosses==40 and count(areas)==57)
assert(links==1187 and count(unique)==456 and secondary==17)

-- Cross-check representative ranks, spell-list ownership and named encounters.
local function verify(id,zone,name,spell,priority)
    local b=assert(ns.enemyProfiles[id])
    assert(b.zone==zone and b.name==name and b.spells[spell].priority==priority)
    return b
end
verify(881,12,"Surena Caledon",20793,"danger")
verify(548,44,"Murloc Minor Tidecaller",547,"heal")
verify(4418,1581,"Defias Wizard",9053,"danger")
verify(11520,2437,"Taragaman the Hungerer",18072,nil)
verify(13601,2100,"Tinkerer Gizlock",21833,nil)
verify(11319,2437,"Ragefire Shaman",11986,"heal")
verify(3840,718,"Druid of the Fang",8040,"control")
local druid=verify(3840,718,"Druid of the Fang",5187,"heal")
assert(not cast(druid,11986).enemySpell) -- another healer's rank
assert(not cast(druid,w.secret).enemySpell)
assert(not cast(druid,9532).castPriority and cast(ns.enemyProfiles[1397],9532).castPriority=="danger")
local expired={boss=druid}
ns.BossCast(expired,5187,"Healing Touch",w.time*1000)
assert(not expired.enemySpell and not expired.planExpiry)
npc,map=3840,43
local snap=ns.Snapshot()
assert(snap.enemy==druid and not snap.enemySpell and not snap.enemyThreat and not snap.kickReserved)
map=w.secret
assert(not ns.IdentifyEnemy())
map,private=43,true
assert(not ns.Snapshot().enemy)
assert(w.forbiddenCalls+w.protectedOps==0)
print("Atlas passed",levels,instances,bosses,links,count(unique),count(areas))

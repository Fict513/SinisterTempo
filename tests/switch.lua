local create=dofile("tests/client.lua")
local w=create("ROGUE",{fight="level",threshold=2,margin=0.2,levelKick="heals"})
local e,plates=w.env,{}
local function plate(i,seconds)
    local unit="nameplate"..i
    local p={name="Healer "..i,spell="Healing Wave",immune=false,ends=1000*(w.time+seconds),range=true,engaged=true,same=false}
    plates[unit]=p
    w.event("NAME_PLATE_UNIT_ADDED",unit)
    return p
end
for _,fn in ipairs({"UnitCanAttack","UnitIsDeadOrGhost","UnitExists","UnitCastingInfo","UnitAffectingCombat"}) do
    local real=e[fn]
    e[fn]=function(a,b)
        local p=plates[b or a]
        if not p then return real(a,b) end
        if fn=="UnitCastingInfo" then return p.spell,nil,nil,nil,p.ends,nil,nil,p.immune,p.id end
        if fn=="UnitAffectingCombat" then return p.engaged end
        if fn=="UnitIsDeadOrGhost" then return p.dead==true end
        if fn=="UnitCanAttack" then return not p.friendly end
        return true
    end
end
e.UnitIsUnit=function(u) return plates[u].same end
e.UnitIsPlayer=function(u) return plates[u].player==true end
e.UnitName=function(u) return plates[u].name end
e.UnitIsVisible=function(u) return not plates[u].hidden end
e.C_Spell.IsSpellInRange=function(id,u)
    if u=="target" then return true end
    return plates[u].range
end
w.learned[1766],w.names[1766],w.cost[1766]=true,"Kick",25
w.targetCast,w.noKick="Fireball",false
w.login()
w.command("timers on")
assert(w.ns.db.timers)
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
local a=plate(1,1.5)
local function show(title,name)
    assert(w.labels[1].text:find(title,1,true),w.labels[1].text)
    assert(w.labels[2].text==name,w.labels[2].text)
    assert(w.protectedOps+w.forbiddenCalls==0)
end
show("Switch · Heal","Healer 1")
assert(w.labels[1].textColor[2]>0.9 and w.labels[1].textColor[3]==1)
-- The Slice and Dice timer must never reclaim the switch instruction.
w.learned[6774],w.expires=true,w.time+10
w.event("SPELLS_CHANGED")
assert(w.ns.Snapshot().sliceLeft==10)
w.step(0.1)
w.update(0.1)
assert(w.labels[3].text=="Check Kick after switching")
assert(w.labels[4]:IsVisible() and w.labels[4].text=="Cast ends in 1.4s")
w.learned[6774],w.expires=nil,nil
w.event("SPELLS_CHANGED")
for _,case in ipairs({{"same",true},{"same",w.secret},{"friendly",true},{"hidden",true},{"player",true},{"dead",true},
    {"engaged",false},{"spell","Fireball"},{"range",false},{"range",w.secret},{"immune",true},{"name",w.secret},{"ends",w.secret}}) do
    local key,value=unpack(case)
    local old=a[key]
    a[key]=value
    w.event("UNIT_SPELLCAST_START","nameplate1")
    show("Interrupt · Single","Kick")
    a[key]=old
    w.event("UNIT_SPELLCAST_START","nameplate1")
    show("Switch · Heal","Healer 1")
end
local b=plate(2,0.4)
show("Switch · Heal","Healer 1")
b.ends=(w.time+1.0)*1000
w.event("UNIT_SPELLCAST_DELAYED","nameplate2")
show("Switch · Heal","Healer 2")
w.targetCast="Lesser Heal"
w.event("UNIT_SPELLCAST_START","target")
show("Interrupt · Heal","Kick")
w.targetCast="Fireball"
w.event("UNIT_SPELLCAST_START","target")
w.step(0.52)
show("Switch · Heal","Healer 1")
w.step(0.55)
show("Interrupt · Single","Kick")
local c=plate(3,1.0)
w.energy,w.poor[1766]=22,true
w.event("UNIT_POWER_UPDATE","player")
show("Switch · Heal","Healer 3")
w.event("NAME_PLATE_UNIT_REMOVED","nameplate3")
assert(w.icon()~=1766)
w.event("UNIT_SPELLCAST_START","nameplate3")
assert(w.icon()~=1766)
w.combat=false
w.event("PLAYER_REGEN_ENABLED")
local function inspect(t)
    for _,v in pairs(t) do
        if type(v)=="table" then inspect(v)
        elseif type(v)=="string" then assert(not v:find("Healer ") and not v:find("nameplate")) end
    end
end
inspect(w.ns.LastFight())
inspect(w.ns.db)
print("Healer priority, deadline, plate recycling, data restrictions and privacy passed")

-- A new pull with two simultaneous heals. Small deadline changes should
-- not make the player chase a different name on every update.
w.command("urgency on")
local clock=w.labels[4].parent
local track,line=clock.regions.BACKGROUND,clock.regions.OVERLAY
w.energy,w.poor[1766],w.combat=50,false,true
w.event("PLAYER_REGEN_DISABLED")
a=plate(1,1.8)
a.spell="Regrowth"
b=plate(2,1.75)
b.spell,b.id=w.secret,16588
assert(w.labels[3].text=="Check Kick after switching" and clock:IsVisible())
assert(line.point[4]==math.floor(track.width*0.25+0.5)) -- 0.2s margin plus 0.3s switch in 2s
for i=1,20 do
    b.ends=(w.time+(i%2==0 and 1.7 or 1.9))*1000
    w.event("UNIT_SPELLCAST_DELAYED","nameplate2")
    show("Switch · Heal","Healer 1")
end
b.ends=(w.time+1.66)*1000
w.event("UNIT_SPELLCAST_DELAYED","nameplate2")
show("Switch · Heal","Healer 2")
b.range=false
w.event("SPELL_RANGE_CHECK_UPDATE")
show("Switch · Heal","Healer 1")
w.event("UNIT_SPELLCAST_START","target")
show("Switch · Heal","Healer 1")
w.targetCast="Flash Heal"
w.event("UNIT_SPELLCAST_START","target")
show("Interrupt · Heal","Kick")
assert(not clock:IsVisible()) -- the target cast has no public deadline
w.targetCast="Healing Reduction"
w.energy,w.poor[1766]=22,true
w.event("UNIT_SPELLCAST_START","target")
show("Switch · Heal","Healer 1")
a.ends=(w.time+0.8)*1000
w.event("UNIT_SPELLCAST_DELAYED","nameplate1")
assert(w.icon()~=1766)
w.energy,w.poor[1766]=50,false
w.event("UNIT_POWER_UPDATE","player")
show("Switch · Heal","Healer 1")
w.fire("NAME_PLATE_UNIT_REMOVED","nameplate1")
b.range=true
b.ends=(w.time+0.75)*1000
w.fire("NAME_PLATE_UNIT_ADDED","nameplate1")
w.flush()
show("Switch · Heal","Healer 2")
w.combat=false
w.event("PLAYER_REGEN_ENABLED")
assert(w.ns.LastFight().interrupts.switches==6,w.ns.LastFight().interrupts.switches)
inspect(w.ns.LastFight())
inspect(w.ns.db)
-- With two eligible healers in an instance, prefer a slightly later
-- group heal but never keep it after the switch deadline.
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
w.ns.book.instance="party"
b.spell,b.id="Heal",12039
b.ends=(w.time+1.6)*1000
w.event("UNIT_SPELLCAST_START","nameplate2")
a=plate(1,1.8)
a.spell,a.id="Prayer of Healing",13857
w.event("UNIT_SPELLCAST_START","nameplate1")
show("Switch · Heal","Healer 1")
a.ends=(w.time+.1)*1000
w.event("UNIT_SPELLCAST_DELAYED","nameplate1")
show("Switch · Heal","Healer 2")
print("Stable nearby heal choice, cutoff, recycling, accurate switch counts and catalog integration passed")

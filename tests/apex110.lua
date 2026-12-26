local create=dofile("tests/client.lua")
local function start(custom)
    local w=create("ROGUE",{fight="level",levelDirect=true,threshold=2,margin=.2,levelKick="heals",burst=false,dagger=false})
    local e=w.env
    w.hp,w.player,w.mob,w.cp,w.energy,w.reads=100,100,510,2,95,0
    e.UnitHealth=function(u) if u=="player" then return w.player end return w.hp end
    e.UnitHealthMax=function() return 100 end
    e.UnitClassification=function() return "normal" end
    e.UnitIsPlayer=function() return false end
    e.UnitLevel=function() return 32 end
    e.UnitIsUnit=function(a,b) return a=="targettarget" and b=="player" and not w.other end
    e.UnitGUID=function() return "Creature-0-0-0-0-"..w.mob.."-abcd" end
    e.C_Secrets.ShouldUnitHealthMaxBeSecret=function() return false end
    e.C_Secrets.ShouldUnitStatsBeSecret=function() return w.restricted or false end
    e.UnitDamage=function() w.reads=w.reads+1 return 50,70,10,20 end
    e.UnitAttackSpeed=function() return w.speed or 2,1.5 end
    e.GetCritChance=function() return w.crit or 12 end
    e.C_Spell.GetSpellDescription=function(id)
        if id==1752 then return "Deals 20 damage in addition to your normal weapon damage." end
        if id==1329549 then return "An off-hand attack for 50% weapon damage." end
        if id==53 then return "Does 150% weapon damage plus 30." end
        if id==2098 then return "1 point: 30-40 damage\n2 points: 120-150 damage\n3 points: 300-350 damage\n4 points: 510-520 damage\n5 points: 800-850 damage" end
    end
    if custom then custom(w,e) end
    w.login()
    return w
end
local function check(w,cmd,expected)
    local i=#w.logs
    w.command(cmd)
    local out=table.concat(w.logs," ",i+1)
    assert(out:find(expected,1,true),out)
    assert(w.protectedOps+w.forbiddenCalls==0)
end

local function equip(w,e)
    w.cp,w.energy=1,95
    w.learned[1766],w.cost[1766]=true,25
    e.Enum.ItemWeaponSubclass,e.Enum.ItemClass={Dagger=15},{Weapon=2}
    e.GetInventoryItemID=function(_,slot) if slot==16 then return 999 end end
    e.C_Item={GetItemInfoInstant=function(id) return id,"","","INVTYPE_WEAPON",1,2,w.weapon or 7 end,
        GetItemCount=function(id) if id==7676 then return w.tea end return w.potion end}
end
local function target(w)
    w.hp,w.alive=100,true
    w.event("PLAYER_TARGET_CHANGED")
end
local function hit(w,v,t)
    w.step(t or .5)
    w.hp,w.alive=v,v>0
    w.event("UNIT_HEALTH","target")
end
local function layout(p)
    for key,b in pairs(p.controls) do
        local a,t,anchor,x,y=b:GetPoint()
        assert(a=="TOPLEFT" and t==p and anchor=="TOPLEFT" and b:IsVisible(),key)
        assert(x>=0 and y<=0 and x+b:GetWidth()<=p:GetWidth() and b:GetHeight()-y<=p:GetHeight(),key)
    end
end
local function fake(w,e)
    equip(w,e)
    e.UnitXP=function() return w.xp end
    e.UnitXPMax=function() return 99999 end
    w.xp,w.hp=0,1500
    e.UnitHealthMax=function(u) return u=="player" and 100 or 1500 end
    e.UnitHealth=function(u) if u=="player" then return w.player end return w.hp end
    e.C_Item.GetItemSpell=function(id) return "test",id==14530 and 888 or 777 end
    e.C_Item.IsUsableItem=function() return true end
    e.C_Item.GetItemCooldown=function() return w.cd or 0,0,true end
    w.potion=1
end
local w=start(fake)
local ns=w.ns
assert(w.version=="13.0.0" and ns.apex and not ns.db.saveHistory)
local a=ns.apex
w.command("apex")
local p=ns.studio
local function click(k) w.click((assert(p.controls[k],k))) layout(p) end
assert(p.page=="apexView")
click("apexHUD")
assert(ns.db.layoutMode=="apex")
click("compactHUD")
assert(ns.db.layoutMode=="compact")
click("lab")
assert(p.page=="labView")
click("pack")
click("pulls")
assert(a.options.pack==2 and a.options.pulls==3)
w.command("lab weapon 88 2.5 34 1.8 dagger")
w.command("lab talents 2 5 2")
w.command("lab coat deadly instant")
w.command("lab first evis")
assert(#ns.LabCompare(a.options).rows==5)
local saved=a.options
for _,bad in ipairs({"weapon 0 2 5 1 strike","pack 5","poison gold","first xyz","set crit 2","set playerhp -5","talents 99 3 1"}) do
    w.command("lab "..bad)
    assert(a.options==saved,bad)
end
w.command("lab set crit .23")
assert(a.options.crit==.23 and a.options.upgrade.talents.lethality==5)
w.command("lab clear")
assert(not a.options.upgrade and not a.options.first and not ns.db.dagger)
click("return")
click("reportcode")
local code=p.box:GetText()
assert(code:match("^ST11") and not code:find("999") and not code:find("Creature") and #code<260)
click("return")
click("apexHUD")
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
assert(not p:IsVisible())
w.command("lab demo")
assert(not p:IsVisible())
w.step(.25)
w.event("UNIT_SPELLCAST_SUCCEEDED","player","test",1752)
w.cp,w.energy=2,60
w.event("UNIT_POWER_UPDATE","player")
w.step(.3)
w.event("UNIT_SPELLCAST_SUCCEEDED","player","next",2098)
w.cp,w.energy=0,25
w.event("UNIT_POWER_UPDATE","player")
w.combat=false
w.event("PLAYER_REGEN_ENABLED")
assert(a.last and #a.last.rows>=2 and a.last.rows[1].actual=="strike")
assert(a.sample and a.sample.main==60)
w.command("ghost")
assert(p.page=="ghostView")
click("nextCue")
assert(a.index==2)
click("prevCue")
click("trySpend")
assert(a.alternate=="evis")
click("tryBuilder")
click("return")
click("lab")
click("live")
assert(a.source=="Recent sample" and a.options.hp==1500)
assert(not ns.db.saveHistory and not ns.db.simRecord)
w.command("calibration")
w.command("program")
w.command("apex help")
-- Invalid and valid response samples, asymmetric CPU budget and gear reset.
for i=1,5 do ns.ApexReaction("strike",.52) end
ns.ApexReaction("strike",50)
local s=ns.Snapshot()
s.cp,s.regen,s.known.strike,s.short=0,10,1752,true
local m={margin=.3}
ns.AdaptApex(s,m)
assert(m.margin==.52 and m.personalPool<0)
for i=1,6 do ns.ApexBudget(2) end
ns.AdaptApex(s,m)
assert(m.depth==4 and m.budget==2)
for i=1,47 do ns.ApexBudget(.1) end
assert(a.depth==1)
ns.ApexBudget(.1)
assert(a.depth==0)
check(w,"lab pin","Pinned pair")
assert(a.pin.pair=="999/0")
w.env.GetInventoryItemID=function(_,slot) if slot==16 then return 1001 end end
w.env.UnitDamage=function() return 82,100,10,25 end
w.event("PLAYER_EQUIPMENT_CHANGED",16)
assert(not next(a.responses) and not a.sample and not a.last and not a.options)
assert(w.forbiddenCalls+w.protectedOps==0)

w.hp,w.cp,w.energy=1500,0,100
w.event("PLAYER_TARGET_CHANGED")
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
w.step(.4)
w.combat=false
w.event("PLAYER_REGEN_ENABLED")
assert(a.sample and a.sample.pair=="1001/0")
check(w,"lab swap","Candidate")
assert(a.options.upgrade.main==91 and a.options.main==60)
w.event("PLAYER_TALENT_UPDATE")
assert(not a.pin and not a.options)

-- Combat cues, personal best, attributable XP and mixed gaps.
w=start(fake)
ns,a=w.ns,w.ns.apex
w.command("food 4601")
local function cycle(mob,d,food)
    w.hp,w.mob,w.alive=1500,mob,true
    w.event("PLAYER_TARGET_CHANGED")
    w.combat=true
    w.event("PLAYER_REGEN_DISABLED")
    hit(w,1080,d)
    hit(w,580,d)
    hit(w,0,1)
    w.xp=w.xp+100
    w.event("PLAYER_XP_UPDATE","player")
    w.combat=false
    w.event("PLAYER_REGEN_ENABLED")
    if food then w.event("UNIT_SPELLCAST_SUCCEEDED","player","heal",food) end
    w.step(1)
end
w.command('program start')
for i=1,5 do cycle(510,4,i==1 and 777 or i==2 and 888 or nil) end
assert(a.course.done and a.course.count==5)
for i=1,5 do cycle(511,8) end
local rows,best,slow=ns.ApexRoutes()
assert(#rows==2 and best and best.n==4 and slow and slow.n==4,#rows)
assert(a.record.count==5 and a.record.seconds==17)
assert(a.food==1 and a.bandage==1 and a.other==7,a.food.." "..a.bandage.." "..a.other)
check(w,"route","Retest")
assert(ns.XPRate()>0)
assert(w.forbiddenCalls+w.protectedOps==0)

-- Health trends require at least two drops. Never use protected cooldown values.
w=start(fake)
ns,a=w.ns,w.ns.apex
w.command("hud apex")
w.combat=true
w.event("PLAYER_REGEN_DISABLED")
local function loss(h)
    w.step(.4)
    w.player=h
    w.event("UNIT_HEALTH","player")
end
loss(80)
assert(not a.ttd)
loss(32)
assert(a.ttd and a.ttd<2 and ns.forecastHUD.note.text:find("Potion ready"))
w.cd=w.secret
loss(28)
assert(not ns.forecastHUD.note.text:find("Potion ready"))
w.dead=true
w.event("PLAYER_DEAD")
w.combat=false
w.event("PLAYER_REGEN_ENABLED")
check(w,"death","Last health trend")
assert(a.deaths==1 and not a.ttd)
w.command("clear")
assert(ns.apex.deaths==0)
assert(w.forbiddenCalls+w.protectedOps==0)
print("Apex HUD, ghost, export, reactions, planning budget, health, route and personal best tests passed.")

-- Reactive boss profiles, including cast reminders with Kick disabled.
w=start(function(w,e)
    fake(w,e)
    w.mob=6487
    e.IsInInstance=function() return true,"party" end
    e.C_Secrets.ShouldUnitThreatStateBeSecret=function() return false end
    e.UnitThreatSituation=function() return 3 end
end)
ns,a=w.ns,w.ns.apex
w.command("hud apex")
w.command("kick off")
w.other=true
w.event("UNIT_TARGET","target")
assert(not ns.Snapshot().threatWarning)
local function spell(id,name,blocked)
    w.castID,w.targetCast,w.noKick=id,name,blocked
    w.castStarted,w.castEndMs=w.time*1000,(w.time+2)*1000
    w.event("UNIT_SPELLCAST_START","target")
end
spell(9435,"Detonation",true)
assert(ns.Snapshot().mechanic and w.icon()~=1766)
assert(ns.forecastHUD.note.text:find("Detonation") and a.bosses.Doan==1)
w.step(2.1)
assert(not ns.Snapshot().mechanic)
w.other=false
w.event("UNIT_TARGET","target")
assert(ns.forecastHUD.note.text:find("aggro"))
w.other=true
w.event("UNIT_TARGET","target")
assert(not ns.forecastHUD.note.text:find("aggro"))
w.mob=3977
target(w)
w.command("kick heals")
spell(12039,"Heal",false)
assert(ns.Snapshot().bossHeal and w.icon()==1766)
spell(12039,"Heal",true)
assert(not ns.Snapshot().interruptible and w.icon()~=1766)
w.mob=3975
target(w)
spell(8989,"Whirlwind",true)
assert(ns.Snapshot().mechanic)
spell(w.secret,w.secret,true)
assert(not ns.Snapshot().mechanic)
w.targetCast=nil
w.event("UNIT_SPELLCAST_STOP","target")
w.command("burst on")
local function dungeon(id,t)
    w.mob=id
    w.hp,w.alive=1500,true
    w.event('PLAYER_TARGET_CHANGED')
    hit(w,1000,t)
    hit(w,450,t)
    hit(w,0,1)
    w.step(.5)
end
for i=1,3 do dungeon(510,5) dungeon(511,10) end
w.mob,w.hp,w.alive=510,1500,true
w.event('PLAYER_TARGET_CHANGED')
assert(ns.PackReserve(ns.db,"party",11) and not ns.PackReserve(ns.db,"raid",11))
assert(not ns.PackReserve(ns.db,"party",15))
for i=1,32 do
    ns.ApexKill({full=true,time=1,due=11,key="510/32/party"},i%2==0 and 11 or 14)
end
local z=ns.Snapshot()
local m={margin=.3}
ns.AdaptApex(z,m)
assert(m.weights.n==20 and m.weights[1]==1 and m.weights[2]==12 and m.weights[3]==11)
w.event("PLAYER_EQUIPMENT_CHANGED",16)
assert(not ns.PackReserve(ns.db,"party",11))
assert(w.forbiddenCalls+w.protectedOps==0)
print("Apex boss profiles, restricted signals, Kick, threat changes and dungeon pack reserves passed.")

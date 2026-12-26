-- Load only the shipped solver. Any attempt to query a game API or modify
-- a global fails even if a mock would normally allow the operation.
local ns={}
local env=setmetatable({math=math,ipairs=ipairs,pairs=pairs,type=type},{
    __index=function(_,k) error("Unexpected read "..k) end,
    __newindex=function(_,k) error("Unexpected write "..k) end})
setfenv(assert(loadfile("SinisterTempo/Lab.lua")),env)("SinisterTempo",ns)
local function near(a,b)
    assert(math.abs(a-b)<1e-6,("expected %.9g, got %.9g"):format(b,a))
end
local function input(overrides)
    local i={main=50,speed=2,hp=10000,crit=0,avoid=0}
    for k,v in pairs(overrides or {}) do i[k]=v end
    return i
end
local function run(t) return assert(ns.LabRun(input(t))) end
local function compare(t) return assert(ns.LabCompare(input(t))) end

-- A landed opening kills immediately. A miss loses the race at t=.1.
-- Bonus points have no effect on the second enemy or the clear chance.
local r=run({strike=120,hp=100,playerHP=1,incoming=10,avoid=.25,bonus=.5,seconds=.5})
near(r.clear,.75)
near(r.risk,.25)
near(r.seconds,.025)
near(r.damage,75)
near(r.kills,.75)
near(r.taken,.25)
near(r.avoids,.25)
assert(r.branches==3 and r.cp==0 and r.first=="strike")

-- Two independent attacks, conditional bonus chance, no third attack.
r=run({avoid=.2,bonus=.5,seconds=1.1,threshold=5})
assert(r.branches==9)
near(r.avoids,.4)
near(r.bonusPoints,.8)
near(r.cp,2.4)
near(r.energy,21)
near(r.damage,96)
r=run({cp=2,first="evis",avoid=1,bonus=1,seconds=.9})
assert(r.first=="evis" and r.cp==2 and r.damage==0 and r.avoids==1 and r.branches==1)
r=run({cp=4,threshold=5,bonus=1,seconds=.8})
assert(r.cp==5 and r.bonusPoints==0)

-- A gap advances the original pulse clock and global cooldown. No
-- incoming pressure in the gap and no stored points on the next enemy.
local chain={hp=60,pulls=2,gap=.2,speed=20,energy=45,incoming=10,
    tickPeriod=2,tickGain=20,tickDelay=.5,seconds=9}
r=run(chain)
assert(r.clear==1 and r.kills==2 and r.cp==0 and r.energy==15)
near(r.times[2],4.5)
near(r.taken,43)
chain.energy=100
r=run(chain)
near(r.seconds,1)
assert(r.clear==1 and r.energy==30 and r.steps[2]=="strike")
chain.gap=3
chain.seconds=1
r=run(chain)
assert(r.clear==0 and r.kills==1 and r.energy==75 and r.taken==0 and r.seconds==1)

-- Pulse at t=0, Rush crossing its expiry, complete lack of income.
r=run({energy=25,tickPeriod=2,tickGain=20,tickDelay=0,seconds=.1})
assert(r.times[1]==0 and r.energy==0)
r=run({known={rush=true},first="rush",energy=0,maximum=500,strikeCost=400,
    tickPeriod=2,tickGain=20,tickDelay=.5,seconds=16.6})
assert(r.energy==340 and r.actions==1)
r=run({energy=0,regen=0,seconds=2})
assert(r.first==nil and r.swings==1 and r.damage==50 and r.actions==0)
r=run({first="cold",known={cold=true},cp=3,seconds=.5})
assert(r.steps[1]=="cold" and r.steps[2]=="evis")
near(r.damage,2*50*(.35+3*.9))

-- A physical hit can overkill two enemies, never three. Incoming DPS
-- scales with survivors. Evasion can avoid a fatal pressure window.
r=run({hp=100,pack=3,main=100,speed=20,incoming=10,
    known={blade=true},first="blade",seconds=1.1})
assert(r.damage==200 and r.kills==2 and r.clear==0 and r.steps[2]=="strike")
near(r.taken,31)
local report=compare({playerHP=110,incoming=10,seconds=12,known={evasion=true}})
assert(report.base.risk==0 and report.base.first=="strike" and report.base.taken>60)
assert(report.rows[3].first=="evasion" and report.rows[3].taken==60)
report=compare({playerHP=110,incoming=10,seconds=12,upgrade={known={evasion=true}}})
assert(report.base.risk==1 and report.best.id=="upgrade" and report.best.deltaRisk==-1)
r=run({energy=0,regen=0,speed=20,playerHP=110,incoming=10,seconds=12,known={evasion=true}})
assert(r.first=="evasion" and r.times[1]==3 and r.taken==75 and r.risk==0)

-- Changes to swing frequency affect both weapon damage and coating rate.
local hands={off=15,offSpeed=1,energy=0,regen=0,seconds=4,poisonHit=20,
    poison="none",offPoison="instant",upgrade={offSpeed=.5}}
report=compare(hands)
assert(report.base.swings==6 and report.base.damage==176 and report.base.poisonDamage==16)
assert(report.upgrade.swings==10 and report.upgrade.poisonDamage==32)
near(report.upgrade.deltaDps,19)
hands.upgrade={off=0}
assert(compare(hands).upgrade.damage==100)
hands.upgrade={poison="deadly"}
assert(compare(hands).upgrade.poisonDamage>0)
hands.seconds=3.99
assert(compare(hands).upgrade.poisonDamage==0)

-- Only the upgrade changes gear. Explicit strikeCost already includes
-- Efficient Strikes. The free baseline stays independent of "first".
local i=input({first="evis",cp=1,seconds=.9,crit=.5,talents={efficient=1},
    strikeCost=42,known={strike=1752},upgrade={main=60,speed=1.7,hp=1,
    talents={efficient=2,lethality=5}}})
report=assert(ns.LabCompare(i))
assert(#report.rows==5 and report.base.first=="strike" and report.whatIf.first=="evis")
near(report.base.energy,67)
near(report.upgrade.energy,69)
near(report.upgrade.damage,70*1.75)
near(report.whatIf.deltaDps,report.whatIf.dps-report.base.dps)
assert(i.known.strike==1752 and i.talents.efficient==1 and i.talents.lethality==nil)
assert(i.upgrade.talents.sliceTalent==nil and i.main==50 and i.first=="evis")
report=compare({dagger=true,backstab=110,seconds=.5,upgrade={dagger=false,main=65}})
assert(report.base.first=="backstab" and report.base.damage==110)
assert(report.upgrade.first=="strike" and report.upgrade.damage==75)
report=compare({cp=1,known={slice=true},seconds=12,speed=1.25,energy=25,regen=0,
    upgrade={talents={sliceTalent=3}}})
assert(report.base.first=="slice" and report.upgrade.swings>report.base.swings)

-- A cooldown only returns at its deadline. Haste carries through a
-- pull gap, as do the Energy cost and unexpired cooldown.
r=run({known={blade=true},cooldowns={blade=2},cooldownDurations={blade=15},
    regen=70,seconds=23,pack=2,hp=50000})
local uses={}
for j,k in ipairs(r.steps) do if k=="blade" then uses[#uses+1]=r.times[j] end end
assert(#uses==2)
near(uses[1],2)
near(uses[2]-uses[1],15)
r=run({known={blade=true},first="blade",pulls=2,pack=2,gap=1,main=50,hp=50,
    speed=2,regen=0,energy=70})
assert(r.kills==4 and r.clear==1 and r.actions==2 and r.energy==0)
near(r.seconds,2+2/1.2)

-- Bad alternatives cannot invalidate the valid strategies or turn into
-- baseline moves. Bad scenario data never yields an extrapolated number.
report=compare({first="slice",known={slice=true},upgrade={speed=0}})
assert(#report.rows==3 and report.whatIfError and report.upgradeError)
assert(not report.whatIf and not report.upgrade)
assert(not ns.LabRun(nil) and not ns.LabCompare({}))
for _,t in ipairs({
    {first="backstab"},{first="evis"},{cp=5,first="strike"},{first="nope"},
    {first="blade",known={blade=true},cooldowns={blade=2}},
    {hp=-1},{main=0/0},{speed=math.huge},{off=4},{energy=101},{cp=1.2},
    {incoming=-5},{avoid=1.1},{bonus=-.1},{known=false},{evis={1,2}},
    {talents={lethality=6}},{talents={efficient=3}},{pack=5},{pulls=6},
    {tickPeriod=0},{tickGain=20},{tickDelay=3,tickGain=20,tickPeriod=2},
    {strategy="?"},{poison="?"},{seconds=301},{dagger=1},{known={strike=false}},
}) do
    local result,reason=ns.LabRun(input(t))
    assert(not result and type(reason)=="string")
end

-- Minimum valid clock periods and a long horizon must still complete.
r=run({main=10,speed=.1,off=2,offSpeed=.10001,hp=1e8,pack=4,
    seconds=300,known={blade=true,slice=true,rush=true},
    cooldownDurations={blade=15},tickDelay=.088,tickPeriod=.1,tickGain=10})
near(r.seconds,300)
assert(r.swings>8000 and r.actions>250 and #r.steps==32)

-- Deterministic grid. Exercise long and short windows, no-hit and
-- full-bonus extremes, both regeneration models, all packs and pulls.
local modes={"aggressive","balanced","survival"}
for n=1,96 do
    local t=input({strategy=modes[n%3+1],hp=80+17*n,playerHP=500,pack=1+n%4,pulls=1+n%5,
        cp=n%6,energy=n%101,avoid=(n%6)/5,bonus=(n%4)/3,crit=.15,off=15,offSpeed=1.6,
        dagger=n%2==0,known={rush=true,blade=true,evasion=true,cold=true,slice=true},
        incoming=n%11,gap=n%7,seconds=n%8==0 and 300 or 12+n%23,
        poison=({"none","instant","deadly"})[n%3+1]})
    if n%2==1 then t.tickPeriod,t.tickGain,t.tickDelay=2,20,(n%21)*.1 end
    local x=assert(ns.LabRun(t))
    local y=assert(ns.LabRun(t))
    assert(x.dps==y.dps and x.seconds==y.seconds and table.concat(x.steps)==table.concat(y.steps))
    assert(x.branches>=1 and x.branches<=9 and #x.steps<=32 and #x.steps==#x.times)
    assert(x.damage>=0 and x.damage<=t.hp*t.pack*t.pulls+1e-6 and x.taken<=t.playerHP+1e-6)
    assert(x.cp>=0 and x.cp<=5+1e-6 and x.energy>=0 and x.energy<=100+1e-6)
    assert(x.risk>=0 and x.clear>=0 and x.risk+x.clear<=1+1e-6)
    for j=2,#x.times do assert(x.times[j]>x.times[j-1] and x.times[j]<t.seconds) end
end
print("Apex lab passed weighted openings, gear, talents, coatings, cooldowns, pull chains, risk and 96 replay pairs.")

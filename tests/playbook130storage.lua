local start=dofile("tests/playbook130client.lua")
local function config(w,e)
    w.rank,w.entry=1,901
    e.C_ClassTalents={GetActiveConfigID=function() return 7 end}
    e.C_Traits={
        GetConfigInfo=function() return {treeIDs={1}} end,
        GetTreeNodes=function() return {49} end,
        GetNodeInfo=function() return {activeRank=w.rank,activeEntry={entryID=w.entry}} end}
end
local function fresh(data)
    return start({fight="level",levelDirect=true,dagger=true,playbook=data},config)
end
local w=fresh()
w.command("playbook on")
assert(w.kill().kills==1)
local old=w.ns.db.playbook
w=fresh(old)
local ns=w.ns
local function check(n)
    local v=ns.PlaybookSummary()
    assert(v.kills==n,v.lastReason or v.detail)
end
check(0) -- clock moved backwards between client fixtures
w.clock=old.rows[1].date+1
ns.db.playbook=old
ns.InitPlaybook()
check(1)
assert(ns.db.playbook~=old and ns.db.playbook.rows[1]~=old.rows[1])
w.weapon=902
w.event("PLAYER_EQUIPMENT_CHANGED",16)
check(0)
w.weapon,w.off=999,500
w.event("PLAYER_EQUIPMENT_CHANGED",17)
check(0)
w.off=1001
w.event("PLAYER_EQUIPMENT_CHANGED",17)
check(1)
w.rank=2
w.event("PLAYER_TALENT_UPDATE")
check(0)
w.rank,w.entry=1,902
w.event("PLAYER_TALENT_UPDATE")
check(0)
w.entry=901
w.event("PLAYER_TALENT_UPDATE")
check(1)
w.level=27
check(0)
w.level=26
w.command("threshold 2")
check(0)
w.command("threshold 3")
check(1)
w.command("adaptive off")
check(0)
w.command("adaptive on")
check(1)
local function copy(x)
    local r={}
    for k,v in pairs(x) do r[k]=v end
    return r
end
local x=old.rows[1]
local list={}
for i=1,4108 do list[i]=copy(x) list[i].meta="hidden" list[i].seconds=i/40+1 end
ns.db.playbook.rows=list
ns.InitPlaybook()
check(4096)
list=ns.db.playbook.rows
assert(list[1].seconds==1.325 and list[4096].seconds==103.7 and list[1].meta==nil)
for _,row in ipairs(list) do
    for k,v in pairs(row) do
        assert(type(v)~="table" and k~="guid" and k~="name" and k~="hp" and k~="history")
    end
end
list[1].date=w.clock+1
list[2].date=w.clock-22*86400
list[3].close="evis"
list[4].seconds=math.huge
list[5].dps=0/0
list[6].gap=-1
list[7].setup="|Tfoo"
list[8].enemy="Player-0-0"
list[9].points=1.5
list[10].builder="bogus"
list[11].loss=101
list[12].style="cleave"
list[13].cooldown=1
list[14].cp=5
list[15].opener=false
list[16].enemy="500/26/unknown"
list[17]=false
ns.InitPlaybook()
check(4079)
w.clock=w.clock+22*86400
check(0)
ns.InitPlaybook()
assert(#ns.db.playbook.rows==0)
ns.db.playbook.version=2
ns.InitPlaybook()
assert(not ns.db.playbook)
w.command("playbook on")
w.command("learn reset")
assert(not ns.db.playbook)
print("Playbook storage passed talent choices and ranks, weapons, settings, expiry, validation, limits and reset.")

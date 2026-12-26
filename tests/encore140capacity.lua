local w=dofile("tests/encore140client.lua")()
local ns=w.ns
local data=w.seed(4096)
assert(data.capacity==4096 and data.stored==4096)
local rows=ns.db.playbook.rows
local oldest,second,last=rows[1],rows[2],rows[4096]
w.command("encore on")
w.begin()
for i=1,30 do
    w.event("UNIT_POWER_UPDATE","player","ENERGY")
    assert(w.icon()==1752 and w.last.encoreKey=="strike")
end
assert(ns.EncoreSummary().changes==1 and #rows==4096 and rows[1]==oldest)
w.cast(1752)
w.hit(750,.5)
w.hit(300,8.5)
w.hit(0,1)
local t=w.finish()
assert(t.stored==4096 and t.kills==4096 and rows[1]==second and rows[4095]==last)
assert(rows[4096]~=last and rows[4096].date>=last.date)
for k,v in pairs(rows[4096]) do
    assert(type(v)~="table" and k~="name" and k~="guid" and k~="hp")
end
print("Encore kept one decision across repeated updates and evicted only the oldest clean pull at capacity.")

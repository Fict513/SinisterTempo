local w=dofile("tests/encore140client.lua")()
local ns=w.ns
local data=w.seed(2048)
assert(data.capacity==2048 and data.stored==2048)
local rows=ns.db.playbook.rows
local oldest,second,last=rows[1],rows[2],rows[2048]
w.command("encore on")
w.begin()
for i=1,30 do
    w.event("UNIT_POWER_UPDATE","player","ENERGY")
    assert(w.icon()==1752 and w.last.encoreKey=="strike")
end
assert(ns.EncoreSummary().changes==1 and #rows==2048 and rows[1]==oldest)
w.cast(1752)
w.hit(750,.5)
w.hit(300,8.5)
w.hit(0,1)
local t=w.finish()
assert(t.stored==2048 and t.kills==2048 and rows[1]==second and rows[2047]==last)
assert(rows[2048]~=last and rows[2048].date>=last.date)
for k,v in pairs(rows[2048]) do
    assert(type(v)~="table" and k~="name" and k~="guid" and k~="hp")
end
print("Encore kept one decision across repeated updates and evicted only the oldest clean pull at capacity.")

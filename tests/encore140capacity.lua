local w=dofile("tests/encore140client.lua")()
local ns=w.ns
local data=w.seed(512)
assert(data.capacity==512 and data.stored==512)
local rows=ns.db.playbook.rows
local oldest,second,last=rows[1],rows[2],rows[512]
w.command("encore on")
w.begin()
for i=1,30 do
    w.event("UNIT_POWER_UPDATE","player","ENERGY")
    assert(w.icon()==1752 and w.last.encoreKey=="strike")
end
assert(ns.EncoreSummary().changes==1 and #rows==512 and rows[1]==oldest)
w.cast(1752)
w.hit(750,.5)
w.hit(300,8.5)
w.hit(0,1)
local t=w.finish()
assert(t.stored==512 and t.kills==512 and rows[1]==second and rows[511]==last)
assert(rows[512]~=last and rows[512].date>=last.date)
for k,v in pairs(rows[512]) do
    assert(type(v)~="table" and k~="name" and k~="guid" and k~="hp")
end
print("Encore kept one decision across repeated updates and evicted only the oldest clean pull at capacity.")

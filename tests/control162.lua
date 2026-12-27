local create=dofile("tests/client.lua")
local w=create("ROGUE",{fight="short",survival=false})
local e,ns=w.env,w.ns
e.IsInInstance=function() return true,"party" end
e.UnitIsPlayer=function() return w.pvp or false end
e.C_UnitAuras.GetUnitAuras=function(unit,filter,limit)
    assert(unit=="target" and filter=="HARMFUL" and limit==12)
    return w.effects
end
local function check(list,id)
    w.effects=list
    w.event("UNIT_AURA","target")
    assert(w.icon()==id,tostring(w.icon()).." expected "..id)
    assert(w.protectedOps+w.forbiddenCalls==0)
    if id~=1752 then
        assert(w.labels[1].text==ns.L.controlTitle and w.labels[2].text==ns.L.controlCaption)
        assert(not ns.AcceptClient(ns.Snapshot(),"strike"))
    end
end
w.login()
assert(not ns.book.known.gouge and w.icon()==1752)
for _,id in ipairs({118,12826,6770,11297,2094,1776,11286,3355,14309,9484,10955,2637,18658,6358}) do
    check({{spellId=id}},id)
    check({},1752)
end
check({{spellId=118,expirationTime=w.time+2}},118)
w.command("why")
assert(w.logs[#w.logs]:find("break crowd control",1,true))
w.step(2.1)
assert(w.icon()==1752)
check({{spellId=408}},1752)
check({w.secret,w.denied,{spellId=w.secret}},1752)
check(w.secret,1752)
check(w.denied,1752)
w.hiddenBuff=true
check({{spellId=118}},1752)
w.hiddenBuff=false
check({w.secret,{spellId=118,expirationTime=w.secret}},118)
w.command("ccguard off")
assert(w.icon()==1752)
w.command("ccguard on")
assert(w.icon()==118)
w.pvp=true check({{spellId=118}},1752)
w.pvp=false
w.stealth=true
w.event("UPDATE_STEALTH")
check({{spellId=6770}},6770)
w.effects=nil w.event("PLAYER_TARGET_CHANGED")
assert(w.icon()==1752)
print("Direct control holds passed breakable effects, natural expiry, removal, stealth, preferences and inaccessible values.")

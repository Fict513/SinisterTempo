local w,ns,m=dofile("tests/maestro130client.lua")()
local rows={}
for i=1,13 do rows[i]={at=i*.5,actual="strike",key="strike",reason="BUILD",energy=i*5,cp=2,model={main=i+70,speed=2.6,hp=320}} end
ns.apex.last={rows=rows,elapsed=7}
for i=1,103 do ns.VirtuosoFight(ns.apex.last) end
assert(#ns.virtuoso.fights==100)
w.command("rehearsal")
w.clickKey("event10")
w.clickKey("nextCue")
assert(m.index==11)
w.clickKey("event2")
assert(m.index==12)
w.clickKey("fork")
assert(m.mix.a.main==82 and ns.studio.page=="composerView")
w.clickKey("mixPage") w.clickKey("mixmain+")
assert(rows[12].model.main==82 and m.mix.b.main==87)
local _,_,old=ns.RehearsalFrame(2,12)
assert(old and old.main==82)
w.event("ADDON_RESTRICTION_STATE_CHANGED")
assert(not m.mix and not ns.RehearsalFrame())
w.clean()
print("Maestro replay checks passed.")

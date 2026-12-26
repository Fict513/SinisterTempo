local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
w.loc="INVTYPE_WEAPONMAINHAND"
assert(w.hover("85 - 115 Schaden","Tempo 2,60")==4)
assert(m.armory.slot=="Main hand" and math.abs(m.armory.strike-51.24)<.01)
w.loc="INVTYPE_WEAPONOFFHAND"
assert(w.hover("85 - 125 dégâts","Vitesse 1,50")==4)
assert(m.armory.slot=="Off hand" and m.armory.strike==0 and m.armory.rate>0)
w.loc="INVTYPE_2HWEAPON"
assert(w.hover()==0)
w.loc="INVTYPE_WEAPON" w.sub=8
assert(w.hover()==0)
w.sub=7 w.link="101"
assert(w.hover()==0)
w.clean()
print("Maestro itemslots checks passed.")

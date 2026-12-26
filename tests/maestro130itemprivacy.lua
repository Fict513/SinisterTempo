local w,ns,m=dofile("tests/maestro130client.lua")()
w.gear()
for _,bad in ipairs({w.secret,w.denied}) do
    for _,v in ipairs({bad,{lines=bad},{lines={bad}},{lines={{leftText=bad}}},{hyperlink=bad,lines={}}}) do
        w.callback(w.env.GameTooltip,v)
    end
    w.link=bad assert(w.hover()==0)
    w.link=nil w.mh=bad assert(w.hover()==0)
end
w.mh=nil w.locked=true
assert(w.hover()==0)
w.locked=false
assert(w.hover("60 - 20 Damage")==0 and w.hover("60 - 200 Damage","Speed ?")==0)
w.mh=999 assert(w.hover()==0)
assert(not m.itemError)
w.clean()
print("Maestro itemprivacy checks passed.")

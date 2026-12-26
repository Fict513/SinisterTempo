local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("monte 1000")
assert(m.job.kind=="trials" and not m.trials)
for i=1,100 do w.step(.02) end
assert(m.trials.a.n==1000 and m.trials.b.n==1000 and not m.job)
w.clean() print("Cadence asynccompleted passed.")

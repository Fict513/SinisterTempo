local make=dofile("tests/cadence160client.lua")
local w=make()
local rows=w.seed(nil,384)
-- Trap an attempted full archive read. The active index already owns
-- the observations and the combat path must never dereference this slot.
w.ns.db.playbook.rows={setmetatable({},{__index=function() error("live archive scan") end})}
local s=w.mid()
assert(s.crescendoObservation.result.n==64)
for i=1,30 do w.refresh() end
w.ns.db.playbook.rows=rows
assert(w.report().scanned==128 and w.report().comparisons==5)
w.finish()
print("Live comparisons use the targeted index even if reading the saved archive would fail.")

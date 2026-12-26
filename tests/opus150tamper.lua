local w,ns,m=dofile("tests/maestro130client.lua")()
w.command("stage swings")
local c=ns.StageExport()
for _,bad in ipairs({c:gsub("st15%.0","st15.509"),c:gsub("st15%.0","st15.-510"),c:gsub("%.1%.st14",".2.st14"),c.."bad","st15.0.0.1.0."..c}) do
    assert(not ns.ReadStage(bad))
end
w.clean() print("Opus tamper passed.")

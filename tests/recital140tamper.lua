local w,ns,m=dofile("tests/maestro130client.lua")()
local code=ns.StageExport()
assert(ns.ReadStage(code))
for _,bad in ipairs({code.."0.bad",code.."|T",code:gsub("classic","unsafe"),code:gsub("auto","back"),code:gsub("st14%.","st14.."),string.rep("a",500)}) do
    assert(not ns.ReadStage(bad))
end
w.command("import "..code) ns.studio.box:SetText(code.."!")
w.clickKey("apply") assert(not ns.studio.preview)
w.clean() print("Recital tamper passed.")

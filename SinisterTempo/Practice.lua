local _, ns = ...

-- Synthetic inputs for the production priority function. No API calls,
-- character settings, timers or combat observations are needed for a lesson.
local steps={
    {"build",0,90,"Build your first combo point."},
    {"miss",0,55,"The attack missed. Check your points before finishing."},
    {"second",1,70,"Build the second point."},
    {"finish",2,35,"Spend at two points."},
    {"prepare",2,22,"A heal ends in 0.8s. Save 3 Energy for Kick."},
    {"heal",2,25,"Kick is ready. Interrupt the heal now."},
    {"switch",1,50,"A second enemy is healing. Switch manually and check for Kick."},
    {"interrupt",1,50,"The target is casting a damage spell. Kick is ready."},
    {"recover",2,34,"After Kick, wait for 1 more Energy before Eviscerate."},
}

local function example(book,row)
    local name,points,energy=unpack(row)
    local s={valid=true,melee=true,short=true,cp=points,energy=energy,maximum=100,regen=10,
        known={strike=book.known.strike,evis=book.known.evis,kick=book.known.kick},
        config={threshold=2,margin=0.2,strategy="balanced",kick=true,kickHeals=true,kickPredict=true},
        cost={strike=45,evis=35,kick=25},ready={},usable={},low={}}
    local nearby=name=="switch"
    s.healing=name=="prepare" or name=="heal"
    s.interruptible=s.healing or name=="interrupt" or nearby
    if s.interruptible and not s.known.kick then return end
    if not s.interruptible and not s.known[points<2 and "strike" or "evis"] then return end
    for k in pairs(s.known) do
        s.ready[k]=true
        s.usable[k]=energy>=s.cost[k]
        s.low[k]=not s.usable[k]
    end
    if nearby then s.switchLeft=1.5 end
    if s.interruptible then
        s.castLeft=0.8
        s.kickDelay=ns.EnergyDelay(s,s.cost.kick)
    end
    local key,reason,detail=ns.Choose(s)
    if not key or not book.icons[key] or not book.labels[key] then return end
    return {points=points,energy=energy,maximum=s.maximum,key=key,reason=reason,detail=detail,
        texture=book.icons[key],spell=book.labels[key],lesson=row[4],name=name}
end

function ns.PracticeExample(arg,previous)
    local first=previous and previous.index or 0
    if arg=="" or arg=="reset" then first,arg=0,"next" end
    for i=1,#steps do
        local index=(first+i-1)%#steps+1
        local row=steps[index]
        if arg=="next" or arg==row[1] then
            local sample=example(ns.book,row)
            if sample then
                sample.index=index
                return sample
            end
            if arg~="next" then return nil,"Practice needs a learned ability with an available icon. Try /stempo check." end
        end
    end
    return nil,"Use /stempo practice next, reset, build, miss, second, finish, prepare, heal, switch, interrupt, recover, timing, healer, pack or off."
end

-- All panel data comes from the same completed fights as /stempo insights,
-- /stempo history and /stempo replay. Mode filters never touch character settings.
local _,ns=...
local ui,L=ns.ui,ns.L
local text,button,rect=ui.text,ui.button,ui.rect
local fmt=string.format

local function metric(p,y,name,pct,color)
    text(p,185,y,152,name)
    rect(p,337,y+7,246,10,"line")
    rect(p,338,y+8,244,8,"ink")
    if pct and pct>0 then rect(p,338,y+8,math.max(1,math.min(244,2.44*pct)),8,color) end
    text(p,585,y,105,pct and fmt("%.1f%%",pct) or "Unavailable",pct and "white" or "muted",14,24,"RIGHT")
end

local function session(p)
    local rows,count=ns.SessionHistory()
    if count==0 then
        text(p,185,200,505,"No completed fights this session.","muted",15)
        return
    end
    text(p,185,169,505,"This session  ·  Latest "..#rows.." of "..count..(count==1 and " fight" or " fights"),"gold")
    local columns={185,225,365,440,520,622}
    local function row(y,values,color)
        for i,v in ipairs(values) do text(p,columns[i],y,(columns[i+1] or 700)-columns[i]-5,v,color,13,23) end
    end
    row(198,{"#","Mode","Length","SnD","Capped","Pool"},"muted")
    for i,f in ipairs(rows) do
        local r=f.total
        local function ratio(value,read)
            return read>0 and fmt("%.1f%%",100*value/read) or "—"
        end
        row(199+i*24,{tostring(count-i+1),f.mixed and "Mixed" or ns.ReportModeLabel(f.mode),fmt("%.1fs",r.duration),
            ratio(r.slice,r.sliceSeen),ratio(r.capped,r.energySeen),fmt("%.1fs",r.pool)},i==1 and "gold" or "white")
    end
    text(p,185,457,505,"Percentages use readable time. A dash means unavailable.","muted",13)
end

local function selectReplay(p,arg)
    if not ns.db.enabled or ns.db.unlocked then
        return ns.ReplayCommand(arg)
    end
    p.reviewing=true
    ns.ReplayCommand(arg)
end

function ui.pages.insights(p)
    local filter=p.reportFilter or ""
    local x=185
    for i,key in ipairs({"","level","boss","pack","session"}) do
        local id=({"Current","Leveling","Boss","Pack","Session"})[i]
        local width=key=="pack" and 145 or 85
        button(p,"filter"..id,x,125,width,ns.ReportModeLabel(id),function()
            p.reportFilter=key
            ns.RefreshPanel()
        end,key==filter)
        x=x+width+5
    end
    if filter=="session" then return session(p) end
    local d=ns.InsightData(filter)
    if not d then
        ui.heading(p,190,"No comparable fights yet")
        text(p,185,225,505,"Finish a fight with this setup and matching encounter and weapon labels. Use Session to see recent fights across modes.","muted",15,76)
        text(p,185,315,505,"These filters leave your active rotation unchanged.","gold")
        return
    end
    local b,cfg=d.sample,d.setup
    text(p,185,167,505,ns.ReportModeLabel(d.mode).."   ·   "..d.summary,"gold",15)
    metric(p,201,"Energy capped",b.rate,"point")
    metric(p,228,"Previous average",d.prior,"muted")
    local delta=d.delta
    local change=delta and fmt("%s   %+.1f pp",delta<0 and "Regression" or "Improvement",delta) or "Comparison unavailable"
    text(p,185,257,270,change,delta and (delta>0 and "green" or delta<0 and "red" or "white") or "muted")
    text(p,455,257,235,fmt("Energy coverage   %.1f%%",100*b.read/b.time),"muted",13,24,"RIGHT")
    rect(p,185,286,505,1,"line")
    local threshold=cfg.autoFinish and "Adaptive" or cfg.short and (cfg.threshold.." CP") or "Builder dependent"
    text(p,185,293,505,fmt("%s%s   ·   %s   ·   %.1fs margin",L["strategy_"..(cfg.strategy or "balanced")],
        ns.HoldLabel(cfg),threshold,cfg.margin))
    if cfg.short then
        local split=b.split>0 and fmt("Opening cap   %.1fs     Mid-combat   %.1fs",b.initial,b.mid) or "Cap breakdown unavailable"
        text(p,185,320,505,split,"muted",13)
    else
        text(p,185,320,505,b.buffSeen>0 and fmt("SnD   %.1f%%    Drops   %d    Pool   %.1fs    Coverage   %.1f%%",
            100*b.buff/b.buffSeen,b.drops,b.pool,100*b.buffSeen/b.time) or "Slice and Dice coverage unavailable","muted",13)
    end
    ui.heading(p,348,"Primary opportunity")
    local k=b.interrupts
    if cfg.heals and k.healMatches and k.healing+k.energy+k.cooldown>0 then
        local matches=k.healing>0 and fmt("%d/%d matched",k.healMatches,k.healing) or "None ready"
        local label=fmt("Heals   %s   ·   %d Energy   ·   %d CD",matches,k.energy,k.cooldown)
        text(p,392,350,298,label,"gold",12,20,"RIGHT")
    elseif cfg.kick and k.fights>0 and k.ready>0 then
        local label=fmt("Kick   %d prompts   ·   %d casts",k.ready,k.casts)
        if cfg.heals then label=label..fmt("   ·   %d heals",k.healing) end
        text(p,392,350,298,label,"gold",12,20,"RIGHT")
    end
    text(p,185,377,505,d.action,"white",14,43)
    if d.evidence then text(p,185,417,505,d.evidence,"muted",13) end
    button(p,"report",185,448,160,"Print report","insights "..filter)
    if d.link then
        button(p,"example",359,448,195,"Review example",function()
            local replay=d.link:match("^/stempo replay (.+)$")
            if not replay then return ns.Command("timeline") end
            ns.OpenPanel("replay")
            selectReplay(p,replay)
        end,false,"gold",d.link)
    end
end

local function replay(p,key,x,y,width,label,token)
    local row=ns.ReplayHighlight(token)
    if row and row.texture then
        button(p,key,x,y,width,label,function() selectReplay(p,token) end,
            ns.replayStep==token or (ns.replayStep=="drop" and ns.ReplayHighlight("drop")==row),
            nil,fmt("%s  +%.1fs",row.spell,row.dropTime or row.time))
    else
        rect(p,x,y,width,32,"ink")
        text(p,x,y,width,width>100 and label.."  —" or "—","muted",14,32,"CENTER")
    end
end

function ui.pages.replay(p)
    local rows,active=ns.RecentDecisions()
    if active or not rows or #rows==0 then
        ui.heading(p,138,"No recorded suggestions")
        text(p,185,177,505,"Finish a fight with the HUD enabled. Only the latest fight in this session can be replayed.","muted",15,52)
        return
    end
    local step=ns.replayStep
    text(p,185,123,505,"Last fight   ·   Select a recorded suggestion to replay it on the HUD.","gold",14)
    for i,row in ipairs(rows) do
        if row.texture then
            ui.spellButton(p,"step"..i,185+64*(i-1),157,row,i,step==i,function() selectReplay(p,tostring(i)) end)
            text(p,185+64*(i-1),216,57,fmt("%.1fs",row.time),"muted",12,20,"CENTER")
        end
    end
    replay(p,"cap",185,244,119,"Energy cap","cap")
    replay(p,"pool",314,244,119,"Pool","pool")
    replay(p,"kick",443,244,119,"Kick","kick")
    replay(p,"heal",572,244,118,"Heal","heal")
    text(p,185,285,129,"Before drop","gold")
    for i=1,6 do replay(p,"drop"..i,318+(i-1)*63,281,57,tostring(i),"drop "..i) end
    rect(p,185,326,505,1,"line")
    local row=type(step)=="string" and ns.ReplayHighlight(step) or rows[step]
    if row then
        local time=fmt("+%.1fs",row.time)
        if row.dropTime then time=time..fmt("   Drop +%.1fs",row.dropTime) end
        text(p,185,332,505,row.spell.."   ·   "..(L[row.reason] or L.UNKNOWN).."   ·   "..time,"gold",15)
        local energy=row.energy and fmt("%.0f",row.energy) or "—"
        text(p,185,355,505,fmt("%s    %s CP    %s Energy    %s",ns.ReportModeLabel(row.mode),row.points or "—",energy,
            L["strategy_"..(row.strategy or "balanced")]),"muted",13)
        text(p,185,380,505,ns.DecisionText(row.key,row.reason,row.detail),nil,14,52)
    elseif not ns.db.enabled or ns.db.unlocked then
        text(p,185,342,505,"Enable and lock the HUD to play a recording.","gold",15,40)
        if ns.db.unlocked then button(p,"lock",185,390,150,"Lock HUD","lock") end
    else
        text(p,185,340,505,"Select a spell or highlight to see why it was suggested. A dash means no replay was recorded for that event.","muted",14,60)
    end
    button(p,"previous",185,444,161,"Previous",function() selectReplay(p,"prev") end)
    button(p,"next",357,444,161,"Next",function() selectReplay(p,"next") end)
    button(p,"off",529,444,161,"Stop replay","replay off",false,step and "gold" or "muted")
end

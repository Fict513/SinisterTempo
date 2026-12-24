local _, ns = ...

-- This policy receives ordinary, checked values only. The health bands used
-- by Leveling remain in force when there is no reliable time estimate.
function ns.EncounterPlan(cfg, book, band, fraction, seconds, chaining)
    if not cfg.adaptive or not fraction or cfg.preset~="normal" or cfg.fight=="short" then return band end
    if seconds and seconds<=2.5 then return "dying","closing" end
    if band=="dying" then return band end
    -- Direct damage permits final-hit planning but never changes to upkeep.
    if cfg.fight=="level" and cfg.levelDirect then
        if seconds and seconds<=6 then return "dying","quick" end
        return band
    end
    if chaining and cfg.fight=="level" and book.known.slice and fraction>0.35
        and (not seconds or seconds>6) then return "long","chain" end
    if seconds and seconds<=6 then return "dying","quick" end
    if band=="short" or (fraction<=0.35 and not seconds) then return band end
    -- Instance membership never grants cleave permission. Level 60 open
    -- world play is a separate case, with its own talent-aware priorities.
    if book.known.slice and (book.instance=="raid" or book.instance=="party") then
        return "long",book.instance
    end
    if book.level==60 and book.order.slice==6774 then return "long","cap" end
    return band
end

-- Different deadlines limit how far ahead to compare attacks. A boss ID
-- never enables cleave or changes a manual encounter selection.
local windows={field=10,elite=12,party=10,raid=12,boss=14,dungeonBoss=14,raidBoss=15}
function ns.ForecastWindow(kind) return windows[kind] or 10 end
function ns.Environment(instance,classification,boss)
    if boss or classification=="worldboss" then
        return instance=="raid" and "raidBoss" or instance=="party" and "dungeonBoss" or "boss"
    end
    if instance=="party" or instance=="raid" then return instance end
    if classification=="elite" or classification=="rareelite" then return "elite" end
    return "field"
end

-- Prior kills can protect long cooldowns, never force a last-hit cue.
function ns.HoldBurst(cfg,kind,seconds,typical,lead)
    if not kind or not cfg.adaptive or not (cfg.burst or cfg.cleave) then return end
    local trash=kind=="party" or kind=="raid"
    local cutoff=trash and 9 or kind=="field" and 8 or 6
    local estimate=seconds or typical
    if not estimate then return end
    if estimate<=cutoff then return true end
    if lead and lead>0 and (trash or kind=="field" or kind=="elite") and estimate<=cutoff+lead then
        return true,true
    end
end

function ns.PlanText(s)
    if not s or not s.config.adaptive then return ns.L.adaptOff end
    local label=ns.L.adaptPlans[s.pace] or ns.L.adaptOn
    if s.lifetime then label=label..string.format(ns.L.adaptTime,s.lifetime) end
    return label
end

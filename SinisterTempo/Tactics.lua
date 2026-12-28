local _,ns=...
local L=ns.L
function ns.Goal(s)
    local cfg=s.config
    local g=cfg.goal or "xp"
    if g=="xp" and cfg.fight~="level" then return "dps" end
    return g
end
local profiles={
    field={label="Outdoor",buffer=0},
    elite={label="Elite",buffer=.15},
    party={label="Dungeon enemies",buffer=.2},
    raid={label="Raid enemies",buffer=.2},
    boss={label="World boss",buffer=.3,boss=true},
    dungeonBoss={label="Dungeon boss",buffer=.35,boss=true},
    raidBoss={label="Raid boss",buffer=.4,boss=true},
}
-- Recovery has value only in observed chain pulls. Reserve additional
-- refresh time on bosses and for slower measured reactions.
function ns.ApplyProfileWindow(s,m)
    local p=profiles[s.environment]
    if not p then return end
    s.tactics=p.label
    if not s.short and s.sliceLeft and s.known.slice then
        local extra=p.buffer+(ns.Goal(s)=="safe" and .35 or 0)
        m.window=math.min(m.window,s.sliceLeft-1-extra)
    end
    if s.poolCost then m.reserve=math.max(m.reserve or 0,s.poolCost) end
    if s.config.fight=="level" and s.short and ns.Goal(s)=="safe" and s.config.survival
        and s.known.gouge and s.danger and s.danger>0 and s.escapeCost then
        m.reserve=math.max(m.reserve or 0,s.escapeCost)
    end
    if p.boss and s.sliceLeft and s.sliceLeft<6+p.buffer then s.protectSlice=true end
end
-- No assumptions about facing. Readiness is still checked by the snapshot.
function ns.SelectOpener(s,key)
    if s.config.opener~="auto" or not s.config.adaptive or s.config.preset~="normal"
        or s.config.fight=="short" or s.config.held then return end
    local early=ns.OpeningHistory(key)
    local life=ns.PriorLifetime(key)
    local tested=ns.TestedOpener(key,s)
    if (early and early<=4) or ns.Goal(s)=="safe" then
        if ns.OpenerAllowed(s,"cheap") then s.openTactic="cheap" end
    elseif (tested=="cheap" or tested=="ambush" or tested=="garrote") and ns.OpenerAllowed(s,tested) then
        s.openTactic=tested
    elseif life and life>=15 and not s.config.dagger and ns.OpenerAllowed(s,"garrote") then
        s.openTactic="garrote"
    elseif life and life<=6 and ns.OpenerAllowed(s,"cheap") and not s.config.dagger then
        s.openTactic="cheap"
    end
end

L.tacticsGoal="Sinister Tempo   %s   %s"
L.tacticsChain="Next pull   %.1fs expected recovery   %.0f Energy held for the next builder"
L.tacticsCast="Keep %.0f Energy for a possible cast. Kick only after a confirmed cue."
L.tacticsCC="Nearby crowd control detected. Hold Blade Flurry until the area is clear."
L.tacticsCleave="Second melee attacker confirmed. Check nearby control before cleaving."
L.tacticsBlade="No second enemy confirmed. Cleave permissions stay as configured."
L.tacticsSafe="Recovery first. Check your escape path and reserve Energy for control under pressure."
L.tacticsOpen="Wait for Stealth before approaching if you intend to open from behind. Verify your position."
L.tacticsReady="Pre-pull checks"
L.tacticsLong="Protect Slice and Dice before committing cooldowns."
L.tacticsFast="Use confirmed damage and the expected time left on this target."
L.tacticsControl="This enemy has opened with a dangerous cast. Consider a stun before it starts."
L.tacticsPlan="Compared %d routes   %s   ~%.0f projected damage over %.1fs"
L.tacticsStress="Hypothetical 10%% opening avoidance   ~%.0f expected damage. Actual avoidance is unknown."
L.tacticsRisk="One avoided opening attack puts ~%.0f damage at risk. Recheck points if it misses, is dodged or parried."
L.tacticsChance="Opening attack   %.0f%% crit input   %.0f%% two-point gain among confirmed gains"
L.tacticsUncertain="Target lifetime sensitivity   %.1f to %.1fs   %s"
L.tacticsVaries="Timing changes the preferred opening."
L.tacticsSteady="Same opening in both cases."
-- Use actual spellbook costs and live weapon damage. Never stack a
-- nominal talent multiplier on top of the equipped weapon's values.
function ns.PrintBuild(s)
    local b=ns.book
    if not b then return end
    local weapon=b.hasDagger==nil and "unknown" or b.hasDagger and "dagger" or "non-dagger"
    print(("Main hand   %s   Flash of Steel %s   Boot Knife %s"):format(weapon,b.flash or "?",
        b.boot==nil and "?" or b.boot and "learned" or "unlearned"))
    if b.efficient or b.lethality or b.sliceTalent then
        print(("Efficient Strikes %s   Lethality %s   Improved Slice %s   Verified bonuses +%.0f%% crit bonus, +%.0f%% duration"):format(
            b.efficient or "?",b.lethality or "?",b.sliceTalent or "?",100*(b.critBonus or 0),100*((b.sliceScale or 1)-1)))
    end
    if b.hasDagger==false and ns.db.dagger then
        print("Backstab is excluded for this main hand. Check your dagger preference.")
    end
    if b.known.shank and b.shankMinGain and b.shankGain then
        print(("Shank   %d to %d Energy   Leave room for regeneration too."):format(b.shankMinGain,b.shankGain))
    end
    if not s then return end
    local m=s.model
    if m and m.strike and m.strikeCost and m.strikeCost>0 then
        local msg=("Estimated damage per Energy   Sinister Strike %.2f"):format(m.strike/m.strikeCost)
        if m.backstab and m.backstabCost and m.backstabCost>0 then
            msg=msg..("   Backstab %.2f   Check your position."):format(m.backstab/m.backstabCost)
        end
        print(msg)
    end
    if s.playerLife and s.lifetime and s.playerLife<s.lifetime then
        print(("Health pressure   %.1fs to danger against %.1fs estimated target lifetime. Check defenses."):format(s.playerLife,s.lifetime))
    end
    if s.threatDelay then print(("Possible cast in %.1fs   Check Kick before spending %.0f Energy."):format(s.threatDelay,s.threatCost)) end
    if s.protectSlice then print("Boss window   Renew Slice and Dice before pairing cooldowns.") end
end
function ns.PrintTactics(s)
    if not s or not s.config then
        print(L.tacticsGoal:format(L[ns.db.goal],L.tacticsReady))
        return
    end
    print(L.tacticsGoal:format(L[ns.Goal(s)],s.tactics or (profiles[s.environment] or {}).label or L.tacticsReady))
    if s.stealth or s.prepull then
        print(s.openTactic=="cheap" and s.earlyThreat and s.earlyThreat<=4 and L.tacticsControl or L.tacticsOpen)
    elseif s.config.fight=="level" and ns.Goal(s)=="safe" then print(L.tacticsSafe)
    elseif s.environment then print(s.short and L.tacticsFast or L.tacticsLong) end
    if s.ccRisk then print(L.tacticsCC)
    elseif s.cleaveWindow then print(L.tacticsCleave)
    elseif s.watchCleave then print(L.tacticsBlade) end
    if s.poolCost then print(L.tacticsCast:format(s.poolCost)) end
    if s.recovery and s.model then print(L.tacticsChain:format(s.recovery,s.model.reserve)) end
    ns.PrintRoutes(s)
end

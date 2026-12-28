local _,ns=...
local L=ns.L
L.forecastReasons={
    disabled="Advice is disabled. Use /stempo on.",
    off="Adaptive Combat is off. Use /stempo adaptive on.",
    pending="A combat update is pending. Check again after it finishes.",
    preview="Preview, practice or replay is active. Exit to check a live target.",
    mode="Boss, Multiple enemies and Short modes use their own priorities.",
    strategy="The damage forecast requires Balanced strategy.",
    held="Cooldown Hold is active.",
    target="Select a living hostile NPC in combat.",
    health="Target health is unavailable or this is not a supported NPC.",
    combat="Waiting for both you and the target to enter combat.",
    stealth="The stealth opener takes priority.",
    range="Melee range is unconfirmed.",
    power="Energy or combo points are unavailable.",
    control="An interrupt, defense or control cue takes priority.",
    confirm="Waiting for a fresh resource reading after a cast.",
    priority="The current priority takes precedence over a damage sequence.",
    api="Weapon damage or spell description API unavailable.",
    rank="A learned builder and Eviscerate are required.",
    description="The current spell description is unavailable.",
    format="Unsupported spell text. The damage model needs recognized English descriptions.",
    stats="Weapon stats are restricted or access cannot be confirmed.",
    weapon="Weapon damage is unreadable or incomplete.",
    cost="A required Energy cost is unavailable.",
    buff="Slice and Dice timing is unavailable or a refresh is due.",
    regen="A positive Energy regeneration rate is unavailable.",
    route="No affordable, usable sequence fits the current time and Energy limits.",
    ready="Damage forecast available. Use /stempo plan for the sequence.",
}
L.diagReadings="Last update   Health %s   Energy %s   Combo points %s   Melee range %s"
L.diagKnown="readable"
L.diagMissing="unavailable"
L.diagPlanner="Planner   "
L.diagDamage="Damage model   "
L.diagParsed="Spell text recognized."
local messages=L.forecastReasons

-- Report only the already-filtered snapshot. A chat command must never
-- retry restricted game APIs or advance the combat model.
function ns.PlanReason(s,reason)
    if not ns.db.adaptive then return messages.off end
    if ns.db.preset~="normal" or ns.db.fight=="short" then return messages.mode end
    if not s or not s.valid then return messages.target end
    if reason=="CONFIRM" then return messages.confirm end
    if reason=="DEFEND" or reason=="CONTROL" or reason=="PREPARE" or reason=="INTERRUPT"
        or reason=="SWITCH" then return messages.control end
    if s.plan then return messages.ready end
    if s.stealth then return messages.stealth end
    if s.config.held then return messages.held end
    if s.config.strategy~="balanced" then return messages.strategy end
    if not s.targetHealthRead then return messages.health end
    if not s.environment then return messages.combat end
    if s.melee~=true then return messages.range end
    if not s.maximum or not s.energy or not s.cp then return messages.power end
    if ns.book.damageIssue then return messages[ns.book.damageIssue] end
    if s.modelIssue then return messages[s.modelIssue] end
    if s.interruptible or s.defense or s.controlled then return messages.control end
    if not s.regen or not (s.regen>0 and s.regen<math.huge) then return messages.regen end
    local m=s.model
    local key=ns.Builder(s)
    if m and key and not m[key] then return messages.format end
    if m and key and (not m[key.."Cost"] or not m.evisCost) then return messages.cost end
    if s.planSuperseded or (reason~="BUILD" and reason~="WAIT" and reason~="SPEND"
        and reason~="ENERGY") then return messages.priority end
    return messages.route
end

local function access(value) return value~=nil and L.diagKnown or L.diagMissing end
function ns.ForecastDiagnostics(s,reason)
    if s and s.valid then
        print(L.diagReadings:format(access(s.targetHealthRead),access(s.energy),access(s.cp),access(s.melee)))
    end
    local issue=ns.book and ns.book.damageIssue
    print(L.diagDamage..(messages[issue] or L.diagParsed))
    print(L.diagPlanner..ns.PlanReason(s,reason))
end

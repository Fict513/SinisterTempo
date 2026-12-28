# Sinister Tempo 18.0.0 · Detailed guide

[⬅ Illustrated setup](README.md) · [Offline tests](#offline-test-selection)

A PvE rotation advisor for Combat Rogues in WoW Forever. Keep one clear action cue, review the last fight or compare how two strategies perform across similar fights. You choose every target, ability and item.

**[Download Sinister Tempo 18.0.0](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-WoW-Forever.zip)** · [Release notes](https://github.com/Fict513/SinisterTempo/releases/tag/v18.0.0) · [Changelog](CHANGELOG.md) · [Encounter reference](ENCOUNTERS.md)

**Prerelease** for interface 16001. The packaged build passed 477 Lua test scripts. One of those scripts ran 920 individually selectable NPC scenario suites. Live verification remains open.

## Install and start

1. Close the game. Extract the linked addon ZIP into `World of Warcraft\_forever_\Interface\AddOns`. GitHub's automatic source archives add an extra wrapper.
2. Confirm the manifest is at `AddOns\SinisterTempo\SinisterTempo.toc`, then launch the game and enable Sinister Tempo on your Rogue.
3. Run `/stempo check` and confirm **18.0.0**. Use `/stempo cadence` to open the dashboard or `/stempo onboarding` for setup. Your existing HUD selection carries over. The `/trg` alias still works.

## Foresight · Enemy advice and poisons

**Reading the icon** · In the standard Minimal Auto layout, gold indicates damage, green an interrupt or a switch to interrupt, blue defense, purple burst, red danger and gray a wait or hold. The words distinguish a switch from an immediate Kick. Accessible colors, contrast and custom themes take precedence.

**A typical pull** · On a Skullsplitter Spiritchaser, the first Lightning Bolt can get a Kick prompt. If two comparable kills show a consistent Healing Wave soon afterward, Auto can save Kick on the next pull. A danger mark, immediate defensive need, missing timing evidence or an unknown cast prevents this specific hold. Pay attention to the actual cast bar.

**Timing and personal history** · Use `/stempo foresight` to inspect the last comparison, steps, projected Energy and recent timing errors. In balanced Auto, Foresight checks affordable alternatives under several timing assumptions. An early Eviscerate needs automatic finishers enabled. Uncertain evidence keeps the existing choice. Session calibration tracks up to 48 groups with 12 samples each. A minimum of five comparable kills and three later checks are required. The adjustment is capped at 15% and expires after 30 minutes without further samples. Changing equipment, spellbook or settings invalidates comparisons. `/stempo learn reset` also clears learned history.

**Enemies and bosses** · The active [reference](docs/SinisterTempo/ATLAS-18.md) is larger than the older encounter directory. Visible plates are checked for engagement, range and breakable control. A slight cast-time correction keeps the current priority when two nearby enemies are closely matched. Predictions of adds, vulnerability or downtime require two consistent intervals in the current pull. A forecast can delay major cooldowns for about 1.5 seconds. Only a matching public aura can confirm an immunity. Unknown or missing nameplates can hide danger.

**Hand controls** · Hover a bottle for a recommendation that considers stock, speed, immunity, control and previous encounters. You choose the coating. After clicking, wait for an observed change or renewal on that weapon. A repeated use of the same vial is blocked while confirmation is pending for up to 15 seconds. Check the weapon if the timer expires. WoW may require a replacement confirmation.


- **Automatic recommendations.** Use `/stempo auto on` outside combat. Auto preserves the saved preference and starts off on a new character. Use Adaptive Combat in your usual Leveling or Long fights mode. An explicit encounter preset, Short fights or a hold takes priority. Your target, attacks and movement stay under your control.
- **Enemy information.** Hover your selected enemy outside combat to see a short counter when available. Use `/stempo enemy` to separate possible mechanics from observed history. Use `/stempo why` for the current recommendation.
- **Weapon poisons.** Once you know Poisons and reach level 20, the two buttons appear above the rotation outside combat. They work without a target. MH starts on Instant and OH on Crippling. Right-click either bottle to choose Instant, Crippling, Deadly or Mind-numbing for that hand. Left-click to apply the highest usable rank of that choice in your bags. Confirm any replacement in WoW. Changing the selection never applies it.
- **Warnings.** The number beside each bottle is bag stock for the selected rank. The timer describes the current weapon coating. Hover to compare the two and check charges. Orange indicates two or fewer vials, ten or fewer charges or at most five minutes left. The button waits for an observed change before showing success. Unknown coatings and Wound are protected. Hide the buttons in WoW Settings under **Cooldowns and interrupts → Clickable weapon poisons**. The `/stempo poisons off` command controls reminders separately.
- **Kick.** Keep your existing preference or use `/stempo kick predictive` for timing advice. After two comparable kills, a repeating priority cast can briefly reserve Energy. The reserve expires if the spell never starts. A ready Kick prompt still requires a live interruptible cast in range.
- **Immunity notes.** Use `/stempo immune stun`, `bleed`, `poison`, `gouge` or `kick` for a confirmed immunity. A generic Immune message never identifies the ability. Use `/stempo immune clear` on that enemy, or `/stempo immune reset` for all marks. `/stempo learn reset` separately clears learned history and trials.

### What changes in combat

The poison controls hide. The main icon stays click-through. A Defias Pillager with a locked Fireball gets a warning. An interruptible heal from Whitemane can get a Kick prompt. Doan’s active Arcane Bubble pauses offensive prompts. An add warning alone cannot authorize Blade Flurry. Auto checks range, engagement and visible control before allowing it.

The index contains 1,162 creatures. 920 have exact cast or aura references, covering 1,462 creature and cast combinations and 21 creature and aura combinations. Other profiles provide hints. Classic reference data may differ in Forever. Restricted or unknown information limits the advice. Previously observed retreats require matching English monster emotes and a readable identity.

[Try the seven HUD examples](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-Foresight.html) · [View a locked cast](pictures/locked-cast.png) · [View an interrupt](pictures/interrupt.png) · [View immunity](pictures/immunity.png)

## Simple settings

Left-click the minimap button or type `/stempo panel`. The first button shows the fight type saved for this character. The highlighted button shows your current selection.

1. Select **Boss** to save Blade Flurry or **Multiple enemies** when it is safe to hit nearby enemies.
2. Click the first button to return to **Leveling**, **Short fights** or **Long fights**. This is the **Normal** preset in WoW Settings and the same action as `/stempo resume`.
3. To change your saved fight type, use **Switch to**. Each click selects the fight type printed on that button.

Right-click the minimap button for [Quick settings](pictures/quick.png). For the eight tabs and dashboard, choose **Advanced settings** or type `/stempo panel advanced`. Choose **Back** to return. The **Multiple enemies** label replaces Pack. Your `/stempo pack` shortcuts and saved profiles still work.

![Multiple enemies selected with Leveling available as the return button](pictures/multiple-enemies.png)

## Interface help

Open `/stempo panel` and hover over a button, tab or input field. English tooltips are on by default in Quick settings, all eight tabs and 54 Studio pages. Strategy buttons show what the next click will select. Confirmation prompts explain the effect before you commit.

During setup or practice, hover over the HUD and its positioning handles for instructions. The locked rotation icon stays click-through. The two poison controls accept clicks only outside combat. The Armory tooltip setting only affects item comparisons.

![Interface help in the Overview panel](pictures/interface-help.png)

[Download the interactive preview](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-Help.html) and open it in a browser to explore 71 simulated screens. The preview is separate from the addon ZIP.

## Position, crowd control and utility

**Two protections start on.** A separate utility cue is optional. Change these in the addon's Settings or use the commands below between fights. Each one accepts `on`, `off` or `status`. Use `/stempo why` for the current explanation.

| What appears | What to do | Setting |
| --- | --- | --- |
| **Reposition behind target** | If Backstab, Ambush or Garrote fails because of your position, move behind the enemy or use the displayed alternative. The first pause lasts two seconds. Another failure within 12 seconds pauses rear moves for five seconds. | `/stempo flank on` |
| **Hold · Crowd control** | Stop your attacks or select a different enemy. Damage could break an effect such as Sap, Polymorph, Blind, Gouge, Freezing Trap, Shackle Undead, Hibernate or Seduction. The addon cannot stop an auto-attack. | `/stempo ccguard on` |
| **May flee · Kidney Shot** | A normal humanoid attacking you solo in the open world has 25% health or less. If it starts to run, decide whether to spend combo points to stun it. Some humanoids never flee. | `/stempo utility on` |
| **Aggro · Feint** | You are in a group and an enemy is targeting you with high threat. Consider reducing your threat with Feint. The main move stays visible. | `/stempo utility on` |

A new target or a successful rear attack clears the position delay. A position error must match the client's localized message while the corresponding move is displayed. The addon cannot see your facing. It rechecks your usual priorities after the delay.

The hold checks up to 12 harmful effects on your current PvE target and ends on aura removal or a confirmed expiry. Incomplete, private or missing data can hide these warnings. Always check the target yourself.

Utility hints require a learned, ready, affordable move in range. They appear only alongside builder advice, including a wait for a builder. Interrupts, defenses, control and finishers take priority. The controls are independent of `/stempo auto`. Turning off a cue leaves the underlying spell and key binding alone.

## Automatic Fight Advice

Auto is **off by default**. To try it between fights, type `/stempo auto on` or enable **Automatic fight advice** in the addon’s Settings. To inspect the decision, use `/stempo auto status`. If Auto is paused, check that your preset is Normal (`/stempo resume`), the fight is Long or Leveling, Adaptive is enabled and cooldown holds are off. Manual Boss, Multiple enemies, Short and cooldown holds take priority.

| Reading | What the icon uses |
| --- | --- |
| Auto · Single | Your usual strategy. Blade Flurry is held even if Burst is on. |
| Auto · Multiple enemies | Your Multiple enemies strategy, or Cleave First if the strategy is set to Inherit. Auto can suggest a learned and enabled Blade Flurry even with manual Cleave off. Cooldowns, Energy and higher priorities still apply. |
| Auto · Boss | Your Boss strategy or default strategy. Auto holds Blade Flurry except during supported add mechanics with a second safe enemy in melee range. It also considers sustained Slice and Dice. |
| Auto · Hold cleave | The addon found a potential hazard or could not verify that cleaving was appropriate. |

Auto looks for a readable PvE fight in melee. For Multiple enemies it needs a second visible, engaged hostile NPC in Sinister Strike range who is attacking you or a player in your group. Turn on enemy nameplates. The scan considers up to 12 plates and holds cleave when it encounters too many, a bystander in reach, recognized breakable control or missing information. Some enemies and effects can be invisible to the addon. Check the pull before using Blade Flurry.

**Manual control** — Type `/stempo auto off` outside combat to return to your saved preferences. Selecting `/stempo st` or `/stempo cleave` turns Auto off even during combat. Manual single-target with Burst on can still suggest Blade Flurry. To disable that ability’s advice altogether, use `/stempo blade off`.

Auto changes recommendations only. It leaves your targets, key bindings, actions and saved preset under your control. Auto and manual play use separate Playbook evidence. Turning on Auto leaves recording and Cadence permissions unchanged.

![Simulated two-target advice with a placeholder icon](pictures/automatic.png)

## 16.0 · Cadence

Start with `/stempo cadence` between pulls. **Shadow** records comparisons while keeping the usual recommendation. **Live advice** permits a personal choice after the evidence and safety checks pass. You press every key yourself. Cadence shares the existing Crescendo setting. A fresh install starts off and an upgrade respects the previous selection.

- Pick **Adaptive** while leveling. It favors health preservation under pressure, repeat-pull time in chains and kill time on isolated targets.
- Pick **Velocity** to compare XP per hour on similar, equal-reward kills. A gain near a kill can include other XP. If reward evidence is sparse, the comparison uses a labeled kill-and-return time proxy.
- Pick **Assassin** to compare measured personal DPS when the meter supplies it. Pick **Survivor** to prioritize lower health loss. Similar losses can be separated by measured return times, which can include travel.
- Use `/stempo cadence list` to inspect evidence. Allow at least 12 matched observations per alternative and three completed shadow checks. Older records without the new combat context remain available for review. To stop Cadence, use `/stempo cadence off`. To pause recording too, use `/stempo playbook off`.

![Cadence, timing, rotations and equipment with synthetic inputs](Cadence-preview.png)

| Command | What to look for |
| --- | --- |
| `/stempo cockpit` | Turn on contextual warnings and choose a layout. Advanced can show one action and up to four forecasts. Minimal stays quiet. |
| `/stempo clocks` | Inspect both hand timers, Energy timing and the response budget. Target avoidance briefly invalidates the forecast. A target event alone cannot identify the attacker. |
| `/stempo rotations` | Compare Composer A over a full scenario. Available cooldowns can be held independently. BF, AR and CB mean Blade Flurry, Adrenaline Rush and Cold Blood. Riposte needs a ready proc. Rupture uses base damage for the recorded rank. |
| `/stempo optimize level` | Compare the worksheet and recent weapon pairs, none/Instant/Deadly per hand and current or one next supported talent rank. Use `dungeon` or `boss` for a different horizon. Send a finalist to Composer B for review. |
| `/stempo pace` | Start with `/stempo pathfinder coast`, then label the route with `/stempo field quest` or `/stempo field grind`. Compare same-level rates and slower enemy bands. The ETA range spans the whole route and two recent windows. |
| `/stempo watch` | Inspect the last readable priority cast. Time to spare subtracts response and any known wait for Kick. Unknown readiness stays unknown. [Encounter references](ENCOUNTERS.md) cover 404 creatures, including the 350 in the in-game browser. |
| `/stempo audit` | Compare one forecast near half health with the actual duration of each qualifying solo kill. Positive bias means the forecast was long. |
| `/stempo monte 1000` | Run 1,000 seeded trials per build. Large runs pause between batches and cancel on combat entry. |

For a sensitivity test, `/stempo clocks model 5 3 2 200` assigns 5% misses, 3% dodges, 2% parries and 200 ms response to both Studio builds. Use `/stempo clocks reset` to drop the assumptions. Without a breakdown, avoidance is reported as a combined rate.

Equipment search screens the combinations on a scenario, then compares one finalist per setup and the baseline on up to 12 matched fights. It ranks safer outcomes first. Assassin then favors modeled DPS, Survivor considers damage taken and the other goals use clear time where possible. These are estimates. Check item effects, poison availability and talent prerequisites before making a change. Equipment search never equips gear, applies a poison or spends a point. Weapon poison buttons require a separate click per hand.

![Leveling, group timing, forecast audit and HUD with synthetic inputs](Cadence-tools.png)

## Crescendo controls

Open **`/stempo crescendo`** between pulls. Choose **Leveling**, **Dungeon** or **Raid** to apply a preset, or leave your current setup in place. These presets change the encounter, priority, objective and display. Your cooldown preferences remain yours. The addon never plays a move, sends an interrupt call, changes equipment or edits another addon.

![Crescendo, calibration, Arsenal and Pathfinder with simulated data](Crescendo-preview.png)

### Personal advice

Crescendo starts **off**. To try it, select **Shadow** or use `/stempo crescendo shadow`. This enables Playbook recording and compares supported alternatives while preserving the ordinary cue. The older Encore opener has its own switch. Use `/stempo encore off` to exclude those tie-breaks during a comparison.

| Objective | What it favors |
| --- | --- |
| Adaptive | Health loss at low health or on a safety goal, measured cycle time in chains, otherwise kill time |
| Velocity | XP per hour with equal rewards, otherwise kill and return time |
| Assassin | Greater measured personal damage per second |
| Survivor | Lower health loss, with a check for longer recovery |

Use `/stempo crescendo list` to inspect the evidence, including observed Eviscerate and Slice and Dice choices at one through five combo points. Fixed threshold settings remain at two through four. Personal automatic thresholds can reach five. A supported one-point spend can apply immediately.

- A comparison needs at least 12 matching pulls per action from the past week, two changes of approach, an 8% median advantage, separated middle ranges and stable recent results. Three completed shadow checks must also agree before an icon can change. Sparse, stale or conflicting samples keep the ordinary recommendation.
- Choose **Enable live advice** or use `/stempo crescendo on` to permit supported changes on clean solo field pulls. A new objective resets the current comparison. The addon rechecks the actual Energy price, combat priorities and route before showing a different move. No action is performed.
- `/stempo crescendo off` stops this advisor. `/stempo playbook off` pauses recording. Playbook can retain 4,096 qualifying pulls for up to 21 days and a separate bounded history of up to 128 unsuccessful pulls or deaths. Recent losses delay new changes. Timing evidence is associated with a setup and target type. A difference between samples does not prove that an action caused it.

### Review a pull

![Replay, Monte Carlo, display controls and Commander with simulated data](Crescendo-tools.png)

| Command | What to look for |
| --- | --- |
| `/stempo meter` | See forecast agreement, timing error, affordability checks, rapid flips, late interrupts, unanswered windows and CPU and memory readings where available. The 12 checks indicate observed signals. A different cast or an unanswered window alone cannot establish an error. |
| `/stempo scrub 1 3` | Inspect cue 3 of the latest fight. Up to 100 fights remain in this session. Click a column or use Previous and Next. Gold shows target health lost between consecutive samples on one target, including damage from others. Green shows Energy and blue shows combo points. Gaps are unknown. |
| `/stempo scrub evis` | Compare a supported alternative with the recorded first move when available, otherwise with the model. Strike, Backstab, Eviscerate and Slice are supported. Time differences require two modeled clears. |
| **Edit copy** | Open a sampled event in Composer. One editable comparison per fight remains available in the session. Editing another event from that fight replaces the comparison. The recording stays intact. |
| `/stempo monte 128` | Compare Composer A and B using 8–1,000 simulated trials per build. The default is 64. Percentiles reflect modeled randomness. Real combat can fall outside this range. `/stempo trials` still opens personal finisher trials. |
| `/stempo batch` | Apply build differences to the first modeled event of each compatible fight. Level, weapon pair and recorded talent ranks must match. Each fight contributes once. |

### Gear and leveling

- Turn on `/stempo armory on`, complete a fight and hover comparable weapons. Use `/stempo loadout add 1` for a supported head comparison, or substitute another slot. Open `/stempo workshop level`, `workshop dungeon` or `workshop boss`. The worksheet compares the equipped hands and the last three candidates for each hand with the selected armor. It rejects duplicate candidate IDs. Without a usable weapon pair the tool can compare Composer builds. A stale pair requires a fresh sample.
- Leveling uses a 30-second single pull, dungeon uses three enemies over 45 seconds and boss uses a high-health target over 90 seconds. Ranked results first consider modeled risk and clears, then paired clear time or DPS. Coatings compare none, Instant and Deadly for each modeled hand. Talent estimates cover the next supported rank of Improved Sinister Strike, Improved Slice and Dice or Lethality when ranks are known. Coatings and talents are separate comparisons against the best gear. Effects, prerequisites, position, threat changes and equipment legality need a manual check.
- Name a route with `/stempo pathfinder coast`. Classify its whole current-level record with `/stempo field quest`, `field grind` or `field mixed`. The same name and level keep their existing totals. Collect at least three minutes and some XP per route. Turn-ins, travel, recovery, deaths and idle time affect the rate. A band needs five matched returns and 45 seconds. The rest comparison requires measured rests, healthy pulls and no deaths. It cannot prove that another pull is safe.
- Use `/stempo field hud` for a compact XP and level estimate between fights. It can sit alongside Zygor and reads no guide data. Use `/stempo raidplan` for the last group warning and `/stempo encounters 1` to browse the 350 [creature profiles](ENCOUNTERS.md). Only some entries have spell-specific warnings.

### HUD and sharing

With **Momentum** or **Advanced** selected, `/stempo queue 4` allows up to five icons including the current action. Forecasts stop at the first unsupported or unreliable step. With a longer queue, a projected balance after a move replaces the price when a timed Energy trace is available. Gold and blue bars track confirmed main-hand and off-hand swings. Timing, range and pending resources are estimates.

Use **HUD & sound** or `/stempo design` for large key labels, reduced motion, Dawn colors, a single Tap sound or the category controls. Sounds remain opt-in. `/stempo arrange` provides separate handles for the queue, training note, badge, Energy and swing bars. Drag between pulls and click Done. Use `/stempo unlock` and `/stempo lock` for the primary icon. **Share HUD** copies settings to a selectable text box. Review imports before applying. History, character identifiers, audio choices and personal-advice permissions stay local.

The images use synthetic fights and substitute fonts. Check actual cue timing, performance, forecast accuracy and HUD placement in Forever before relying on the addon. There is no measured XP, survival or DPS improvement yet.

## 14.0 · Encore

Open **`/stempo encore`** out of combat. You can use the tools below with personal tie-breaks switched off.

![Encore, timing, layout controls and Commander with simulated data](Encore-preview.png)

### Try a personalized opening

1. For recording alone use `/stempo playbook on`. To allow a personal recommendation, use **`/stempo encore on`**. This also enables Playbook recording. No setting presses a key or changes your target.
2. Use Adaptive, Leveling, Balanced, Dagger mode, a main-hand dagger and a learned Backstab. Alternate eligible first builders on comparable, short solo outdoor pulls. You still need the right position. The advisor checks which abilities the client reports as available.
3. Check `/stempo evidence` for missing samples, skipped pulls and the last changed cue. `/stempo encore list` prints comparisons and setup counts. Recent pulls carry more weight. From newest to oldest, the three weeks have weights of 4, 2 and 1.
4. An icon change needs at least **12 comparable pulls per builder in the last seven days**, a consistent winner under both recent and weighted comparisons, and supporting evidence for your chosen goal. Cycle time, personal DPS and health loss use different measures. The alternatives must project within 2.5%, both be ready and affordable, and the Rogue must have zero combo points. An urgent interrupt, defensive, active reserve, unreliable projection or changed conditions can veto the suggestion. Use `/stempo why` to see the reason.

**`/stempo encore off`** stops personal icon changes and leaves recording on if enabled. **`/stempo playbook off`** pauses recording and disables personal changes. **`/stempo encore reset`** clears the Playbook and turns both off. Separate HUD and session tools remain available.

### Review a fight or compare equipment

| Command | What to look for |
| --- | --- |
| `/stempo calibration` | Check how often the next cue matched the forecast, how often your cast matched the cue and how far the kill estimate missed. CPU figures cover measured decisions. Memory refreshes on request. Use `/stempo calibration text` for the older chat report. |
| `/stempo rehearsal` | Pick an event in one of the last 50 fights this session. Select **Compare event** to edit a copy of its model or **What if** to force a first action. An unsampled event still shows its timeline. |
| `/stempo whatif evis` | Force Eviscerate at the selected event. Try `strike`, `backstab` or `slice`. An observed cast is replayed when possible. Otherwise the baseline is the unforced simulation. Numbered commands such as `/stempo whatif 1 strike` still open Ghost. |
| `/stempo batch` | Compare Composer A and B on the first sampled event in each fight with matching weapons. `/stempo batch strike` forces a Strike opening on B. View paired DPS, time for paired clears, risk for known pairs and reasons for exclusions. |
| `/stempo loadout` | Enable `/stempo armory on`, finish a readable fight and hover candidates out of combat. Use `/stempo loadout add 16` for main hand, `add 17` for off hand or the slot shown for armor. Select each piece before hovering another for that slot. Use `remove SLOT` or `clear` to change the list. |
| `/stempo loadout stats 10 0 20 1 0` | Add a hypothetical 10 Agility, 0 Strength, 20 AP, 1 percentage point of hit and 0 of crit. This replaces the manual bonus. **Edit builds** sends a copy to Composer for talent, coating and weapon changes. |

These are modeled differences. Item effects, set bonuses, equip restrictions, position, external damage and unreadable conversions can change the result. Missing player health or incoming damage leaves risk unavailable. A measured or explicitly entered zero incoming rate is a distinct case.

![Batch, event replay, evidence and sound options using simulated data](Encore-tools.png)

### Plan a route and adjust the HUD

- Start `/stempo pathfinder north`. Check `/stempo itinerary` after three minutes of play for XP per hour including downtime and all readable XP. Compare similar activities at the same player level. A suggested enemy level needs at least five clean returns over 45 seconds. Adjacent levels within 7% of the best rate join the band. The journal retains up to 32 route and level totals on this character. Stop with `/stempo pathfinder off`.
- Open `/stempo commander` for the most recent combined warning and `/stempo encounters` for the roster. Call for help yourself when a cast is about to finish and Kick is unavailable.
- Use `/stempo stage` to move the queue, training note, badge and Energy bar. For example, `/stempo stage queue 20 -8` offsets follow-ups from the main icon. Select Jade or Orchid, toggle vertical layout, or adjust category switches in `/stempo sounds`. The SFX master starts off. Queue fades follow the motion setting.
- Choose **Profiles → Include HUD** to copy a visual profile. Paste, check and confirm before applying. The extended code includes the theme and queue geometry. Recording, personal history and sound category switches stay local. Original st10 profile codes still work.

## Maestro tools

Open **`/stempo maestro`** between pulls. Select **First steps** to choose a leveling setup, try a practice fight and position your icon. Your old HUD and settings carry over. For extra guidance beside the main icon use `/stempo hud apex`. Keep the single icon if you prefer, then check `/stempo why` for the reasoning.

![Maestro home, two simulated builds, replay and HUD editor with example data](Maestro-preview.png)

### Build your playbook

1. Use `/stempo playbook on` on a Rogue with Adaptive enabled in Leveling or Long mode. Start with a healthy, fresh solo target. The advisor needs readable weapons, talents, resources, health and creature identity.
2. Change one choice on comparable pulls. Try alternating Sinister Strike and Backstab if you use a dagger and can safely get behind the enemy. Keep the rest of the opening, finishing choice and cooldown use consistent.
3. Open `/stempo playbook` after combat. Review the number of kills, the typical result for each choice, the middle half of the readings and the confidence label. Use **Next** to inspect other comparisons. `/stempo playbook list` prints the report.
4. Aim for six clean kills per alternative and vary the order at least twice. The advisor looks for separated outcomes and a meaningful gain without worse median health loss. A faster kill can still lose on the time to reach the next pull. Personal DPS needs a matching meter reading. These are observational comparisons. Other damage, movement and enemy behavior can influence them.

The six comparisons cover the first builder, Eviscerate versus Slice and Dice, opening moves including Cheap Shot, Garrote and Ambush, burst timing, conserving versus spending Energy, and single-target versus cleave. It compares the outcomes of whole fights. Only Encore can use this evidence to change an opening recommendation. You press every ability. A finish estimate can show possible excess damage, Energy left and how often a similar move preceded a kill. Other damage can finish the target. Check the actual enemy health.

`/stempo playbook off` pauses learning. `/stempo playbook reset` clears it. Opting in stores up to 4,096 qualifying observations on this character for up to 21 days. Weapon, level, talent and setting changes separate comparisons. Names, GUIDs and raw event streams stay out of this record.

### Choose a tool

| Command | How to use it |
| --- | --- |
| `/stempo validation` | Inspect late cues, long pauses at full Energy, builders used at five CP with a usable finisher, rapid cue changes, and CPU timing. An observation flag means an event occurred. It cannot certify gameplay quality. |
| `/stempo armory on` | After a readable combat sample, hover a one-handed sword, dagger, mace or fist weapon outside combat. Compare the best eligible slot, 30-second DPS, Strike damage, kill time when both simulations finish, and an Instant Poison example. `armory off` disables tooltips. |
| `/stempo armory` | Compare one additional rank of Improved Sinister Strike, Lethality or Improved Slice and Dice. Check prerequisites yourself. The page shows which Lab data you are using. |
| `/stempo pathfinder north` | Save XP and recovery totals under a short label. Use a different label on another route. Fight consecutive enemies of one type in the same area. Rank comparisons need five unambiguous XP pairs and 45 seconds per row at the same player level. |
| `/stempo pathfinder` | Review up to 48 route and enemy combinations across sessions. The gap includes travel. Rest is the identified portion. Lost XP/h is an upper bound if all gaps vanished. Red rows trail the fastest eligible row by at least 15%. Use `pathfinder off` to pause or `pathfinder clear` to erase. |
| `/stempo encounters` | Browse the 350 [directory entries](ENCOUNTERS.md). Use `/stempo enemy` for the expanded 404-creature index. A reminder comes from the target ID. Timed warnings require a matching readable cast or aura. Check nearby enemies and arrange a backup interrupt manually. |
| `/stempo rehearsal` | Select a timestamp in one of the last 50 fights. Blue bars show Energy, green ticks show combo points and gold marks the selection. Compare the proposed move with what you pressed. **Compare event** uses the selected event when a model was recorded. |
| `/stempo composer` | Select Edit A or B, then cycle strategies, spend thresholds, builder, cooldown timing or poisons. **Gear** and **Talents** open the other controls. Enemy HP, enemy count and number of pulls apply to both sides. **Reload Lab** discards edits. No live settings change. |
| `/stempo editor` | Drag the HUD outside combat, then use `/stempo lock`. Pick Advanced for up to four confirmed follow-ups. `queue 0`, `queue 1`, `queue 2`, `queue 3`, `queue 4`, `queue left`, `queue right` and `queue auto` control the preview. Safety checks can hide uncertain steps. |
| `/stempo companion left` | Place the compact HUD to the left of center for use beside Zygor. Use `companion right` to mirror it. Adjust by dragging if needed. No Zygor data is read or changed. |
| `/stempo audio on` | Enable three short original effects on the SFX channel for interrupt, danger and closing finisher cues. `audio off` silences these cues. Your existing heal alert remains separate. |

![Armory, validation, Pathfinder and Playbook pages with simulated observations](Maestro-tools.png)

Weapon estimates keep other stats fixed, assume a half-damage off hand and use public English, German or French damage and speed lines. The Instant example assumes 20% of landed unmodified swings. Item bonuses, weapon skills, procs, armor and positional effects can alter the result. Missing, incompatible or restricted data can suppress the comparison. Treat every estimate as a reason to test.

The forecast strip compares a predicted next move with the next eligible fresh cue for that creature and player level. With Adaptive enabled, fewer than half matching across at least six of the last twelve observations hides the optional follow-up. Hidden predictions continue to be checked. This measures consistency, not DPS.

The Studio navigation and first steps include translated labels. Most explanations remain in English. A release candidate needs in-game evidence for reloads, inventory hovers, combat restrictions, fresh pulls, group casts, sound, layout, stability and timing. The previews use synthetic data.

![Virtuoso dashboard, personal trials, comparison timeline and pull planner using simulated fights](Virtuoso-preview.png)

## 12.0 · Virtuoso

Use `/stempo virtuoso` outside combat. Choose one question to investigate. For example, **should I spend at two or three combo points on my usual leveling enemies?** You can try the Combat Lab immediately with practice data. Personal trials need your own comparable fights.

### Run a personal trial

1. Choose a solo leveling area with plenty of similar enemies. Check your setup with `/stempo check`. Trials require `/stempo level`, `/stempo leveling direct`, `/stempo adaptive on` and `/stempo finishers locked`. These commands change your settings if you run them. Opening the trial dashboard leaves them alone.
2. Use `/stempo trials start 2 3`. You can compare any two different thresholds from 2 to 4. Starting opts this character into saving up to 32 matched pairs.
3. Set `/stempo threshold 2` and fight a fresh enemy. Use Eviscerate at that threshold. Change to `/stempo threshold 3` for a comparable enemy. Reverse the order on your next pair. Keep weapons, talents, opening move, starting resources and enemy type consistent.
4. Read `/stempo trials status` for the next suggested threshold, skipped pulls and results. Mixed targets, major cooldowns, shared pulls, late starts or missing readings can exclude a fight. Unpaired candidates expire after ten minutes. A positive B minus A means A was quicker.
5. Use `/stempo trials pause` to keep results, `/stempo trials resume` to continue, or `/stempo trials reset` to remove them. Changing a threshold for the trial is manual. Choose the setting you want afterwards.

A speed recommendation needs at least eight decisive pairs, both pull orders, a consistent direction and a median advantage of at least 5% and 0.35 seconds. Differences under 0.25 seconds count as ties. A sufficiently large observed health penalty can block a recommendation. Mid-fight cap time is a proxy for wasted Energy. Health loss is net change, including healing. Combat XP/hour uses equal matched rewards and excludes travel. Outside damage, crits, overlapping XP and gear changes can still skew results. Start a new trial after major changes.

### Review your Rogue

| Command | Use |
| --- | --- |
| `/stempo accuracy` | Check predicted next cues against later eligible recommendations. Damage error sums absolute differences against matched spell totals and divides by observed damage. After three consecutive misses for an ability its optional next tile is withheld until an eligible forecast agrees again. |
| `/stempo timeline` | Select a timestamp in the latest fight. Compare events at the same elapsed time with one of five earlier fights. The strips scale independently. `/stempo timeline 4` selects the fourth recorded cue. |
| `/stempo trends` | Compare the latest five saved fights with the prior five for matching gear and spell ranks. The original text report and weighted options remain available. |
| `/stempo efficiency` | Review estimated XP/hour by area. Read the enemy comparison in chat. Compare two areas at one player level with at least five eligible returns over 45 seconds in each. Other rewards can overlap kills. |
| `/stempo recovery` | Check current health against the 80th percentile of net loss over at least four comparable local pulls. Food and bandage estimates need two observed breaks of each kind. Healing from other sources can influence them. |
| `/stempo encounters` | Browse 225 encounter notes and the session’s observed priority casts. Reminders are contextual. Cast warnings require readable evidence. You must coordinate with the group yourself. |
| `/stempo theme accessible` | Add action letters and symbols. Alternatives are `classic`, `frost` and `ember`. Use `/stempo motion off` to reduce motion. |
| `/stempo hud compact` | Place the HUD beside Zygor or another guide using `/stempo unlock`, drag, then `/stempo lock`. No guide integration is required. |

### Try gear and strategy changes

Use `/stempo lab demo` to start from practice data or `/stempo lab live` after a readable encounter. Check the source label. Lab changes stay separate from live settings.

| Command | Inputs and output |
| --- | --- |
| `/stempo upgrades` | Compare a Lab candidate, if set, and the effect of changing each hand’s mean hit by 5%. |
| `/stempo upgrades weapon 92 2.6 38 1.6 dagger` | Enter mean main-hand hit, speed, mean off-hand hit after penalties, speed and `dagger` or `strike`. Dagger comparisons assume a valid rear position. |
| `/stempo upgrades enchant 5 0 0.01` | Model +5 main-hand hit damage and one percentage point of crit. The middle number changes off-hand damage. Convert procs to an expected effect yourself. |
| `/stempo upgrades talents 2 5 3` | Compare Improved Sinister Strike, Lethality and Improved Slice and Dice ranks. Check that your build can afford the ranks. |
| `/stempo upgrades poisons` | Compare Instant and Deadly applications. The poison column estimates total damage. |
| `/stempo chain 3` | Model one to five consecutive pulls with Energy carryover. Compare only available actions. A delayed burst row requires an eligible cooldown and at least two pulls. |

**Data controls.** Replays, cast records and area comparisons stay in memory. Use `/stempo virtuoso memory on` to save up to 15 timing samples per supported ability for this character. `/stempo virtuoso memory off` removes stored timing samples. Equipment and talent changes invalidate calibration. Fight summaries use the independent `/stempo history save on` setting. No report is transmitted automatically.

[Accuracy, Arsenal, themes and encounter previews](Virtuoso-tools.png) · [Apex preview](Apex-preview.png)

## 11.0 · Apex

Start with `/stempo check` on a Rogue. Open `/stempo apex` outside combat. Your current layout is preserved. Use `/stempo hud apex` for context and warnings, `/stempo hud compact` for a smaller readout alongside a leveling guide, or `/stempo hud minimal` for the original single icon. The compact layout works independently of Zygor.

### Try the Combat Lab

1. Use `/stempo lab demo` for practice data. Try `/stempo lab pack 3`, then `/stempo lab pulls 2`. Each plan now faces two groups of three enemies.
2. After a fight with readable weapon and enemy data, run `/stempo lab live` to try a recent snapshot. Use `/stempo lab pin` to keep this weapon pair. Equip a different pair yourself, fight again and run `/stempo lab swap`. The comparison uses the pinned encounter and resources for both setups. Temporary effects can influence sampled damage.
3. To compare hypothetical gear, use `/stempo lab gear 80 2.5 26 1.6 strike`, then `/stempo lab weapon 88 2.5 38 1.6 dagger`. Enter mean main-hand damage, seconds per swing, mean off-hand damage after penalties, seconds per swing and the builder style. Dagger scenarios assume you can attack from behind.
4. Use `/stempo lab poison instant deadly` for baseline coatings and `/stempo lab coat deadly instant` for the candidate. Use `none` for an uncoated weapon. Try `/stempo lab talents 2 5 2` for candidate ranks in Improved Sinister Strike (0–2), Lethality (0–5) and Improved Slice and Dice (0–3).
5. Try `/stempo lab first evis` with combo points or `/stempo lab first auto` to release the opening constraint. Use `/stempo lab set crit 0.15` for 15% crit. `avoid` and `bonus` also use fractions. Other settings include `hp`, `playerhp`, `incoming`, `gap`, `energy`, `cp`, `seconds`, `threshold` and `poisonhit`.
6. Use `/stempo lab clear` to remove the candidate and forced move. `/stempo lab reset` starts from recent data when available. `/stempo lab help` lists the options.

The Lab weights the first two damaging specials, approximates subsequent hits, and carries health, cooldowns and Energy between pulls. Missing incoming damage defaults to zero. Treat a zero risk result cautiously. Check your inputs and compare against similar fights before making gear decisions. Lab changes stay separate from your active settings.

### Review a fight

| Command | What to look for |
| --- | --- |
| `/stempo ghost` | Step through up to 96 recorded cues from the last fight. Use `/stempo ghost next`, `/stempo ghost back` or `/stempo ghost 3`. A blank cast means a matching cast was unavailable. |
| `/stempo whatif 1 strike` | Compare starting with Sinister Strike at cue 1 when a suitable snapshot exists. The projected difference is an estimate. |
| `/stempo calibration text` | Review reaction samples, enemy timing, estimated damage adjustments, measured poison share where available and comparable personal bests. |
| `/stempo program start` | Work on one recommended goal. Use `/stempo program` to check progress and `/stempo program off` to stop. |
| `/stempo death` | Review the latest observed health trend and defensive ability. The addon cannot establish what killed you. |
| `/stempo route` | Compare similar enemies at one level with four or more XP pairs over at least 30 seconds each. Session XP includes other rewards. |
| `/stempo diagnostics` | Check whether the planner is running at full depth or has reduced projection work. |
| `/stempo reportcode` | Press Ctrl+C to copy the aggregate session report without character names or GUIDs. Nothing is sent automatically. |

Use `/stempo potion 13446`, `/stempo bandage 14530` or `/stempo food ITEMID` to choose tracked supplies. Replace the numbers with your item IDs. The potion and bandage settings accept `reset` to restore their defaults. Risk prompts require readable health and the survival setting. They never use an item or trigger an escape.

Apex recognizes Whitemane, Doan, Herod and Baron Geddon. Encounter hints depend on creature identity. Specific warnings require matching spell data. A missing cue does not imply a safe cast or safe pull. Raw replay and practice data last for the session. Named Pathfinder totals persist until cleared or evicted. Your existing saved summaries remain subject to the history setting.

## Offline test selection

The repository includes 354 standalone Lua test scripts and six test helpers for the new features and the preceding engine. Run them with Lua 5.1 from the repository root. Only the runtime folder is included in the addon ZIP.

```sh
lua5.1 tests/atlas180.lua
lua5.1 tests/venom180.lua
lua5.1 tests/foresight180.lua
lua5.1 tests/outlook180.lua
lua5.1 tests/power180.lua
lua5.1 tests/encounter180.lua
lua5.1 tests/encounter180.lua 3977
lua5.1 tests/coatings170.lua
lua5.1 tests/predator170.lua
lua5.1 tests/bestiary170.lua
lua5.1 tests/hunt170.lua
lua5.1 tests/routes170.lua
lua5.1 tests/performance.lua
lua5.1 tests/simple164.lua
lua5.1 tests/panel.lua
lua5.1 tests/panelpolish.lua
lua5.1 tests/tooltips163.lua
lua5.1 tests/flank162.lua
lua5.1 tests/control162.lua
lua5.1 tests/utility162.lua
lua5.1 tests/settings.lua
lua5.1 tests/automatic161.lua
lua5.1 tests/autohistory161.lua
lua5.1 tests/cadence160budget.lua
lua5.1 tests/suite160navigator.lua
lua5.1 tests/suite160asynccompleted.lua
lua5.1 tests/crescendo150live.lua
lua5.1 tests/opus150deadlines.lua
lua5.1 tests/opus150tour.lua
lua5.1 tests/encore140live.lua
lua5.1 tests/recital140matches.lua
lua5.1 tests/recital140resources.lua
lua5.1 tests/maestro130tour.lua
lua5.1 tests/maestro130tooltip.lua
lua5.1 tests/playbook130integration.lua
lua5.1 tests/trials120.lua
lua5.1 tests/arsenal120.lua
lua5.1 tests/studio120.lua
lua5.1 tests/virtuoso120.lua
lua5.1 tests/apex110.lua
lua5.1 tests/lab110.lua
lua5.1 tests/engine100.lua
lua5.1 tests/switch.lua
```

To reproduce the [matched combat replay](validation/comparison.txt), run the following from the 18.0.0 repository root, with a free sibling directory for the older reference. The test uses separate simulated clients. It does not launch WoW or change installed files.

```sh
git clone --depth 1 --branch v17.0.0 https://github.com/Fict513/SinisterTempo.git ../SinisterTempo-17.0.0
lua5.1 validation/compare180.lua ../SinisterTempo-17.0.0
```

The [paired benchmark](validation/performance.txt) compared three runs per version. In the multiple-enemy preset, the median of run medians went from 30.08 to 24.17 µs per update. With Auto on against a single Defias Pillager, it went from 42.00 to 41.33 µs. The harness holds time fixed during repeated power notifications. Normal event spacing, active casts and additional enemies can change the cost. With Auto off, the packaged multiple-enemy benchmark measured 24.17 µs per update against a 25 µs target.

**ZIP SHA-256** `37C4536F6C6C9A0477DFB75DE6449774A6D18E14881E172056B4CF3FE15E74F0`

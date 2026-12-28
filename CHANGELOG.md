# Sinister Tempo release notes

## Sinister Tempo 18.0.0 · Foresight

[Download Sinister Tempo 18.0.0 for WoW Forever](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-WoW-Forever.zip) · [Try the HUD](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-Foresight.html) · [Explore settings](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-Help.html)

![One Rogue action and two manual poison buttons](https://raw.githubusercontent.com/Fict513/SinisterTempo/v18.0.0/pictures/foresight.png)

**Foresight** compares the next few attacks, checks for nearby threats and keeps one recommendation on screen. With predictive Kick enabled, it can save Kick during a familiar Lightning Bolt when two comparable fights point to an imminent heal. A real interrupt prompt still requires an interruptible cast in reach.

- **Enemy coverage** grows to 1,162 profiles. 920 have specific spell or aura IDs. The [reference and sources](https://github.com/Fict513/SinisterTempo/blob/v18.0.0/docs/SinisterTempo/ATLAS-18.md) explain where Classic encounters may differ in Forever.
- **Survival and bosses** account for enemies attacking you, crowd control, observed immunities, vulnerability windows and repeated phase timing. An expected phase can briefly delay burst. Only a confirmed immunity can trigger an immunity hold.
- **Poisons** factor in stock, weapon speed, immunity, nearby control and likely fight length. Right-click a bottle to choose its poison and left-click to apply it outside combat. A suggestion never changes your selection.
- **Personal timing** uses comparable kills from this session and checks a proposed adjustment against later fights. Use `/stempo foresight` to review the evidence, `/stempo enemy` for target information and `/stempo why` for the current action.

**Setup** · Extract the SinisterTempo folder into `World of Warcraft/_forever_/Interface/AddOns/` with WoW closed. Start the game, run `/stempo check`, then use `/stempo auto on` outside combat for automatic advice. Auto is optional and keeps your existing preference. You choose targets, move and press each ability.

**Prerelease** · Interface 16001. The packaged build passed 477 Lua test scripts. One of those scripts ran 920 individually selectable NPC scenario suites. With Auto off, the packaged multiple-enemy benchmark measured 24.17 µs per update against a 25 µs target. The separate single-target Auto benchmark measured 41.33 µs. The [58-checkpoint replay](https://github.com/Fict513/SinisterTempo/blob/v18.0.0/validation/comparison.txt) caught all 17 priority interrupts and suggested none on seven ineligible casts. These are simulated results. Live combat, poison replacement, controller behavior and DPS remain unverified.

[Detailed guide](https://github.com/Fict513/SinisterTempo/blob/v18.0.0/GUIDE.md) · [Timing results](https://github.com/Fict513/SinisterTempo/blob/v18.0.0/validation/performance.txt)

**ZIP SHA-256** `37C4536F6C6C9A0477DFB75DE6449774A6D18E14881E172056B4CF3FE15E74F0`

## Sinister Tempo 17.0.0 · Predator

[Download the WoW Forever addon ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v17.0.0/SinisterTempo-17.0.0-WoW-Forever.zip) · [Try the HUD](https://github.com/Fict513/SinisterTempo/releases/download/v17.0.0/SinisterTempo-17.0.0-Predator.html) · [Explore the settings](https://github.com/Fict513/SinisterTempo/releases/download/v17.0.0/SinisterTempo-17.0.0-Help.html)

![Main and off-hand controls on the preparation display](https://raw.githubusercontent.com/Fict513/SinisterTempo/v17.0.0/pictures/predator.png)

**WoW Forever prerelease · Interface 16001.** Close the game and extract the SinisterTempo folder into `World of Warcraft\_forever_\Interface\AddOns`. Download the optional HTML previews separately. [Illustrated setup](https://github.com/Fict513/SinisterTempo/blob/v17.0.0/README.md)

### Get started

- **Automatic recommendations.** Use `/stempo auto on` outside combat. Auto preserves the saved preference and starts off on a new character. Use Adaptive Combat in your usual Leveling or Long fights mode. An explicit encounter preset, Short fights or a hold takes priority. Your target, attacks and movement stay under your control.
- **Enemy information.** Hover your selected enemy outside combat to see a short counter when available. Use `/stempo enemy` to separate possible mechanics from observed history. Use `/stempo why` for the current recommendation.
- **Weapon poisons.** Once you know Poisons and reach level 20, the two buttons appear above the rotation outside combat. They work without a target. MH starts on Instant and OH on Crippling. Right-click either bottle to choose Instant, Crippling, Deadly or Mind-numbing for that hand. Left-click to apply the highest usable rank of that choice in your bags. Confirm any replacement in WoW. Changing the selection never applies it.
- **Warnings.** The number beside each bottle is bag stock for the selected rank. The timer describes the current weapon coating. Hover to compare the two and check charges. Orange indicates two or fewer vials, ten or fewer charges or at most five minutes left. The button waits for an observed change before showing success. Unknown coatings and Wound are protected. Hide the buttons in WoW Settings under **Cooldowns and interrupts → Clickable weapon poisons**. The `/stempo poisons off` command controls reminders separately.
- **Kick.** Keep your existing preference or use `/stempo kick predictive` for timing advice. After two comparable kills, a repeating priority cast can briefly reserve Energy. The reserve expires if the spell never starts. A ready Kick prompt still requires a live interruptible cast in range.
- **Immunity notes.** Use `/stempo immune stun`, `bleed`, `poison`, `gouge` or `kick` for a confirmed immunity. A generic Immune message never identifies the ability. Use `/stempo immune clear` on that enemy, or `/stempo immune reset` for all marks. `/stempo learn reset` separately clears learned history and trials.

### What changes in combat

The poison controls hide. The main icon stays click-through. A Defias Pillager with a locked Fireball gets a warning. An interruptible heal from Whitemane can get a Kick prompt. Doan’s active Arcane Bubble pauses offensive prompts. An add warning alone cannot authorize Blade Flurry. Auto checks range, engagement and visible control before allowing it.

The index contains 404 creatures. 162 have exact cast or aura references, covering 275 creature and cast combinations and 21 creature and aura combinations. Other profiles provide hints. Classic reference data may differ in Forever. Restricted or unknown information limits the advice. Previously observed retreats require matching English monster emotes and a readable identity.

### Validation

All 472 offline suites passed. [The 52-checkpoint replay](https://github.com/Fict513/SinisterTempo/blob/v17.0.0/validation/comparison.txt) prompted all 14 eligible interrupts and none of the seven ineligible ones. Major cooldown suggestions during Arcane Bubble fell from three to zero. Scripted Energy caps stayed at 14. Icon changes increased from 34 to 35 across 46 transitions.

[Paired timing](https://github.com/Fict513/SinisterTempo/blob/v17.0.0/validation/performance.txt) measured 30.08 microseconds per update in both versions on the steady multiple-enemy benchmark. The target is 25 microseconds. These checks measure offline behavior and cannot establish live DPS, XP per hour or actual interrupts.

Live acceptance is pending for hand targeting, enchant replacement prompts, combat transitions, gamepad cursor interaction, actual scaling, protected UI errors and the encounter data. The preview uses illustrative spell and bottle icons.

ZIP SHA-256 `5508350B9D1488AD6D2A440976ECC70816767B94F56E1FF414A47AFACD8F1E61`

## Sinister Tempo 16.4.0 · Simple settings

[Download the WoW Forever addon ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v16.4.0/SinisterTempo-16.4.0-WoW-Forever.zip) · [Illustrated setup](https://github.com/Fict513/SinisterTempo/blob/v16.4.0/README.md) · [Download the interactive preview](https://github.com/Fict513/SinisterTempo/releases/download/v16.4.0/SinisterTempo-16.4.0-Help.html)

Open `/stempo panel` or left-click the minimap button. Your first button now shows **Leveling**, **Short fights** or **Long fights**. It keeps that name while you use **Boss** or **Multiple enemies**, so one click takes you back to your saved fight type. **Switch to** shows the next choice before you change it.

- **Fewer controls.** The main panel has at most eight buttons. Right-click the minimap button for six quick controls. Hover over a control to see what it does.
- **Multiple enemies** replaces the Pack label. Existing profiles, key bindings and `/stempo pack` macros keep working.
- **Advanced settings** opens the full panel. Use **Back** to return. Direct commands such as `/stempo panel rotation` still work.

Open the optional HTML preview in your browser to explore 71 example screens. Install only the SinisterTempo folder from the addon ZIP.

**WoW Forever prerelease · Interface 16001.** The packaged addon passed 467 offline Lua suites, including 5,022 hover checks. The simulated combat benchmark measured 29.92 µs per update against a 25 µs target. Live gameplay remains unverified.

**ZIP SHA-256** `8D777B3332895AE616DBB7ED27BE6783F1664120DF80BF45779F56D441FC91C1`

## Sinister Tempo 16.3.0 · Interface Help

[Download the WoW Forever addon ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v16.3.0/SinisterTempo-16.3.0-WoW-Forever.zip) · [Illustrated setup](https://github.com/Fict513/SinisterTempo/blob/v16.3.0/README.md) · [Download the interactive preview](https://github.com/Fict513/SinisterTempo/releases/download/v16.3.0/SinisterTempo-16.3.0-Help.html)

Open `/stempo panel` and hover over a control to see what it does. English tooltips are available immediately in Quick settings, all eight panel tabs and 54 Studio pages.

- Check which strategy a click will select next and what a confirmation will change.
- Get help with setup, replays, profile fields and HUD placement.
- The locked HUD stays click-through. This update leaves combat recommendations and saved preferences unchanged.

Open the optional HTML preview in a browser to explore 67 example screens without launching WoW. Only the ZIP goes into your addon installation.

**WoW Forever prerelease · Interface 16001.** All 466 offline Lua suites passed, including 4,961 hover checks across four locales. The simulated combat benchmark measured 29.92 µs per update against a 25 µs target. In-game testing remains pending.

**ZIP SHA-256** `1642A0B5E341D02E46822E1E99A282384E72433E520436F3FBE4E3464A23C483`

## Sinister Tempo 16.2.0 · Position, Crowd Control and Utility

[Download the WoW Forever addon ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v16.2.0/SinisterTempo-16.2.0-WoW-Forever.zip) · [Illustrated setup](https://github.com/Fict513/SinisterTempo/blob/v16.2.0/README.md) · [New settings](https://github.com/Fict513/SinisterTempo/blob/v16.2.0/GUIDE.md#position-crowd-control-and-utility)

Two new protections are enabled by default for Combat Rogues. You still select targets, stop attacks and press each ability yourself.

- **Rear attacks.** After a position error on Backstab, Ambush or Garrote, the addon briefly suggests an alternative. Use `/stempo flank off` to disable this behavior.
- **Crowd control.** The main icon says **Stop damage** when it detects a breakable effect such as Sap or Polymorph on your PvE target. Use `/stempo ccguard off` to disable the extra check.
- **Utility.** Type `/stempo utility on` outside combat for a separate Feint cue when you draw group aggro or a Kidney Shot cue for a possible solo runner. These hints start off and leave your primary action visible.

**WoW Forever prerelease · Interface 16001.** The addon needs readable combat data and can miss effects. Live gameplay remains unverified. The packaged addon passed 465 offline Lua suites, including 1,507,968 priority combinations. The standard simulation measured 31.33 µs per update against a 25 µs target.

**ZIP SHA-256** `F946E0783175B04A805858AA818D9EC466E5A266F7A90EAA24D5C779B91263F4`

## Sinister Tempo 16.1.0 · Automatic Fight Advice

[Download the WoW Forever addon ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v16.1.0/SinisterTempo-16.1.0-WoW-Forever.zip) · [Illustrated setup](https://github.com/Fict513/SinisterTempo/blob/v16.1.0/README.md) · [Auto guide](https://github.com/Fict513/SinisterTempo/blob/v16.1.0/GUIDE.md#automatic-fight-advice)

**Auto switches recommendations between single targets, packs and bosses.** Type `/stempo auto on` outside combat to enable it. You still select targets and press the abilities.

- Auto can recommend Blade Flurry when a second engaged enemy is in melee and fighting you or a group member. It holds cleave on bosses, on recognized breakable control and when it lacks a clear reading.
- Use `/stempo auto status` to check the active recommendation mode. Manual Boss, Pack, Short and cooldown holds take priority.
- Use `/stempo auto off` between pulls, or select `/stempo st` or `/stempo cleave` to exit Auto during combat.
- Playbook keeps separate evidence for manual and automatic advice. Existing recording and Cadence preferences are preserved.

**Prerelease for Combat Rogue PvE** · WoW Forever interface 16001. Auto is off by default. It requires Normal mode and Adaptive planning. The scan covers up to 12 enemy nameplates and can miss hazards.

The ZIP passed 462 offline Lua suites, including 1,507,968 priority combinations. The existing benchmark with Auto off measured 30.08 µs per update, above the 25 µs target. Live gameplay and performance with Auto enabled remain unverified.

**ZIP SHA-256** `5438F8CDF2244685579DB68BB24316F5E902C8FFB9E5EC65B30CAE21DC1555BD`

## Sinister Tempo 16.0.0 · Cadence

[Download the WoW Forever addon ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v16.0.0/SinisterTempo-16.0.0-WoW-Forever.zip) · [Guide](https://github.com/Fict513/SinisterTempo/blob/v16.0.0/README.md) · [Encounter sources](https://github.com/Fict513/SinisterTempo/blob/v16.0.0/ENCOUNTERS.md)

**Prerelease for Combat Rogue PvE** · Forever interface 16001. Extract the ZIP into `_forever_\Interface\AddOns` with WoW closed. Confirm 16.0.0 with `/stempo check`. Open `/stempo cadence` between fights. Choose Shadow to compare without changing your first icon. Cadence shares the previous Crescendo permission. Every ability, target, equipment change and talent choice stays manual.

- **15.1 · Stability** — Recheck both weapon clocks after target avoidance, key swing comparisons by combo points, count rest once and suppress rapidly reversing follow-ups.
- **15.2 · Memory IV** — Retain up to 4,096 qualifying pulls. Compare current prices, weapon speed, burst readiness and fight stage. Report expired or rejected evidence.
- **15.3 · Precision IV** — Combine both swing phases, Energy ticks and response time. Support optional hit outcome assumptions in trials.
- **15.4 · Execution IV** — Compare Eviscerate, Slice and Dice and supported Rupture plans with optional Riposte and independent cooldown combinations in Studio.
- **15.5 · Arsenal IV** — Search weapon pairs, worksheet stats, both coatings and one supported next talent rank together. Replay finalists on matched fights.
- **15.6 · Pathfinder IV** — Compare route pace, questing and grinding rates, recovery costs, slower level bands and a range of times to level.
- **15.7 · Commander IV** — Cover 350 creature IDs. Combine interrupt timing, backup, threat, defense and cleave guidance.
- **15.8 · Combat Studio IV** — Keep 100 fights per session, audit kill-time errors and run up to 1,000 simulated trials per build outside combat.
- **15.9 · Evolution IV** — Add contextual HUD warnings, width-aware queues, quick display settings and eight connected Studio pages.
- **16.0 · Cadence** — Connect four personal goals to recorded decisions and offline comparisons. Require opt-in for personal advice and completed shadow checks for eligible changes.

### What to try

- Open `/stempo rotations` for up to 48 plans. Use `/stempo monte 1000` for 1,000 simulated trials per build. Riposte needs a ready proc and Rupture uses base rank damage.
- Use `/stempo optimize level` to screen setups and replay finalists on up to 12 matched fights. Treat results as estimates, especially for partial item stats and unmodeled effects.
- Use `/stempo pace` for a named leveling route, `/stempo watch` for group timing and `/stempo cockpit` to enable contextual warnings.

The ZIP and installed addon each passed 460 offline Lua 5.1 suites, including 1,507,968 priority combinations. All 332 standalone suites in the public source tree passed separately. The packaged benchmark measured 30.00 µs per update. Five isolated repeats from the installed folder had a median of 29.67 µs, above the 25 µs target. No live performance, DPS or leveling improvement has been established.

**ZIP SHA-256** `D0248B1E5F335186E7EF794C15CF1DEB0442CD941DCECB9EE2CC32F0E1057716`

## Sinister Tempo 15.0.0 · Crescendo

[Download the WoW Forever addon ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v15.0.0/SinisterTempo-15.0.0-WoW-Forever.zip) · [Guide](https://github.com/Fict513/SinisterTempo/blob/v15.0.0/README.md) · [Encounter sources](https://github.com/Fict513/SinisterTempo/blob/v15.0.0/ENCOUNTERS.md)

**Prerelease for Combat Rogue PvE, interface 16001.** Extract the attached ZIP to `World of Warcraft\_forever_\Interface\AddOns` while WoW is closed. On your Rogue, run `/stempo check` and open **`/stempo crescendo`** out of combat. Existing HUD choices carry over. All actions stay manual.

- **14.1 · Calibration II** adds affordability checks, late and unanswered Kick windows, performance readings and a 12-signal checklist.
- **14.2 · Memory III** retains up to 2,048 qualifying pulls per character with opt-in recording. A separate ledger tracks failed pulls and deaths.
- **14.3 · Precision III** combines confirmed hand timers, Energy ticks, response margins and return gaps. Uncertain steps disappear from the preview.
- **14.4 · Execution III** compares finishers at one through five points, immediate damage, upkeep and saving Energy for the next pull.
- **14.5 · Arsenal III** ranks supported gear combinations, hand speeds, coatings and next talent ranks across three scenarios.
- **14.6 · Pathfinder III** adds route categories, real-time XP pace, level ETA and rest estimates. The optional XP strip can sit alongside a leveling guide.
- **14.7 · Commander III** expands the roster to 225 enemy IDs and combines cast, threat, defense and crowd-control cues.
- **14.8 · Combat Studio III** adds a 50-fight session timeline, per-fight editable comparisons and seeded Monte Carlo trials.
- **14.9 · Evolution III** adds a five-icon ceiling, draggable groups, swing bars, large key labels, presets and HUD sharing.
- **15.0 · Crescendo** adds Adaptive, Velocity, Assassin and Survivor priorities. Use `/stempo crescendo shadow` to record and compare without changing ordinary advice. Only `/stempo crescendo on` or its dashboard equivalent permits changes after sufficient evidence and three completed shadow checks. Use `/stempo playbook off` to pause recording.

The packaged and installed copies passed all 313 offline Lua suites including 641,088 priority cases. All 185 standalone suites in the public test selection also passed in an isolated checkout. The coalesced Energy benchmark measured 29.25 µs/update in the package and 39.42 µs during the installed suite run. Five separate reruns against the installation measured 29.25–29.42 µs. These are offline measurements of one workload. The previews use simulated fights. Live client compatibility, encounter behavior, timing, memory and any gameplay improvement still need verification in Forever.

**ZIP SHA-256** `710A1AAAF7BDD2DE9DC30D0BA376212124BA5086FB30E269A7F447A9F947417D`

## Sinister Tempo 14.0.0 · Encore

[Download the WoW Forever addon ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v14.0.0/SinisterTempo-14.0.0-WoW-Forever.zip) · [Guide](https://github.com/Fict513/SinisterTempo/blob/v14.0.0/README.md) · [Dashboard preview](https://github.com/Fict513/SinisterTempo/blob/v14.0.0/Encore-preview.png) · [Replay preview](https://github.com/Fict513/SinisterTempo/blob/v14.0.0/Encore-tools.png)

**Prerelease for WoW Forever, interface 16001.** Extract the addon ZIP under `_forever_\Interface\AddOns`. Start the client, log in on a Rogue and run `/stempo check`, then `/stempo encore`. Existing character settings carry over.

**Personalized recommendations start off.** To allow an opening icon change, run `/stempo encore on`. This enables Playbook recording. Eligible solo Leveling pulls require 12 recent matches per builder, consistent evidence for the selected goal and projections within 2.5%. `/stempo encore off` disables changes. `/stempo playbook off` also stops recording. You choose your target, press each ability and equip items yourself.

### Changes since 13.0

- **13.1 Calibration** — Separate forecast agreement from manual follow-through. Show timing error, rapid reversals, CPU and memory. Mark missing risk data.
- **13.2 Memory II** — Keep up to 512 clean pulls for 21 days with weekly weighting, setup separation, rejection reasons and sample counts.
- **13.3 Precision II** — Combine per-ability response times and world latency. Track Energy and swing error, preserve interrupt and escape reserves, and flag point waste.
- **13.4 Execution II** — Compare closing attacks, low swings, excess damage and Energy remaining before the next pull. Respect cooldown holds.
- **13.5 Armory II** — Compare both weapons and armor together using readable stats. Carry the result into talent, poison and strategy tests.
- **13.6 Pathfinder II** — Measure movement, combat, rest and death across visits. Suggest enemy levels from comparable XP results and fit a compact HUD beside Zygor.
- **13.7 Commander II** — Cover 150 encounter IDs. Combine observed mechanics, adds, threat, defensive and backup interrupt cues.
- **13.8 Combat Studio II** — Keep 20 session timelines, edit sampled events and compare alternative builds or opening actions across matched fights.
- **13.9 Evolution II** — Position HUD elements independently. Choose queue geometry, themes, motion and sound categories. Share the visual layout with preview and confirmation.
- **14.0 Encore** — Allow a separate opt-in personal choice between two closely projected, usable first builders under strong matched evidence. All actions remain manual.

### Verification

All 210 offline Lua suites passed on both the packaged and installed files, including 193,536 priority combinations. The public repository includes 82 standalone suites. The offline Lua 5.1 benchmark measured 33.33 µs per update on the package and 33.50 µs on the installed copy, each the median of three runs of 12,000 simulated updates. These timings include the simulated event loop and UI. They do not measure game FPS or combat gains. Previews use artificial data.

Live verification remains open for client loading, timing, HUD placement, tooltips, encounter cues, saved data and combat outcomes.

**ZIP SHA-256** `3FC7C4D7374CFDDA17061806DDE64EDAE5DA85CD426F95DA2EDD2CE6A1B89D4E`

## Sinister Tempo 13.0.0 · Maestro

[Download the WoW Forever ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v13.0.0/SinisterTempo-13.0.0-WoW-Forever.zip) · [Player guide](https://github.com/Fict513/SinisterTempo/blob/v13.0.0/README.md) · [Studio preview](https://github.com/Fict513/SinisterTempo/blob/v13.0.0/Maestro-preview.png)

Try `/stempo maestro` on your Rogue. Compare full fights, review the moment a prediction changed and test a second build before changing gear or talents. Use `/stempo playbook on` to start collecting comparable fights. Every cast, movement, target and equipment change stays under your control.

- **12.1 Accuracy** — Record late cues, capped holds and avoidable point loss candidates. Track rapid changes and down-rank unreliable follow-ups per enemy.
- **12.2 Memory** — Match saved results by character build, weapon pair, levels, enemy, starting conditions and rotation settings.
- **12.3 Execution** — Show finish and overkill estimates, post-hit Energy and a reserve hint for a near-term swing when supported.
- **12.4 Strategist** — Compare six choices over completed fights. Separate kill time, downtime, cycle time and matched meter DPS.
- **12.5 Armory** — Estimate weapon changes from public tooltip lines and compare individual talent ranks.
- **12.6 Pathfinder** — Save route totals by label, rank comparable XP pairs, separate recovery and offer a compact companion layout.
- **12.7 Commander** — Expand the roster to 100 IDs with conditional mechanic warnings and backup interrupt prompts.
- **12.8 Combat Studio** — Inspect recorded events and compare editable builds on matching scenarios.
- **12.9 Evolution** — Offer onboarding, localized navigation, drag positioning, queue controls, migration and optional SFX.
- **13.0 Maestro** — Expose the personal playbook, its evidence and confidence through the dashboard, HUD and explanations.

**Prerelease for WoW Forever 1.60.1.71619, interface 16001.** Personal history, named routes, tooltip estimates and new sound effects require opt-in. Live client checks and real combat benefits are unverified.

All 161 offline Lua suites passed on both the extracted package and the installed files. The benchmark median was 38.83 µs on the package and 38.75 µs on the installation. Each figure is the median of three 12,000-update Lua 5.1 runs with a simulated client. These results do not measure in-game FPS or DPS.

**ZIP SHA-256** `5612D157D5321E09041C2651B15417B6CB5B99A07E6A8C367E6000F6DD738182`

## Sinister Tempo 12.0.0 · Virtuoso

[Download the installable WoW Forever ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v12.0.0/SinisterTempo-12.0.0-WoW-Forever.zip) · [Player guide](https://github.com/Fict513/SinisterTempo/blob/v12.0.0/README.md) · [Dashboard preview](https://github.com/Fict513/SinisterTempo/blob/v12.0.0/Virtuoso-preview.png)

Which finisher threshold is faster on your usual enemies? Compare two settings with matched kills, see how often each wins, and check the health and Energy costs. Your Rogue stays under your control. Personal trials and saved response times are opt-in.

Run `/stempo check` after starting the game, then open `/stempo virtuoso` outside combat. Use `/stempo lab demo` followed by `/stempo chain 3` to try the planner without collecting any fights.

| Version | Included in this release |
| --- | --- |
| 11.1 · Precision | Track next-cue agreement and damage error by ability, flag unreliable forecasts, check Energy tick drift and show median, 95th percentile and peak update costs. Reuse public resource readings when safe. |
| 11.2 · Muscle Memory | Give variable responses a small planning margin, separate pooling from late casts at full Energy and optionally remember response times on this character. |
| 11.3 · Arsenal | Compare hypothetical weapon pairs, flat enchant effects, talent ranks and poison combinations with a common baseline. |
| 11.4 · Predator | Include return time in eligible opener and finisher comparisons. Model another builder, spending now, different thresholds and delaying burst until the second pull. |
| 11.5 · Dungeon Master | Expand to 45 identified enemies, track repeated priority casts and signal when Kick is unavailable and the group may need to cover. |
| 11.6 · Guardian | Flag urgent multi-attacker pressure. Compare recent net health losses and observed food and bandage recovery before a similar pull. |
| 11.7 · Expedition | Compare XP and downtime by area and player level, alongside the existing enemy-type breakdown. Keep the compact layout beside your guide. |
| 11.8 · Combat Analyst | Select a timestamp and compare two fights. Inspect forecast misses, damage opportunities at the Energy cap and saved trends. |
| 11.9 · Refinement | Add a new dashboard, four HUD palettes, accessible action markers, reduced-motion controls and validation for stored observations. |
| 12.0 · Virtuoso | Run opt-in personal finisher trials. Review paired results, consistency, uncertainty and a suggested next step. |

### Release checks

- The installable ZIP contains one addon folder and 60 runtime files for WoW Forever 1.60.1.71619, interface 16001.
- 136 offline Lua 5.1 suites passed on both the packaged and installed addon, including 94,080 priority boundary cases. The release benchmark measured 49.58 microseconds per routine update over three runs of 12,000 simulated updates. A separate installed suite run measured 58.50. Five interleaved comparisons gave median results of 49.25 for 12.0 and 55.25 for 11.0. These are offline CPU timings.
- Prerelease pending in-game validation of the new UI, encounter hints, resource timing and frame cost. Gear and chain comparisons are estimates. No live DPS, XP or survival increase has been measured.

**ZIP SHA-256** `DF3F292BB2C41057C63379C9C4A8A9F57AE995D3F450F6A28F47E509528C07BA`

## Sinister Tempo 11.0.0 · Apex

[Download the installable WoW Forever ZIP](https://github.com/Fict513/SinisterTempo/releases/download/v11.0.0/SinisterTempo-11.0.0-WoW-Forever.zip) · [Player guide](https://github.com/Fict513/SinisterTempo/blob/v11.0.0/README.md) · [Apex preview](https://github.com/Fict513/SinisterTempo/blob/v11.0.0/Apex-preview.png)

The 10.0.1–11.0 roadmap ships in one update for Combat Rogues. Existing layouts carry forward. After restarting WoW, run `/stempo check` and open `/stempo apex` outside combat. Try `/stempo hud apex` to enable the new display or `/stempo lab demo` to compare plans with practice data.

| Milestone | What changed for Combat Rogues |
| --- | --- |
| 10.0.1 · Stability | Recheck expiring cues, suppress stale hints when data becomes unavailable and reduce planning work during expensive updates. |
| 10.1 · Adaptive Intelligence | Measure response times by ability, adjust Energy headroom and weight enemy lifetimes from comparable fights. Clear affected estimates when equipment changes. |
| 10.2 · Weapon Mastery | Compare equipped weapon pairs, speeds, dagger and Strike setups, and poison choices. Check observed poison share when matched meter data is available. |
| 10.3 · Dungeon Commander | Prioritize competing healing casts, flag threat changes and nearby crowd control, and reserve burst after repeated transitions to harder packs. |
| 10.4 · Survival Intelligence | Flag rapid health loss, show a ready potion when supported and review recent defenses after death. |
| 10.5 · Leveling Optimizer | Compare XP per hour for repeated enemies, including time between pulls. Separate observed food and bandage breaks. Add a compact HUD. |
| 10.6 · Combat Laboratory | Compare strategies, equipment, talents, coatings and opening moves. Review estimated damage opportunities and copy an aggregate session report. |
| 11.0 · Apex | Add an adaptive HUD, four boss profiles, Ghost Rotation, personal bests, practice goals and weighted scenarios for up to four enemies per pack and five pulls. |

### Verification

- Target client 1.60.1.71619, interface 16001. The ZIP contains one addon folder with 55 runtime files.
- All 132 offline Lua 5.1 suites passed on the extracted ZIP and again on the installed files, including 94,080 priority boundary cases.
- Prerelease pending in-game verification of client data availability, encounters, layout, and frame time. Estimates depend on available data and model assumptions. No DPS or XP gain is claimed.
- All targeting, abilities and item use remain manual.

**ZIP SHA-256** `55C3580999A7DBBD5421B309F7F3A79DBDF505E46EAC7CC45A0466320E54F4EF`

[Previous release · 10.0.0 Momentum](https://github.com/Fict513/SinisterTempo/releases/tag/v10.0.0)

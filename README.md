# Sinister Tempo 11.0.0 · Apex

A manual PvE rotation advisor for Combat Rogues in WoW Forever. See the next move, review your last fight and compare weapon setups against the same enemy. You choose targets, press abilities and use items yourself.

**[Download Sinister Tempo 11.0.0](https://github.com/Fict513/SinisterTempo/releases/download/v11.0.0/SinisterTempo-11.0.0-WoW-Forever.zip)** · [Release notes](https://github.com/Fict513/SinisterTempo/releases/tag/v11.0.0) · [Changelog](CHANGELOG.md)

**Prerelease** for interface 16001. The packaged and installed copies passed 132 offline Lua suites. In-game validation is pending. No gameplay or leveling gains have been measured.

## Install and start

1. Close WoW and extract the linked addon ZIP into `World of Warcraft\_forever_\Interface\AddOns`. The GitHub source archives add a wrapper folder.
2. Confirm `AddOns\SinisterTempo\SinisterTempo.toc` exists. Enable the addon on a Rogue and launch the game.
3. Run `/stempo wizard` to configure your character or keep your existing settings. Use `/stempo why` for the current recommendation. The `/trg` alias still works.

![Apex dashboard, Combat Lab, Ghost Rotation and aggregate report using simulated data](Apex-preview.png)

## 11.0 · Apex

Start with `/stempo check` on a Rogue. Open `/stempo apex` outside combat. Your current layout is preserved. Use `/stempo hud apex` for context and warnings, `/stempo hud compact` for a smaller readout alongside a leveling guide, or `/stempo hud minimal` for the original single icon. The compact layout works independently of Zygor.

### Try the Combat Lab

1. Use `/stempo lab demo` for practice data. Try `/stempo lab pack 3`, then `/stempo lab pulls 2`. Each plan now faces two packs of three.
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
| `/stempo calibration` | Review reaction samples, enemy timing, estimated damage adjustments, measured poison share where available and comparable personal bests. |
| `/stempo program start` | Work on one recommended goal. Use `/stempo program` to check progress and `/stempo program off` to stop. |
| `/stempo death` | Review the latest observed health trend and defensive ability. The addon cannot establish what killed you. |
| `/stempo route` | Compare similar enemies at one level with four or more XP pairs over at least 30 seconds each. Session XP includes other rewards. |
| `/stempo diagnostics` | Check whether the planner is running at full depth or has reduced projection work. |
| `/stempo reportcode` | Press Ctrl+C to copy the aggregate session report without character names or GUIDs. Nothing is sent automatically. |

Use `/stempo potion 13446`, `/stempo bandage 14530` or `/stempo food ITEMID` to choose tracked supplies. Replace the numbers with your item IDs. The potion and bandage settings accept `reset` to restore their defaults. Risk prompts require readable health and the survival setting. They never use an item or trigger an escape.

Apex recognizes Whitemane, Doan, Herod and Baron Geddon. Encounter hints depend on creature identity. Specific warnings require matching spell data. A missing cue does not imply a safe cast or safe pull. The new replay, practice and route history lasts for the session. Your existing saved summaries remain subject to the history setting.

## Offline model checks

This repository includes a selection of offline tests. From the repository root, use Lua 5.1 to run the Lab, mock client, planning and interrupt checks.

```sh
lua5.1 tests/lab110.lua
lua5.1 tests/apex110.lua
lua5.1 tests/engine100.lua
lua5.1 tests/switch.lua
```
 The downloadable addon ZIP contains only the runtime folder.

**ZIP SHA-256** `55C3580999A7DBBD5421B309F7F3A79DBDF505E46EAC7CC45A0466320E54F4EF`

# Sinister Tempo release notes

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

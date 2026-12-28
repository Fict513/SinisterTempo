# Foresight enemy reference

The reference answers “what might this enemy do?” Use `/stempo enemy` on a hostile target to see the possible abilities alongside any separate evidence from your own pulls. A reference entry alone cannot start an interrupt countdown, establish immunity or prove another enemy is engaged.

| Coverage | 17.0 | Added in Atlas | 18.0 |
| --- | ---: | ---: | ---: |
| Distinct creature IDs | 404 | 758 | 1,162 |
| Creatures with at least one exact spell or aura ID | 162 | 758 | 920 |
| Creature and cast ID pairs | 275 | 1,187 | 1,462 |
| Creature and aura ID pairs | 21 | 0 | 21 |
| Creatures with multiple cast IDs | 89 | 316 | 405 |

Atlas covers 550 outdoor creatures in 39 areas and 208 dungeon creatures in 18 instances. The dungeon group includes 40 named encounters, including optional bosses and rare minibosses. Across these profiles, 456 distinct spell IDs recur in different combinations. The original 350-entry encounter directory and all 404 previous profiles stay intact.

## How to read the hints

The short hint highlights one possible ability. Each profile has its own list of exact spell IDs. For example, a Druid of the Fang can have Healing Touch **5187**, while a Ragefire Shaman can have Healing Wave **11986**. Seeing the other creature's spell cannot activate that profile's specific warning. Separate general heal recognition and personal danger marks can still apply.

For 17 identified healers, Lightning Bolt **9532** is a secondary cast. This lets Foresight consider saving Kick for a higher priority ability when it has enough recent evidence and the fight is safe. Other casters can have a different priority for exactly the same spell ID. No static role, level or name provides evidence of the next cast.

These are **Classic reference values**. WoW Forever may change ranks, timing, targeting or abilities. Some listed abilities are instant and may never expose a cast bar. Cast-specific warnings require a public matching spell ID on the identified enemy and an unexpired cast. Whether Kick is possible depends on separate live checks. Outdoor area labels are context. Where the game supplies an instance map ID, the dungeon lookup checks that map.

## Source and selection

The reference uses selected creature names, locations, spell names and numeric links from the [VMaNGOS database release](https://github.com/vmangos/core/releases/tag/db_latest) published on 23 December 2026 at [revision a69907e](https://github.com/vmangos/core/tree/a69907e30d4ebf12b1c7096e3c2e0a2c7a0d5de5). VMaNGOS publishes its [license](https://github.com/vmangos/core/blob/a69907e30d4ebf12b1c7096e3c2e0a2c7a0d5de5/LICENSE) and [snapshot workflow](https://github.com/vmangos/core/blob/a69907e30d4ebf12b1c7096e3c2e0a2c7a0d5de5/.github/workflows/development-db-dump.yaml). The database, server code, descriptions and scripts are excluded from the add-on. The selection, tactics, warnings and generator are specific to Sinister Tempo.

1. The generator uses an explicit creature list, favoring early leveling zones, dungeons and creatures with useful spell mechanics. It selects [content patch 10](https://github.com/vmangos/core/blob/a69907e30d4ebf12b1c7096e3c2e0a2c7a0d5de5/src/mangosd/mangosd.conf.dist.in) and spell and faction records through build 5875.
2. It checks the spawn map, faction and active creature template. It joins `creature_template.spell_list_id` to `creature_spells.entry`, requiring the list label to match the creature name. A matching name alone cannot add a spell.
3. It keeps positive-probability entries from the eight spell slots, resolves exact IDs through `spell_template`, and includes only abilities with a reviewed tactic. Duplicate ranks on a single enemy are counted once per ID. Outdoor area labels come from the spell list and `area_template`. Dungeon areas use the spawn's instance map.
4. Encounter designations, featured abilities and secondary Lightning Bolts use explicit allowlists. The generator rejects missing reviewed IDs. The Lua tests check every new pair and compare all old profiles independently.

These are six spot checks against the **Abilities** tabs in ClassicDB. The selection can omit other abilities listed there.

| Enemy | Matching examples |
| --- | --- |
| [Surena Caledon](https://classicdb.ch/?npc=881) | Fireball 20793 |
| [Murloc Minor Tidecaller](https://classicdb.ch/?npc=548) | Healing Wave 547, Frostbolt 9672 |
| [Defias Wizard](https://classicdb.ch/?npc=4418) | Chains of Ice 113, Fireball 9053 |
| [Druid of the Fang](https://classicdb.ch/?npc=3840) | Healing Touch 5187, Druid's Slumber 8040, Lightning Bolt 9532 |
| [Ragefire Shaman](https://classicdb.ch/?npc=11319) | Healing Wave 11986, Lightning Bolt 9532 |
| [Tinkerer Gizlock](https://classicdb.ch/?npc=13601) | Goblin Dragon Gun 21833, Bomb 9143, Shoot 16100 |

## Reproduce the reference

No download or generator runs in the game. The upstream release tag moves. Keep a local copy of the [matching SQLite archive](https://github.com/vmangos/core/releases/download/db_latest/db-sqlite-a69907e.zip) for exact regeneration. A later archive will fail the hash check.

| Source | SHA-256 |
| --- | --- |
| `db-sqlite-a69907e.zip` | `aa9e63a61e32afe3021a8af196a707e7db6f437d42bb4300cb4fb924feb1e053` |
| `sqlite-dump/mangos.sqlite` | `56982e276125410548ae2c4ceba95fb0068883d607817d4ebff12f67f9b9ae33` |

With the archive extracted outside the repository, run from the project root. The Python script reads the pinned SQLite file in read-only mode and compares the generated text to `SinisterTempo/Atlas.lua`. Append `--write` only to regenerate that file.

```text
python tools/Atlas180/build.py path/to/sqlite-dump/mangos.sqlite
lua5.1 tests/atlas180.lua
lua5.1 tests/predator170.lua
lua5.1 tests/bestiary170.lua
lua5.1 tests/hunt170.lua
```

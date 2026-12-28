"""Reproduce or check the Foresight reference. No network, SQL writes or game APIs."""
from argparse import ArgumentParser
from collections import defaultdict
from hashlib import sha256
from json import dumps
from pathlib import Path
import sqlite3

ROOT = Path(__file__).resolve().parents[2]
ATLAS = ROOT / "SinisterTempo" / "Atlas.lua"
SHA256 = "56982e276125410548ae2c4ceba95fb0068883d607817d4ebff12f67f9b9ae33"

# Ordered for the short pre-pull tip. The first matching tactic wins that
# spot, but each documented ID keeps its own warning and priority.
# No inferred cast length, target count, cooldown, immunity or interrupt flag.
TACTICS = [
    ("healer", "heal", "heal", "check Kick", "Save Energy for a confirmed heal",
     "Healing Wave|Heal|Healing Touch|Holy Light|Flash Heal|Chain Heal|Regrowth"),
    ("healer", "heal", "heal", "check the pet heal", "Watch the pet and cover its heal if safe",
     "Dark Restore"),
    ("healer", "adds", None, "look for a ward", "Check for a healing ward before committing burst",
     "Healing Ward|Superior Healing Ward"),
    ("healer", "heal", "heal", "watch healing", "Watch for healing over time before changing targets",
     "Renew|Rejuvenation"),
    ("caster", "danger", "control", "check Kick range", "Keep a response ready for loss of control",
     "Sleep|Druid's Slumber|Crystalline Slumber|Polymorph|Hex|Dominate Mind|Enveloping Winds|Crystal Gaze"),
    ("caster", "danger", "control", "check nearby packs", "Clear space behind you before a possible fear",
     "Fear|Terrify|Intimidating Roar"),
    ("caster", "danger", "danger", "check the ground", "Leave the affected area before returning to melee",
     "Rain of Fire|Flamestrike|Flame Spike|Fire Storm|Blizzard|Lightning Cloud|Bomb|Fiery Burst"),
    ("caster", "danger", "danger", "watch group health", "Check group health and cover the volley when safe",
     "Shadow Bolt Volley|Fireball Volley|Frostbolt Volley"),
    ("caster", "danger", "danger", "check spacing", "Leave space between allies when the cast starts",
     "Chain Lightning"),
    ("caster", "danger", "danger", "check the channel", "Watch for a channel and stop it if possible",
     "Drain Life|Mind Flay|Arcane Missiles"),
    ("caster", "danger", "danger", "check Kick range", "Close safely before the next slowing bolt",
     "Frostbolt|Weak Frostbolt"),
    ("caster", "danger", "danger", "check Kick range", "Use cover or close to melee for the next cast",
     "Fireball|Shadow Bolt|Lightning Bolt|Arcane Bolt|Holy Smite|Wrath|Scorch|Poison Bolt|Forked Lightning|Mind Blast"),
    ("caster", "danger", "danger", "watch lingering damage", "Check your health before chaining another pull",
     "Immolate|Corruption|Shadow Word: Pain|Curse of Agony|Starshards"),
    ("caster", "danger", "control", "check melee range", "Close before a root leaves you out of reach",
     "Entangling Roots|Chains of Ice|Frost Nova"),
    ("caster", "danger", None, "check allies", "Watch the healer's mana and cover a dangerous cast",
     "Mana Burn"),
    ("caster", "adds", None, "check for adds", "Confirm new enemies are engaged before cleaving",
     "Summon Bone Minion|Atal'ai Skeleton Totem|Hukku's Guardians|Summon Water Elemental|Summon Illusionary Phantasm"),
    ("caster", "danger", None, "check health", "Leave space to step out of the blast",
     "Fire Nova|Arcane Explosion|Blast Wave"),
    ("caster", "danger", None, "watch incoming hits", "Avoid taking extra hits while the curse lasts",
     "Curse of Blood"),
    ("caster", "danger", None, "check movement", "Keep the exit clear before closing to melee",
     "Slow|Frost Shock"),
    ("caster", "danger", None, "check stats", "Recheck health and damage before extending the fight",
     "Frailty|Shrink|Submersion"),
    ("caster", "danger", None, "check positioning", "Regain safe footing before moving back in",
     "Massive Geyser"),
    ("caster", "danger", None, "watch melee damage", "Check health between swings against a fire shield",
     "Fire Shield|Fire Shield II|Fire Shield III|Fire Shield IV"),
    ("ranged", "danger", None, "check your escape", "Fight on cleared ground in case of a snare",
     "Net|Web|Slowing Poison|Frost Shot"),
    ("ranged", "danger", None, "check nearby allies", "Spread out if the infection lands",
     "Volatile Infection"),
    ("ranged", "danger", None, "watch health", "Check for lingering damage before the next pull",
     "Poisoned Shot|Venom Spit|Acid Spit|Toxic Spit|Diseased Spit|Acid of Hakkar"),
    ("ranged", "danger", None, "keep clear of the front", "Stay on the flank if the tank holds the target",
     "Goblin Dragon Gun|Flame Spray"),
    ("ranged", "danger", None, "avoid the stun", "Stay clear of nearby enemies if stunned in smoke",
     "Smoke Bomb"),
    ("ranged", None, None, "use cover", "Use a corner to bring the shooter closer",
     "Multi-Shot|Shoot|Throw|Piercing Shot"),
    ("melee", "danger", None, "step clear", "Give the spinning attacker room until the strikes stop",
     "Whirlwind"),
    ("melee", "danger", None, "check the front", "Attack from a flank when another player holds the target",
     "Cleave|Sundering Cleave|Wide Slash|Arcing Smash|Flame Breath|Cone of Cold|Crystallize"),
    ("melee", "danger", None, "watch health", "Check the damage before committing to another attack",
     "Frost Breath|Magma Splash"),
    ("melee", "danger", None, "watch healing", "Avoid trading hits while healing is reduced",
     "Mortal Strike"),
    ("melee", "danger", None, "recheck weapons", "Check weapon availability before your next builder",
     "Disarm|Grab Weapon"),
    ("melee", "danger", None, "guard your back", "Face the attacker while repositioning",
     "Backstab"),
    ("melee", "danger", None, "check incoming hits", "Keep an exit clear if your armor drops",
     "Pierce Armor|Sunder Armor"),
    ("melee", "danger", None, "avoid extra attackers", "Watch for extra swings before taking another attacker",
     "Thrash"),
    ("melee", "danger", None, "check footing", "Keep your back away from ledges and other pulls",
     "Knock Away|Uppercut|Sweeping Slam|Mighty Blow|Shield Charge"),
    ("melee", "danger", None, "watch for control", "Leave a health margin in case you lose control",
     "Knockdown|Ground Tremor|War Stomp|Backhand|Swoop|Encage|Paralyzing Poison|Gust of Wind|Snap Kick|Petrify|Gouge|Pacify"),
    ("melee", None, None, "check maximum health", "Allow for a smaller health pool before the next hit",
     "Head Crack"),
    ("melee", "danger", None, "watch movement", "Start retreating early if you need distance",
     "Tendon Rip|Hamstring|Thunderclap"),
    ("melee", "danger", None, "avoid the cloud", "Move out of the cloud before resuming melee",
     "Plague Cloud|Poison Cloud"),
    ("melee", "danger", None, "check health", "Allow for lingering damage before using Vanish",
     "Rend|Rend Flesh|Vicious Rend|Deadly Poison|Poisonous Stab|Poison|Rupture|Puncture"),
    ("melee", "danger", None, "watch incoming hits", "Avoid trading hits while the enemy is empowered",
     "Enrage|Battle Shout|Quick Bloodlust|Bloodlust|Berserker Stance|Battle Fury|Enlarge"),
    ("melee", None, None, "check positioning", "Move behind the target when another player holds it",
     "Improved Blocking|Defensive Stance|Shield Block"),
    ("melee", None, None, "check health", "Check health before staying in reach for another strike",
     "Sinister Strike|Shield Slam|Heroic Strike|Strike|Holy Strike|Ravage|Trample"),
    ("melee", None, None, "check damage", "Allow more time to finish if your damage drops",
     "Curse of Weakness|Demoralizing Shout"),
    ("melee", None, None, "check your healer", "Leave a safe margin in case the healer is interrupted",
     "Pummel|Shield Bash"),
    ("caster", None, None, "watch health", "Check health after the hit before extending the fight",
     "Shadow Shock|Shock"),
    ("caster", "adds", None, "look for a totem", "Check the totem and stay clear of its range",
     "Earthbind Totem|Lava Spout Totem"),
    ("caster", "danger", None, "check the target", "Recheck the target's health before your finisher",
     "Lay on Hands"),
    ("caster", None, None, "check range", "Check nearby groups before chasing a teleport",
     "Blink"),
    ("melee", "danger", None, "leave room", "Avoid standing near allies if the poison lands",
     "Mother's Milk"),
]

# Explicit encounter selections. A rank or a name alone never creates a boss.
BOSSES = {
    3872, 4420, 4842, 6168, 6228, 6488, 6489, 5708, 5712, 5713, 5714, 5715, 5716, 5717, 8580,
    8983, 9016, 9017, 9217, 10080, 10082, 10393, 10509, 10596, 10811, 10899, 11032,
    11517, 11518, 11519, 11520, 12236, 12237, 12258, 13280, 13601, 16097, 16101, 16102, 16118,
}

# Each featured ability must exist on this creature. These short reminders
# take precedence over the default role tactic before an actual cast occurs.
FEATURED = {
    60: (12024, "Pull out of the camp before a net can pin you"),
    335: (12468, "Leave the flames, then close again for Fireball"),
    548: (547, "Keep Kick for Healing Wave if the Frostbolt is safe"),
    881: (20793, "Use the room corner to bring Surena into melee"),
    3840: (5187, "Coordinate interrupts for the heal and sleep"),
    4293: (1090, "Cover Sleep before spending Kick on Shadow Bolt"),
    4418: (113, "Stay close enough to respond to Fireball if rooted"),
    4517: (6063, "Save Kick for Heal when Shadow Bolt is safe"),
    4820: (6063, "Watch for healing while covering Lightning Bolt"),
    4842: (2484, "Check for a slowing totem before chasing the caster"),
    5712: (12506, "Locate the skeleton totem before switching targets"),
    5715: (12790, "Check the summoned guards before using Blade Flurry"),
    5717: (11899, "Look for the ward and watch for Renew"),
    8580: (12887, "Stay away from the front and leave room for knockback"),
    9017: (13899, "Move out of the fire and keep your back away from the ledge"),
    10596: (16468, "Leave space around poisoned players to avoid a shared root"),
    11319: (11986, "Reserve Kick for the heal if the bolt is safe"),
    11520: (18072, "Keep your back away from lava and leave room for Fire Nova"),
    12236: (21655, "Recheck melee range after Blink before committing Energy"),
    12237: (15593, "Stand away from ledges before the stomp"),
    13280: (22421, "Recheck position and health before closing again"),
    13601: (21833, "Stand off the front and watch for bombs"),
    16102: (27641, "Keep a response for Fear and avoid extra pulls"),
    16118: (27690, "Watch for skeletons before committing to single-target burst"),
}

# Treat this specific Lightning Bolt rank as a secondary cast only for
# reviewed healers. Real cast evidence and defensive checks stay in Foresight.
SECONDARY_BOLT = {
    873, 1013, 1399, 2171, 2207, 2570, 2718, 2892, 2965, 3672, 3840, 4404, 4820, 5254, 6351, 7439, 11319,
}

# The allowlist intentionally excludes the 17.0 profiles.
PICKS = {
    # Dun Morogh
    808, 946, 1115, 1116, 1122, 1123, 1124, 1130, 1134, 1135, 1137, 1397, 1961, 6209, 6210,
    6221, 8503,
    # Badlands
    2718, 2720, 2725, 2726, 2740, 2743, 2745, 2892, 2907, 2932, 4844,
    # Blasted Lands
    5979, 5981, 5990, 6010, 7666, 7667, 7728, 7846, 8296, 8298, 8302, 8675, 8716, 8718, 12396,
    # Swamp of Sorrows
    740, 741, 743, 759, 761, 1106, 5225,
    # Duskwood
    48, 202, 203, 210, 212, 215, 217, 503, 507, 534, 628, 787, 891, 892, 909,
    910, 949, 1110, 1251, 1258, 1487,
    # Wetlands
    1009, 1011, 1013, 1014, 1017, 1019, 1022, 1026, 1027, 1028, 1029, 1034, 1036, 1037, 1038,
    1043, 1044, 1045, 1046, 1047, 1049, 1050, 1057, 1069, 1140, 1159, 1259, 1353, 1364, 1418,
    2089, 2090, 2091, 2103, 2108, 6523, 12899, 14424, 14425,
    # Elwynn Forest
    60, 61, 79, 94, 99, 100, 478, 732, 881, 6927,
    # Durotar
    3101, 3112, 3113, 3114, 3120, 3183, 3198, 3199, 3203, 3204, 3207, 3281, 5808, 5822,
    # Dustwallow Marsh
    4334, 4370, 4371, 4404, 4414, 16072,
    # Azshara
    6129, 6188, 6200, 6351, 6370, 6378, 6649, 8409, 8763,
    # The Barrens
    3247, 3249, 3256, 3258, 3260, 3261, 3263, 3265, 3266, 3269, 3275, 3277, 3280, 3282, 3283,
    3380, 3381, 3382, 3383, 3384, 3397, 3424, 3434, 3435, 3436, 3456, 3457, 3672, 5829, 5830,
    5832, 5834, 5838, 5859, 5864, 6494, 9336,
    # Western Plaguelands
    1784, 1785, 1789, 1826, 1832, 1848, 1852, 4475, 4494, 10608, 11873, 12387,
    # Stranglethorn Vale
    679, 688, 689, 690, 710, 815, 818, 873, 875, 939, 941, 979, 1060, 1096, 1653,
    2534, 4723, 6366, 11346, 11383,
    # Alterac Mountains
    2247, 2250, 2251, 2255, 2306, 2318, 2417, 2423, 2447, 2453,
    # Loch Modan
    1163, 1164, 1174, 1205, 1207, 1210, 1399, 1425,
    # Westfall
    95, 98, 115, 121, 122, 126, 127, 391, 449, 452, 458, 462, 481, 500, 506,
    519, 520, 594, 599, 623, 832, 1236, 1424,
    # Deadwind Pass
    7372, 7379, 12378,
    # Redridge Mountains
    334, 335, 345, 397, 424, 428, 429, 436, 437, 445, 446, 485, 486, 544, 548,
    579, 584, 616, 711, 819, 4064, 4462, 4463, 4464,
    # Arathi Highlands
    2553, 2555, 2567, 2570, 2573, 2577, 2590, 2591, 2596, 2598, 2600, 2601, 2605, 2606, 2609,
    2762,
    # Burning Steppes
    7026, 7028, 7041, 7044, 7045, 7046, 7047, 7048, 7049, 8976, 9776, 9778, 10078, 14388,
    # The Hinterlands
    2640, 2642, 2654, 4467, 7995, 7996, 8636, 10802,
    # Searing Gorge
    5839, 5858, 5860, 5862, 8444, 14621,
    # Tirisfal Glades
    1507, 1522, 1523, 1540, 1544, 1660, 1664, 1910, 1911, 4280, 4284, 4285, 10356, 10358,
    # Silverpine Forest
    1768, 1773, 1868, 1908, 1909, 1940, 1947, 1956, 1957, 1958, 1973, 2283, 6570, 12431, 12432,
    # Eastern Plaguelands
    8521, 8526, 8528, 9447, 9449, 9450, 9451, 9452, 10823, 10827, 11896, 12337,
    # Teldrassil
    2003, 2009, 2012, 2027, 7234, 7235, 14432,
    # Darkshore
    2169, 2170, 2171, 2180, 2181, 2182, 2183, 2184, 2186, 2188, 2191, 2192, 2203, 2205, 2207,
    2212, 2324, 2337, 2338, 2339, 3662, 6788, 6789, 7015, 7016, 10157, 10158, 10160,
    # Shadowfang Keep
    3854, 3866, 3872, 14682,
    # Mulgore
    2951, 2953, 2963, 2964, 2965, 2968, 2979, 5785,
    # Hillsbrad Foothills
    2244, 2368, 2369, 2371, 2373, 2375, 2376, 2428, 7070, 7075,
    # Ashenvale
    3664, 3696, 3711, 3715, 3721, 3722, 3725, 3740, 3745, 3746, 3772, 3773, 3789, 3799, 3801,
    3917, 3922, 3924, 3926, 3987, 4788, 4802, 10559, 10639, 10641, 10642, 10643, 10644, 10647, 11697,
    12474, 12498, 12759,
    # Feralas
    5236, 5240, 5254, 5305, 5317, 5328, 5336, 5343, 5349, 5462, 11443,
    # Felwood
    7093, 7104, 7109, 7111, 7112, 7118, 7132, 9517, 9877,
    # Thousand Needles
    4117, 4119, 4147, 4150, 4151, 12865,
    # Desolace
    4635, 4642, 4651, 4658, 4663, 4665, 4667, 4668, 4676, 4678, 4684, 4705, 4712, 4718, 4719,
    4728, 4729, 5643, 5771, 11559, 11788, 13019,
    # Stonetalon Mountains
    3989, 4003, 4004, 4007, 4013, 4023, 4032, 4036, 4037, 4038, 5930, 11917,
    # Tanaris
    5420, 5481, 8200, 8202, 8667,
    # Un'Goro Crater
    6520,
    # Razorfen Kraul
    4420, 4515, 4516, 4517, 4518, 4519, 4520, 4530, 4532, 4842, 6168,
    # Winterspring
    7439, 7461, 7462, 10197, 10199, 10201, 10202, 10660, 10661, 10662, 10663, 10664, 10738, 10807, 14457,
    # Wailing Caverns
    3840, 5048, 5053, 5055, 5056, 5756,
    # Blackfathom Deeps
    4815, 4820, 4825, 4827, 12902,
    # Gnomeregan
    6226, 6228, 6230,
    # Razorfen Downs
    7345, 7346, 7347, 7353,
    # Scarlet Monastery
    4293, 4297, 4298, 4301, 4302, 4540, 6427, 6488, 6489,
    # Zul'Farrak
    8120, 10080, 10082,
    # Uldaman
    4860, 4863, 7012, 7030, 7290, 7320, 7321, 7397,
    # Silithus
    11729, 11733, 11745, 11882, 11883, 12178, 14454, 14474, 14478, 14479, 15202, 15215,
    # The Temple of Atal'Hakkar
    5228, 5277, 5280, 5283, 5291, 5708, 5712, 5713, 5714, 5715, 5716, 5717, 8384, 8580,
    # The Deadmines
    4416, 4417, 4418,
    # Blackrock Spire
    9045, 9096, 9097, 9098, 9197, 9198, 9199, 9200, 9201, 9217, 9239, 9240, 9241, 9257, 9259,
    9260, 9261, 9262, 9263, 9265, 9266, 9267, 9268, 9269, 9583, 9693, 9716, 9717, 9817, 9818,
    10083, 10316, 10317, 10318, 10319, 10366, 10371, 10374, 10509, 10596, 10814, 10899,
    # Blackrock Depths
    8896, 8899, 8900, 8901, 8902, 8903, 8904, 8907, 8909, 8910, 8911, 8912, 8913, 8983, 9016,
    9017, 9956,
    # Stratholme
    10390, 10393, 10407, 10414, 10416, 10417, 10419, 10420, 10421, 10422, 10423, 10424, 10425, 10426, 10811,
    11032, 11043, 14684, 16101, 16102,
    # Scholomance
    10469, 10476, 10487, 10488, 10491, 10678, 11257, 11551, 11582, 14695, 14861, 16118,
    # Maraudon
    11790, 11791, 11793, 11794, 12207, 12216, 12236, 12237, 12258, 13141, 13601,
    # Ragefire Chasm
    11318, 11319, 11322, 11323, 11324, 11517, 11518, 11519, 11520,
    # Dire Maul
    11451, 11452, 11453, 11454, 11455, 11456, 11457, 11459, 11461, 11462, 11464, 11465, 11467, 11470, 11471,
    11475, 11484, 13036, 13197, 13280, 13285, 14303, 14349, 14398, 14399, 14690, 16097,
}

# AreaTable IDs. Matching the spawn map independently excludes outdoor
# creatures in dungeon entrance caves whose lists carry a dungeon label.
DUNGEONS = {
    33: 209, 36: 1581, 43: 718, 47: 491, 48: 719, 70: 1337, 90: 721, 109: 1477,
    129: 722, 189: 796, 209: 1176, 229: 1583, 230: 1584, 289: 2057, 329: 2017,
    349: 2100, 389: 2437, 429: 2557,
}
ALIASES = {
    "barrens": "the barrens", "redridge": "redridge mountains", "hinterlands": "the hinterlands",
    "ungoro crater": "un'goro crater", "aszhara": "azshara",
}


def candidates(db):
    """Extract patch 1.12 entries with a documented spawn and a named spell list."""
    areas = {(world, name.lower()): zone for world, name, zone in db.execute(
        "SELECT map_id, name, entry FROM area_template WHERE zone_id=0 AND map_id IN (0,1)"
    )}
    spells = dict(db.execute("""
        SELECT s.entry, s.name FROM spell_template s
        WHERE s.build=(SELECT max(build) FROM spell_template WHERE entry=s.entry AND build<=5875)
    """))
    order = {name: i for i, tactic in enumerate(TACTICS) for name in tactic[-1].split("|")}
    mobs = {}
    for entry, name, level, world, source, *ids in db.execute("""
        WITH spawns AS (
            SELECT id, min(map) AS map FROM creature
            WHERE 10 BETWEEN patch_min AND patch_max
            GROUP BY id HAVING min(map)=max(map)
        )
        SELECT c.entry, c.name, c.level_max, p.map, s.name,
               s.spellId_1, s.probability_1, s.spellId_2, s.probability_2,
               s.spellId_3, s.probability_3, s.spellId_4, s.probability_4,
               s.spellId_5, s.probability_5, s.spellId_6, s.probability_6,
               s.spellId_7, s.probability_7, s.spellId_8, s.probability_8
        FROM creature_template c JOIN creature_spells s ON s.entry=c.spell_list_id
        JOIN spawns p ON p.id=c.entry JOIN faction_template f ON f.id=c.faction
        WHERE c.patch=(SELECT max(patch) FROM creature_template WHERE entry=c.entry AND patch<=10)
          AND f.build=(SELECT max(build) FROM faction_template WHERE id=c.faction AND build<=5875)
          AND f.hostile_mask & 1 AND c.npc_flags=0
    """):
        area, _, label = source.partition(" - ")
        if label.split(" (Post-")[0] != name:
            continue
        area = ALIASES.get(area.lower(), area.lower())
        zone = DUNGEONS.get(world) or areas.get((world, area))
        if not zone:
            continue
        known = {sid for sid, chance in zip(ids[::2], ids[1::2]) if chance > 0 and spells.get(sid) in order}
        if known:
            rows = sorted((order[spells[sid]], sid, spells[sid]) for sid in known)
            mobs[entry] = (zone, level, name, rows)
    return mobs


HEAD = """-- Classic reference, generated by tools/Atlas180/build.py from selected
-- VMaNGOS a69907e facts and original tactics. See docs/SinisterTempo/ATLAS-18.md.
-- These are possible abilities only. Apex separately requires a public cast
-- ID and a future end time. No pull, aura, cast timer or immunity is created.
local _,ns=...
local entries,abilities={},{}
local function tactic(role,phase,priority,warning,hint)
    return function(name,...)
        for _,id in ipairs({...}) do
            abilities[id]={id=id,warning=name.." · "..warning,phase=phase,priority=priority}
            entries[id]={name=name,role=role,hint=hint}
        end
    end
end
local zone
-- Only these healers have a reviewed secondary Lightning Bolt rank.
-- No interrupt is reserved here. Foresight checks live evidence separately.
local secondary={}
for _,id in ipairs({SECONDARY_IDS}) do secondary[id]=true end
local bolt={id=9532,warning="Lightning Bolt · watch for a heal"}
local function add(id,name,boss,hint,...)
    if ns.enemyProfiles[id] then return end
    local first=entries[(...)]
    hint=hint or first.hint
    local casts={}
    for _,sid in ipairs({...}) do casts[sid]=abilities[sid] end
    if secondary[id] and casts[9532] then casts[9532]=bolt end
    ns.enemyProfiles[id]={id=id,name=name,zone=zone,ordinary=not boss,
        role=boss and "boss" or first.role,strength=first.name,hint=hint,
        counter=hint,spells=casts}
end

-- Shared spell rows are read-only. Every creature has its own explicit ID set.
local register"""


def lua(value):
    return "nil" if value is None else dumps(value, ensure_ascii=False)


def render(db):
    mobs = candidates(db)
    missing = (PICKS - mobs.keys()) | ((BOSSES | FEATURED.keys() | SECONDARY_BOLT) - PICKS)
    if missing:
        raise ValueError(f"Missing reviewed NPCs: {sorted(missing)}")
    areas = dict(db.execute("SELECT entry, name FROM area_template"))
    grouped = defaultdict(set)
    zones = defaultdict(list)
    pairs = 0
    for entry in sorted(PICKS):
        area, level, name, rows = mobs[entry]
        ids = []
        for order, sid, spell in rows:
            grouped[order, spell].add(sid)
            ids.append(str(sid))
        if entry in SECONDARY_BOLT:
            if "9532" not in ids or not any(TACTICS[i][2] == "heal" for i, _, _ in rows):
                raise ValueError(f"Missing reviewed Lightning Bolt / heal combination: {entry}")
        pairs += len(ids)
        featured, hint = FEATURED.get(entry, (None, None))
        if featured:
            ids.remove(str(featured))
            ids.insert(0, str(featured))
        arg = "true" if entry in BOSSES else "false"
        zones[area].append((level, entry, f"add({entry},{lua(name)},{arg},{lua(hint)},{','.join(ids)})"))

    out = [HEAD.replace("SECONDARY_IDS", ",".join(map(str, sorted(SECONDARY_BOLT))))]
    prev = None
    for (order, spell), ids in sorted(grouped.items()):
        if order != prev:
            args = ",".join(map(lua, TACTICS[order][:-1]))
            out.append(f"register=tactic({args})")
            prev = order
        out.append(f"register({lua(spell)},{','.join(map(str, sorted(ids)))})")
    for zone, records in sorted(zones.items()):
        out.extend(["", f"zone={zone} -- {areas[zone]}"])
        out.extend(row for _, _, row in sorted(records))
    print(f"{len(PICKS)} NPCs, {len(BOSSES)} bosses, {pairs} NPC/spell pairs, {len(zones)} areas")
    return "\n".join(out) + "\n"


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path, help="Extracted VMaNGOS mangos.sqlite")
    parser.add_argument("--write", action="store_true", help="Regenerate Atlas.lua instead of comparing")
    args = parser.parse_args()
    digest = sha256()
    with args.snapshot.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    if digest.hexdigest() != SHA256:
        parser.error("Unexpected database. See ATLAS-18.md for the pinned source.")
    db = sqlite3.connect(args.snapshot.resolve().as_uri() + "?mode=ro&immutable=1", uri=True)
    try:
        result = render(db)
    finally:
        db.close()
    if args.write:
        ATLAS.write_bytes(result.encode("utf-8"))
    elif result != ATLAS.read_text(encoding="utf-8"):
        raise SystemExit("Atlas.lua differs from the reviewed database selection.")


if __name__ == "__main__":
    main()

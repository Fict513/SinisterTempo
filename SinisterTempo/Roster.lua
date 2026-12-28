-- Creature IDs index context reminders. Only observed spells with explicit
-- expiry can elevate one of these reminders to a mechanic warning.
local _,ns=...
ns.roster={
    [10478]={name="Splintered Skeleton",zone=2057,role="pack",hint="Stay on the marked target during the pull"},
    [10480]={name="Unstable Corpse",zone=2057,role="pack",hint="Check the next group of enemies before changing targets"},
    [10481]={name="Reanimated Corpse",zone=2057,role="pack",hint="Wait for grouped enemies before cleaving"},
    [10485]={name="Risen Aberration",zone=2057,role="tank",hint="Attack from behind when positioning allows"},
    [10486]={name="Risen Warrior",zone=2057,role="melee",hint="Wait for the tank before entering melee"},
    [5256]={name="Atal'ai Warrior",zone=1477,role="melee",hint="Wait for the tank before entering melee"},
    [5259]={name="Atal'ai Witch Doctor",zone=1477,role="healer",hint="Stop a confirmed heal before switching"},
    [5263]={name="Mummified Atal'ai",zone=1477,role="melee",hint="Use a finisher before changing targets"},
    [5267]={name="Unliving Atal'ai",zone=1477,role="pack",hint="Check crowd control before Blade Flurry"},
    [5269]={name="Atal'ai Priest",zone=1477,role="healer",hint="Keep Kick ready for a healing cast"},
    [5270]={name="Atal'ai Corpse Eater",zone=1477,role="pack",hint="Stay on the marked target during the pull"},
    [5271]={name="Atal'ai Deathwalker",zone=1477,role="caster",hint="Close the gap and watch the cast bar"},
    [5273]={name="Atal'ai High Priest",zone=1477,role="healer",hint="Coordinate heal interrupts with the group"},
    [598]={name="Defias Miner",zone=1581,role="pack",hint="Check the next group of enemies before changing targets"},
    [622]={name="Goblin Engineer",zone=1581,role="ranged",hint="Bring ranged enemies into the tank’s line"},
    [634]={name="Defias Overseer",zone=1581,role="tank",hint="Hold burst if the target turns toward you"},
    [636]={name="Defias Blackguard",zone=1581,role="melee",hint="Check remaining health before refreshing Slice"},
    [641]={name="Goblin Woodcarver",zone=1581,role="melee",hint="Stay behind the tank’s target"},
    [657]={name="Defias Pirate",zone=1581,role="melee",hint="Check aggro before committing burst"},
    [1725]={name="Defias Watchman",zone=1581,role="patrol",hint="Check nearby enemies before closing the gap"},
    [1729]={name="Defias Evoker",zone=1581,role="caster",hint="Check Kick range before spending Energy"},
    [1731]={name="Goblin Craftsman",zone=1581,role="ranged",hint="Check melee range before a builder"},
    [1732]={name="Defias Squallshaper",zone=1581,role="caster",hint="Cover priority casts before burst"},
    [8889]={name="Anvilrage Overseer",zone=1584,role="tank",hint="Attack from behind when positioning allows"},
    [8890]={name="Anvilrage Warden",zone=1584,role="tank",hint="Check incoming damage before another builder"},
    [8891]={name="Anvilrage Guardsman",zone=1584,role="tank",hint="Let the tank build threat before cooldowns"},
    [8892]={name="Anvilrage Footman",zone=1584,role="melee",hint="Wait for the tank before entering melee"},
    [8893]={name="Anvilrage Soldier",zone=1584,role="melee",hint="Use a finisher before changing targets"},
    [8894]={name="Anvilrage Medic",zone=1584,role="healer",hint="Watch for a heal and plan a backup Kick"},
    [8895]={name="Anvilrage Officer",zone=1584,role="patrol",hint="Avoid moving past the tank for this target"},
    [8897]={name="Doomforge Craftsman",zone=1584,role="melee",hint="Check remaining health before refreshing Slice"},
    [8898]={name="Anvilrage Marshal",zone=1584,role="tank",hint="Hold burst if the target turns toward you"},
    [10381]={name="Ravaged Cadaver",zone=2017,role="pack",hint="Wait for grouped enemies before cleaving"},
    [10382]={name="Mangled Cadaver",zone=2017,role="pack",hint="Watch the number of active attackers"},
    [10391]={name="Skeletal Berserker",zone=2017,role="melee",hint="Stay behind the tank’s target"},
    [10398]={name="Thuzadin Shadowcaster",zone=2017,role="caster",hint="Check line of sight before an interrupt"},
    [10399]={name="Thuzadin Acolyte",zone=2017,role="healer",hint="Stop a confirmed heal before switching"},
    [10400]={name="Thuzadin Necromancer",zone=2017,role="caster",hint="Keep Energy available for a dangerous cast"},
    [10405]={name="Plague Ghoul",zone=2017,role="pack",hint="Check crowd control before Blade Flurry"},
    [10406]={name="Ghoul Ravener",zone=2017,role="melee",hint="Check aggro before committing burst"},
    [10408]={name="Rockwing Gargoyle",zone=2017,role="patrol",hint="Watch the pull boundary before switching"},
    [10470]={name="Scholomance Neophyte",zone=2057,role="caster",hint="Close the gap and watch the cast bar"},
    [10471]={name="Scholomance Acolyte",zone=2057,role="healer",hint="Keep Kick ready for a healing cast"},
    [10472]={name="Scholomance Occultist",zone=2057,role="caster",hint="Check Kick range before spending Energy"},
    [10477]={name="Scholomance Necromancer",zone=2057,role="caster",hint="Cover priority casts before burst"},
    [6223]={name="Leprous Defender",zone=721,role="tank",hint="Check incoming damage before another builder"},
    [6224]={name="Leprous Machinesmith",zone=721,role="caster",hint="Check line of sight before an interrupt"},
    [7328]={name="Withered Reaver",zone=722,role="melee",hint="Check remaining health before refreshing Slice"},
    [7329]={name="Withered Quilguard",zone=722,role="tank",hint="Let the tank build threat before cooldowns"},
    [7332]={name="Withered Spearhide",zone=722,role="ranged",hint="Bring ranged enemies into the tank’s line"},
    [7333]={name="Withered Battle Boar",zone=722,role="pack",hint="Check crowd control before Blade Flurry"},
    [7335]={name="Death's Head Geomancer",zone=722,role="caster",hint="Keep Energy available for a dangerous cast"},
    [7337]={name="Death's Head Necromancer",zone=722,role="caster",hint="Close the gap and watch the cast bar"},
    [7341]={name="Skeletal Frostweaver",zone=722,role="caster",hint="Check Kick range before spending Energy"},
    [7342]={name="Skeletal Summoner",zone=722,role="caster",hint="Cover priority casts before burst"},
    [7343]={name="Splinterbone Skeleton",zone=722,role="pack",hint="Stay on the marked target during the pull"},
    [4286]={name="Scarlet Soldier",zone=796,role="melee",hint="Stay behind the tank’s target"},
    [4287]={name="Scarlet Gallant",zone=796,role="melee",hint="Check aggro before committing burst"},
    [4288]={name="Scarlet Beastmaster",zone=796,role="pack",hint="Check the next group of enemies before changing targets"},
    [4289]={name="Scarlet Evoker",zone=796,role="caster",hint="Check line of sight before an interrupt"},
    [4290]={name="Scarlet Guardsman",zone=796,role="tank",hint="Hold burst if the target turns toward you"},
    [4291]={name="Scarlet Diviner",zone=796,role="caster",hint="Keep Energy available for a dangerous cast"},
    [4292]={name="Scarlet Protector",zone=796,role="healer",hint="Stop a confirmed heal before switching"},
    [4294]={name="Scarlet Sorcerer",zone=796,role="caster",hint="Close the gap and watch the cast bar"},
    [4295]={name="Scarlet Myrmidon",zone=796,role="melee",hint="Wait for the tank before entering melee"},
    [4296]={name="Scarlet Adept",zone=796,role="healer",hint="Keep Kick ready for a healing cast"},
    [5648]={name="Sandfury Shadowcaster",zone=1176,role="caster",hint="Check Kick range before spending Energy"},
    [5649]={name="Sandfury Blood Drinker",zone=1176,role="melee",hint="Use a finisher before changing targets"},
    [5650]={name="Sandfury Witch Doctor",zone=1176,role="healer",hint="Coordinate heal interrupts with the group"},
    [7246]={name="Sandfury Shadowhunter",zone=1176,role="ranged",hint="Check melee range before a builder"},
    [7247]={name="Sandfury Soul Eater",zone=1176,role="caster",hint="Cover priority casts before burst"},
    [7268]={name="Sandfury Guardian",zone=1176,role="tank",hint="Attack from behind when positioning allows"},
    [7274]={name="Sandfury Executioner",zone=1176,role="melee",hint="Check remaining health before refreshing Slice"},
    [7797]={name="Ruuzlu",zone=1176,role="tank",hint="Check incoming damage before another builder"},
    [8095]={name="Sul'lithuz Sandcrawler",zone=1176,role="pack",hint="Wait for grouped enemies before cleaving"},
    [4847]={name="Shadowforge Relic Hunter",zone=1337,role="ranged",hint="Avoid chasing into more enemies"},
    [4848]={name="Shadowforge Darkcaster",zone=1337,role="caster",hint="Check line of sight before an interrupt"},
    [4849]={name="Shadowforge Archaeologist",zone=1337,role="patrol",hint="Avoid moving past the tank for this target"},
    [4850]={name="Stonevault Cave Lurker",zone=1337,role="patrol",hint="Watch the pull boundary before switching"},
    [4851]={name="Stonevault Rockchewer",zone=1337,role="melee",hint="Stay behind the tank’s target"},
    [4852]={name="Stonevault Oracle",zone=1337,role="healer",hint="Watch for a heal and plan a backup Kick"},
    [4853]={name="Stonevault Geomancer",zone=1337,role="caster",hint="Keep Energy available for a dangerous cast"},
    [4855]={name="Stonevault Brawler",zone=1337,role="melee",hint="Check aggro before committing burst"},
    [4857]={name="Stone Keeper",zone=1337,role="tank",hint="Let the tank build threat before cooldowns"},
    [5226]={name="Murk Worm",zone=1477,role="pack",hint="Watch the number of active attackers"},
    [3853]={name="Shadowfang Moonwalker",zone=209,role="melee",hint="Stay behind the tank’s target"},
    [3855]={name="Shadowfang Darksoul",zone=209,role="caster",hint="Close the gap and watch the cast bar"},
    [3857]={name="Shadowfang Glutton",zone=209,role="melee",hint="Check aggro before committing burst"},
    [3861]={name="Bleak Worg",zone=209,role="pack",hint="Check crowd control before Blade Flurry"},
    [3862]={name="Slavering Worg",zone=209,role="pack",hint="Stay on the marked target during the pull"},
    [3863]={name="Lupine Horror",zone=209,role="pack",hint="Check the next group of enemies before changing targets"},
    [3873]={name="Tormented Officer",zone=209,role="tank",hint="Let the tank build threat before cooldowns"},
    [3875]={name="Haunted Servitor",zone=209,role="melee",hint="Wait for the tank before entering melee"},
    [3877]={name="Wailing Guardsman",zone=209,role="tank",hint="Hold burst if the target turns toward you"},
    [4427]={name="Ward Guardian",zone=491,role="tank",hint="Attack from behind when positioning allows"},
    [4435]={name="Razorfen Warrior",zone=491,role="melee",hint="Use a finisher before changing targets"},
    [4436]={name="Razorfen Quilguard",zone=491,role="tank",hint="Check incoming damage before another builder"},
    [4437]={name="Razorfen Warden",zone=491,role="tank",hint="Let the tank build threat before cooldowns"},
    [4438]={name="Razorfen Spearhide",zone=491,role="ranged",hint="Bring ranged enemies into the tank’s line"},
    [4440]={name="Razorfen Totemic",zone=491,role="caster",hint="Check Kick range before spending Energy"},
    [4442]={name="Razorfen Defender",zone=491,role="tank",hint="Hold burst if the target turns toward you"},
    [4512]={name="Rotting Agam'ar",zone=491,role="pack",hint="Wait for grouped enemies before cleaving"},
    [4514]={name="Raging Agam'ar",zone=491,role="pack",hint="Watch the number of active attackers"},
    [1706]={name="Defias Prisoner",zone=717,role="pack",hint="Check crowd control before Blade Flurry"},
    [1707]={name="Defias Captive",zone=717,role="pack",hint="Stay on the marked target during the pull"},
    [1708]={name="Defias Inmate",zone=717,role="melee",hint="Check remaining health before refreshing Slice"},
    [1711]={name="Defias Convict",zone=717,role="melee",hint="Stay behind the tank’s target"},
    [1715]={name="Defias Insurgent",zone=717,role="patrol",hint="Watch the pull boundary before switching"},
    [1720]={name="Bruegal Ironknuckle",zone=717,role="tank",hint="Attack from behind when positioning allows"},
    [4799]={name="Fallenroot Hellcaller",zone=719,role="caster",hint="Cover priority casts before burst"},
    [4805]={name="Blackfathom Sea Witch",zone=719,role="caster",hint="Check line of sight before an interrupt"},
    [4807]={name="Blackfathom Myrmidon",zone=719,role="melee",hint="Check aggro before committing burst"},
    [4809]={name="Twilight Acolyte",zone=719,role="healer",hint="Watch for a heal and plan a backup Kick"},
    [4810]={name="Twilight Reaver",zone=719,role="melee",hint="Wait for the tank before entering melee"},
    [4811]={name="Twilight Aquamancer",zone=719,role="caster",hint="Keep Energy available for a dangerous cast"},
    [4812]={name="Twilight Loreseeker",zone=719,role="caster",hint="Close the gap and watch the cast bar"},
    [4813]={name="Twilight Shadowmage",zone=719,role="caster",hint="Check Kick range before spending Energy"},
    [4814]={name="Twilight Elementalist",zone=719,role="caster",hint="Cover priority casts before burst"},
    [6206]={name="Caverndeep Burrower",zone=721,role="pack",hint="Check the next group of enemies before changing targets"},
    [6207]={name="Caverndeep Ambusher",zone=721,role="patrol",hint="Check nearby enemies before closing the gap"},
    [6211]={name="Caverndeep Reaver",zone=721,role="melee",hint="Use a finisher before changing targets"},
    [6212]={name="Dark Iron Agent",zone=721,role="ranged",hint="Check melee range before a builder"},
    [6218]={name="Irradiated Slime",zone=721,role="pack",hint="Wait for grouped enemies before cleaving"},
    [6219]={name="Corrosive Lurker",zone=721,role="pack",hint="Watch the number of active attackers"},
    [6222]={name="Leprous Technician",zone=721,role="ranged",hint="Avoid chasing into more enemies"},
    [14517]={name="High Priestess Jeklik",hint="Check bat control and save Kick for a heal",spell=23954,warning="Great Heal · check Kick",priority="heal"},
    [14507]={name="High Priest Venoxis",hint="Stay clear of the venom cloud"},
    [14510]={name="High Priestess Mar'li",hint="Check spider adds before cleaving",spell=23953,warning="Mind Flay · check cast",priority="control"},
    [14509]={name="High Priest Thekal",hint="Follow the kill order and check for healing"},
    [14515]={name="High Priestess Arlokk",hint="Disengage during the vanish and watch prowlers"},
    [11382]={name="Bloodlord Mandokir",hint="Stop attacking when assigned to hold"},
    [11380]={name="Jin'do the Hexxer",hint="Prioritize assigned totems and shades"},
    [14834]={name="Hakkar",hint="Check your position before the siphon"},
    [15114]={name="Gahz'ranka",hint="Recheck threat after being launched"},
    [15082]={name="Gri'lek",hint="Leave space for the earthquake"},
    [15083]={name="Hazza'rah",hint="Check for sleep and nearby illusions"},
    [15084]={name="Renataki",hint="Watch the reappearance before spending burst"},
    [15085]={name="Wushoolay",hint="Move clear of lightning clouds"},
    [14988]={name="Ohgan",hint="Check the assigned raptor kill timing"},
    [15348]={name="Kurinnaxx",hint="Step out of sand traps"},
    [15341]={name="General Rajaxx",hint="Keep Energy available between waves"},
    [15340]={name="Moam",hint="Check the mana drain phase with your group"},
    [15370]={name="Buru the Gorger",hint="Move away from the egg if targeted"},
    [15369]={name="Ayamiss the Hunter",hint="Save burst for a reachable target"},
    [15339]={name="Ossirian the Unscarred",hint="Wait for the crystal vulnerability"},
    [15392]={name="Captain Tuubid",hint="Check the marked wave leader"},
    [15391]={name="Captain Qeez",hint="Keep cleave away from controlled enemies"},
    [15389]={name="Captain Drenn",hint="Watch your tank during the wave"},
    [15390]={name="Captain Xurrem",hint="Recheck threat when the wave arrives"},
    [15263]={name="The Prophet Skeram",hint="Confirm the real target after a split"},
    [15516]={name="Battleguard Sartura",hint="Step out during Whirlwind",spell=26083,warning="Whirlwind · move clear"},
    [15510]={name="Fankriss the Unyielding",hint="Watch for incoming worms and check threat"},
    [15509]={name="Princess Huhuran",hint="Follow the assigned soak position"},
    [15276]={name="Emperor Vek'lor",hint="Switch to the assigned physical target"},
    [15275]={name="Emperor Vek'nilash",hint="Check the tank after each teleport"},
    [15517]={name="Ouro",hint="Watch for the sweep and burrow"},
    [15727]={name="C'Thun",hint="Wait for the weakened phase before burst"},
    [15511]={name="Lord Kri",hint="Leave the poison cloud on death"},
    [15543]={name="Princess Yauj",hint="Reserve Kick for a heal"},
    [15544]={name="Vem",hint="Recheck the kill order before using cleave"},
    [15299]={name="Viscidus",hint="Follow the frost and shatter calls"},
    [15589]={name="Eye of C'Thun",hint="Spread out and follow the beam direction",spell=26029,warning="Dark Glare · move clear"},
    [15956]={name="Anub'Rekhan",hint="Stay clear of the swarm"},
    [15953]={name="Grand Widow Faerlina",hint="Check the frenzy assignment before burst"},
    [15952]={name="Maexxna",hint="Prepare to disengage before the web",spell=29484,warning="Web Spray · check health"},
    [15954]={name="Noth the Plaguebringer",hint="Watch for the curse and balcony transition",spell=29213,warning="Curse · check dispel"},
    [15936]={name="Heigan the Unclean",hint="Follow the safe floor pattern"},
    [16011]={name="Loatheb",hint="Track your assigned spore group"},
    [16061]={name="Instructor Razuvious",hint="Check controlled understudies before burst"},
    [16060]={name="Gothik the Harvester",hint="Stay on the assigned side of the gate"},
    [16062]={name="Highlord Mograine",hint="Switch corners at your assigned mark count"},
    [16063]={name="Sir Zeliek",hint="Spread out and check the mark count"},
    [16064]={name="Thane Korth'azz",hint="Stay in your assigned Meteor group",spell=28884,warning="Meteor · check group"},
    [16065]={name="Lady Blaumeux",hint="Move out of the void zone",spell=28863,warning="Void Zone · move clear"},
    [16028]={name="Patchwerk",hint="Keep threat below the assigned soak tanks"},
    [15931]={name="Grobbulus",hint="Take the injection away from the group",spell=28169,warning="Injection · check target"},
    [15932]={name="Gluth",hint="Save burst for the Decimate transition",spell=28374,warning="Decimate · check adds"},
    [15928]={name="Thaddius",hint="Move to your assigned polarity side"},
    [15989]={name="Sapphiron",hint="Find cover before Frost Breath",spell=28524,warning="Breath · seek cover"},
    [15990]={name="Kel'Thuzad",hint="Spread out and leave shadow fissures",spell=28478,warning="Frostbolt · check Kick",priority="danger"},
    [16168]={name="Stoneskin Gargoyle",hint="Save burst for the low-health regeneration"},
    [12435]={name="Razorgore the Untamed",hint="Use the assigned add lane while eggs remain"},
    [14601]={name="Ebonroc",hint="Check threat when the tank is marked",spell=23340,warning="Shadow · check threat"},
    [11981]={name="Flamegor",hint="Watch for Frenzy and verify threat",spell=23342,warning="Frenzy · check threat"},
    [11658]={name="Molten Giant",hint="Allow the first tank to establish threat"},
    [11659]={name="Molten Destroyer",hint="Recheck threat after knockback"},
    [11661]={name="Flamewaker",hint="Follow the raid leader's kill order"},
    [11662]={name="Flamewaker Priest",hint="Hold Kick for a heal",spell=19775,warning="Dark Mending · check Kick",priority="heal"},
    [11663]={name="Flamewaker Healer",hint="Check crowd control before stopping a heal"},
    [11664]={name="Flamewaker Elite",hint="Keep Blade Flurry away from controlled adds"},
    [11665]={name="Lava Annihilator",hint="Recheck the current target after a switch"},
    [11666]={name="Firewalker",hint="Move clear of the incoming fire"},
    [11667]={name="Flameguard",hint="Check fire exposure before staying in melee"},
    [11668]={name="Firelord",hint="Switch to the assigned spawn"},
    [11671]={name="Core Hound",hint="Watch for the assigned dispel"},
    [11672]={name="Core Rager",hint="Stay on the assigned target near Golemagg"},
    [11673]={name="Ancient Core Hound",hint="Give the enemies room to turn"},
    [12119]={name="Flamewaker Protector",hint="Check mind control before using cleave"},
    [12143]={name="Son of Flame",hint="Move to the assigned add lane"},
    [12101]={name="Lava Surger",hint="Keep your back away from lava"},
    [9024]={name="Pyromancer Loregrain",hint="Stay clear of fire and check the patrol"},
    [9025]={name="Lord Roccor",hint="Check aggro before the opening burst"},
    [9027]={name="Gorosh the Dervish",hint="Leave melee range during Whirlwind"},
    [9028]={name="Grizzle",hint="Give the tank room during knockback"},
    [9029]={name="Eviscerator",hint="Watch your health as the duel wears on"},
    [9030]={name="Ok'thor the Breaker",hint="Keep a clear route out of the arcane blast"},
    [9031]={name="Anub'shiah",hint="Check curses before pushing damage"},
    [9032]={name="Hedrum the Creeper",hint="Disengage early if the web holds you"},
    [9033]={name="General Angerforge",hint="Save cleave for the reinforcements"},
    [9041]={name="Warder Stilgiss",hint="Check Verek before opening on the caster"},
    [9056]={name="Fineous Darkvire",hint="Keep track of the nearby workers"},
    [9156]={name="Ambassador Flamelash",hint="Help intercept spirits before they reach him"},
    [9499]={name="Plugger Spazzring",hint="Clear a path out of the bar before pulling"},
    [9502]={name="Phalanx",hint="Keep your back to a safe wall"},
    [9537]={name="Hurley Blackbreath",hint="Mark the intended target before cleaving"},
    [9938]={name="Magmus",hint="Check statue fire before moving to the flank"},
    [11486]={name="Prince Tortheldrin",hint="Recheck threat after a knockback"},
    [11487]={name="Magister Kalendris",hint="Keep a defensive ready for the shadow phase"},
    [11488]={name="Illyanna Ravenoak",hint="Check the bear before using cleave"},
    [11489]={name="Tendris Warpwood",hint="Save Sprint for a clean exit from roots"},
    [11490]={name="Zevrim Thornhoof",hint="Watch the sacrificed ally and your health"},
    [11492]={name="Alzzin the Wildshaper",hint="Check incoming adds before cleaving"},
    [11496]={name="Immol'thar",hint="Watch for eyes while you stay on the flank"},
    [11501]={name="King Gordok",hint="Check the tribute plan before hitting Cho'Rush"},
    [14324]={name="Cho'Rush the Observer",hint="Reserve Kick for a confirmed heal"},
    [14327]={name="Lethtendris",hint="Separate the imp from controlled targets"},
    [11583]={name="Nefarian",hint="Watch the Rogue class call and your facing",spell=22667,warning="Shadow Command · check control"},
    [11983]={name="Firemaw",hint="Drop exposed stacks behind cover as assigned",spell=23341,warning="Flame Buffet · check stacks"},
    [12017]={name="Broodlord Lashlayer",hint="Recheck tank threat before burst",spell=16856,warning="Mortal Strike · watch tank"},
    [12018]={name="Majordomo Executus",hint="Respect the assigned add and crowd control"},
    [13020]={name="Vaelastrasz the Corrupt",hint="Move out if marked with Burning Adrenaline",spell=18173,warning="Adrenaline · check target"},
    [14020]={name="Chromaggus",hint="Use the corner to avoid exposed breaths",spell=23342,warning="Frenzy · check dispel"},
    [9196]={name="Highlord Omokk",hint="Watch threat after the tank is knocked away"},
    [9237]={name="War Master Voone",hint="Keep behind the target and away from cleave"},
    [9736]={name="Quartermaster Zigris",hint="Keep a clear path back to the group"},
    [9816]={name="Pyroguard Emberseer",hint="Allow room to move away from fire"},
    [10268]={name="Gizrul the Slavener",hint="Keep a defensive ready after Halycon"},
    [10339]={name="Gyth",hint="Stay clear of the frontal breath"},
    [10429]={name="Warchief Rend Blackhand",hint="Check the tank swap as Rend dismounts"},
    [10430]={name="The Beast",hint="Avoid the front and check nearby fire"},
    [10435]={name="Magistrate Barthilas",hint="Keep other enemies away from your back"},
    [10436]={name="Baroness Anastari",hint="Check for possession before using cleave"},
    [10437]={name="Nerub'enkan",hint="Check the scarabs and healer threat"},
    [10438]={name="Maleki the Pallid",hint="Save Kick for the marked cast"},
    [10439]={name="Ramstein the Gorger",hint="Leave room for the wave after the kill"},
    [10502]={name="Lady Illucia Barov",hint="Pause cleave during control effects"},
    [10503]={name="Jandice Barov",hint="Confirm the real target before spending burst"},
    [10504]={name="Lord Alexei Barov",hint="Check the guards before cleaving"},
    [10505]={name="Instructor Malicia",hint="Reserve Kick for a confirmed heal"},
    [11622]={name="Rattlegore",hint="Pull away from the remaining bone piles"},
    [646]={name="Mr. Smite",hint="Recheck the tank after Smite Stomp",spell=6432,warning="Stomp · recheck threat"},
    [1663]={name="Dextren Ward",hint="Keep an escape path clear for fear"},
    [1696]={name="Targorr the Dread",hint="Watch your threat on the opening swings"},
    [1716]={name="Bazil Thredd",hint="Check both guards before burst"},
    [3653]={name="Kresh",hint="Allow extra time against the shell"},
    [3674]={name="Skum",hint="Watch nearby allies for lightning"},
    [3886]={name="Razorclaw the Butcher",hint="Leave room to disengage in the corridor"},
    [3914]={name="Rethilgore",hint="Check your group before pushing past the cells"},
    [3927]={name="Wolf Master Nandos",hint="Check the wolves before cleaving"},
    [3974]={name="Houndmaster Loksey",hint="Confirm hound control before Blade Flurry"},
    [3983]={name="Interrogator Vishas",hint="Save defenses for the final stretch"},
    [4274]={name="Fenrus the Devourer",hint="Watch the room after the kill"},
    [4424]={name="Aggem Thorncurse",hint="Check for a second attacker"},
    [4428]={name="Death Speaker Jargba",hint="Watch the group for mind control"},
    [4542]={name="High Inquisitor Fairbanks",hint="Check for a heal before spending"},
    [4854]={name="Grimlok",hint="Confirm control on the escort"},
    [4887]={name="Ghamoo-ra",hint="Watch the tank during heavy hits"},
    [5710]={name="Jammal'an the Prophet",hint="Pause cleave if an ally turns hostile"},
    [5711]={name="Ogom the Wretched",hint="Coordinate interrupts with the tank"},
    [5719]={name="Morphaz",hint="Stay clear of the front and tail"},
    [5720]={name="Weaver",hint="Check the other dragon before burst"},
    [5721]={name="Dreamscythe",hint="Keep room to reposition after a knockback"},
    [5722]={name="Hazzas",hint="Check the flank before rejoining melee"},
    [6229]={name="Crowd Pummeler 9-60",hint="Allow space for a knockback",spell=10887,warning="Pummel · mind the edge"},
    [6235]={name="Electrocutioner 6000",hint="Check spacing during lightning"},
    [6243]={name="Gelihast",hint="Watch melee range after a net"},
    [6490]={name="Azshir the Sleepless",hint="Clear space before the pull"},
    [6906]={name="Baelog",hint="Follow the group kill order"},
    [6907]={name="Eric \"The Swift\"",hint="Check who has threat after a rush"},
    [6908]={name="Olaf",hint="Stand behind the shield"},
    [6910]={name="Revelosh",hint="Check nearby enemies before opening"},
    [7023]={name="Obsidian Sentinel",hint="Recheck adds before committing"},
    [7206]={name="Ancient Stone Keeper",hint="Keep an exit clear near the statues"},
    [7228]={name="Ironaya",hint="Check threat after a stun"},
    [7271]={name="Witch Doctor Zum'rah",hint="Watch the graves for adds"},
    [7272]={name="Theka the Martyr",hint="Recheck damage before using a finisher"},
    [7275]={name="Shadowpriest Sezz'ziz",hint="Reserve Kick for the heal"},
    [7291]={name="Galgann Firehammer",hint="Check nearby enemies before cleave"},
    [7354]={name="Ragglesnout",hint="Watch allies for control"},
    [7355]={name="Tuten'kash",hint="Allow time to recover from a web"},
    [7356]={name="Plaguemaw the Rotting",hint="Watch group health before committing"},
    [7357]={name="Mordresh Fire Eye",hint="Close in after the tank has threat"},
    [7795]={name="Hydromancer Velratha",hint="Check for a heal before using Kick"},
    [8127]={name="Antu'sul",hint="Check the hatchlings before burst"},
    [8443]={name="Avatar of Hakkar",hint="Keep clear of the head and tail"},
    [8567]={name="Glutton",hint="Watch your health during the last stretch"},
    [10440]={name="Baron Rivendare",hint="Check skeletons before returning to the boss"},
    [10508]={name="Ras Frostwhisper",hint="Check group health during frost damage"},
    [11982]={name="Magmadar",hint="Prepare for fear and check Frenzy",spell=19451,warning="Frenzy · check defenses"},
    [12098]={name="Sulfuron Harbinger",hint="Assign interrupts on the priests"},
    [12118]={name="Lucifron",hint="Watch for the curse before spending",spell=19702,warning="Doom · check health"},
    [12201]={name="Princess Theradras",hint="Leave room to move during knockbacks"},
    [12259]={name="Gehennas",hint="Move out of Rain of Fire",spell=19717,warning="Rain of Fire · move clear"},
    [12264]={name="Shazzrah",hint="Recheck aggro after each teleport"},
    [13282]={name="Noxxion",hint="Save cleave for the split"},
    [639]={name="VanCleef",hint="Watch the adds before spending burst"},
    [642]={name="Sneed's Shredder",hint="Save Energy for Sneed after the shredder"},
    [643]={name="Sneed",hint="Recheck your target after the shredder"},
    [644]={name="Rhahk'Zor",hint="Watch threat on heavy melee hits"},
    [645]={name="Cookie",hint="Finish runners before they reach other enemies"},
    [647]={name="Greenskin",hint="Check the guards before Blade Flurry"},
    [1763]={name="Gilnid",hint="Avoid cleaving a controlled guard"},
    [1666]={name="Kam Deepfury",hint="Keep room to move after a knockback"},
    [1717]={name="Hamhock",hint="Look for an interruptible cast"},
    [4275]={name="Arugal",hint="Close the gap after a teleport"},
    [4278]={name="Springvale",hint="Reserve Kick for Holy Light"},
    [4279]={name="Odo",hint="Watch incoming damage during enrage"},
    [3887]={name="Silverlaine",hint="Check healing pressure under the curse"},
    [3671]={name="Anacondra",hint="Keep Kick available for a heal"},
    [3669]={name="Cobrahn",hint="Watch for a change of form"},
    [3670]={name="Pythas",hint="Watch for heals after a stun"},
    [3673]={name="Serpentis",hint="Reserve Kick for a heal"},
    [3654]={name="Mutanus",hint="Check allies before cleaving"},
    [4829]={name="Aku'mai",hint="Wait for tank threat before burst"},
    [4831]={name="Sarevess",hint="Check melee range after a root"},
    [4832]={name="Kelris",hint="Watch for Sleep on the healer"},
    [7800]={name="Thermaplugg",hint="Check the bomb lanes before committing"},
    [7361]={name="Grubbis",hint="Confirm both targets before cleaving"},
    [7079]={name="Viscous Fallout",hint="Watch poison pressure"},
    [4421]={name="Charlga",hint="Check casts before spending Energy"},
    [4422]={name="Agathelos",hint="Watch threat during Rampage"},
    [4543]={name="Thalnos",hint="Look for a fire cast to interrupt"},
    [3976]={name="Mograine",hint="Keep burst for the return after resurrection"},
    [3977]={name="Whitemane",hint="Keep Kick for a heal",heal=true},
    [3975]={name="Herod",hint="Watch for Whirlwind",spell=8989,warning="Whirlwind · back away"},
    [6487]={name="Doan",hint="Watch for Detonation",spell=9435,warning="Detonation · move away"},
    [7358]={name="Amnennar",hint="Watch the Frost Spectres"},
    [2748]={name="Archaedas",hint="Check active adds before using burst"},
    [7267]={name="Ukorz",hint="Watch damage during enrage"},
    [7273]={name="Gahz'rilla",hint="Recheck melee range after knockback"},
    [5709]={name="Eranikus",hint="Watch the healer during Deep Slumber"},
    [9019]={name="Thaurissan",hint="Spare the princess if agreed with your group"},
    [9568]={name="Wyrmthalak",hint="Watch for reinforcements"},
    [9236]={name="Vosh'gajin",hint="Keep cleave off controlled guards"},
    [10363]={name="Drakkisath",hint="Confirm the guards are secure"},
    [10813]={name="Balnazzar",hint="Check for controlled allies before cleaving"},
    [1853]={name="Gandling",hint="Recheck your target after a teleport"},
    [12056]={name="Geddon",hint="Watch for Inferno",spell=19695,warning="Inferno · move away"},
    [11502]={name="Ragnaros",hint="Check threat after knockback"},
    [10184]={name="Onyxia",spell=18435,warning="Breath · stay on the flank",hint="Stay on the flank away from breath and tail"},
}

-- Keep the original 350-entry encounter directory stable for its consumers.
-- The active index includes outdoor enemies too. Roles and strengths explain
-- a tactic, never prove interruptibility, immunity, extra targets or a phase.
local profiles={}
ns.enemyProfiles=profiles
local function cast(npc,id,warning,phase,priority)
    local b=profiles[npc]
    b.spells=b.spells or {}
    b.spells[id]={id=id,warning=warning,phase=phase,priority=priority}
end
local function aura(npc,id,warning,phase,immune)
    local b=profiles[npc]
    b.auras=b.auras or {}
    b.auras[#b.auras+1]={id=id,warning=warning,phase=phase,immune=immune}
end
local function tactic(npc,strength,counter)
    local b=profiles[npc]
    b.strength,b.counter=strength,counter
end
local function add(id,name,role,strength,hint,zone)
    profiles[id]={id=id,name=name,role=role,zone=zone,ordinary=role~="worldboss" and role~="boss",
        strength=strength,hint=hint,counter=hint}
end
for id,b in pairs(ns.roster) do
    profiles[id]=b
    b.id,b.ordinary=id,b.role~=nil
    if b.spell then
        local phase=id==646 and "downtime" or b.priority=="heal" and "heal" or "danger"
        cast(id,b.spell,b.warning,phase,b.priority)
    end
end
for _,id in ipairs({11658,11659,11661,11662,11663,11664,11665,11666,11667,11668,11671,11672,11673,
    12119,12143,12101,16168}) do profiles[id].ordinary=true end

-- Vanilla baselines: https://classicdb.ch/?npc=<id> (Abilities) and
-- https://classicdb.ch/?spell=<id>. Forever can change ranks or mechanics.
-- Include a spell only for its specific creature. An instant cast may never
-- have a readable cast bar. No timers are synthesized for such spells.
local function heal(npc,id,name) cast(npc,id,name.." · check Kick","heal","heal") end
local function bolt(npc,id,name) cast(npc,id,name.." · check Kick range","danger","danger") end
local function snare(npc,id) cast(npc,id,"Net · keep an exit clear","danger","control") end
local function wave(npc,id) heal(npc,id,"Healing Wave") end

-- Outdoor quest targets, including both factions' early leveling areas.
add(40,"Kobold Miner","melee","Pierce Armor","Leave room to disengage if armor drops")
add(103,"Garrick Padfoot","tank","Defensive Stance","Clear the camp before committing cooldowns")
add(116,"Defias Bandit","melee","Snap Kick","Keep the fight clear of the next patrol")
add(448,"Hogger","melee","Charge and armor loss","Isolate Hogger before closing the gap")
cast(448,6730,"Head Butt · check health","danger")
cast(448,6016,"Pierce Armor · watch incoming hits","danger")
add(471,"Mother Fang","melee","Web and poison","Clear an exit before the spider can root you")
add(473,"Morgan the Collector","melee","Gouge and Backstab","Keep other attackers in front of you")
add(474,"Defias Rogue Wizard","caster","Frostbolt slow","Close to Kick range before the next bolt")
bolt(474,13322,"Frostbolt")
add(476,"Kobold Geomancer","caster","Fireball","Use the tunnel corner to break line of sight")
bolt(476,133,"Fireball")
bolt(476,20793,"Fireball")
add(504,"Defias Trapper","melee","Net and Backstab","Fight away from patrols before a net lands")
snare(504,12024)
add(513,"Murloc Netter","melee","Net and armor loss","Keep the shoreline clear before engaging")
snare(513,12024)
add(589,"Defias Pillager","caster","Heavy Fireball damage","Break line of sight or close for Kick")
bolt(589,20793,"Fireball")
add(590,"Defias Looter","melee","Disarm and Backstab","Face the looter and watch weapon availability")
cast(590,6713,"Disarm · recheck builders","danger")
add(573,"Foe Reaper 4000","melee","Trample","Isolate the harvester before entering melee")
add(453,"Riverpaw Mystic","healer","Healing Wave and Lightning Bolt","Save Kick for the heal when safe")
wave(453,11986)
cast(453,9532,"Lightning Bolt · watch for a heal")
add(456,"Murloc Minor Oracle","healer","Healing Wave","Watch for a heal while fighting nearby murlocs")
wave(456,332)
cast(456,9532,"Lightning Bolt · watch for a heal")
add(545,"Murloc Tidecaller","healer","Frost Nova and Healing Wave","Stay near the caster and cover the heal")
wave(545,913)
cast(545,122,"Frost Nova · recheck melee range","danger")
add(430,"Redridge Mystic","healer","Lightning Bolt and Healing Wave","Reserve Kick for a confirmed heal")
wave(430,547)
cast(430,20802,"Lightning Bolt · watch for a heal")
add(441,"Black Dragon Whelp","caster","Fireball","Close to interrupt range before spending Energy")
bolt(441,20793,"Fireball")
add(450,"Defias Renegade Mage","caster","Fireball and Fire Shield","Watch health during repeated melee swings")
for _,id in ipairs({143,145,20793}) do bolt(450,id,"Fireball") end
add(533,"Nightbane Shadow Weaver","caster","Shadow Bolt and lingering damage","Interrupt the bolt if the next hit is unsafe")
bolt(533,9613,"Shadow Bolt")
add(574,"Naraxis","melee","Web and poison","Fight away from other spiders before a root")
add(1200,"Morbent Fel","caster","Unholy Shield","Check the quest item before opening")
add(1165,"Stonesplinter Geomancer","caster","Flamestrike","Leave the fire before rejoining melee")
cast(1165,11829,"Flamestrike · move clear","danger","danger")
add(1538,"Scarlet Friar","healer","Lesser Heal","Keep Energy for a visible healing cast")
heal(1538,2052,"Lesser Heal")
add(1539,"Scarlet Neophyte","caster","Frostbolt","Close the gap before the next slow")
bolt(1539,13322,"Frostbolt")
add(1753,"Maggot Eye","caster","Life Harvest","Watch your health before pushing deeper")
cast(1753,3243,"Life Harvest · check Kick","danger","danger")
add(3118,"Dustwind Storm Witch","caster","Lightning Bolt","Close the gap without pulling other harpies")
bolt(3118,9532,"Lightning Bolt")
add(3192,"Lieutenant Benedict","tank","Blocking and Shield Bash","Clear the room before committing burst")
add(3196,"Burning Blade Neophyte","caster","Immolate","Check fire damage before another pull")
bolt(3196,348,"Immolate")
add(3205,"Zalazane","healer","Shrink and Healing Wave","Hold Kick for Healing Wave when safe")
wave(3205,332)
cast(3205,7289,"Shrink · check damage output")
add(3206,"Voodoo Troll","healer","Lightning Shield and Healing Wave","Watch reflected damage while covering the heal")
wave(3206,332)
add(3253,"Silithid Harvester","pack","Harvester Swarm","Check for new attackers before cleaving")
cast(3253,7278,"Harvester Swarm · check adds","adds")
add(3271,"Razormane Mystic","healer","Healing Wave and Lightning Shield","Check remaining health before trading hits")
wave(3271,547)
add(3272,"Kolkar Wrangler","ranged","Net and ranged attacks","Avoid chasing the wrangler through the camp")
snare(3272,12024)
add(3273,"Kolkar Stormer","caster","Lightning Cloud and Lightning Bolt","Move clear of the cloud before re-engaging")
bolt(3273,9532,"Lightning Bolt")
cast(3273,6535,"Lightning Cloud · move clear","danger","danger")
add(3278,"Witchwing Slayer","melee","Execute","Disengage before health becomes critical")
add(3394,"Barak Kodobane","ranged","Net and ranged attacks","Pull away from nearby centaurs before a net")
snare(3394,6533)
add(3458,"Razormane Seer","healer","Healing Ward","Check for a ward before spending cooldowns")
cast(3458,6274,"Healing Ward · check totems","adds")
add(595,"Bloodscalp Hunter","ranged","Net and Enrage","Fight in a cleared spot to avoid extra pulls")
snare(595,6533)
aura(595,8599,"Enrage · watch health","danger")
add(672,"Skullsplitter Spiritchaser","healer","Healing Wave and Lightning Bolt","Save Kick for a heal when safe")
wave(672,11986)
cast(672,9532,"Lightning Bolt · watch for a heal")
add(780,"Skullsplitter Mystic","healer","Healing Wave and Lightning Bolt","Stay close enough to interrupt a heal")
wave(780,11986)
cast(780,9532,"Lightning Bolt · watch for a heal")
add(781,"Skullsplitter Headhunter","ranged","Net and Head Crack","Check nearby enemies before closing the gap")
snare(781,6533)

-- Deadmines. A summon cast is a warning to look for adds, never a count.
add(3586,"Miner Johnson","boss","Pierce Armor","Check the tank before committing to melee",1581)
add(2520,"Remote-Controlled Golem","pack","Additional attacker","Confirm the tank has the add before cleaving",1581)
add(1726,"Defias Magician","caster","Fireball and Living Flame","Check for a summon before spending Kick",40)
add(619,"Defias Conjurer","caster","Fireball and Voidwalker","Check the summoned target before cleaving",40)
add(625,"Undead Dynamiter","ranged","Dynamite","Give the blast room before closing the gap",40)
add(626,"Foreman Thistlenettle","melee","Draw of Thistlenettle","Clear the miners before engaging the foreman",40)
cast(1726,5110,"Living Flame · check adds","adds","danger")
bolt(1726,9053,"Fireball")
cast(619,5108,"Voidwalker · check adds","adds","danger")
bolt(619,9053,"Fireball")
cast(625,7395,"Dynamite · move clear","danger")
for _,id in ipairs({639,642,643,644,645,646,647,1763}) do profiles[id].zone=1581 end
tactic(639,"Blackguard reinforcements","Check the guards and crowd control before cleaving")
cast(639,5200,"VanCleef's Allies · check guards","adds")
tactic(642,"Fear and a second target","Keep room for fear and save Energy for Sneed")
cast(642,7399,"Terrify · mind the patrols","danger","control")
cast(642,5141,"Eject Sneed · recheck target","adds")
cast(643,6713,"Disarm · recheck builders","danger")
cast(644,6304,"Slam · check tank health","danger")
tactic(645,"Self-healing","Reserve Kick for Cookie's Cooking")
heal(645,5174,"Cookie's Cooking")
cast(645,6306,"Acid Splash · check health")
tactic(646,"Stomp and weapon changes","Wait for the tank to recover after Stomp")
cast(646,6435,"Smite Slam · watch the tank","danger")
cast(647,5208,"Poisoned Harpoon · watch health")
cast(647,15496,"Cleave · avoid the front","danger")
cast(1763,5213,"Molten Metal · check attack speed")
cast(622,3605,"Golem summon · check adds","adds","danger")
cast(1729,11829,"Flamestrike · move clear","danger","danger")
cast(1732,122,"Frost Nova · recheck melee range","danger")
cast(1732,2138,"Fire Blast · check health")
cast(636,1833,"Cheap Shot · watch the guards","danger")
aura(634,5115,"Battle Command · watch the pack","danger")

-- Scarlet Monastery. Scripted boss pairs and phase markers cross-checked
-- with cmangos/mangos-classic, src/game/AI/ScriptDevAI/scripts/
-- eastern_kingdoms/scarlet_monastery/boss_{arcanist_doan,herod,mograine_and_whitemane}.cpp
for _,id in ipairs({3974,3975,3976,3977,3983,4542,4543,6487,6490}) do profiles[id].zone=796 end
add(4299,"Scarlet Chaplain","healer","Renew and shielding","Check for a fresh shield before spending burst",796)
add(4300,"Scarlet Wizard","caster","Arcane Explosion","Leave melee if nearby damage spikes",796)
add(4303,"Scarlet Abbot","healer","Heal and Renew","Keep Kick available for Heal",796)
add(4306,"Scarlet Torturer","caster","Immolate","Check for lingering damage before the next pull",796)
heal(4303,6064,"Heal")
cast(4300,8439,"Arcane Explosion · check health","danger")
bolt(4306,9276,"Immolate")
bolt(4306,17883,"Immolate")
bolt(4289,9053,"Fireball")
cast(4289,8422,"Flamestrike · move clear","danger","danger")
bolt(4291,9053,"Fireball")
cast(4291,8131,"Mana Burn · check the healer","danger","danger")
heal(4292,15493,"Holy Light")
cast(4294,8364,"Blizzard · move clear","danger","danger")
bolt(4294,9672,"Frostbolt")
heal(4296,6063,"Heal")
cast(4296,9734,"Holy Smite · watch for a heal")
tactic(3977,"Healing and resurrection","Save Kick for Heal and watch for Mograine's return")
cast(3977,12039,"Heal · Whitemane","heal","heal")
cast(3977,9256,"Deep Sleep · expect resurrection","downtime")
cast(3977,9232,"Resurrection · watch Mograine","adds")
cast(3977,9481,"Holy Smite · watch for Heal")
tactic(3976,"Divine Shield and a returning phase","Check the shield and tank before using cooldowns")
aura(3976,1020,"Divine Shield · wait for expiry","downtime",true)
aura(3976,642,"Divine Shield · wait for expiry","downtime",true)
cast(3976,5589,"Hammer · check the tank","danger")
tactic(3975,"Whirlwind and Enrage","Move clear during Whirlwind and recheck range")
aura(3975,8989,profiles[3975].warning,"danger")
aura(3975,8269,"Enrage · check defenses","danger")
aura(3975,8599,"Enrage · check defenses","danger")
cast(3975,22540,"Cleave · avoid the front","danger")
cast(3975,15579,"Cleave · avoid the front","danger")
tactic(6487,"Arcane Bubble and Detonation","Leave melee during the bubble and wait out Detonation")
aura(6487,9438,"Arcane Bubble · move clear","downtime",true)
cast(6487,13323,"Polymorph · check Kick","danger","control")
cast(6487,8988,"Silence · watch the healer","danger")
cast(6487,9433,"Arcane Explosion · check health","danger")
heal(4542,12039,"Heal")
cast(4542,8282,"Curse of Blood · watch damage")
bolt(4543,9613,"Shadow Bolt")
cast(4543,8814,"Flame Spike · move clear","danger","danger")
cast(4543,12470,"Fire Nova · leave melee","danger")

-- Cross-dungeon cast catalog. Shared names do not imply shared spell IDs.
-- In particular, save the high-priority label for the heal or control
-- spell on enemies that also have a routine offensive cast.
local function control(npc,id,name)
    cast(npc,id,name.." · check control","danger","control")
end
local function summon(npc,id,name) cast(npc,id,name.." · check adds","adds") end
local function nova(npc,id) cast(npc,id,"Fire Nova · leave melee","danger") end
local function chain(npc,id) cast(npc,id,"Lightning · check spacing","danger","danger") end
for _,id in ipairs({3671,3670,3673}) do
    heal(id,id==3673 and 6778 or 5187,"Healing Touch")
    control(id,700,"Sleep")
    cast(id,9532,"Lightning Bolt · watch for a heal")
end
control(3669,8040,"Slumber")
bolt(3669,9532,"Lightning Bolt")
control(3654,7967,"Nightmare")
control(3654,7399,"Terrify")
chain(3674,6254)
control(1663,5246,"Shout")
control(1663,19134,"Shout")
aura(1696,8599,"Enrage · watch health","danger")
cast(1716,7964,"Smoke Bomb · recheck position")
chain(1717,421)
cast(1717,6742,"Bloodlust · watch incoming hits")
cast(3914,7295,"Soul Drain · check Kick","danger","danger")
for _,id in ipairs({7487,7488,7489}) do summon(3927,id,"Worg call") end
bolt(4275,22709,"Void Bolt")
bolt(4275,7588,"Void Bolt")
control(4275,7621,"Arugal's Curse")
heal(4278,1026,"Holy Light")
cast(4278,5588,"Hammer · check the tank","danger")
cast(3887,7068,"Veil · check healing pressure")
bolt(4799,9613,"Shadow Bolt")
cast(4799,8129,"Mana Burn · watch the healer","danger","danger")
heal(4809,2055,"Heal")
bolt(4811,9672,"Frostbolt")
summon(4811,8372,"Aqua Guardian")
control(4813,7645,"Dominate Mind")
cast(4813,9613,"Shadow Bolt · watch for control")
cast(4829,3815,"Poison Cloud · move clear","danger")
aura(4829,3490,"Rage · watch the tank","danger")
chain(4831,8435)
cast(4831,865,"Frost Nova · recheck range","danger")
control(4832,8399,"Sleep")
cast(4832,15587,"Mind Blast · watch for Sleep")
snare(6243,6533)
chain(4421,8292)
cast(4421,8358,"Mana Spike · check the healer")
control(4428,14515,"Dominate Mind")
cast(4428,9613,"Shadow Bolt · watch for control")
cast(4440,4971,"Healing Ward · check totems","adds")
cast(6229,16169,"Smash · avoid the front","danger")
cast(6229,8374,"Smash · avoid the front","danger")
chain(6235,11085)
cast(6235,11082,"Megavolt · check spacing","danger")
cast(7800,10101,"Knock Away · check threat","danger")
cast(7800,11130,"Knock Away · check threat","danger")
cast(4848,9081,"Shadow Volley · check Kick","danger","danger")
cast(4848,15800,"Mana Burn · check the healer","danger","danger")
chain(4854,8292)
bolt(4854,9532,"Lightning Bolt")
chain(6910,15117)
chain(6910,16006)
bolt(6910,15801,"Lightning Bolt")
summon(7023,10061,"Obsidian Shard")
nova(7291,11969)
bolt(7335,9053,"Fireball")
cast(7335,6725,"Flame Spike · move clear","danger","danger")
bolt(7337,9613,"Shadow Bolt")
summon(7337,12420,"Skeletal Servant")
bolt(7341,9672,"Frostbolt")
bolt(7342,9532,"Lightning Bolt")
summon(7342,12258,"Shadowcaster")
control(7354,7645,"Dominate Mind")
heal(7354,12039,"Heal")
cast(7355,12252,"Web Spray · check range","danger")
bolt(7357,12466,"Fireball")
nova(7357,12470)
aura(8567,12795,"Enrage · watch health","danger")
bolt(5648,12471,"Shadow Bolt")
heal(5650,17843,"Flash Heal")
cast(5650,11899,"Healing Ward · check totems","adds")
for _,id in ipairs({7271,7795}) do
    wave(id,12491)
    cast(id,15245,"Shadow Volley · watch health","danger")
    cast(id,12739,"Shadow Bolt · watch for a heal")
end
cast(7267,11837,"Wide Slash · avoid the front","danger")
cast(7267,15496,"Cleave · avoid the front","danger")
wave(5259,11986)
control(5259,11641,"Hex")
cast(5259,12058,"Lightning · check spacing")
heal(5269,11642,"Heal")
heal(5273,12039,"Heal")
for _,id in ipairs({5269,5273}) do
    cast(id,11660,"Shadow Bolt · watch for a heal")
    cast(id,9613,"Shadow Bolt · watch for a heal")
end
summon(5273,12151,"Skeleton")
control(5271,12096,"Fear")
summon(5271,12095,"Spirit")
control(5710,12480,"Hex of Jammal'an")
cast(5710,12468,"Flamestrike · move clear","danger","danger")
bolt(5711,11660,"Shadow Bolt")
for _,id in ipairs({5719,5720,5721,5722}) do
    cast(id,12882,"Wing Flap · check threat","danger")
    cast(id,(id==5719 or id==5722) and 12884 or 16359,"Acid Breath · flank","danger")
end
control(8443,12888,"Insanity")
cast(12201,21909,"Dust Field · leave melee","danger")
control(12201,21869,"Repulsive Gaze")
summon(13282,21707,"Noxxion Spawns")
cast(13282,21687,"Toxic Volley · check health","danger")
heal(8894,8812,"Heal")
heal(8894,10961,"Prayer of Healing")
cast(8894,10947,"Mind Blast · watch for a heal")
cast(9019,17492,"Hand · check the tank","danger")
control(9236,16097,"Hex")
cast(9236,16098,"Curse of Blood · watch damage")
nova(10363,23462)
cast(10363,23023,"Conflagration · check threat","danger")
cast(10363,20691,"Cleave · avoid the front","danger")
control(10813,15398,"Psychic Scream")
control(10813,9256,"Deep Sleep")
cast(10813,20741,"Shadow Volley · check health","danger","danger")
cast(10472,17228,"Shadow Volley · check Kick","danger","danger")
cast(10472,17682,"Drain Mana · check healer","danger","danger")
bolt(1853,10212,"Arcane Missiles")
cast(1853,18702,"Curse · check dispel")
control(11487,7645,"Dominate Mind")
cast(11487,22919,"Mind Flay · watch for control")
cast(11490,22651,"Sacrifice · check ally","danger")
cast(11490,22478,"Intense Pain · watch health")
cast(11492,22691,"Disarm · recheck builders","danger")
cast(11492,10101,"Knock Away · check threat","danger")

-- Raid and outdoor bosses. References in the same scripts tree:
-- eastern_kingdoms/{boss_kazzak,molten_core/boss_ragnaros}.cpp,
-- kalimdor/{boss_azuregos,temple_of_ahnqiraj/boss_{cthun,ouro}}.cpp.
add(6109,"Azuregos","worldboss","Teleport and frost breath","Recheck threat after teleport and stay off the front")
cast(6109,21147,"Arcane Vacuum · recheck threat","danger")
cast(6109,21097,"Manastorm · move clear","danger")
cast(6109,21099,"Frost Breath · stay on the flank","danger")
cast(6109,22479,"Frost Breath · stay on the flank","danger")
add(12397,"Lord Kazzak","worldboss","Soul capture and Berserk","Avoid deaths and recheck the tank before burst")
cast(12397,21341,"Shadow Volley · watch health","danger")
cast(12397,21063,"Reflection · check dispel","danger")
aura(12397,21340,"Berserk · check survival","danger")
cast(11983,23339,"Wing Buffet · check threat","danger")
cast(11982,19408,"Panic · prepare for fear")
cast(12118,19703,"Curse · check Energy cost")
cast(10184,22686,"Roar · watch the floor")
cast(10184,15847,"Tail Sweep · stay on the flank","danger")
for _,id in ipairs({11982,11981,14020,15516,12056}) do
    local b=profiles[id]
    aura(id,b.spell,b.warning,"danger")
end
tactic(11502,"Knockback and submerge","Look for Sons of Flame while the boss is submerged")
cast(11502,20566,"Wrath · watch knockback","danger")
cast(11502,21108,"Sons of Flame · check adds","adds")
aura(11502,21859,"Submerged · check adds","downtime",true)
-- 21107 is the fade effect. Only 21859 grants school immunity.
aura(11502,21107,"Submerged · check adds","downtime")
cast(15517,26103,"Sweep · check threat","danger")
cast(15517,26102,"Sand Blast · avoid the front","danger")
aura(15517,26615,"Berserk · check health","danger")
cast(15589,26134,"Eye Beam · spread out","danger")
cast(15589,26152,"Eye Tentacles · check adds","adds")
tactic(15727,"Protected body and tentacles","Check the vulnerability aura before spending cooldowns")
cast(15727,26768,"Giant Eye · check adds","adds")
aura(15727,26235,"Vulnerable · check burst window","burst")

-- AreaTable reference IDs from https://classicdb.ch/?zone=<id>. Outdoor
-- areas are context only. Creatures can roam or be pulled across borders.
for area,ids in pairs({
    [12]={40,103,116,448,471,473,474,476},[40]={504,513,589,590,573,453,456},
    [44]={545,430,441},[10]={533,574,1200},[38]={1165},[85]={1538,1539,1753},
    [14]={3118,3192,3196,3205,3206},[17]={3253,3271,3272,3273,3278,3394,3458},
    [33]={595,672,780,781},[16]={6109},[4]={12397},
    [209]={3886,3887,3914,3927,4274,4275,4278,4279},
    [491]={4421,4422,4424,4428},[717]={1663,1666,1696,1716,1717},
    [718]={3653,3654,3669,3670,3671,3673,3674},[719]={4829,4831,4832,4887,6243},
    [721]={6229,6235,7079,7361,7800},[722]={7354,7355,7356,7357,7358,8567},
    [1176]={7267,7271,7272,7273,7275,7795,8127},
    [1337]={2748,4854,6906,6907,6908,6910,7023,7206,7228,7291},
    [1477]={5709,5710,5711,5719,5720,5721,5722,8443},
    [1583]={9196,9236,9237,9568,9736,9816,10268,10339,10363,10429,10430},
    [1584]={9019,9024,9025,9027,9028,9029,9030,9031,9032,9033,9041,9056,9156,9499,9502,9537,9938},
    [1977]={11380,11382,14507,14509,14510,14515,14517,14834,14988,15082,15083,15084,15085,15114},
    [2017]={10435,10436,10437,10438,10439,10440,10813},
    [2057]={1853,10502,10503,10504,10505,10508,11622},
    [2100]={12201,13282},[2159]={10184},
    [2557]={11486,11487,11488,11489,11490,11492,11496,11501,14324,14327},
    [2677]={11583,11981,11983,12017,12435,13020,14020,14601},
    [2717]={11502,11658,11659,11661,11662,11663,11664,11665,11666,11667,11668,11671,11672,
        11673,11982,12018,12056,12098,12101,12118,12119,12143,12259,12264},
    [3428]={15263,15275,15276,15299,15509,15510,15511,15516,15517,15543,15544,15589,15727},
    [3429]={15339,15340,15341,15348,15369,15370,15389,15390,15391,15392},
    [3456]={15928,15931,15932,15936,15952,15953,15954,15956,15989,15990,16011,16028,16060,
        16061,16062,16063,16064,16065,16168},
}) do
    for _,id in ipairs(ids) do profiles[id].zone=area end
end

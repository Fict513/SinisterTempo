<div align="center">

<img src="pictures/icon.png" alt="Sinister Tempo silver dagger on a purple clock" width="82">

# Sinister Tempo 18.0.0 · Foresight

**A leveling and combat guide for Rogues in WoW Forever**

[**⬇ Download the addon ZIP**](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-WoW-Forever.zip) · [Release notes](https://github.com/Fict513/SinisterTempo/releases/tag/v18.0.0) · [Detailed guide](GUIDE.md)

</div>

Sinister Tempo shows **one main icon** to help you decide what to press next. It checks your Energy, combo points and learned abilities. You choose the target and press every key yourself.

**New in 18.0.0** · Foresight can save Kick for a likely heal, notice an attacker while your target is on the tank, and hold burst for a short boss phase. The [enemy reference](docs/SinisterTempo/ATLAS-18.md) now covers **1,162 creatures**, including 920 with specific spell or aura IDs.

<img src="pictures/foresight.png" alt="Foresight preview with main-hand and off-hand poison buttons above one rotation icon" width="860">

**Player-controlled poisons.** Once you know Poisons at level 20 or higher, right-click **MH** or **OH** to choose Instant, Crippling, Deadly or Mind-numbing. Left-click that bottle to apply the highest usable rank you carry to that hand. The buttons hide during combat.

**Automatic advice.** Type `/stempo auto on` outside combat to compare moves and react to supported casts and boss mechanics. Auto starts off and remembers your choice. You still pick targets, move and press abilities.

[Try the HUD](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-Foresight.html) · [Explore the settings](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-Help.html) · [See Quick settings](pictures/quick.png) · [Check encounter coverage](ENCOUNTERS.md)

Use `/stempo why` to explain the icon, `/stempo enemy` to inspect your target and `/stempo foresight` to review recent comparisons. Your first timing adjustment needs at least five comparable kills followed by three checks on later fights.

## 📦 Install in three steps

1. **Close WoW** and [download SinisterTempo-18.0.0-WoW-Forever.zip](https://github.com/Fict513/SinisterTempo/releases/download/v18.0.0/SinisterTempo-18.0.0-WoW-Forever.zip). Skip GitHub’s automatic **Source code** downloads.
2. **Extract the ZIP** and copy the **SinisterTempo** folder into `World of Warcraft\_forever_\Interface\AddOns\`. If updating, move your old SinisterTempo folder outside AddOns first. Keep your **WTF** folder for your settings.
3. **Start WoW Forever**. At character selection, open **AddOns**, enable **Sinister Tempo** and log in on your Rogue. Type `/stempo check` in chat and look for **Sinister Tempo 18.0.0**.

<details>
<summary>📂 Can’t find the addon in the list?</summary>

Open **SinisterTempo** once. You should see **SinisterTempo.toc** immediately.

```text
World of Warcraft
└── _forever_
    └── Interface
        └── AddOns
            └── SinisterTempo
                ├── SinisterTempo.toc
                ├── Main.lua
                └── Media
```

If there’s a second **SinisterTempo** folder inside the first, move the inner folder directly into **AddOns**. Restart WoW after fixing the folder.

</details>

## 🗡️ Set up for solo leveling

**Quick start** — Outside combat, type `/stempo start level auto xp`. This sets up single-target leveling and checks your main-hand weapon. If the weapon check is unavailable, use the wizard below.

**Prefer buttons?** Type `/stempo wizard`. Pick one option on each page, then click **Apply**.

| Step | Suggested choice |
| --- | --- |
| 1. Encounter | **Leveling** for solo quests |
| 2. Builder | **Sinister Strike** for a simple start, or **Dagger** if you use a main-hand dagger and want Backstab |
| 3. Goal | **Leveling speed** |
| 4. Display | **Minimal** for one clear recommendation |

<img src="pictures/setup.png" alt="First page of the setup wizard with Leveling selected and Next at the bottom right" width="720">

## 🎯 Read the icon in your first fight

Left-click the **purple dagger** on the minimap or type `/stempo panel`. Click **Move icon**, drag the preview into position and click **Lock icon**. For rotation and cooldown controls, choose **Advanced settings**.

Target a living enemy and move into melee range. The icon normally hides when you have no valid target.

| When you see… | What to do |
| --- | --- |
| **Build** | Use the pictured attack to earn combo points. |
| **Wait · Energy** | Let Energy recover and check the icon again. |
| **Finish** | Spend combo points on the pictured finisher, such as Eviscerate. |

In the default Minimal Auto layout, gold means damage, green means interrupt, blue means defense, purple means burst, red warns of danger and gray means wait or hold. Read the action text before pressing a key. Custom themes and contrast settings keep their colors.

<img src="pictures/overview.png" alt="Simple settings with Leveling selected, Boss and Multiple enemies beside it, and Move icon below." width="720">

*These previews use the addon’s own layout with example values and a substitute font. In-game spell icons come from WoW.*

## Position, crowd control and utility

If a rear attack fails because of your position, the icon briefly suggests another move. If the main icon says **Stop damage**, stop attacking or switch targets to avoid breaking crowd control. Both protections start on.

For a small utility hint above your normal move, type **`/stempo utility on`** between fights. Feint can help you drop threat in a group. When a low-health humanoid might run, you can choose to spend combo points on Kidney Shot.

<details>
<summary>See the solo runner example</summary>

<img src="pictures/utility.png" alt="Simulated HUD with a May flee hint for Kidney Shot above the main Sinister Strike icon." width="780">

</details>

[How the three settings work](GUIDE.md#position-crowd-control-and-utility)

## Automatic Fight Advice

Outside combat, type **`/stempo auto on`**. Auto starts off. It switches the recommendation as a pull changes. You still choose your target and press every ability.

| Situation | What changes |
| --- | --- |
| One enemy | Auto holds Blade Flurry, even with Burst on. |
| A second enemy joins | Auto can suggest Blade Flurry when a second engaged enemy is in melee and attacking you or a group member. |
| Boss | Boss priorities stay active. Auto requires a supported add mechanic and an independently confirmed safe second enemy for Blade Flurry. |

Use **`/stempo auto status`** to see the current reading. Use **`/stempo auto off`** between pulls to restore your usual preferences. During combat, `/stempo st` or `/stempo cleave` turns Auto off and selects that manual mode.

<details>
<summary>See an example and check why Auto might be waiting</summary>

<img src="pictures/automatic.png" alt="Simulated two-enemy pull with a Blade Flurry recommendation" width="840">

Auto needs the Normal preset, Adaptive planning and a Long or Leveling fight. Manual Boss, Multiple enemies and cooldown holds take priority. Turn on enemy nameplates so the addon can check nearby threats. [Full instructions and limits](GUIDE.md#automatic-fight-advice)

</details>

## ✨ Try Cadence when you’re ready

The regular guide works immediately. **Cadence and its Playbook start off on a fresh character.** Upgrades keep your previous settings.

Type `/stempo cadence` between fights. Choose **Shadow** and leave **Adaptive** selected for solo leveling. Play as usual and open **Evidence** later to see what Cadence has learned.

<img src="pictures/cadence.png" alt="Cadence panel with Shadow and Adaptive selected. Live advice, Off and Evidence appear on the same row as Shadow." width="720">

| Choose | What happens |
| --- | --- |
| **Shadow** | Turns on Playbook recording and compares similar solo fights. The main icon keeps its usual recommendation. |
| **Live advice** | Lets strong results change an eligible recommendation. You still press every key. |
| **Off** | Stops Cadence advice. Use `/stempo playbook off` to stop recording too. |

Seeing **Learning** for a while is normal. Cadence needs at least 12 comparable observations per choice within seven days, three completed shadow checks and a consistent result. There’s no need to force a particular attack.

Playbook keeps up to 4,096 qualifying fights and 128 failed attempts on this character for 21 days. Turning recording off keeps existing records.

## 🧭 Find the tool you need

| I want to… | Type in chat |
| --- | --- |
| Understand the current icon | `/stempo why` |
| Check my spell ranks and action bars | `/stempo check` |
| Move the icon | `/stempo unlock`, drag it, then `/stempo lock` |
| Return to one main icon | `/stempo hud minimal` |
| Track XP per hour | `/stempo pathfinder coast`, then `/stempo pace` after earning XP for at least three minutes |
| Review a fight | `/stempo replay`, then `/stempo replay off` to return |
| Compare weapons and poisons | `/stempo optimize level` |
| Restore a hidden or misplaced icon | `/stempo on`, then `/stempo pos 0 -90` and `/stempo lock` |

<details>
<summary>🖼️ See the leveling and display panels</summary>

Start a route with `/stempo pathfinder coast`. Replace **coast** with a name you’ll remember. Label the route with `/stempo field quest` or `/stempo field grind`, then open `/stempo pace` to compare XP rates at the same level.

<img src="pictures/pace.png" alt="Leveling panel showing example questing and grinding rates and a range of times to the next level" width="720">

Open `/stempo cockpit` to change the display. **Advanced** can show up to four possible follow-ups. Check the main icon after each action because the next move can change.

<img src="pictures/cockpit.png" alt="HUD panel showing the context switch, layout controls and Advanced selected" width="720">

</details>

## 🔧 Help and compatibility

**WoW Forever · Interface 16001 · Combat Rogue PvE · Prerelease.** The packaged build passed 477 Lua test scripts. One of those scripts ran 920 individually selectable NPC scenario suites. With Auto off, the packaged multiple-enemy benchmark measured 24.17 µs per update against a 25 µs target. See the [separate Auto results](validation/performance.txt). Live gameplay, poison application and leveling gains remain unverified.

[Detailed guide](GUIDE.md) · [Changelog](CHANGELOG.md) · [Encounter reference](ENCOUNTERS.md) · [Report a problem](https://github.com/Fict513/SinisterTempo/issues/new)

If you report a problem, include the version and build from `/stempo check`, the steps that triggered it and any Lua error. Remove personal details first. The older `/trg` shortcut still works.


**ZIP SHA-256** `37C4536F6C6C9A0477DFB75DE6449774A6D18E14881E172056B4CF3FE15E74F0`

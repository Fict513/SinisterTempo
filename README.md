# Sinister Tempo 10.0.0 Momentum

A Combat Rogue PvE rotation advisor for WoW Forever with Energy planning, interrupt reminders and post-fight coaching.

**[Download Sinister Tempo 10.0.0 for WoW Forever](https://github.com/Fict513/SinisterTempo/releases/download/v10.0.0/SinisterTempo-10.0.0-WoW-Forever.zip)** · [Release notes](https://github.com/Fict513/SinisterTempo/releases/tag/v10.0.0)

## Install

1. Close the game and download the linked addon ZIP. GitHub's automatic source archives add an extra folder.
2. Extract the ZIP into `World of Warcraft\_forever_\Interface\AddOns`.
3. Confirm the manifest is at `AddOns\SinisterTempo\SinisterTempo.toc`. Enable Sinister Tempo on your Rogue in the AddOns menu.

## First steps

Start with a single icon or switch to Momentum for up to two conditional follow-ups. When the forecast changes, follow the bright current icon. The planner can compare Energy use across consecutive outdoor pulls and flag opportunities to save cooldowns.

| Command | Purpose |
| --- | --- |
| `/stempo check` | Confirm the version and available spell data. |
| `/stempo wizard` | Choose your encounter, weapon preference, goal and display. |
| `/stempo hud momentum` | Show conditional moves and the Energy tick bar. |
| `/stempo hud minimal` | Return to one icon. |
| `/stempo dashboard` | Review training, equipment and profiles outside combat. |
| `/stempo unlock` and `/stempo lock` | Move the icon and save its position. |

## Compatibility

Built for WoW Forever, interface 16001. You choose targets and press abilities manually. Predictions depend on readable game data. This prerelease has been tested offline. Live gameplay validation is pending.

If you encounter a problem, [open an issue](https://github.com/Fict513/SinisterTempo/issues/new) with your addon version, game build, steps to reproduce and any relevant Lua error. Remove personal details before posting.

# YEET AN EGG FOR MYTHICS

A Roblox game for up to 5 players. Train Strength on the yellow pad, launch an egg down a five-biome runway, and hatch whatever it lands on. Each pet is three separate rolls: tier, mutation and size. Carry the pet to one of the 8 slots in your pen and it earns cash every second. Spend cash on Strength, on Trails (more training XP) and on Rebirths (permanent luck and distance).

## Open it

Open `YeetAnEgg.rbxlx` in Roblox Studio and press Play. The map is generated when the game starts.

## Folder map

| File in `src/` | Where it lives in Roblox |
| --- | --- |
| `ReplicatedStorage/Modules/GameConfig.luau` | ReplicatedStorage > Modules > GameConfig |
| `ReplicatedStorage/Modules/PetFactory.luau` | ReplicatedStorage > Modules > PetFactory |
| `ServerScriptService/DataManager.luau` | ServerScriptService > DataManager |
| `ReplicatedStorage/Modules/MythicLooks.luau` | ReplicatedStorage > Modules > MythicLooks |
| `ReplicatedStorage/Modules/BiomeConfig.luau` | ReplicatedStorage > Modules > BiomeConfig |
| `ServerScriptService/MapBuilder.luau` | ServerScriptService > MapBuilder |
| `ServerScriptService/BiomeBuilder.luau` | ServerScriptService > BiomeBuilder |
| `ServerScriptService/GameService.server.luau` | ServerScriptService > GameService |
| `StarterPlayer/StarterPlayerScripts/UIBuilder.luau` | StarterPlayer > StarterPlayerScripts > UIBuilder |
| `StarterPlayer/StarterPlayerScripts/UIKit.luau` | StarterPlayer > StarterPlayerScripts > UIKit |
| `StarterPlayer/StarterPlayerScripts/UIIcons.luau` | StarterPlayer > StarterPlayerScripts > UIIcons |
| `StarterPlayer/StarterPlayerScripts/UIHud.luau` | StarterPlayer > StarterPlayerScripts > UIHud |
| `StarterPlayer/StarterPlayerScripts/UILaunch.luau` | StarterPlayer > StarterPlayerScripts > UILaunch |
| `StarterPlayer/StarterPlayerScripts/UIPanels.luau` | StarterPlayer > StarterPlayerScripts > UIPanels |
| `StarterPlayer/StarterPlayerScripts/UIReveal.luau` | StarterPlayer > StarterPlayerScripts > UIReveal |
| `StarterPlayer/StarterPlayerScripts/ClientController.client.luau` | StarterPlayer > StarterPlayerScripts > ClientController |
| `StarterPlayer/StarterPlayerScripts/VFX.luau` | StarterPlayer > StarterPlayerScripts > VFX |
| `StarterPlayer/StarterPlayerScripts/Animator.luau` | StarterPlayer > StarterPlayerScripts > Animator |

`.server.luau` files become Scripts, `.client.luau` files become LocalScripts, and the rest become ModuleScripts. `build_place.py` creates ReplicatedStorage > Remotes.

## Rebuild the place file

```
python build_place.py
```

This packs `src/` into a fresh `YeetAnEgg.rbxlx`. **It overwrites the old file, including any edits you made in Studio.** Either edit the files in `src/` and rebuild, or stop using the script once you start working in Studio.

## Regenerate the map

The game builds the map only if it is missing. To rebuild it from scratch, stop playing and run this in Studio's command bar:

```lua
require(game.ServerScriptService.MapBuilder).build()
```

This replaces the existing map, so hand-made changes to it are lost.

## Numbers to tune

All of these are in `GameConfig`:

| To change | Edit |
| --- | --- |
| How far eggs fly | `getMaxDistance` |
| Training speed | `Training.BaseXP`, `getXPNeeded` |
| Price of Strength | `getStrengthCost` |
| Trail prices and XP multipliers | `Trails` |
| Rebirth price, requirement and rewards | `getRebirthCost`, `getRebirthStrength`, `getRebirthLuck`, `getRebirthDistance` |
| Cash per second | `Income` in `Tiers` |
| Odds in each biome | `Loot` in `Biomes` |
| Mutation and size odds | `Weight` in `Mutations` and `Sizes` |
| How much luck matters | `TierLuckExponent`, `LayerLuckExponent` |
| Offline earnings | `Offline` |

Distance and the XP curve decide when each biome opens. Rebirth price mostly decides when players first rebirth. Change one at a time.

Pet heights are `GameConfig.Heights`. The toy-brick map's sizes, colours and tree
density are in `BiomeConfig`.

## Test the giants (Studio only)

While playing in Studio, type in chat: `/pet stag`, `/pet mammoth`, `/pet hellwing`
or `/pet phoenix`. Add a size or mutation if you like: `/pet stag titanic golden`.
`/pet clear` empties your pen, including real pets.

## Sculpted models

`tools/models/` holds the models as code, in the look described in `STYLE.md`.
`python tools/models/export.py launch_pad` writes the FBX and its data file to
`assets/launch_pad/`. After uploading the FBX, insert it in Studio and run
`tools/import_assets.luau` to turn it into `ReplicatedStorage.Assets`, then keep it
with `tools/extract_assets.py`. The stud images' ids are in `build_place.py`.
`PadFX.luau` animates the pads.

## Biomes

`BiomeConfig.luau` holds every biome's colours, models, spacing, landmark and sky.
`BiomeBuilder.luau` builds all five from it when the server starts. Small scenery is
stored in chunks in `ReplicatedStorage.YeetScenery`; `BiomeView.luau` shows only the
chunks near each player's camera and blends the light and sky between biomes.

## Dev panel

Add your UserId in `src/ServerScriptService/DevConfig.luau`, then rebuild. In the game,
press P or the DEV button. `DevService.luau` checks the list on every request, so nobody
else can use it. Infinite money, the slingshot tier and the forced results are never saved.

## Before you publish

1. Publish the place to Roblox. DataStore saves need a published place.
2. In the Creator Hub, set the place's maximum players to **5**. A script cannot set this, and there are only 5 pens.
3. To test saves in Studio, turn on **Enable Studio Access to API Services** under Game Settings > Security. Studio then uses the live saves, so test on a separate copy once you have real players.

## Random rolls and Robux

Every roll uses currency earned by playing. If you ever sell rolls, luck or cash for Robux, Roblox's paid random items rules apply: check `PolicyService` for each player, block the purchase where it is restricted, and show the odds before purchase. Read Roblox's current policy before adding any of these.

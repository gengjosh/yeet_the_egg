# YEET AN EGG FOR MYTHICS

A Roblox game for up to 5 players. Train Strength on the yellow pad, launch an egg down a six-biome runway, and watch it hatch where it lands. A luck die is rolled on every launch, and each creature is three separate rolls: rarity, mutation and size. You come back holding it: put it in your pen (up to 10), where it wanders about and earns cash every second, or keep it in your backpack. Spend cash on Strength, better slingshots (distance and luck), Trails (more training XP) and Rebirths (permanent luck and distance).

## Open it

Open `YeetAnEgg.rbxlx` in Roblox Studio and press Play. The map is generated when the game starts.

## Folder map

Each folder in `src/` has the same name as the place in Roblox its scripts go to.

| Script | What it does |
| --- | --- |
| **ReplicatedStorage/Modules** | |
| `GameConfig` | Every number you may want to tune |
| `BiomeConfig` | Colours, sky and spacing of the biomes |
| `SlingshotModels`, `PetFactory`, `MythicLooks` | Build the slingshots, eggs and creatures |
| **ServerScriptService** | |
| `GameService` | Launches, luck roll, training, purchases |
| `CreatureService` | Held creatures, backpack and pens |
| `DataManager` | Saves, and bringing old saves up to date |
| `DevService`, `DevConfig` | Dev panel and who may use it |
| `MapBuilder`, `MapKit` | Put the map together; shared building helpers |
| `PenBuilder`, `Surroundings`, `StationBuilder`, `ShopBuilder` | One part of the hub each |
| `BiomeBuilder`, `MeadowBuilder`, `ForestBuilder`... | Shared biome pieces, and one builder per biome |
| **StarterPlayer/StarterPlayerScripts** | |
| `ClientController` | Starts everything, charging, prompts |
| `Flight`, `RevealUI` | Camera and egg of the reveal; its words and sounds |
| `HoldController`, `GuideArrow` | Carrying and placing; the yellow ground arrows |
| `SlingshotView`, `PadFX`, `MeadowLife`, `ForestLife`..., `LifeKit`, `Animator`, `BiomeView` | Things that move |
| `UI...` | The menus, one file per panel |
| `Audio`, `VFX` | Sounds and effects |

`docs/AGENTS.md` explains how these files work together.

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
| Slingshot prices, power and luck | `Slingshots` |
| Egg hatch: shake, timing, particles per rarity | `HatchConfig` (its own file) |
| Luck die faces and odds | `LuckDie` |
| Speed of the egg reveal | `Reveal` |
| Backpack size | `MaxBackpack` |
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
Each biome has a builder on the server (`ForestBuilder.luau`) and a script that moves its
scenery on each player's screen (`ForestLife.luau`). Small scenery is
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

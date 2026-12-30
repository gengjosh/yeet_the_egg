# Agent guide: read this first

Game: YEET AN EGG FOR MYTHICS (Roblox, Luau `--!strict`). Players sling an egg down a lane, it hatches, the creature goes in their pen and earns cash. Source is in `src/`; `build_place.py` turns it into a place. Every `*.luau` file in a `src` folder is picked up by itself.

## Rules
0. The Studio rules in `CLAUDE.md` come first: the user plays on the main monitor. Agents never open Studio, Blender windows or anything else that takes focus.
1. Edit only the files in your row below. Everything else is shared: read it, never edit it. If you need a shared change, put it in your report as an exact "Shared change needed: file, what, why" and work around it meanwhile.
2. Don't use Roblox Studio, any `mcp__` tool, git, `build_place.py`, uploads or downloads, and don't start other agents. The lead builds, runs, takes pictures and sends you fixes. Check the syntax of every file you change with the Luau compiler named in your brief; it doesn't know Roblox types, so still reread your code slowly before you finish: types, nil, typos, functions defined before use.
3. Keep the names, arguments and return values of every function that already exists in your file: other files call them. Adding is fine.
4. Do what your brief asks and no extra features. Keep code short and simple; comment the why, not the what.
5. Never put the user's name, email or ids in a file. Don't use asset ids: only `rbxasset://` content, Parts, and what is in `ReplicatedStorage.Assets`.
6. Your final message is a report: what you built, triangle or part counts, what you're unsure of, shared changes needed. No code in it.

## Who owns what
| # | Job | Files | Map folder |
|---|---|---|---|
| 1 | Reveal and hatch | `StarterPlayerScripts/Flight.luau`, `Hatch.luau`, `HatchCamera.luau`, `HatchPieces.luau`, `HatchLook.luau`, `HatchCracks.luau`, `HatchSky.luau`, `HatchClear.luau`, `HatchProp.luau`, `DiceShow.luau`, `RevealUI.luau`, `UIReveal.luau`, `BiomeView.luau`, `ReplicatedStorage/Modules/HatchConfig.luau` | - |
| 15 | Sound | `StarterPlayerScripts/Audio.luau`, `ReplicatedStorage/Modules/SoundConfig.luau` | - |
| 16 | Meteor shower | `ServerScriptService/MeteorService.luau`, `StarterPlayerScripts/MeteorShower.luau` | - (client effects in a local folder) |
| 2 | Creatures and pens | `ServerScriptService/CreatureService.luau`, `PenBuilder.luau`, `GiantField.luau`, `StarterPlayerScripts/HoldController.luau`, `UIBackpack.luau`, `Animator.luau`, `PenLife.luau` | `workspace.Pets`, `YeetMap.Pens` |
| 3 | Creature models | `tools/models/pet_<name>.py`, one owner per creature | - |
| 5 | Surroundings | `ServerScriptService/Surroundings.luau` | `YeetMap.Surroundings` |
| 6 | Slingshots | `ReplicatedStorage/Modules/SlingshotModels.luau`, `StarterPlayerScripts/SlingshotView.luau` | - |
| 7 | Shop stall and launch stations | `ServerScriptService/ShopBuilder.luau`, `StationBuilder.luau`, `LaunchPadBuilder.luau`, `TrainingPadBuilder.luau` | `YeetMap.Shop`, `YeetMap.Station` |
| 8 | Slingshot shop panel | `StarterPlayerScripts/UISlingshots.luau` | - |
| 9 | Meadow | `ServerScriptService/MeadowBuilder.luau`, `StarterPlayerScripts/MeadowLife.luau` | `YeetMap.Biome1_Meadow` |
| 10 | Forest | `ServerScriptService/ForestBuilder.luau`, `StarterPlayerScripts/ForestLife.luau` | `YeetMap.Biome2_Forest` |
| 11 | Savanna | `ServerScriptService/SavannaBuilder.luau`, `StarterPlayerScripts/SavannaLife.luau` | `YeetMap.Biome3_Savanna` |
| 12 | Snow | `ServerScriptService/SnowBuilder.luau`, `StarterPlayerScripts/SnowLife.luau` | `YeetMap.Biome4_Snow` |
| 13 | Rainbow | `ServerScriptService/RainbowBuilder.luau`, `StarterPlayerScripts/RainbowLife.luau` | `YeetMap.Biome5_Rainbow` |
| 14 | Cosmic | `ServerScriptService/CosmicBuilder.luau`, `StarterPlayerScripts/CosmicLife.luau` | `YeetMap.Biome6_Cosmic` |
| 17 | Volcano | `ServerScriptService/VolcanoBuilder.luau`, `StarterPlayerScripts/VolcanoLife.luau`, `Modules/SoundVolcano.luau`, `tools/models/pet_<its six>.py`, the Magma slingshot in `SlingshotModels` and `SlingshotView` | `YeetMap.Biome7_Volcano` |
| 18 | Sunken Kingdom | `SunkenKingdomBuilder.luau`, `SunkenKingdomLife.luau`, `Modules/SoundSunkenKingdom.luau`, `tools/models/pet_<its six>.py` | `YeetMap.Biome8_SunkenKingdom` |
| 19 | Sky Temple | `SkyTempleBuilder.luau`, `SkyTempleLife.luau`, `Modules/SoundSkyTemple.luau`, `tools/models/pet_<its six>.py` | `YeetMap.Biome9_SkyTemple` |
| 20 | Bounces and meteor launches | `Flight.luau`, `MeteorShower.luau`, `Modules/SoundBounce.luau` | - |
| 21 | Mythical moments | `Hatch*.luau`, `RevealUI.luau`, `UIReveal.luau`, `MythicEntrance.luau`, `CreatureEffects.luau`, `EffectPath.luau`, `Modules/EffectLooks.luau` (what surrounds special creatures; player attribute `OthersEffects`), `MythicBeam.luau`, `Modules/HatchConfig.luau`, `Modules/SoundMythic.luau` | - |
| 23 | Intro | `Intro.luau` (director: camera, timing, loading, skip), `IntroPlayer`, `IntroLogo`, `IntroEgg*`, `IntroTour*`, `IntroFinale*`, `IntroScreen*`, `IntroSound*`, `Modules/IntroConfig.luau`, `ServerScriptService/IntroService.luau` | - |
| 22 | Goal bar, popups, odds | `UIGoal.luau`, `UIHud.luau`, `UIOdds.luau` | - |
| Lead | Everything else | Balance (every tuning number), GameConfig, DataManager, GameService, DevService, MapBuilder, MapKit, BiomeBuilder, BiomeConfig, ClientController, GuideArrow, LifeKit, Audio, VFX, PadFX, UIKit, UIIcons, UIHud, UIPanels, UIBuilder... | `Hub` |

## Style
Original designs only. The reference pictures are for style, layout and pacing: never copy their characters, logos, names or UI art.
- Flat-shaded, chunky, toy-like. Big shapes first, a few medium ones, very little small detail. Thick, tapered, leaning, stepped. No bare box, no thin sticks, no plain slab.
- 2 or 3 tones per colour, darker toward the bottom. Bright saturated toy colours. Creatures, eggs and slingshots stand out most; scenery is calmer.
- Everything uses the shared stud material: `Material = SmoothPlastic`, `MaterialVariant = "Stud"` (BiomeConfig.StudVariant; MapKit and BiomeBuilder helpers set it). Neon only for small accents.
- Text on world signs and UI: white or yellow, thick dark outline, same font as the rest (use the helpers).
- `tools/models/STYLE.md` has the longer version.

Limits: prop or tree 1,500 triangles, slingshot 3,000, station 2,000 without its slingshot, shop stall 8,000, one pen 6,000, landmark 10,000. A block Part is 12 triangles, a wedge 8, a ball or cylinder a few hundred: prefer blocks and wedges. Build from Parts; no new meshes.
Phones matter. Scenery Parts: Anchored, CanCollide/CanTouch/CanQuery false, CastShadow only on big shapes. At most 12 particles a second for a permanent effect, no permanent PointLights beyond one per station. No per-frame work for things far from the camera, and nothing allocated each frame.

## Map (studs; 4 m = 1 stud; +X is down the lane)
- Launch line x = 0. Hub ground is y = 1 for x <= 6; the lane beyond is y = -5 (`GameConfig.getGroundY(x)`).
- Lanes and pens 1-5: z = -56, -28, 0, 28, 56 (`GameConfig.getLaneZ(i)`).
- Hub ground: |z| <= 120 behind x = -30. From x = -30 to 125 hills flank the lane outside |z| 62. Meadow x -30..125, then the next biome.
- Launch pad X -18..-2, |z| <= 68. Training pad X -52..-30, |z| <= 20. Spawn (-62, 1, 0).
- Pens X -114..-78, 26 wide with 2 studs between them. Players come back from a reveal at X -66 in their own lane, facing -X.
- Giants (Epic and rarer) stand behind their pen from X -136 to -480, |z| < 100: keep that lawn empty.
- Shop stall: box X -70..-36, Z 76..106, centre `Hub.ShopStall` (-54,1,92), faces -Z. Mirror side (Z -106..-76) is calm scenery (job 5).
- Eggs and cameras fly inside |z| < 62, y < 90 over the lane. Nothing solid or visible goes in that box, except a bridge deck whose underside is y >= 95 with pillars outside |z| 64. Moving things never collide.
- StreamingEnabled is on. What a player must always see goes in a Persistent model (`MapKit.persistentModel`, `BiomeBuilder.persistent`). Small biome scenery goes in chunks (`BiomeBuilder.chunkMaker`), which BiomeView shows near the camera. Client scripts find map things by CollectionService tag, and must cope with them arriving late or leaving.

Helpers: `BiomeBuilder` also has placeNamed, terraceY, buildCliff, buildTerraces. `MapKit` (part, deco, drum, orb, bar, billboard, signText...), `BiomeBuilder` (brick, box, solid, zRange, gridCells, checkerboard, placeModel, animate, breathe...). Animator already moves things tagged by `BiomeBuilder.animate(part, "Bob"|"Spin", seed, hinge?, spin?)`.

## Biomes (jobs 9-14)
| Index | Name | Lane, studs X | Length | Checker tile |
|---|---|---|---|---|
| 1 | Meadow (done, the quality bar) | -30..125 | 155 | 10 |
| 2 | Forest | 125..500 | 375 | 15 |
| 3 | Savanna | 500..1250 | 750 | 25 |
| 4 | Snow | 1250..2250 | 1000 | 25 |
| 5 | Rainbow | 2250..3500 | 1250 | 25 |
| 6 | Cosmic | 3500..5000 | 1500 | 25 |
| 7 | Volcano | 5000..6500 | 1500 | 25 |
| 8 | Sunken Kingdom | 6500..8000 | 1500 | 25 |
| 9 | Sky Temple | 8000..9750 | 1750 | 37.5 |

Metres to X: always `GameConfig.toX(meters)` and `GameConfig.toMeters(x)`; 4 metres a stud up to the Sky Temple, more there.

`biome.Key` is the name without spaces ("SunkenKingdom"): scripts, folders and tags use it. The last biome also builds what is seen behind the finish.

**Builder.** `XBuilder.build(map, scenery): Folder` returns the folder `Biome{index}_{Name}` parented to `map`. MapBuilder parents the distance signs to it. Read positions from GameConfig and BiomeConfig, don't type them in. `MeadowBuilder` is the example to learn from; copy small helpers from it into your own file instead of requiring it. Its look is the bar, its layout is not: every biome needs its own silhouette, so don't hand in a recoloured Meadow.

**What each biome has**
- The ground: `checkerboard(ground, x0, x1, WALL_Z, LANE_Y, style, style.Tile)` and an invisible `solid` floor, in a persistent model. `buildSeam(ground, Config.getStyle(index - 1), style, x0)` mixes the bricks where your biome begins; the next biome does its own. In the first 40 studs a gateway of your own design on both sides of the lane marks the start.
- Walls at |z| 75 and hills behind them, closed: no gaps, no view under or behind the map from the lane at any height up to 90. In the first and last 15 studs keep the standard profile, so neighbours join: wall top `terraceY(0)` = 29, then four steps of 10 up and 14 deep to `terraceY(4)` = 69, hill to |z| 340. In between, shape it freely. The hills are `solid`; props are not.
- Three layers each side. Near: things against the wall and on its top. Middle: landmarks on the terraces, each clearly different and spread along the length. Far: big, simple, paler silhouettes.
- One big moving feature, and several small moving things.
- The biome is long and the egg flies through at up to 400 studs a second, but it can also land anywhere and be filmed from the lane for ten seconds. So: big readable shapes, a new sight at least every 250 studs, and no bare stretch longer than 60 studs.

**Budgets.** Per biome: at most 2,200 parts in persistent models (ground, terrain, landmarks, the big feature), and at most 260 parts and 12,000 triangles per 125-stud chunk (`chunkMaker`, everything small). The big feature: at most 10,000 triangles per landmark. A sculpted model part is one part of 300-1,500 triangles. At most 90 moving parts near the camera at once.

**Sculpted models you may reuse** with `placeNamed(parent, fullName, cframe, scale, { PartName = Color3 }?)`; they stand on y = 0 and face -Z:
MeadowOak, MeadowTower, MeadowLean (Trunk, LeavesLow, Leaves, LeavesTop), MeadowBush (LeavesLow, LeavesTop), MeadowRock (RockLow, Rock), MeadowFlower (Stems, Petals, Hearts), MeadowFence (Posts, Rails), MeadowCaveArch (ArchLow, Arch), MeadowWallDrip (DripLow, Drip); LavaCanyonFlatTree (Trunk, CanopyLow, Canopy), LavaCanyonHoodoo and LavaCanyonSpike (RockLow, Rock, RockTop), LavaCanyonRock (RockLow, Rock), LavaCanyonBones (Bone, BoneLow), LavaCanyonWallDrip (Drip, DripLow), LavaCanyonCaveArch (ArchLow, Arch, ArchKey); CyberTundraPine (Trunk, NeedlesLow, Needles, Snow), CyberTundraIceSpire (IceDeep, Ice, IceLight, Snow), CyberTundraCrystal (IceDeep, IceLight, Snow), CyberTundraSnowRock (RockLow, Rock, Snow), CyberTundraDrift (SnowShade, Snow), CyberTundraFrozenFall (RockLow, Rock, Snow, IceDeep, Ice, IceLight), CyberTundraWallDrip (SnowShade, Snow, Ice), CyberTundraCaveArch (IceDeep, Ice, IceLight, Snow); GlitchVoidCrystalTree (TrunkLow, Trunk, Crown, Glow), GlitchVoidCrystal (Base, Shell, Glow), GlitchVoidFloatRock (Base, FloatRock, FloatTop, FloatGlow), GlitchVoidPlanet (CrustLow, Crust, CrustTop, Magma, Ring), GlitchVoidShard (StoneLow, Stone, Glow), GlitchVoidWallDrip (DripLow, Drip). WallDrip models are about 10 wide with a flat top at y 14 (CyberTundra: y 0). Your landmarks and your main plants should still be your own.

**Life.** Tag moving parts `"{Name}Mover"` with `CollectionService:AddTag` and describe them with attributes (`Motion`, `Seed`, your own). A thing of several parts is welded to one anchored root, which alone is tagged. In `XLife.start()` call `LifeKit.run(tag, minX, maxX, reach, pose)` once; `pose(mover, now, calm) -> CFrame` must follow from `now` alone and allocate no tables. `mover.Data` holds the attributes. Set `Always = true` on things that travel further than `reach`. Movers in chunks arrive and leave all the time: LifeKit copes. Read LifeKit first. Nothing that moves may enter the camera box (|z| < 62 and y < 90) or hang lower than y 95 over the lane, at any moment, and nothing moving is solid.
For colour changes or anything else, keep to a few parts and at most 10 updates a second.

**Streaming.** Persistent models only for what the skyline needs. Chunks are shown within 750 studs of the camera.

## Contracts

**Launch** (server to every client; all of it is decided before the animation, clients only play it):
`{ UserId, Origin: Vector3, Trail, Slingshot: id, Grade, Charge 0..1, First, Total, Bounces = { { To, Mega } }, Meteor: bool, FlightTime, FirstThrow: bool, NewBest: bool (distance), NewRarest: bool (rarest hatch), Biome: 1..9, Pet: { Uid, Name, Tier, Mutation, Size, OneIn, Biome }, Reveal: { Tiers = { { Name, OneIn } }, Creature: number, Sizes = { { Name, OneIn } }, Skin: number }, Income: $/s, Luck = { Dice = { 1..6 }, Boost, Total } }`. Distances are metres; divide by `GameConfig.MetersPerStud`.
- `Bounces`: up to four, in order. `To` is the metres where that bounce comes down, so the last one is `Total`; empty = no bounce. `Mega`: a MEGA BOUNCE. `Meteor`: launched during a shower, so its distance already is `GameConfig.Meteor.Distance` times as far.
- `Luck.Dice` is what each die rolled, left to right; the slingshot decides how many (`Slingshots.Dice`, 2 to 7). `Luck.Boost` is 3 when the launch was released during a meteor shower, else 1. Total = all the dice multiplied together, times Boost. Nothing else changes these base odds: a rebirth multiplies money and distance instead, a perfect throw goes further.
- `Reveal.Tiers`: the rarities the egg climbs through, from the lowest this biome has up to the real one (1 to 9 steps), each with the base chance of getting this far. `Reveal.Creature`: this exact creature. `Reveal.Sizes`: the sizes it grows through, `Normal, Big, Huge, Giant, Titanic` up to its own, or just `Tiny`. `Reveal.Skin` = `Pet.OneIn` = creature, size and skin together. All numbers only climb. Write them with `GameConfig.oneIn(n)` ("1 in 12.3 million"). Never show a number, name or rarity that isn't in here.
- Our own client fires `Remotes.RevealDone` when the show is over (Flight.play does it). The server then puts the creature in the player's hands at X -66 and restores control. It finishes by itself after `GameConfig.Reveal.MaxSeconds` (75), so the show must be shorter than that even if the player never clicks (auto-continue after 12 s).

**Biome of a creature.** `Pet.Biome` is where it hatched and multiplies what it earns. Creatures from before that have none and earn what they always did. `GameConfig.getCreatures(biome, tier)` lists what hatches where.

**Hidden luck.** `ServerScriptService/HiddenLuck.luau` holds every guarantee: meters with hidden targets, the lucky throw, the first hatch in a biome. Players don't know it exists. Never send its counters, targets or numbers to a client, never mention it in a client script or in anything players see, and never make a guaranteed hatch look different. Saved as `data.Luck`. Only DevService shows it, to devs. Clients show base odds: `GameConfig.getLaunchOdds(biome, dice, boost)`, always as "this rarity or better" (`AtLeast`), because only that is never higher than the real chance.

**Goal.** `GameConfig.getNextGoal(bestDistance) -> biome?, 0..1`: the next biome and how far they are.

**Announce** (server to everyone, after the show): `(who, pet, landedAt: Vector3, userId)`. For Mythic and up ClientController also calls `MythicBeam.show(pet, landedAt, isMine)`.

**Mythical moments (rank 6 and up).** All numbers and the twelve entrances are in `HatchConfig.Mythic`; its sounds are in `SoundMythic`. `reveal.hideWords()` clears the screen for the camera circle.

**Rarities** `GameConfig.TierOrder`: Common .. Secret, then Celestial (8) and Eternal (9). **Sizes**: Tiny, Normal, Big, Huge, Giant, Titanic. **Skins** (the field is still `Mutation`): Normal, Golden, Frost, Rainbow, Cosmic; Diamond, Void and Glitch are retired but old creatures wear them. `PetFactory.getPainter()`, called right after `createPet`, returns a function that repaints that model in any skin, without its particles.

**Meteor shower.** The server alone runs it: workspace attributes `MeteorStart` and `MeteorEnd`, in `workspace:GetServerTimeNow()` time, are the current or next one. `GameConfig.getMeteor() -> active, secondsUntilThatChanges`. `GameConfig.Meteor` has the numbers.

**Reveal: Flight (job 1) calls RevealUI (job 2)**, in this order, for our own launches only:
`reveal.begin(info)` > DiceShow: `reveal.rollDice()`, `reveal.diceResult(index, value, x, y, high)` for each die, `reveal.diceTotal()`, `reveal.diceBoosted()` (meteor shower only), `reveal.diceDone(shrink, wait)` > flight > landing > `reveal.showStage(i, at)` for each rarity it climbs > `reveal.crack(i)` for each crack > `reveal.burst()` > the creature leaps and lands > `reveal.askSize()`, `reveal.showSize(i)` from 2 up > `reveal.askSkin()`, `reveal.showSkin(name, locked)` > `reveal.showCreature()` > `reveal.waitForContinue()` (yields) > `reveal.finish()` (always, also after an error).
Every time, shake and particle amount of the hatch is in `HatchConfig.luau`, by rarity. `Hatch.luau` plays the egg and the creature for Flight. `reveal.speed()` gives the playback speed (fast mode setting, clicking to hurry); Flight multiplies its time by it and calls `reveal.step(dt)` each frame with the sped-up time, so UI moves on `step`, not on tweens. The words and sounds, black bars, dice, multiplier, odds, rarity and flying cash are job 2; camera, egg, light, dust, cracks, chunks and creature are job 1. Landing to burst takes 3 s for a Common and 15 s for a Secret.

**Creatures.** `data.Backpack` holds every creature that isn't in a pen slot; `data.Held` is the Uid of the one in hand (it stays in Backpack). Server to owner: `Remotes.Pets` `{ Backpack = {pet}, Held = uid|false, Slots = {pet|false} x10 }`; a slot is only a place in the save. Client asks with `Remotes.Creature:InvokeServer(action, value) -> ok, message`: `"Place", nil | slot | Vector3 on the floor` (first free place; refuses when the pen is full), `"Swap", uid | { Uid, At }`, `"PickUp", uid`, `"Sell", uid` (hands, backpack or pen), `"Stow"`, `"Take", uid`. `GameConfig.MaxBackpack` = 24. Player attributes: `Carrying`, `Pen` (lane number, 0 = none), `Cash`, `FastReveal`, `Slingshot`, `OwnedSlingshots` ("Wooden,Iron").

**Pens.** Each `YeetMap.Pens.Pen1..5` is a Persistent model. It and `YeetMap.Pens.GiantFence` carry the attributes `RoomLow` and `RoomHigh`, the floor creatures may walk on. Creature models in a pen carry `Pen, Slot, Uid, OwnerUserId, Width, Depth, Front, PlacedAt`; giants also `Home, Roam`. `PenLife` moves them on each client from the server clock; the server never does. PenBuilder has `setOwner(i, player?)`, `setIncome(i, income)`, `setCount(i, count)`, `getRoom(i)`, `getField()`, `setUpgrade(i, strength, nextStrength, cost)` and calls `PenBuilder.onUpgrade(player)` when the owner uses the sign.

**Slingshots.** `GameConfig.Slingshots` = { Id, Name, Cost, Power, Dice, Color } in order: Wooden, Reinforced, Iron, Gold, Crystal, Inferno, Storm, Cosmic, Magma. `SlingshotModels.create(id): Model` is used on the pad, in the stall and in the shop preview (server and client). The model stands on y = 0 at the origin with WorldPivot identity, faces +X, fits X -6..3, Z -5.5..5.5, height about 9; the egg sits at (-0.6, 4.4, 0) above its base, and the bands' cup is there. Parts that move with the pull have a Vector3 attribute `Pivot`. StationBuilder pivots it to (0, 1, laneZ), tags it `Slingshot`, sets `Lane` and `Slingshot`, never changes it afterwards. SlingshotView animates tagged models: `stretch(laneZ, 0..1)`, `launch(z, id, power, mine, charge)`, `decorate(egg, id) -> { stop }` (the egg's trail in flight), `step(dt)`.
Buy or equip: `Remotes.Purchase:InvokeServer("Slingshot", id) -> ok, message`. The server checks it.

**Bounce and meteor popups.** Flight (20) calls UIGoal (22) for our own launches: `ui.showBounce(index, addedMetres, mega)` at each bounce, `ui.showMeteorBonus(true)` as the egg takes off and `(false)` when it lands. `ui.refreshGoal(data)` gets the same table as `ui.refresh`, with `BestDistance`.

**UI.** `UIBuilder` calls each UI file with `(ui, screen)`. Useful: `ui.makePanel(name, title, color, icon?)` returns the scrolling list; `ui.togglePanel(name)`, `ui.OpenPanel`, `ui.toast(text, good)`, `ui.callout(text, color, seconds)`, `ui.flash(color, strength, seconds)`. Look at `UIPanels.luau` and copy its way of building cards. `UIKit` has make, text, plain, button, stripes, rim, shade, spring, punch, paintRarity. `UIIcons.make(kind, size, props, parent)` draws 3D icons. The UI scales itself for phones: lay out in the same offsets the other panels use, and keep tap targets at least 44 px at 0.6 scale.

**Sound.** All sound goes through `Audio`; every sound, its id, volume, pitch and place is a row in `SoundConfig`. `Audio.play(name, pitch?, volume?)` still works for the old names. Big moments are cues of several light layers, `Audio.cue(name, value?)`, which never error and never yield:
| Cue | value | When |
|---|---|---|
| `DiceDrop` | die 1..7 | that die lands in the row: a soft tick |
| `DiceSpin` | - | once, a light rattle while they spin |
| `DiceDing` | die 1..7 | its number shows: each the next note up |
| `DiceTotal` | number of dice | the total slams in: a bright chord |
| `MeteorHit` | - | the meteor strikes the multiplier |
| `EggLand` | - | the egg touches down |
| `TierUp` | step 1.. | the egg climbs one rarity: the next note of a major scale |
| `Riser` | seconds | a quiet riser under the climb and the cracks; ends by itself or at the hush |
| `Crack` | crack 1.. | shell cracks |
| `CrackleSpread`, `CrackleBurst`, `Thunder` | rank | once per hatch each, as the cracks spread, right after `Burst`, and as the creature lands. The config decides from which rank each is heard (5, 4, 6). They never overlap, and lightning you see never plays a sound of its own |
| `Burst` | rank 1..9 | shell crackle, soft thump, happy chord |
| `Melody` | rank 1..9 | the creature shows its colours: longer for rarer |
| `CreatureLand` | rank | feet on the ground |
| `SizeUp` | step 1.. | it grows one size |
| `SkinTick` | 0..1 how far through | each skin that flicks past |
| `SkinLock` | skin 1..5 | the skin locks in |
| `NewBest` | - | personal record |
| `CashTick` | 0..1 | money counting up, rising |
| `ChaChing` | - | the money is in |
`Audio.hush(seconds)` fades everything but the interface almost out and brings it back after that long: the silent beat before the burst (0.3-0.5 s). `Audio.music(name?)`: `"Hub"`, `"Meteor"` or nil for none; it crossfades. `Audio.wind(0..1)`, `Audio.fanfare(rank)`. `Audio.place(key?)`: the biome's own quiet loop, from `SoundConfig.Ambience`; BiomeView calls it. Volcano, Sunken Kingdom, Sky Temple, bounces and Mythicals keep their sounds in `Sound<Name>.luau`, with the same fields as SoundConfig. Volumes come from the player attributes `MusicVolume` and `EffectsVolume` (0..1, default 1).

**VFX.** burst, streaks, flare, shock, shards, lightning, pillar, bloom, wake, crack, reveal, speedLines, glitch. `VFX.calm()` is true for players with reduced motion: cut shake and flashes to a hint.

**Arrow.** `GuideArrow.set(name, position?, priority)` draws the yellow ground arrow. Pen = 2, Shop = 1.

**Creature models (job 3) and moving them (jobs 1 and 2).** A creature is a Model whose PrimaryPart `Root` is invisible and anchored; everything else hangs from it by Welds named `Joint` (see PetFactory). `Body` hangs from the Root, `Head` from the Body, and the rest from one of those. Names that move, each with its own pivot: `Head`, `Tail`, `WingL/R`, `EarL/R`, and either `FootL/R` (two legs) or `LegFL, LegFR, LegBL, LegBR` (four legs: front/back, left/right). A creature with neither hovers or slithers. Extra meshes of one limb carry the attribute `Joint` = the limb's name. Creatures face -Z. Old models have only FootL/FootR: everything must work with both kinds.
Animator (job 2) is the only file that moves a creature's joints. Others ask it:
- `Animator.pose(model, kind, seconds)`: plays a one-off on top of the idle. Kinds: `"Land"` (squash and recover), `"Signature"` (small: spin-jump, wings and ears flung wide, a shout to the sky; giants rear up, spread their wings and roar) and `"Look"`. Works on any model tagged `Pet`; does nothing on others. Never errors.

**Hatch settings.** `HatchConfig` holds every number of the hatch a person may want to tune: shake, timings, particle amounts, per rarity. `VFX.calm()` is true with Roblox's reduced motion or the player's own "Reduce shake and flashes" setting (attribute `ReduceEffects`, saved; `Remotes.SetSetting:FireServer("ReduceEffects", bool)`).

**Intro.** `Intro.luau` calls each part the same way: `build(stage)` while loading (may yield), `event(name, index, late)` for every moment in `IntroConfig.Events` and for `Enter`, `Best` (each biome) and `Rise` (each creature), `step(...)` every frame, `stop()`. `late` means the intro jumped past it. `stop()` must leave nothing behind, also when `build` is only half done. Whatever ends the intro goes through one clean-up list (`later`), so camera, controls, screens and map always come back. During the tour `LifeClock` holds the moving scenery at the second `IntroConfig.Clocks` says, on that device only. Remote `Intro`: "Start" and "Done".

## Reference pictures
Not part of the repository. The lead gives you their folder in your brief.
`4.webp` screenshot 1 (pens and hills), `5.webp` screenshot 2 (shop stalls), `6.webp` screenshot 3 (biome quality), `7.jpg` storyboard: 20 frames, about 1.2 s apart, left to right, top to bottom.
Our game now: see the picture path in your brief, if any.

## Done means
Your file does everything in your brief, keeps its contracts, stays inside its box and limits, has no placeholder left, copes with streaming, several players and reduced motion, and you have reread it for errors.

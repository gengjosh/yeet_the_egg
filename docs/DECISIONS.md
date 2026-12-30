# Decisions made without asking (night of 2026-12-28)

- **Rare creatures are 6.5-9 studs tall (were 8-15).** Ten of them fill a pen without piling up; at 7-10 they still overlapped in 22% of pairs. Undo in `GameConfig.Heights`.
- **Mutations keep dark, middle and light tones** (`DRESSES` in `PetFactory.luau`) so the new models' detail stays visible.
- **Backups** of the place file go in `backups/`, named after their commit. Git ignores that folder.

# Last jobs of the night

- **Two new rarities, Celestial and Eternal,** hold existing creatures (Cosmic Stag, Stormfeather Phoenix, The Zeroth Hatchling), so nothing new had to be made or uploaded.
- **Saved creatures keep their saved rarity and skin.** Diamond, Void and Glitch can't be hatched any more, but anyone who has one keeps it.
- **Luck only changes the creature.** Sizes and skins have fixed odds, so one table is true for everybody.
- **"1 in X" is for one launch,** averaged over everything your number of dice can roll, in the biome where it landed. During a meteor shower it uses the tripled total.
- **Prices from the Iron slingshot upward and the cost of a rebirth went up.** See the simulation in MORNING_REPORT.md. Undo in `GameConfig.Slingshots`, `GameConfig.Trails` and `GameConfig.getRebirthCost`.
- **Volume groups are AudioFaders with one AudioLimiter,** Roblox's current replacement for SoundGroups.
- **A chat message goes to the server from 1 in 10,000** (`GameConfig.AnnounceOneIn`).
- **The first meteor shower starts 15 minutes after a server opens.**

# Row of dice and quieter lightning

- **Luck is the dice and nothing else,** so the highest possible is exactly 279,936, or 839,808 in a meteor shower. The old luck bonuses became something else instead of disappearing: a rebirth now multiplies everything your pen earns (the same x1.5, x2, x2.5...), a PERFECT! throw goes 1.1x as far, a FRAME PERFECT! 1.75x (was 1.5x). Undo in `GameConfig.getRebirthMoney` and `GameConfig.Launch`.
- **"Basic" is the slingshot already called Wooden.** Its name stays, because saves store it.
- **Creature odds are per biome and allow for the dice.** Seven dice average 525 times the luck of two, so the far biomes got much harder numbers and the first ones hardly changed. Undo in `GameConfig.Biomes`.
- **Slingshots from Inferno upward and the last two trails cost more again,** or the game would have been finished in under 9 hours.
- **The luck number in the corner is now your number of dice.**
- **Old saves:** nothing to convert. A creature keeps the odds it was hatched with, so your rarest hatch record stays too.

# Balance and content update (2026-12-29)

- **Every tuning number is in `Balance.luau`.** `python tools/sim/run.py` plays the real configs; `--what gaps` shows how often something new comes, `--what check` tests every promise (guarantees, bounce shares, old creatures).
- **The last biomes are longer:** 6, 6 and 16 km. With at least 30% per slingshot they would otherwise be over in minutes. On the map the Sky Temple is no longer than the others: metres count faster there (`GameConfig.toX`).
- **One new slingshot, Magma.** The other eight reach the rest on time.
- **Strength upgrades at the pen give 5, then 2 from the 21st and 1 from the 44th,** so there is always one close by. Old saves are converted and never lose strength.
- **Training levels cost more from level 15 on,** or trails alone would carry players through the last biomes. Levels already reached stay.
- **Bounce chances are shares of all throws:** 65% bounce at least once, 40% at least twice, 20% three times, 5% end in a MEGA BOUNCE.
- **The first hatch in a new biome is guaranteed Rare or better from Forest on.** Meadow is where everybody starts.
- **Creatures from before keep exactly what they earn.** New ones earn 10x more per biome.
- **Guarantees are hidden.** Their numbers are in `HiddenLuck.luau`, on the server only, and not in `Balance.luau`, which every player downloads. The first hatch in a biome is hidden too.
- **The odds screen shows base odds as "or better",** rounded against the player. The exact chance of one rarity can drop (a sure Epic can't be a Rare), so only "or better" keeps the promise "never lower".
- **Counters from older saves carry over** and get a target they have not passed yet.
- **Cosmic's black hole behind the finish is gone,** because the Volcano starts there now. The Sky Temple has the finish.
- **The simulator ignores rebirths.**
- **The launch pad and the training pad are built from the Meadow's own blocks and colours** (`LaunchPadBuilder`, `TrainingPadBuilder`). Of the old sculpted pads only the chevrons, the star and the dumbbell are still used.

## Giants keep their places
A new giant takes the nearest free spot on the field (`GiantField.luau`) and nobody else moves. Before, every new one re-sorted the field and the others walked through each other to new places. One full pen of 10 Mythicals stands clear, two touch at the tips; from three full pens on (30 Mythicals on one server) they crowd.

# Intro (2026-12-29)
- **It plays by itself once, for someone who has never launched.** The save remembers `IntroSeen` after finishing, skipping or a failed load. Saves with any progress count as seen. Without saving (Studio) it plays on every Play.
- **Everybody sees a short cover until their save is there.** Before that nobody can know who is new.
- **The ten seconds of loading count from joining.** After that the game starts without the intro.
- **The show runs only on that player's device.** The server anchors them in their lane, refuses other actions and lets go after 60 seconds at the latest. Nothing is given.
- **The best slingshot in it is Magma, the last one in the list.** The small one at the end is the one the player really owns.
- **The explosion takes the finish and the backdrop away** (local, until the shot ends), so the four Mythicals stand free against the sky.
- **It ends in the player's lane,** at the same place it stood them in.
- **The biome tour uses the real map.** `LifeClock` holds the train, herd, eruption and whale at the second they look best, on that device only, and lets go at the slam.
- **The crater is built for the intro** where the finish stands. The finish is hidden locally and comes back when the intro ends or is skipped.
- **The Volcano shot passes in front of the eruption,** because its boulders are solid enough to hide the egg.

## Launch bar
- **One list, `GameConfig.Launch.Zones`, decides the bar, labels, prompt, popup and distance.** The multipliers are in Balance.
- **Two bonuses have no label:** the middle of GREAT is worth 1.1x and the pale tip of the rainbow (FRAME PERFECT) 1.75x.
- **On phones the prompt is above the bar,** because the YEET button is below it.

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

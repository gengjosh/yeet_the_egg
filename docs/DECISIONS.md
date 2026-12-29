# Decisions made without asking (night of 2026-12-28)

- **Rare creatures are 6.5-9 studs tall (were 8-15).** Ten of them fill a pen without piling up; at 7-10 they still overlapped in 22% of pairs. Undo in `GameConfig.Heights`.
- **Mutations keep dark, middle and light tones** (`DRESSES` in `PetFactory.luau`) so the new models' detail stays visible.
- **Backups** of the place file go in `backups/`, named after their commit. Git ignores that folder.

# Last jobs of the night

- **Two new rarities, Celestial and Eternal,** hold existing creatures (Cosmic Stag, Stormfeather Phoenix, The Zeroth Hatchling), so nothing new had to be made or uploaded.
- **Saved creatures keep their saved rarity and skin.** Diamond, Void and Glitch can't be hatched any more, but anyone who has one keeps it.
- **Luck only changes the creature.** Sizes and skins have fixed odds, so one table is true for everybody.
- **"1 in X" is for one launch,** averaged over every face of the die, with your own luck, in the biome where it landed. During a meteor shower it uses the tripled die.
- **The die prints its real result on one face from the start.** The other five show a plain star, so nothing looks like a near miss. The old fake-out is gone.
- **Prices from the Iron slingshot upward and the cost of a rebirth went up.** See the simulation in MORNING_REPORT.md. Undo in `GameConfig.Slingshots`, `GameConfig.Trails` and `GameConfig.getRebirthCost`.
- **Volume groups are AudioFaders with one AudioLimiter,** Roblox's current replacement for SoundGroups.
- **A chat message goes to the server from 1 in 10,000** (`GameConfig.AnnounceOneIn`).
- **The first meteor shower starts 15 minutes after a server opens.**

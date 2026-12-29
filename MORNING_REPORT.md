# Morning report

Everything you asked for is built, tested in Studio and saved on this computer. **Nothing was published, and nothing went to GitHub.** Nothing was bought, and no player data was touched.

**To play it:** open `YeetAnEgg.rbxlx`. **To get the dev panel:** put your own user ID in `DevConfig.AllowedUserIds`. **To go live:** publish from Studio when you're happy.

## What needs you

1. **Listen to it.** I can't hear, so I set the sounds by measuring them. Every sound and volume is in `SoundConfig.luau` (list below).
2. **Try it on a real phone.** I only tested phone screen sizes in Studio.
3. **Check a save after publishing.** Roblox saving is off in an unpublished copy, so I could only check the data while the game was running.

## Row of dice

| Rolling | A meteor hits x279,936 | Tripled |
|---|---|---|
| ![](report/dice_1_rolling.jpg) | ![](report/dice_2_meteor.jpg) | ![](report/dice_3_tripled.jpg) |

| Luck stays on screen in flight | Two dice, both 1s | Seven dice on a phone |
|---|---|---|
| ![](report/dice_4_flight.jpg) | ![](report/dice_all_ones.jpg) | ![](report/dice_phone.jpg) |

Before (the golden die that this replaces): ![](report/after_die_x100.jpg)

- **Time from release until the dice vanish and the egg flies on:** 4.5 s with 7 dice, 3.4 s with 2, 1.8 s with 7 in fast mode. It ran at 60 frames a second.
- **Dice per slingshot:** Wooden 2, Reinforced 2, Iron 3, Gold 3, Crystal 4, Inferno 5, Storm 6, Cosmic 7. Wooden is the one you called Basic; saves store that name.

| Slingshot shop | Odds screen | What the dice can roll |
|---|---|---|
| ![](report/dice_shop.jpg) | ![](report/dice_odds.jpg) | ![](report/dice_odds_rolls.jpg) |

| Dev panel | Rebirth |
|---|---|
| ![](report/dice_devpanel.jpg) | ![](report/dice_rebirth.jpg) |

### Three changes to know about

- **Luck is only the dice now.** Your maximum of 279,936 (839,808 in a meteor shower) leaves no room for other luck bonuses. So a rebirth now multiplies the **money** your pen earns, by the same x1.5, x2 and so on. A PERFECT! throw goes 1.1x as far, and a FRAME PERFECT! 1.75x.
- **Creature odds are harder in the far biomes**, because 7 dice average 525 times the luck of 2 dice.
- **Old saves need no conversion.** Creatures keep their rarity, skin and odds. Anyone who has rebirths swaps their luck bonus for the money bonus.

## Simulation

Each run plays about 1 million launches by computer players who always buy the best thing they can afford. Real players will be slower.

| | Before tonight | With the golden die | **Now, with the dice** |
|---|---|---|---|
| $/s after 5 minutes | 130 | 90 | **88** |
| $/s after 1 hour | 11.2K | 1.97K | **2.46K** |
| $/s after 24 hours | 3.55M | 107K | **258K** |
| First Legendary | - | 20 min | **24 min** |
| First Mythic | 0.7 h | 1.6 h | **2.5 h** |
| First Secret | 1.6 h | 6.7 h | **14 h** |
| Everything bought | 1.7 h | 55 h | **63 h** (47 of 66 players within 72 h) |

With the dice but the old odds and prices, everything was bought in under 9 hours.

**Prices that went up with the dice:** Inferno 50M (was 30M), Storm 2B (800M), Cosmic 50B (20B), Plasma trail 10M (8M), Glitch trail 1B (600M).

**1 million launches with each slingshot**, in the biome its owners usually reach:

| Slingshot | Dice | Biome | Legendary | Mythic | Secret | Celestial | Eternal |
|---|---|---|---|---|---|---|---|
| Wooden | 2 | Meadow | 1 in 12,369 | 1 in 1.2 million | 1 in 124.3 million | 1 in 8.2 billion | 1 in 816.3 billion |
| Reinforced | 2 | Forest | 1 in 657 | 1 in 123,374 | 1 in 16.5 million | 1 in 1.2 billion | 1 in 122.4 billion |
| Iron | 3 | Savanna | 1 in 52 | 1 in 5,860 | 1 in 1.2 million | 1 in 70.7 million | 1 in 7 billion |
| Gold | 3 | Savanna | 1 in 52 | 1 in 5,860 | 1 in 1.2 million | 1 in 70.7 million | 1 in 7 billion |
| Crystal | 4 | Snow | 1 in 9.5 | 1 in 603 | 1 in 101,868 | 1 in 5.4 million | 1 in 533.1 million |
| Inferno | 5 | Rainbow | 1 in 2.7 | 1 in 87 | 1 in 7,789 | 1 in 345,827 | 1 in 38.1 million |
| Storm | 6 | Cosmic | 1 in 1.6 | 1 in 17 | 1 in 669 | 1 in 27,428 | 1 in 3.3 million |
| Cosmic | 7 | Cosmic | 1 in 1.5 | 1 in 5.6 | 1 in 191 | 1 in 7,837 | 1 in 932,556 |
| Cosmic | 7 | Cosmic in a meteor shower | 1 in 1.8 | 1 in 2.7 | 1 in 64 | 1 in 2,612 | 1 in 310,852 |

What came out matched the odds shown, including the odds of rolling all 6s. The rarest results come up too seldom in a million launches to check that way.

## Fewer lightning sounds

I logged every sound in one hatch of each rarity:

| Rarity | As the cracks spread | At the burst | As it lands |
|---|---|---|---|
| Common, Uncommon, Rare | - | - | - |
| Epic | - | 1 crackle | - |
| Legendary | 1 crackle | 1 crackle | - |
| Mythic, Secret, Celestial, Eternal | 1 crackle | 1 crackle | 1 thunder |

- **They never overlapped.** The crackle picks from 3 recordings and never repeats one straight away.
- **Volume** is 0.12; the old ones were 0.2 and 0.3. A filter also takes off the harsh highs.
- **Other repeats:** skin and money ticks are thinned out to 8 at most. Any moment that asks for its sound more than 9 times in 1.5 seconds goes quiet. Musical notes still come close together, because chords are made of several notes.
- **Slingshots:** I also took the low booms out of the Inferno, Storm and Cosmic releases.

## The five earlier jobs

| | Before | After |
|---|---|---|
| Cracks | ![](report/before_legendary.jpg) | ![](report/after_cracks_sides.jpg) |
| Reveal | ![](report/before_mythic.jpg) | ![](report/after_payoff_mythic.jpg) |
| Skins | ![](report/before_skins.jpg) | ![](report/after_skins.jpg) |

- **Why the cracks bunched up:** the old code started every crack within about 36 degrees of the point facing the camera. Pivots and textures were fine. They now start all over the egg, and I checked them from five sides and at sizes from 2 to 30 studs. ![](report/after_cracks_sizes.jpg)
- **Reveal:** platform, silhouette, "HOW BIG IS IT?", "WHICH SKIN?", then name, odds and $/s. All nine rarities played through at 60 frames a second. ![](report/after_how_big.jpg)
- **Meteor shower:** every 15 minutes for 2 minutes, with a start/stop button in the dev panel. In a 25-second check, no meteor came lower than 113 studs over the lane. ![](report/after_meteor_sky.jpg)
- **Volume settings:** music and effects are separate. ![](report/after_settings.jpg)

## What I tested

- **Dice:** 16 real launches through the server, all correct: every slingshot, all 1s, all 6s, each die set by hand, and a meteor shower.
- **Leaving mid-roll:** the creature was already in the player's data, and there were no errors.
- **Before the dice were added:** 58 launches across every multiplier, rarity, size and skin, with and without a shower. 57 went as expected. In the other one the shower ended while the throw was charging, so it correctly didn't count. I didn't repeat every size and skin with the dice; that code didn't change.
- **Reduce shake and flashes:** tested on the longest reveal, no lightning at all. The dice with it on were only checked outside Studio.
- **Not tested:** real phones, gamepads, sound by ear, saving online, and several players at once since tonight's changes (it passed with 3 to 8 players before them).

## Known weak spots

- The Cosmic egg has a stepped shell, so its cracks stand slightly off the surface.
- With 2 dice, most rows of "what the dice can roll" say "needs more dice".
- The thunder recording is long, so I picked a quiet 4 seconds by measuring it. Listen to that one first.

## Every sound

All are free Creator Store or built-in Roblox sounds, and nothing needs uploading. Names ending in .ogg or .mp3 are built in. Volumes are before each moment's own share, which is in the same file under `Cues`.

| Sound | ID | Volume | What it is and where it plays |
|---|---|---|---|
| Click | volume_slider.ogg | 0.35 | Tiny click. Each die landing in the row, the dice total, each skin that flicks past, money ticks. |
| Pop | 9117848644 | 0.35 | Mouth pop. Egg lands, each rarity, burst, creature lands, each size, new best. |
| Crack | 9120190904 | 1.8 | One small dry snap. Every crack in the shell. |
| Crackle | 9119577515 | 0.55 | A handful of crisp snaps. The shell flying apart, and a meteor hitting the total. |
| Rattle | 9114073627 | 0.6 | One die shaken and rolled. The dice spinning. |
| Register | 9113728049 | 0.6 | Cash drawer springing open. The "cha" of cha-ching. |
| Thump | 9119328220 | 0.35 | Soft ball kick. The gentle thump inside every big moment. |
| Bass | 9114079650 | 0.5 | Low, short bass. ONLY Legendary and rarer: their burst and their landing. |
| Note | 9120288772 | 0.3 | A tuning fork that rings an A. Every note, scale, chord and melody is made from it. |
| Ding | 1842361193 | 1.2 | Finger cymbal. A little brightness in the dice "dings", and the "ching" of cha-ching. |
| Shimmer | 9116395089 | 1.8 | Soft cluster of chimes. The glitter after most big moments. |
| Twinkle | 9125635430 | 0.25 | Chimes that sweep away. Totals of 6 and 7 dice, meteor hits, the rarest creatures and skins. |
| Static | 9116279560, 9116275998, 9116276288 (picked in turn) | 0.12 | Soft electric crackle. Legendary and up: once as the cracks spread. Epic and up: once at the burst. |
| Thunder | 9120021259 | 0.45 | Distant thunder that rolls in and away. Mythic and up: once, as the creature lands. |
| Boom | 9119328220 | 0.3 | Used to be an explosion, now a soft thump. Launch grades, slingshots, giant steps. |
| Whoosh | action_jump.mp3 | 0.4 | Air rushing past. Slingshots, flight and leaps. |
| Land | action_jump_land.mp3 | 0.45 | Feet or egg on the ground. Bounces, putting a creature down, giants walking. |
| Splat | impact_water.mp3 | 0.3 | Wet splash. A broken egg, and the Inferno slingshot. |
| Tick | volume_slider.ogg | 0.4 | Buttons, the shop, charging a throw and slingshots. |
| Wind | action_falling.ogg | 0.5 | Wind around the flying egg, louder with speed. |
| Riser | 9116409842 | 0.06 to 0.3 | Quiet riser under the climb and the cracks. |
| Music: Hub | 1840007392 | 0.13 | Normal music, "Maypole Summer". |
| Music: Meteor | 1835323368 | 0.17 | Meteor shower music, "Villain's Lair". |

## Other notes

- My smaller decisions, and how to undo them, are in `docs/DECISIONS.md`.
- Place file backups are in `backups/`, named after their commit.
- A Studio window with `i1.rbxlx`, one of my old test copies, is open. I didn't open it myself, so I left it alone. You can close it without saving.

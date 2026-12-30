--!strict
-- EffectLooks: what flows, orbits and glows around the special creatures, and every
-- number of it. CreatureEffects plays it. Nothing here makes a sound or flashes.
--
-- Sizes and heights are shares of the creature's height, so one design fits 5 studs in
-- a hand and 120 on the lawn.
--
-- A design:
--   Glow      the colour of the cloud behind it, the ring on the ground and the sparkles
--   Strands   everything made of parts; see below. The first ones are the giant ribbon
--   Veil      smooth light under the ribbon: Wide, Colors (they follow each other around
--             it), Clear; Of: which strands it runs along (the first, if missing)
--   Motes     sparkles: Texture, Rate (a second), Size, Up (shares of the height a second)
--   Halo      how see-through the cloud behind it is, if not EffectLooks.Halo.Clear
--
-- A strand is one path with links that travel along it:
--   Path      points { degrees, reach, height }. 0 degrees is in front of the creature, 90
--             its right, 180 behind it. Reach 1 is just outside its body. The path is
--             smooth and closed: after the last point it goes on to the first, a whole
--             turn further. THE RULE: from -60 to 60 degrees it stays below 0.3, or above
--             the head, so nothing ever passes the face.
--   Loops     how many times it goes around before it closes (1 if missing; 0: it turns
--             back and never passes the front)
--   Square    a square instead of a circle       Open      it has two ends (an arm)
--   Links     how many links (phones: half)      Share     they fill only this much of the path
--   Flow      turns of the whole path a second   Jump      it moves in hops this many seconds apart
--   Taper     { first, last }: size of the links at both ends
--   Twist     whole turns the links make around the path
--   Wave      { Size, Count, Rate }: sways up and down; Count waves around the path
--   Kind      "Orbit" or "Ground": gets less of the burst, and phones keep it simple
--   Items     the parts of one link:
--     Shape   "Block", "Wedge", "Ball" or "Disc" (its Size: thick, wide, wide; flat with Turn 0, 0, 90)
--     Size    along the path, up, outward. For a Wedge: thick, tall, long, as Roblox has it
--     Fill    its length is this share of a link instead, so the ribbon has no gaps
--     Color   or Colors: every link takes the next one
--     Neon, Clear (how see-through), Step (0 to 1: further along the link),
--     At (offset), Turn (degrees), Spin (turns a second)
-- Links travel towards -X of their own space. Up is +Y and away from the body is +Z.
local EffectLooks = {}

local rgb, v = Color3.fromRGB, Vector3.new
local WHITE = Color3.new(1, 1, 1)

-- NUMBERS FOR ALL OF THEM --------------------------------------------------------------
EffectLooks.Full = 5 -- this many of the nearest Legendary and rarer creatures get everything
EffectLooks.Most = 45 -- this many get at least the simple version
EffectLooks.MostShimmer = 8 -- Epics with a shimmer
EffectLooks.LookEvery = 0.5 -- seconds between two looks at who is near
EffectLooks.Keep = 0.8 -- one that has everything counts as this much closer, so two don't swap all the time
-- Studs from the camera. Calm: past this no particles, and only every second frame.
EffectLooks.Range = { Full = 480, Calm = 230, Simple = 750, Legendary = 400, Epic = 160 }
-- How close to its body the ribbon runs, in creature heights: half its width or depth, within these.
EffectLooks.Reach = { Low = 0.52, High = 0.68 }
-- Neighbours: a loop shrinks so far that it ends where the next one begins, but never under Least.
EffectLooks.Tight = { Least = 0.74, Step = 0.04 }
-- Too close to the camera it fades, so it never covers a screen. All of it, by the distance
-- to the creature in reaches; a single part by its own distance in studs.
EffectLooks.Near = { Gone = 1.15, Whole = 1.7, PartGone = 7, PartWhole = 16 }
EffectLooks.FadeTime = 0.6 -- seconds to appear or go
EffectLooks.Turn = 3.2 -- how quickly the ribbon follows when the creature turns
EffectLooks.Calm = 0.4 -- speed of everything with "Reduce shake and flashes"
EffectLooks.Burst = { Time = 1.5, Spin = 7, Motes = 26 } -- at the hatch it shoots out of the creature
-- The cloud behind it, and the ring and the light on the ground.
EffectLooks.Halo = { Size = 1.35, Clear = 0.5, Behind = 0.8 }
EffectLooks.Ground = { Reach = 1.12, Ring = 0.07, RingClear = 0.25, Light = 2.6, LightClear = 0.55, Lift = 0.35 }
EffectLooks.MostMotes = 11 -- particles a second
EffectLooks.Shimmer = { Rate = 3, Size = 0.05, Up = 0.05 } -- an Epic

-- PATHS SEVERAL DESIGNS START FROM -------------------------------------------------------
-- Low in front, high behind the head: like a frame around it.
local HOOP = { { 0, 1, 0.1 }, { 60, 1, 0.15 }, { 115, 1, 0.42 }, { 180, 1, 0.98 }, { 245, 1, 0.42 }, { 300, 1, 0.15 } }
-- Twice around: once low, once up behind it.
local SWIRL = { { 0, 1, 0.07 }, { 90, 1.02, 0.1 }, { 180, 0.95, 0.3 }, { 270, 1, 0.24 }, { 360, 0.95, 0.21 }, { 440, 1.04, 0.34 }, { 540, 1.04, 1.04 }, { 640, 1.04, 0.3 } }

local function circle(reach: number, height: number): any
	return { { 0, reach, height }, { 180, reach, height } }
end
-- Things that circle it slowly: low in front, at its shoulders behind.
local function orbit(links: number, speed: number, items: any, high: number?): any
	local top = high or 0.78
	return { Kind = "Orbit", Links = links, Flow = speed, Wave = { Size = 0.025, Count = 3, Rate = 1.1 }, Items = items,
		Path = { { 0, 1.18, 0.17 }, { 90, 1.2, 0.36 }, { 180, 1.16, top }, { 270, 1.2, 0.36 } } }
end
-- Pieces lying on the ground around its feet.
local function ground(links: number, reach: number, speed: number, items: any): any
	return { Kind = "Ground", Links = links, Flow = speed, Items = items, Path = circle(reach, 0.012) }
end

-- THE RIBBONS OF THE MYTHICALS ------------------------------------------------------------
local Mythic: { [string]: any } = {
	-- A band of sunlight: gold and cream tiles with a crown of rays along the top.
	["Omega Yolk Dragon"] = {
		Glow = rgb(255, 196, 60),
		Strands = {
			{ Path = HOOP, Links = 11, Flow = 0.035, Items = {
				{ Shape = "Block", Fill = 0.52, Size = v(0, 0.13, 0.03), Color = rgb(255, 190, 30) },
				{ Shape = "Block", Fill = 0.52, Size = v(0, 0.1, 0.045), Color = rgb(255, 244, 200), Step = 0.5 },
				{ Shape = "Wedge", Fill = 0.42, Size = v(0.028, 0.1, 0), Color = rgb(255, 128, 24), At = v(0, 0.112, 0), Turn = v(0, 90, 0) },
			} },
			orbit(6, -0.03, { -- little fried suns
				{ Shape = "Disc", Size = v(0.022, 0.12, 0.12), Color = rgb(255, 250, 232), Turn = v(0, 0, 90) },
				{ Shape = "Ball", Size = v(0.065, 0.065, 0.065), Color = rgb(255, 176, 20), At = v(0, 0.02, 0), Neon = true },
			}),
			ground(8, 1.32, 0.02, { { Shape = "Wedge", Size = v(0.09, 0.02, 0.2), Colors = { rgb(255, 176, 20), rgb(255, 226, 110) }, Turn = v(0, 180, 0) } }),
		},
		Veil = { Wide = 0.21, Colors = { rgb(255, 220, 100), rgb(255, 150, 30) }, Clear = 0.42 },
		Motes = { Texture = "Spark", Rate = 9, Size = 0.04, Up = 0.12 },
	},
	-- A stream of ice splinters that winds around it twice.
	["Cryo Leviathan"] = {
		Glow = rgb(90, 220, 255),
		Strands = {
			{ Path = { { 0, 1, 0.06 }, { 80, 1.02, 0.16 }, { 145, 1, 0.86 }, { 185, 1, 0.96 }, { 230, 1, 0.5 }, { 285, 1, 0.2 }, { 360, 0.94, 0.19 }, { 435, 1.02, 0.18 }, { 495, 1.04, 0.5 }, { 540, 1.05, 0.98 }, { 580, 1.02, 0.86 }, { 640, 1.02, 0.14 } },
				Loops = 2, Links = 14, Flow = 0.02, Wave = { Size = 0.012, Count = 6, Rate = 1.2 }, Items = {
				{ Shape = "Wedge", Size = v(0.05, 0.085, 0.22), Colors = { rgb(80, 170, 250), rgb(50, 120, 226), rgb(130, 214, 255) }, At = v(0, 0.05, 0.012), Turn = v(0, 90, 20) },
				{ Shape = "Wedge", Size = v(0.04, 0.07, 0.18), Color = rgb(230, 250, 255), At = v(0, -0.045, 0.012), Turn = v(180, 90, 20), Step = 0.36 },
				{ Shape = "Block", Size = v(0.13, 0.036, 0.036), Color = rgb(130, 250, 255), Neon = true, At = v(0, 0.045, 0.01), Turn = v(45, 0, -40), Step = 0.68 },
			} },
			orbit(5, 0.025, { -- snow stars
				{ Shape = "Block", Size = v(0.13, 0.03, 0.026), Color = rgb(226, 248, 255), Turn = v(0, 0, 45), Spin = 0.12 },
				{ Shape = "Block", Size = v(0.13, 0.03, 0.026), Color = rgb(120, 236, 255), Neon = true, Turn = v(0, 0, -45), Spin = 0.12 },
			}),
			ground(6, 1.25, 0, { { Shape = "Wedge", Size = v(0.05, 0.13, 0.08), Colors = { rgb(120, 214, 255), rgb(206, 244, 255) }, At = v(0, 0.045, 0), Turn = v(-18, 0, 0) } }),
		},
		Veil = { Wide = 0.1, Colors = { rgb(190, 244, 255), rgb(90, 170, 255) }, Clear = 0.35 },
		Motes = { Texture = "Spark", Rate = 8, Size = 0.04, Up = 0.03 },
	},
	-- An avalanche that never ends: broken slabs of ice, snow and frozen earth, tumbling.
	["Frostquake Mammoth"] = {
		Glow = rgb(140, 206, 255),
		Strands = {
			{ Path = { { 0, 1.12, 0.09 }, { 45, 1.12, 0.05 }, { 95, 1.15, 0.24 }, { 140, 1.12, 0.5 }, { 180, 1.1, 0.78 }, { 220, 1.12, 0.5 }, { 265, 1.15, 0.24 }, { 315, 1.12, 0.05 } },
				Links = 12, Flow = 0.03, Wave = { Size = 0.03, Count = 5, Rate = 2 }, Items = {
				{ Shape = "Block", Size = v(0.17, 0.14, 0.045), Colors = { rgb(130, 196, 246), rgb(84, 128, 210), rgb(190, 232, 255) }, Turn = v(10, 14, 24), Spin = 0.05 },
				{ Shape = "Wedge", Size = v(0.1, 0.1, 0.14), Color = rgb(246, 251, 255), At = v(0, 0.045, 0.02), Turn = v(20, 30, -18), Step = 0.36, Spin = -0.07 },
				{ Shape = "Wedge", Size = v(0.085, 0.1, 0.13), Colors = { rgb(64, 72, 124), rgb(92, 84, 116) }, At = v(0, -0.03, -0.01), Turn = v(0, 60, 25), Step = 0.68, Spin = 0.09 },
			} },
			orbit(6, -0.02, { { Shape = "Ball", Size = v(0.085, 0.085, 0.085), Colors = { rgb(255, 255, 255), rgb(196, 228, 255) } } }, 0.95),
			ground(8, 1.38, 0, { -- the ground broke open
				{ Shape = "Block", Size = v(0.035, 0.012, 0.26), Color = rgb(120, 230, 255), Neon = true, Turn = v(0, 14, 0) },
				{ Shape = "Block", Size = v(0.028, 0.012, 0.15), Color = rgb(120, 230, 255), Neon = true, At = v(0.03, 0, 0.17), Turn = v(0, -38, 0) },
			}),
		},
		Veil = { Wide = 0.17, Colors = { rgb(240, 249, 255), rgb(170, 214, 255) }, Clear = 0.42 },
		Motes = { Texture = "Smoke", Rate = 5, Size = 0.09, Up = 0.03 },
	},
	-- A scarf of fire, thrown over one shoulder, with tongues that lick backwards.
	["Hellwing Dragon"] = {
		Glow = rgb(255, 96, 24),
		Strands = {
			{ Path = { { 0, 1, 0.08 }, { 55, 1.05, 0.1 }, { 105, 1.1, 0.46 }, { 150, 1.05, 1 }, { 195, 1.05, 1.08 }, { 245, 1.05, 0.5 }, { 295, 1, 0.2 }, { 330, 1, 0.12 } },
				Links = 13, Flow = 0.055, Wave = { Size = 0.022, Count = 5, Rate = 4 }, Items = {
				{ Shape = "Block", Fill = 1.08, Size = v(0, 0.06, 0.035), Colors = { rgb(196, 24, 22), rgb(232, 52, 20) } },
				{ Shape = "Wedge", Fill = 0.95, Size = v(0.034, 0.13, 0), Colors = { rgb(255, 106, 20), rgb(240, 70, 18) }, At = v(0, 0.09, 0), Turn = v(0, 90, 0), Step = 0.2 },
				{ Shape = "Wedge", Fill = 0.6, Size = v(0.05, 0.07, 0), Color = rgb(255, 214, 70), Neon = true, At = v(0, 0.06, 0), Turn = v(0, 90, 0), Step = 0.32 },
			} },
			orbit(7, 0.045, { { Shape = "Block", Size = v(0.04, 0.04, 0.04), Colors = { rgb(255, 170, 40), rgb(255, 90, 20) }, Neon = true, Turn = v(45, 0, 45), Spin = 0.3 } }, 1.05),
			ground(8, 1.26, -0.03, { { Shape = "Wedge", Size = v(0.05, 0.075, 0.12), Colors = { rgb(255, 120, 24), rgb(255, 200, 60) }, At = v(0, 0.03, 0), Turn = v(0, 90, 0) } }),
		},
		Veil = { Wide = 0.18, Colors = { rgb(255, 130, 20), rgb(236, 40, 20) }, Clear = 0.4 },
		Motes = { Texture = "Fire", Rate = 8, Size = 0.06, Up = 0.28 },
	},
	-- A chain of black rock, every second link on its side, with lava inside.
	["Caldera Colossus"] = {
		Glow = rgb(255, 120, 24),
		Strands = {
			{ Path = { { 0, 1.1, 0.09 }, { 60, 1.12, 0.12 }, { 120, 1.12, 0.34 }, { 180, 1.1, 0.86 }, { 240, 1.12, 0.6 }, { 300, 1.12, 0.16 } },
				Links = 8, Flow = 0.018, Items = {
				{ Shape = "Block", Fill = 0.6, Size = v(0, 0.046, 0.06), Color = rgb(58, 48, 62), At = v(0, 0.058, 0) },
				{ Shape = "Block", Fill = 0.6, Size = v(0, 0.046, 0.06), Color = rgb(58, 48, 62), At = v(0, -0.058, 0) },
				{ Shape = "Block", Size = v(0.048, 0.162, 0.068), Color = rgb(96, 78, 90), Step = -0.26 },
				{ Shape = "Block", Size = v(0.048, 0.162, 0.068), Color = rgb(96, 78, 90), Step = 0.26 },
				{ Shape = "Block", Fill = 0.6, Size = v(0, 0.056, 0.15), Color = rgb(78, 60, 72), Step = 0.5 },
				{ Shape = "Block", Fill = 0.4, Size = v(0, 0.03, 0.165), Colors = { rgb(255, 130, 24), rgb(255, 180, 50) }, Neon = true, Step = 0.5 },
			} },
			orbit(3, 0.022, { -- lumps of lava
				{ Shape = "Block", Size = v(0.085, 0.075, 0.08), Color = rgb(66, 52, 62), Turn = v(20, 0, 30), Spin = 0.08 },
				{ Shape = "Block", Size = v(0.092, 0.024, 0.088), Color = rgb(255, 150, 30), Neon = true, Turn = v(20, 0, 30), Spin = 0.08 },
			}),
			ground(4, 1.32, 0, { { Shape = "Block", Size = v(0.05, 0.012, 0.24), Colors = { rgb(255, 120, 20), rgb(255, 190, 50) }, Neon = true, Turn = v(0, 22, 0) } }),
		},
		Veil = { Wide = 0.07, Colors = { rgb(255, 110, 20), rgb(255, 190, 60) }, Clear = 0.25 },
		Motes = { Texture = "Fire", Rate = 7, Size = 0.045, Up = 0.22 },
	},
	-- A stream of sea water with foam on its waves, twice around.
	["Tidecrown Kraken"] = {
		Glow = rgb(60, 236, 226),
		Strands = {
			{ Path = SWIRL, Loops = 2, Links = 14, Flow = 0.03, Wave = { Size = 0.016, Count = 7, Rate = 2.4 }, Items = {
				{ Shape = "Wedge", Fill = 0.8, Size = v(0.05, 0.1, 0), Colors = { rgb(46, 150, 236), rgb(70, 206, 240) }, At = v(0, 0.1, 0), Turn = v(0, 90, 0), Clear = 0.1 },
				{ Shape = "Block", Size = v(0.05, 0.036, 0.075), Color = rgb(244, 255, 255), At = v(0, 0.14, 0), Step = -0.36 },
				{ Shape = "Block", Fill = 0.5, Size = v(0, 0.034, 0.05), Colors = { rgb(30, 96, 206), rgb(170, 250, 250) }, At = v(0, -0.045, 0), Step = 0.4 },
			} },
			orbit(8, 0.02, { { Shape = "Ball", Size = v(0.08, 0.08, 0.08), Colors = { rgb(170, 250, 250), rgb(110, 210, 255) }, Clear = 0.4 } }, 0.95),
			ground(8, 1.3, 0.03, { { Shape = "Block", Size = v(0.2, 0.012, 0.03), Colors = { rgb(236, 255, 255), rgb(90, 226, 236) } } }),
		},
		Veil = { Wide = 0.15, Colors = { rgb(60, 200, 240), rgb(34, 116, 240) }, Clear = 0.25 },
		Motes = { Texture = "Spark", Rate = 7, Size = 0.035, Up = 0.14 },
	},
	-- Northern lights: tall curtains of light that hang behind it, and lanterns around it.
	["Aurora Qilin"] = {
		Glow = rgb(110, 255, 196),
		Strands = {
			{ Path = { { 62, 1.05, 0.5 }, { 105, 1.1, 0.62 }, { 150, 0.95, 0.78 }, { 180, 1.02, 0.84 }, { 210, 0.95, 0.78 }, { 255, 1.1, 0.62 }, { 298, 1.05, 0.5 },
				{ 262, 1.42, 0.7 }, { 215, 1.35, 0.92 }, { 180, 1.4, 1 }, { 145, 1.35, 0.92 }, { 98, 1.42, 0.7 } },
				Loops = 0, Links = 9, Flow = 0.022, Wave = { Size = 0.04, Count = 4, Rate = 1.1 }, Items = {
				{ Shape = "Block", Fill = 0.25, Size = v(0, 0.5, 0.014), Color = rgb(80, 255, 170), Clear = 0.3 },
				{ Shape = "Block", Fill = 0.25, Size = v(0, 0.36, 0.014), Color = rgb(70, 220, 255), Clear = 0.3, At = v(0, 0.05, 0), Step = 0.25 },
				{ Shape = "Block", Fill = 0.25, Size = v(0, 0.44, 0.014), Color = rgb(120, 140, 255), Clear = 0.3, At = v(0, -0.02, 0), Step = 0.5 },
				{ Shape = "Block", Fill = 0.25, Size = v(0, 0.3, 0.014), Color = rgb(206, 120, 255), Clear = 0.3, At = v(0, 0.06, 0), Step = 0.75 },
			} },
			{ Kind = "Orbit", Path = circle(1.02, 0.1), Links = 6, Flow = -0.03, Wave = { Size = 0.03, Count = 3, Rate = 1.4 }, Items = { -- paper lanterns
				{ Shape = "Block", Size = v(0.06, 0.075, 0.06), Colors = { rgb(140, 255, 210), rgb(200, 160, 255), rgb(130, 226, 255) }, Neon = true },
				{ Shape = "Disc", Size = v(0.018, 0.085, 0.085), Color = rgb(255, 214, 110), At = v(0, 0.045, 0), Turn = v(0, 0, 90) },
			} },
			ground(8, 1.25, 0.02, { { Shape = "Block", Size = v(0.05, 0.012, 0.05), Colors = { rgb(120, 255, 200), rgb(200, 150, 255) }, Neon = true, Turn = v(0, 45, 0) } }),
		},
		Veil = { Wide = 0.62, Colors = { rgb(90, 255, 180), rgb(90, 200, 255), rgb(190, 130, 255), rgb(90, 200, 255) }, Clear = 0.8 },
		Motes = { Texture = "Spark", Rate = 9, Size = 0.04, Up = 0.05 },
	},
	-- A broken strip of picture: a square loop of pixels that skips instead of flowing.
	ERR_EGG_NOT_FOUND = {
		Glow = rgb(255, 40, 210),
		Strands = {
			{ Path = { { 0, 0.98, 0.09 }, { 45, 0.98, 0.09 }, { 90, 0.98, 0.3 }, { 135, 0.98, 0.82 }, { 180, 0.98, 0.94 }, { 225, 0.98, 0.7 }, { 270, 0.98, 0.3 }, { 315, 0.98, 0.09 } },
				Square = true, Links = 9, Flow = 0.05, Jump = 0.5, Items = {
				{ Shape = "Block", Fill = 0.5, Size = v(0, 0.075, 0.03), Color = rgb(255, 0, 200), Neon = true, At = v(0, 0.0375, 0) },
				{ Shape = "Block", Fill = 0.5, Size = v(0, 0.075, 0.03), Color = rgb(26, 20, 44), At = v(0, -0.0375, 0) },
				{ Shape = "Block", Fill = 0.5, Size = v(0, 0.075, 0.03), Color = rgb(236, 236, 255), At = v(0, 0.0375, 0), Step = 0.5 },
				{ Shape = "Block", Fill = 0.5, Size = v(0, 0.075, 0.03), Color = rgb(0, 240, 220), Neon = true, At = v(0, -0.0375, 0), Step = 0.5 },
			} },
			{ Kind = "Orbit", Path = { { 0, 1.2, 0.2 }, { 90, 1.15, 0.5 }, { 180, 1.1, 1.05 }, { 270, 1.15, 0.5 } }, Links = 10, Flow = -0.06, Jump = 0.5, Items = {
				{ Shape = "Block", Size = v(0.055, 0.055, 0.055), Colors = { rgb(255, 0, 200), rgb(40, 32, 66), rgb(0, 255, 220), rgb(240, 240, 255) } },
			} },
			ground(8, 1.2, 0.05, { { Shape = "Block", Size = v(0.11, 0.012, 0.11), Colors = { rgb(255, 0, 200), rgb(0, 240, 220) }, Neon = true, Clear = 0.25 } }),
		},
		Motes = { Texture = "Square", Rate = 9, Size = 0.028, Up = 0.1 },
	},
	-- The void reaches for it: four dark arms rise out of the ground and close above it.
	["Eggsistential Dread"] = {
		Glow = rgb(150, 70, 255),
		Strands = {
			{ Path = { { 96, 1.25, -0.02 }, { 100, 1.38, 0.35 }, { 112, 1.3, 0.72 }, { 136, 1.02, 1.04 }, { 165, 0.6, 1.2 } }, Open = true, Links = 9, Taper = { 1.25, 0.35 }, Wave = { Size = 0.035, Count = 1, Rate = 1 }, Items = {
				{ Shape = "Block", Fill = 1.12, Size = v(0, 0.1, 0.1), Colors = { rgb(40, 22, 72), rgb(70, 34, 124) } } } },
			{ Path = { { 264, 1.25, -0.02 }, { 260, 1.38, 0.35 }, { 248, 1.3, 0.72 }, { 224, 1.02, 1.04 }, { 195, 0.6, 1.2 } }, Open = true, Links = 9, Taper = { 1.25, 0.35 }, Wave = { Size = 0.035, Count = 1, Rate = 1.2 }, Items = {
				{ Shape = "Block", Fill = 1.12, Size = v(0, 0.1, 0.1), Colors = { rgb(40, 22, 72), rgb(70, 34, 124) } } } },
			{ Path = { { 150, 1.1, -0.02 }, { 146, 1.4, 0.25 }, { 138, 1.45, 0.55 }, { 122, 1.35, 0.78 }, { 104, 1.4, 0.92 } }, Open = true, Links = 7, Taper = { 1.1, 0.35 }, Wave = { Size = 0.03, Count = 1, Rate = 1.4 }, Items = {
				{ Shape = "Block", Fill = 1.12, Size = v(0, 0.085, 0.085), Colors = { rgb(70, 34, 124), rgb(104, 50, 170) } } } },
			{ Path = { { 210, 1.1, -0.02 }, { 214, 1.4, 0.25 }, { 222, 1.45, 0.55 }, { 238, 1.35, 0.78 }, { 256, 1.4, 0.92 } }, Open = true, Links = 7, Taper = { 1.1, 0.35 }, Wave = { Size = 0.03, Count = 1, Rate = 1.3 }, Items = {
				{ Shape = "Block", Fill = 1.12, Size = v(0, 0.085, 0.085), Colors = { rgb(70, 34, 124), rgb(104, 50, 170) } } } },
			{ Path = circle(1.05, 0.1), Links = 12, Flow = -0.025, Wave = { Size = 0.02, Count = 3, Rate = 1 }, Items = { -- shell splinters that are pulled around
				{ Shape = "Wedge", Size = v(0.035, 0.075, 0.12), Colors = { rgb(236, 226, 214), rgb(176, 96, 255), rgb(44, 24, 78) }, Turn = v(0, 90, 18) } } },
			ground(8, 1.2, -0.04, { { Shape = "Wedge", Size = v(0.05, 0.02, 0.26), Colors = { rgb(120, 50, 220), rgb(40, 20, 74) }, Turn = v(0, 60, 0) } }),
		},
		Veil = { Wide = 0.09, Colors = { rgb(140, 60, 255), rgb(90, 30, 200) }, Clear = 0.5, Of = { 5 } },
		Motes = { Texture = "Smoke", Rate = 5, Size = 0.1, Up = 0.09 },
	},
	-- Two comets chase each other on crossing paths, with tails of stars.
	["Cosmic Stag"] = {
		Glow = rgb(130, 170, 255),
		Strands = {
			{ Path = { { 0, 1.12, 0.09 }, { 90, 1.15, 0.16 }, { 180, 1.12, 0.7 }, { 255, 1.15, 0.95 }, { 310, 1.15, 0.32 } }, Links = 10, Share = 0.7, Flow = 0.06, Taper = { 1.7, 0.4 }, Items = {
				{ Shape = "Block", Size = v(0.075, 0.075, 0.024), Colors = { rgb(255, 226, 110), rgb(200, 140, 255), rgb(120, 230, 255) }, Neon = true, At = v(0, 0, 0.004), Turn = v(0, 0, 45) },
				{ Shape = "Block", Size = v(0.075, 0.075, 0.03), Colors = { rgb(255, 150, 50), rgb(110, 60, 210), rgb(40, 120, 230) } },
			} },
			{ Path = { { 0, 1.02, 0.17 }, { 50, 1.02, 0.3 }, { 105, 1.02, 0.95 }, { 180, 1, 0.7 }, { 270, 1.02, 0.16 } }, Links = 10, Share = 0.7, Flow = 0.06, Taper = { 1.7, 0.4 }, Items = {
				{ Shape = "Block", Size = v(0.075, 0.075, 0.024), Colors = { rgb(120, 230, 255), rgb(255, 226, 110), rgb(240, 140, 255) }, Neon = true, At = v(0, 0, 0.004), Turn = v(0, 0, 45) },
				{ Shape = "Block", Size = v(0.075, 0.075, 0.03), Colors = { rgb(40, 120, 230), rgb(255, 150, 50), rgb(150, 50, 200) } },
			} },
			{ Kind = "Orbit", Path = { { 0, 1.3, 0.14 }, { 90, 1.35, 0.55 }, { 180, 1.25, 1.1 }, { 270, 1.35, 0.55 } }, Links = 4, Flow = -0.018, Items = { -- planets with a ring
				{ Shape = "Ball", Size = v(0.12, 0.12, 0.12), Colors = { rgb(255, 160, 90), rgb(110, 200, 255), rgb(236, 120, 190), rgb(150, 230, 150) } },
				{ Shape = "Disc", Size = v(0.014, 0.21, 0.21), Colors = { rgb(255, 226, 150), rgb(226, 246, 255) }, Turn = v(16, 0, 74) },
			} },
			ground(9, 1.25, 0.015, { { Shape = "Block", Size = v(0.05, 0.012, 0.05), Colors = { rgb(255, 230, 130), rgb(150, 220, 255), rgb(200, 150, 255) }, Neon = true, Turn = v(0, 45, 0) } }),
		},
		Veil = { Wide = 0.07, Colors = { rgb(170, 120, 255), rgb(110, 210, 255) }, Clear = 0.35, Of = { 1, 2 } },
		Motes = { Texture = "Spark", Rate = 10, Size = 0.045, Up = 0.04 },
	},
	-- A laurel of storm feathers that stands behind it, with lightning for a stem.
	["Stormfeather Phoenix"] = {
		Glow = rgb(255, 224, 80),
		Strands = {
			{ Path = { { 0, 0.98, 0.05 }, { 50, 1.02, 0.07 }, { 88, 1.12, 0.3 }, { 122, 1.12, 0.82 }, { 155, 1.02, 1.12 }, { 205, 1.02, 1.12 }, { 238, 1.12, 0.82 }, { 272, 1.12, 0.3 }, { 310, 1.02, 0.07 } },
				Links = 11, Flow = 0.028, Items = {
				{ Shape = "Wedge", Size = v(0.034, 0.1, 0.27), Colors = { rgb(36, 82, 210), rgb(84, 156, 250) }, At = v(0.03, 0.085, -0.01), Turn = v(0, 90, 32) },
				{ Shape = "Wedge", Size = v(0.034, 0.1, 0.27), Colors = { rgb(170, 220, 255), rgb(28, 54, 156) }, At = v(0.03, -0.085, -0.01), Turn = v(180, 90, 32), Step = 0.5 },
				{ Shape = "Block", Fill = 0.62, Size = v(0, 0.026, 0.04), Color = rgb(255, 224, 60), Neon = true, Turn = v(0, 0, 26) },
				{ Shape = "Block", Fill = 0.62, Size = v(0, 0.026, 0.04), Color = rgb(255, 224, 60), Neon = true, Turn = v(0, 0, -26), Step = 0.5 },
			} },
			orbit(5, -0.022, { { Shape = "Wedge", Size = v(0.024, 0.06, 0.17), Colors = { rgb(255, 226, 80), rgb(120, 190, 255) }, Turn = v(0, 90, 24) } }, 1.05),
			ground(4, 1.3, 0.03, { -- bolts on the ground
				{ Shape = "Block", Size = v(0.035, 0.012, 0.15), Color = rgb(255, 230, 90), Neon = true, At = v(0, 0, -0.05), Turn = v(0, 30, 0) },
				{ Shape = "Block", Size = v(0.035, 0.012, 0.15), Color = rgb(255, 230, 90), Neon = true, At = v(0, 0, 0.05), Turn = v(0, -30, 0) },
			}),
		},
		Veil = { Wide = 0.13, Colors = { rgb(110, 190, 255), rgb(40, 90, 230) }, Clear = 0.4 },
		Motes = { Texture = "Spark", Rate = 9, Size = 0.045, Up = 0.1 },
	},
	-- Where everything began: a double helix in every colour, held by golden rungs.
	["The Zeroth Hatchling"] = {
		Glow = rgb(255, 236, 180),
		Strands = {
			{ Path = HOOP, Links = 15, Flow = 0.028, Twist = 4, Items = {
				{ Shape = "Ball", Size = v(0.088, 0.088, 0.088), Colors = { rgb(255, 90, 130), rgb(255, 150, 60), rgb(255, 220, 70), rgb(110, 236, 130), rgb(80, 200, 255), rgb(110, 120, 255), rgb(200, 110, 255) }, At = v(0, 0.088, 0) },
				{ Shape = "Ball", Size = v(0.088, 0.088, 0.088), Colors = { rgb(80, 200, 255), rgb(110, 120, 255), rgb(200, 110, 255), rgb(255, 90, 130), rgb(255, 150, 60), rgb(255, 220, 70), rgb(110, 236, 130) }, At = v(0, -0.088, 0) },
				{ Shape = "Block", Size = v(0.034, 0.15, 0.034), Color = rgb(255, 210, 90) },
			} },
			{ Kind = "Orbit", Path = { { 0, 1.32, 0.13 }, { 90, 1.32, 0.5 }, { 180, 1.2, 1.12 }, { 270, 1.32, 0.5 } }, Links = 3, Flow = -0.02, Items = { -- the first eggs
				{ Shape = "Ball", Size = v(0.085, 0.085, 0.085), Colors = { rgb(255, 250, 236), rgb(255, 214, 226), rgb(214, 240, 255) }, At = v(0, -0.02, 0) },
				{ Shape = "Ball", Size = v(0.062, 0.062, 0.062), Colors = { rgb(255, 250, 236), rgb(255, 214, 226), rgb(214, 240, 255) }, At = v(0, 0.025, 0) },
			} },
			ground(6, 1.3, 0.03, { { Shape = "Block", Size = v(0.17, 0.012, 0.045), Colors = { rgb(255, 90, 130), rgb(255, 150, 60), rgb(255, 220, 70), rgb(110, 236, 130), rgb(80, 200, 255), rgb(110, 120, 255), rgb(200, 110, 255) }, Neon = true } }),
		},
		Veil = { Wide = 0.2, Colors = { rgb(255, 120, 150), rgb(255, 220, 110), rgb(120, 240, 170), rgb(110, 190, 255), rgb(200, 130, 255) }, Clear = 0.5 },
		Motes = { Texture = "Spark", Rate = 11, Size = 0.045, Up = 0.1 },
	},
	-- A veil of night sky, very wide and thin, hemmed with stars.
	["Starveil Jellyfish"] = {
		Glow = rgb(170, 130, 255),
		Strands = {
			{ Path = { { 0, 1.05, 0.13 }, { 45, 1.1, 0.13 }, { 90, 1.15, 0.38 }, { 125, 1.15, 0.36 }, { 155, 1.1, 0.8 }, { 180, 1.1, 1 }, { 205, 1.1, 0.8 }, { 235, 1.15, 0.36 }, { 270, 1.15, 0.38 }, { 315, 1.1, 0.13 } },
				Links = 15, Flow = 0.02, Wave = { Size = 0.02, Count = 4, Rate = 1.2 }, Items = {
				{ Shape = "Block", Fill = 1.04, Size = v(0, 0.2, 0.012), Colors = { rgb(60, 50, 160), rgb(92, 66, 200), rgb(48, 70, 180) }, Clear = 0.35 },
				{ Shape = "Block", Size = v(0.055, 0.055, 0.03), Color = rgb(255, 236, 150), Neon = true, At = v(0, 0.1, 0), Turn = v(0, 0, 45) },
				{ Shape = "Block", Size = v(0.055, 0.055, 0.03), Color = rgb(150, 236, 255), Neon = true, At = v(0, -0.1, 0), Turn = v(0, 0, 45), Step = 0.5 },
			} },
			orbit(4, 0.018, { -- moons, half of each in the dark
				{ Shape = "Ball", Size = v(0.1, 0.1, 0.1), Colors = { rgb(236, 226, 255), rgb(255, 214, 236) } },
				{ Shape = "Ball", Size = v(0.095, 0.095, 0.095), Color = rgb(70, 56, 150), At = v(0.016, -0.006, 0.01) },
			}, 1.08),
			ground(5, 1.25, -0.02, { { Shape = "Block", Size = v(0.05, 0.012, 0.05), Colors = { rgb(200, 160, 255), rgb(150, 236, 255) }, Neon = true, Turn = v(0, 45, 0) } }),
		},
		Veil = { Wide = 0.26, Colors = { rgb(150, 110, 255), rgb(100, 170, 255), rgb(230, 130, 255), rgb(100, 170, 255) }, Clear = 0.45 },
		Motes = { Texture = "Spark", Rate = 10, Size = 0.04, Up = -0.04 },
	},
	-- Overlapping plates of crust, like a tail that curls over it, with fire between them.
	["Cinderplate Scorpion"] = {
		Glow = rgb(255, 110, 30),
		Strands = {
			{ Path = { { 0, 1.08, 0.08 }, { 60, 1.1, 0.09 }, { 100, 1.15, 0.22 }, { 140, 1.1, 0.6 }, { 180, 0.92, 1.16 }, { 220, 1.1, 0.6 }, { 260, 1.15, 0.22 }, { 300, 1.1, 0.09 } },
				Links = 14, Flow = 0.024, Items = {
				{ Shape = "Block", Fill = 0.98, Size = v(0, 0.125, 0.034), Colors = { rgb(70, 46, 52), rgb(48, 36, 46) }, At = v(0, 0, 0.022), Turn = v(0, 22, 0) },
				{ Shape = "Block", Fill = 0.6, Size = v(0, 0.15, 0.03), Colors = { rgb(255, 150, 30), rgb(255, 96, 20) }, Neon = true, At = v(0, 0, -0.012), Step = 0.5 },
				{ Shape = "Wedge", Size = v(0.05, 0.075, 0.09), Color = rgb(120, 66, 56), At = v(0, 0.105, 0.03), Turn = v(0, 90, 0) },
			} },
			orbit(4, -0.025, { -- drops of lava
				{ Shape = "Ball", Size = v(0.06, 0.06, 0.06), Color = rgb(255, 130, 24), Neon = true },
				{ Shape = "Block", Size = v(0.032, 0.05, 0.032), Color = rgb(255, 200, 70), Neon = true, At = v(0, 0.045, 0), Turn = v(0, 45, 0) },
			}),
			ground(6, 1.32, 0, { { Shape = "Block", Size = v(0.15, 0.014, 0.12), Color = rgb(58, 42, 50), Turn = v(0, 20, 0) } }),
		},
		Veil = { Wide = 0.165, Colors = { rgb(255, 150, 30), rgb(255, 80, 20) }, Clear = 0.3 },
		Motes = { Texture = "Fire", Rate = 7, Size = 0.045, Up = 0.24 },
	},
	-- A garland of kelp and coral that rides over the waves.
	["Reefmane Sea Dragon"] = {
		Glow = rgb(90, 246, 210),
		Strands = {
			{ Path = { { 0, 1.05, 0.14 }, { 45, 1.08, 0.06 }, { 85, 1.12, 0.34 }, { 118, 1.12, 0.2 }, { 150, 1.08, 0.74 }, { 180, 1.05, 0.56 }, { 210, 1.08, 1 }, { 242, 1.12, 0.36 }, { 275, 1.12, 0.42 }, { 315, 1.08, 0.06 } },
				Links = 12, Flow = 0.024, Wave = { Size = 0.014, Count = 5, Rate = 1.5 }, Items = {
				{ Shape = "Wedge", Size = v(0.036, 0.095, 0.22), Colors = { rgb(40, 190, 120), rgb(130, 230, 110) }, At = v(0.02, 0.075, 0), Turn = v(0, 90, 32) },
				{ Shape = "Wedge", Size = v(0.036, 0.095, 0.22), Colors = { rgb(20, 150, 130), rgb(60, 210, 150) }, At = v(0.02, -0.07, 0), Turn = v(180, 90, 32), Step = 0.5 },
				{ Shape = "Block", Size = v(0.045, 0.13, 0.045), Colors = { rgb(255, 96, 130), rgb(255, 150, 70), rgb(240, 120, 220) }, At = v(0, 0.05, 0.035), Turn = v(20, 0, -22), Step = 0.25 },
				{ Shape = "Ball", Size = v(0.055, 0.055, 0.055), Colors = { rgb(255, 246, 236), rgb(255, 210, 226) }, At = v(0, -0.005, 0.03), Step = 0.72 },
			} },
			orbit(3, 0.04, { -- small fish
				{ Shape = "Block", Size = v(0.1, 0.055, 0.03), Colors = { rgb(255, 196, 60), rgb(255, 120, 150) } },
				{ Shape = "Wedge", Size = v(0.022, 0.07, 0.055), Colors = { rgb(255, 240, 180), rgb(255, 200, 210) }, At = v(0.068, 0, 0), Turn = v(0, 90, 0) },
			}, 0.92),
			ground(4, 1.3, 0.02, { { Shape = "Block", Size = v(0.19, 0.012, 0.03), Colors = { rgb(200, 255, 236), rgb(70, 220, 200) } } }),
		},
		Veil = { Wide = 0.075, Colors = { rgb(30, 170, 140), rgb(50, 210, 190) }, Clear = 0.12 },
		Motes = { Texture = "Spark", Rate = 7, Size = 0.035, Up = 0.13 },
	},
	-- A thunderhead: a road of dark cloud, and a golden bolt that runs through it.
	["Tempest Serpent"] = {
		Glow = rgb(255, 214, 90),
		Strands = {
			{ Path = { { 0, 1.02, 0.08 }, { 90, 1.06, 0.12 }, { 180, 1, 0.38 }, { 270, 1.04, 0.24 }, { 360, 1.02, 0.2 }, { 440, 1.1, 0.42 }, { 500, 1.1, 0.9 }, { 540, 1.05, 1.08 }, { 590, 1.1, 0.8 }, { 650, 1.08, 0.24 } },
				Loops = 2, Links = 14, Flow = 0.03, Wave = { Size = 0.02, Count = 5, Rate = 1.3 }, Items = {
				{ Shape = "Ball", Size = v(0.135, 0.135, 0.135), Colors = { rgb(96, 104, 156), rgb(176, 186, 226), rgb(70, 76, 128) }, At = v(0, 0.03, -0.03), Step = 0.25 },
				{ Shape = "Block", Fill = 0.56, Size = v(0, 0.034, 0.034), Color = rgb(255, 214, 60), Neon = true, At = v(0, 0, 0.055), Turn = v(0, 0, 22) },
				{ Shape = "Block", Fill = 0.56, Size = v(0, 0.034, 0.034), Color = rgb(255, 236, 140), Neon = true, At = v(0, 0, 0.055), Turn = v(0, 0, -22), Step = 0.5 },
			} },
			orbit(4, -0.03, { -- golden plates of armour
				{ Shape = "Block", Size = v(0.085, 0.085, 0.03), Color = rgb(255, 200, 60), Turn = v(0, 0, 45), Spin = 0.06 },
				{ Shape = "Block", Size = v(0.045, 0.045, 0.045), Color = rgb(150, 220, 255), Neon = true, Turn = v(0, 0, 45), Spin = 0.06 },
			}, 1),
			ground(8, 1.3, 0.035, { { Shape = "Block", Size = v(0.16, 0.012, 0.04), Colors = { rgb(255, 220, 90), rgb(130, 150, 230) }, Turn = v(0, 18, 0) } }),
		},
		Veil = { Wide = 0.15, Colors = { rgb(120, 134, 210), rgb(66, 74, 150) }, Clear = 0.3 },
		Motes = { Texture = "Spark", Rate = 9, Size = 0.045, Up = 0.06 },
	},
}

-- THE LEGENDARIES: things that circle it, sparkles, a soft light on the ground --------------
-- Two rings of `links`, one at its feet and one around its shoulders, going opposite ways.
local function pair(glow: Color3, motes: any, low: any, high: any?, links: number?): any
	local count = links or 5
	return { Glow = glow, Motes = motes, Strands = {
		{ Kind = "Orbit", Links = count, Flow = 0.035, Wave = { Size = 0.025, Count = 2, Rate = 1.2 }, Items = low, Path = circle(1.12, 0.14) },
		{ Kind = "Orbit", Links = count, Flow = -0.028, Wave = { Size = 0.025, Count = 3, Rate = 1 }, Items = high or low,
			Path = { { 0, 1.12, 1.08 }, { 90, 1.12, 0.86 }, { 180, 1.12, 0.7 }, { 270, 1.12, 0.86 } } },
	} }
end
local RAINBOW = { rgb(255, 80, 100), rgb(255, 160, 50), rgb(255, 226, 70), rgb(90, 230, 120), rgb(70, 190, 255), rgb(170, 110, 255) }

local Legendary: { [string]: any } = {
	["Magma Dragon"] = pair(rgb(255, 110, 30), { Texture = "Fire", Rate = 5, Size = 0.04, Up = 0.2 }, { -- glowing rocks
		{ Shape = "Block", Size = v(0.08, 0.07, 0.075), Color = rgb(74, 42, 44), Turn = v(20, 0, 30), Spin = 0.1 },
		{ Shape = "Block", Size = v(0.087, 0.022, 0.082), Color = rgb(255, 130, 24), Neon = true, Turn = v(20, 0, 30), Spin = 0.1 },
	}, nil, 4),
	["Golden Gryphon"] = pair(rgb(255, 206, 80), { Texture = "Spark", Rate = 6, Size = 0.04, Up = 0.05 }, { -- golden feathers
		{ Shape = "Wedge", Size = v(0.022, 0.055, 0.17), Colors = { rgb(255, 196, 40), rgb(255, 236, 170) }, Turn = v(0, 90, 24) },
	}),
	["Inferno Ram"] = pair(rgb(255, 120, 40), { Texture = "Fire", Rate = 5, Size = 0.045, Up = 0.22 }, { -- flames
		{ Shape = "Wedge", Size = v(0.05, 0.11, 0.08), Colors = { rgb(255, 110, 24), rgb(230, 50, 24) }, Turn = v(0, 90, 0) },
		{ Shape = "Wedge", Size = v(0.06, 0.055, 0.045), Color = rgb(255, 220, 80), Neon = true, At = v(0.008, -0.022, 0), Turn = v(0, 90, 0) },
	}, nil, 4),
	["Obsidian Rhino"] = pair(rgb(255, 150, 50), { Texture = "Fire", Rate = 5, Size = 0.035, Up = 0.12 }, { -- splinters of black glass, still hot inside
		{ Shape = "Wedge", Size = v(0.06, 0.17, 0.075), Colors = { rgb(48, 38, 72), rgb(104, 72, 156) }, Turn = v(12, 90, 0), Spin = 0.08 },
		{ Shape = "Wedge", Size = v(0.07, 0.08, 0.036), Color = rgb(255, 160, 40), Neon = true, At = v(0, -0.036, 0), Turn = v(12, 90, 0), Spin = 0.08 },
	}, nil, 4),
	["Abyss Shark"] = pair(rgb(60, 220, 240), { Texture = "Spark", Rate = 5, Size = 0.032, Up = 0.14 }, { -- bubbles
		{ Shape = "Ball", Size = v(0.085, 0.085, 0.085), Colors = { rgb(170, 246, 255), rgb(90, 200, 250) }, Clear = 0.35 },
	}, nil, 6),
	["Solar Roc"] = pair(rgb(255, 214, 80), { Texture = "Spark", Rate = 6, Size = 0.045, Up = 0.08 }, { -- small suns
		{ Shape = "Block", Size = v(0.1, 0.1, 0.024), Color = rgb(255, 170, 40), Spin = 0.1 },
		{ Shape = "Block", Size = v(0.1, 0.1, 0.03), Color = rgb(255, 238, 150), Neon = true, Turn = v(0, 0, 45), Spin = 0.1 },
	}, nil, 4),
	["Elderleaf Beetle"] = pair(rgb(150, 255, 130), { Texture = "Spark", Rate = 5, Size = 0.035, Up = 0.07 }, { -- glowing mushrooms, and leaves
		{ Shape = "Block", Size = v(0.026, 0.06, 0.026), Color = rgb(240, 236, 210), At = v(0, -0.03, 0) },
		{ Shape = "Disc", Size = v(0.036, 0.09, 0.09), Colors = { rgb(120, 255, 200), rgb(190, 255, 120) }, Neon = true, At = v(0, 0.012, 0), Turn = v(0, 0, 90) },
	}, { { Shape = "Wedge", Size = v(0.018, 0.08, 0.15), Colors = { rgb(70, 170, 60), rgb(140, 214, 70), rgb(224, 170, 50) }, Turn = v(0, 90, 24), Spin = 0.06 } }),
	["Sunblade Lion"] = pair(rgb(255, 200, 70), { Texture = "Spark", Rate = 6, Size = 0.04, Up = 0.08 }, { -- golden blades, points up
		{ Shape = "Wedge", Size = v(0.026, 0.19, 0.055), Colors = { rgb(255, 190, 40), rgb(255, 230, 130) }, Turn = v(0, 90, 12) },
		{ Shape = "Block", Size = v(0.085, 0.022, 0.036), Color = rgb(150, 70, 30), At = v(0.018, -0.1, 0), Turn = v(0, 0, 12) },
	}, nil, 4),
	["Stainglass Swan"] = pair(rgb(150, 226, 255), { Texture = "Spark", Rate = 5, Size = 0.038, Up = -0.04 }, { -- panes in a dark frame
		{ Shape = "Block", Size = v(0.1, 0.1, 0.018), Color = rgb(40, 56, 96), Turn = v(0, 0, 45), Spin = 0.05 },
		{ Shape = "Block", Size = v(0.076, 0.076, 0.03), Colors = { rgb(120, 220, 255), rgb(230, 170, 255), rgb(170, 255, 236) }, Neon = true, Clear = 0.2, Turn = v(0, 0, 45), Spin = 0.05 },
	}, nil, 4),
	["Prism Peacock"] = pair(rgb(255, 190, 240), { Texture = "Spark", Rate = 6, Size = 0.04, Up = 0.06 }, { -- a whole rainbow of prisms
		{ Shape = "Wedge", Size = v(0.06, 0.12, 0.07), Colors = RAINBOW, Spin = 0.09 },
	}, nil, 6),
}

-- ANYBODY ELSE: a plain ribbon, or a plain ring, in the colour of the rarity ------------------
local BLACK = Color3.new(0, 0, 0)
local function plain(color: Color3): any
	local dark, light = color:Lerp(BLACK, 0.3), color:Lerp(WHITE, 0.55)
	return {
		Glow = color,
		Strands = {
			{ Path = HOOP, Links = 14, Flow = 0.03, Wave = { Size = 0.015, Count = 4, Rate = 1.2 }, Items = {
				{ Shape = "Block", Fill = 0.52, Size = v(0, 0.12, 0.032), Color = color },
				{ Shape = "Block", Fill = 0.52, Size = v(0, 0.09, 0.044), Color = dark, Step = 0.5 },
			} },
			orbit(8, -0.025, { { Shape = "Block", Size = v(0.06, 0.06, 0.06), Colors = { light, color }, Neon = true, Turn = v(45, 0, 45), Spin = 0.1 } }),
			ground(8, 1.28, 0.02, { { Shape = "Block", Size = v(0.05, 0.012, 0.14), Color = light } }),
		},
		Veil = { Wide = 0.17, Colors = { color, light }, Clear = 0.65 },
		Motes = { Texture = "Spark", Rate = 9, Size = 0.04, Up = 0.1 },
	}
end

local made: { [string]: any } = {}
-- What this creature wears: its own design, or a plain one. rank: 5 is Legendary.
function EffectLooks.get(name: string, rank: number, color: Color3): any
	local own = if rank >= 6 then Mythic[name] else Legendary[name]
	if own then
		return own
	end
	local key = `{rank}{color:ToHex()}`
	if not made[key] then
		made[key] = if rank >= 6 then plain(color) else pair(color, { Texture = "Spark", Rate = 5, Size = 0.04, Up = 0.06 }, {
			{ Shape = "Block", Size = v(0.06, 0.06, 0.06), Colors = { color, color:Lerp(WHITE, 0.5) }, Neon = true, Turn = v(45, 0, 45), Spin = 0.1 },
		})
	end
	return made[key]
end
EffectLooks.Mythic, EffectLooks.Legendary = Mythic, Legendary

return EffectLooks

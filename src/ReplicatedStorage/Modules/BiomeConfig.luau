--!strict
-- BiomeConfig: every number and colour of the toy-brick map. Change something,
-- then press Play: the map is built when the server starts.
-- Biome LENGTH is not here: it comes from Start/End in GameConfig.Biomes,
-- because the same numbers decide which pets an egg can hatch.
local rgb = Color3.fromRGB

export type Landmark = {
	Name: string,
	X: number, -- studs from the start of the biome
	Z: number, -- negative is the left side of the lane, seen from the launch pad
	Y: number?, -- foot of the model; on the hilltop when left out
	Scale: number,
	Clear: number, -- no trees this close to it
}
export type Sky = {
	Clock: number, Brightness: number, Ambient: Color3, Outdoor: Color3,
	Haze: number, Density: number, Air: Color3, Decay: Color3,
}
export type Style = {
	Models: string, -- start of the model names in ReplicatedStorage.Assets.Scenery
	-- Two-tone checkerboards
	GroundA: Color3, GroundB: Color3, -- lane and terraces
	WallA: Color3, WallB: Color3,
	Hill: Color3, -- plain ground behind the terraces
	Line: Color3, -- distance lines across the lane
	Tile: number, -- one checkerboard square; divides 150 evenly
	Trees: { string }, -- tall things on the terraces; repeat one to see it more
	Small: { string }, -- small things between them
	Foot: { string }, -- along the foot of the walls, halfway between the caves
	Edge: string?, -- in a row along the top of the wall
	Tint: { Part: string, Colors: { Color3 } }?, -- a part that varies in colour
	TreeGap: number, -- studs between trees on one terrace
	SmallGap: number,
	HillGap: number, -- between the big trees on the hilltop
	HillScale: number,
	CaveGap: number,
	DripTop: number, -- height of the overhang model's flat top
	DripScale: number,
	Landmarks: { Landmark },
	Sky: Sky,
}

local BiomeConfig = {
	Seed = 2025,

	-- LAYOUT (studs)
	LaneHalfWidth = 75, -- inner face of the walls; keep it 3 or more above GameConfig.RunwayHalfWidth
	WallHeight = 34, -- from the lane up to the first terrace
	TerraceSteps = 4,
	TerraceHeight = 10,
	TerraceDepth = 14,
	HillOuterZ = 340, -- how far the hills reach behind the terraces
	CaveWidth = 9,
	CaveHeight = 11,
	SeamTile = 5, -- the mixed bricks where two biomes meet

	-- The stud material in MaterialService, shared with the pads and pets.
	StudVariant = "Stud",

	-- Scenery is stored in chunks. Each player's game shows only the ones near
	-- their camera. Ground, walls and landmarks always show.
	ChunkLength = 125,
	ViewRange = 750,

	Platform = {
		HillStartX = -30, -- the walls carry on past the launch line and end here as stepped hills
		HalfWidth = 120, -- checkerboard behind the hills, under the pens and stands
		LawnTileSize = 24, -- bigger squares for the big empty lawn behind the pens
		MeadowX = -600,
		StepWidth = 11, -- the way back up, against each wall
		StepLength = 12,
		StepCount = 6,
		LineColor = rgb(255, 92, 0),
		BackTrees = 11, -- along each side of the lawn
	},

	Clouds = { Count = 16, MinY = 125, MaxY = 185 },

	-- One style per biome in GameConfig.Biomes, in the same order.
	Styles = {
		{ -- Backyard
			Models = "Meadow",
			GroundA = rgb(66, 196, 30), GroundB = rgb(34, 152, 22),
			WallA = rgb(132, 82, 54), WallB = rgb(100, 60, 42),
			Hill = rgb(50, 174, 26), Line = rgb(255, 255, 255), Tile = 10,
			Trees = { "Oak", "Tower", "Oak", "Lean" },
			Small = { "Bush", "Flower", "Rock", "Flower" },
			Foot = { "Bush", "Rock", "Flower" },
			Edge = "Fence",
			Tint = { Part = "Petals", Colors = { rgb(250, 250, 250), rgb(255, 120, 170), rgb(120, 170, 255), rgb(255, 150, 60) } },
			TreeGap = 24, SmallGap = 22, HillGap = 22, HillScale = 1.3, CaveGap = 26,
			DripTop = 14, DripScale = 1,
			Landmarks = { { Name = "Windmill", X = 104, Z = -166, Scale = 1, Clear = 34 } },
			Sky = {
				Clock = 13.6, Brightness = 2.3, Ambient = rgb(108, 110, 120), Outdoor = rgb(134, 138, 150),
				Haze = 0, Density = 0.14, Air = rgb(190, 222, 255), Decay = rgb(120, 180, 255),
			},
		},
		{ -- Neon City
			Models = "NeonCity",
			GroundA = rgb(140, 104, 222), GroundB = rgb(108, 76, 190),
			WallA = rgb(84, 66, 146), WallB = rgb(66, 50, 122),
			Hill = rgb(96, 70, 170), Line = rgb(0, 235, 255), Tile = 15,
			Trees = { "Tower", "Spire", "Holotree", "Tower", "Holotree" },
			Small = { "Lamp", "Vent", "Sign" },
			Foot = { "Lamp", "Vent" },
			TreeGap = 34, SmallGap = 38, HillGap = 27, HillScale = 1.9, CaveGap = 42,
			DripTop = 14, DripScale = 1.15,
			Landmarks = { { Name = "EggTower", X = 200, Z = 182, Scale = 1.4, Clear = 44 } },
			Sky = {
				Clock = 17.4, Brightness = 2.2, Ambient = rgb(166, 146, 200), Outdoor = rgb(172, 150, 208),
				Haze = 2.4, Density = 0.3, Air = rgb(236, 112, 214), Decay = rgb(90, 60, 190),
			},
		},
		{ -- Lava Canyon
			Models = "LavaCanyon",
			GroundA = rgb(150, 68, 46), GroundB = rgb(122, 50, 40),
			WallA = rgb(198, 88, 46), WallB = rgb(156, 60, 42),
			Hill = rgb(112, 46, 40), Line = rgb(255, 170, 60), Tile = 25,
			Trees = { "Spike", "FlatTree", "Hoodoo", "FlatTree" },
			Small = { "Rock", "Ember", "Bones", "Ember" },
			Foot = { "Ember", "Rock", "Bones" },
			TreeGap = 42, SmallGap = 46, HillGap = 34, HillScale = 1.9, CaveGap = 50,
			DripTop = 14, DripScale = 1.2,
			Landmarks = { { Name = "Volcano", X = 330, Z = -238, Scale = 1.35, Clear = 100 } },
			Sky = {
				Clock = 16.7, Brightness = 2.2, Ambient = rgb(156, 118, 108), Outdoor = rgb(164, 126, 112),
				Haze = 2, Density = 0.3, Air = rgb(255, 138, 120), Decay = rgb(190, 60, 90),
			},
		},
		{ -- Cyber Tundra
			Models = "CyberTundra",
			GroundA = rgb(214, 236, 252), GroundB = rgb(168, 210, 246),
			WallA = rgb(126, 176, 236), WallB = rgb(92, 142, 214),
			Hill = rgb(200, 228, 250), Line = rgb(40, 110, 230), Tile = 25,
			Trees = { "Pine", "IceSpire", "Pine", "Beacon" },
			Small = { "Crystal", "SnowRock", "Drift" },
			Foot = { "Crystal", "Drift", "SnowRock" },
			TreeGap = 50, SmallGap = 54, HillGap = 40, HillScale = 2, CaveGap = 62.5,
			DripTop = 0, DripScale = 1.2,
			Landmarks = {
				{ Name = "FrozenFall", X = 520, Z = 238, Scale = 1.5, Clear = 100 },
				{ Name = "FrozenFall", X = 1330, Z = -238, Scale = 1.5, Clear = 100 },
			},
			Sky = {
				Clock = 11.5, Brightness = 2, Ambient = rgb(140, 160, 200), Outdoor = rgb(140, 160, 196),
				Haze = 1.4, Density = 0.27, Air = rgb(196, 226, 255), Decay = rgb(90, 140, 220),
			},
		},
		{ -- Glitch Void
			Models = "GlitchVoid",
			GroundA = rgb(132, 84, 196), GroundB = rgb(98, 58, 158),
			WallA = rgb(122, 72, 184), WallB = rgb(92, 52, 146),
			Hill = rgb(88, 50, 144), Line = rgb(255, 0, 200), Tile = 25,
			Trees = { "CrystalTree", "Obelisk", "FloatRock", "CrystalTree" },
			Small = { "Crystal", "Shard", "Cube" },
			Foot = { "Crystal", "Cube", "Shard" },
			TreeGap = 50, SmallGap = 54, HillGap = 40, HillScale = 2, CaveGap = 62.5,
			DripTop = 14, DripScale = 1.2,
			-- Past the end of the lane, so it shows in the middle of the view all the way.
			Landmarks = { { Name = "Planet", X = 2340, Z = 0, Y = -110, Scale = 4, Clear = 0 } },
			Sky = {
				Clock = 19.4, Brightness = 2, Ambient = rgb(186, 156, 220), Outdoor = rgb(192, 160, 226),
				Haze = 1.2, Density = 0.22, Air = rgb(150, 50, 190), Decay = rgb(40, 14, 80),
			},
		},
	} :: { Style },
}

function BiomeConfig.getStyle(biomeIndex: number): Style
	return BiomeConfig.Styles[biomeIndex]
end

return BiomeConfig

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
		{ -- Meadow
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
		{ -- Forest
			Models = "Meadow",
			GroundA = rgb(52, 150, 58), GroundB = rgb(34, 118, 48),
			WallA = rgb(112, 78, 54), WallB = rgb(84, 58, 44),
			Hill = rgb(38, 126, 50), Line = rgb(255, 255, 255), Tile = 15,
			Trees = { "Oak", "Tower", "Oak", "Lean" },
			Small = { "Bush", "Flower", "Rock", "Flower" },
			Foot = { "Bush", "Rock", "Flower" },
			Edge = "Fence",
			Tint = { Part = "Petals", Colors = { rgb(250, 250, 250), rgb(255, 120, 170), rgb(120, 170, 255), rgb(255, 150, 60) } },
			TreeGap = 24, SmallGap = 22, HillGap = 22, HillScale = 1.3, CaveGap = 26,
			DripTop = 14, DripScale = 1,
			Landmarks = {},
			Sky = {
				Clock = 10.4, Brightness = 2.2, Ambient = rgb(116, 132, 116), Outdoor = rgb(134, 152, 134),
				Haze = 1.2, Density = 0.24, Air = rgb(196, 236, 206), Decay = rgb(110, 180, 140),
			},
		},
		{ -- Savanna
			Models = "LavaCanyon",
			GroundA = rgb(238, 190, 92), GroundB = rgb(214, 158, 70),
			WallA = rgb(204, 122, 66), WallB = rgb(168, 90, 54),
			Hill = rgb(218, 164, 74), Line = rgb(255, 250, 220), Tile = 25,
			Trees = { "Spike", "FlatTree", "Hoodoo", "FlatTree" },
			Small = { "Rock", "Ember", "Bones", "Ember" },
			Foot = { "Ember", "Rock", "Bones" },
			TreeGap = 42, SmallGap = 46, HillGap = 34, HillScale = 1.9, CaveGap = 50,
			DripTop = 14, DripScale = 1.2,
			Landmarks = {},
			Sky = {
				Clock = 16.4, Brightness = 2.4, Ambient = rgb(150, 130, 110), Outdoor = rgb(166, 144, 118),
				Haze = 1.4, Density = 0.24, Air = rgb(255, 214, 150), Decay = rgb(236, 140, 80),
			},
		},
		{ -- Snow
			Models = "CyberTundra",
			GroundA = rgb(226, 240, 252), GroundB = rgb(188, 218, 246),
			WallA = rgb(134, 176, 226), WallB = rgb(100, 142, 204),
			Hill = rgb(212, 232, 250), Line = rgb(60, 130, 230), Tile = 25,
			Trees = { "Pine", "IceSpire", "Pine", "Beacon" },
			Small = { "Crystal", "SnowRock", "Drift" },
			Foot = { "Crystal", "Drift", "SnowRock" },
			TreeGap = 50, SmallGap = 54, HillGap = 40, HillScale = 2, CaveGap = 62.5,
			DripTop = 0, DripScale = 1.2,
			Landmarks = {},
			Sky = {
				Clock = 11.5, Brightness = 2, Ambient = rgb(140, 160, 200), Outdoor = rgb(140, 160, 196),
				Haze = 1.4, Density = 0.27, Air = rgb(196, 226, 255), Decay = rgb(90, 140, 220),
			},
		},
		{ -- Rainbow
			Models = "NeonCity",
			GroundA = rgb(255, 190, 220), GroundB = rgb(240, 158, 206),
			WallA = rgb(176, 146, 240), WallB = rgb(142, 114, 216),
			Hill = rgb(250, 176, 214), Line = rgb(255, 255, 255), Tile = 25,
			Trees = { "Tower", "Spire", "Holotree", "Tower", "Holotree" },
			Small = { "Lamp", "Vent", "Sign" },
			Foot = { "Lamp", "Vent" },
			TreeGap = 50, SmallGap = 54, HillGap = 40, HillScale = 1.9, CaveGap = 62.5,
			DripTop = 14, DripScale = 1.15,
			Landmarks = {},
			Sky = {
				Clock = 14.2, Brightness = 2.2, Ambient = rgb(134, 120, 144), Outdoor = rgb(142, 130, 154),
				Haze = 1, Density = 0.2, Air = rgb(255, 206, 238), Decay = rgb(170, 170, 255),
			},
		},
		{ -- Cosmic
			Models = "GlitchVoid",
			GroundA = rgb(122, 106, 204), GroundB = rgb(94, 78, 178),
			WallA = rgb(112, 96, 196), WallB = rgb(92, 76, 176),
			Hill = rgb(62, 46, 134), Line = rgb(120, 230, 255), Tile = 25,
			Trees = { "CrystalTree", "Obelisk", "FloatRock", "CrystalTree" },
			Small = { "Crystal", "Shard", "Cube" },
			Foot = { "Crystal", "Cube", "Shard" },
			TreeGap = 50, SmallGap = 54, HillGap = 40, HillScale = 2, CaveGap = 62.5,
			DripTop = 14, DripScale = 1.2,
			Landmarks = {},
			Sky = {
				Clock = 20.2, Brightness = 2, Ambient = rgb(160, 146, 220), Outdoor = rgb(168, 152, 228),
				Haze = 1, Density = 0.2, Air = rgb(96, 60, 190), Decay = rgb(30, 16, 80),
			},
		},
		{ -- Volcano
			Models = "LavaCanyon",
			GroundA = rgb(86, 78, 94), GroundB = rgb(66, 58, 74),
			WallA = rgb(74, 62, 76), WallB = rgb(54, 44, 58),
			Hill = rgb(70, 60, 74), Line = rgb(255, 170, 60), Tile = 25,
			Trees = { "Spike", "Hoodoo" }, Small = { "Rock", "Bones" }, Foot = { "Rock" },
			TreeGap = 50, SmallGap = 54, HillGap = 40, HillScale = 2, CaveGap = 62.5,
			DripTop = 14, DripScale = 1.2,
			Landmarks = {},
			Sky = {
				Clock = 18.25, Brightness = 2.6, Ambient = rgb(214, 160, 156), Outdoor = rgb(226, 170, 158),
				Haze = 2.4, Density = 0.28, Air = rgb(255, 120, 70), Decay = rgb(150, 36, 40),
			},
		},
		{ -- Sunken Kingdom
			Models = "GlitchVoid",
			GroundA = rgb(236, 218, 164), GroundB = rgb(212, 190, 138),
			WallA = rgb(52, 138, 170), WallB = rgb(36, 106, 146),
			Hill = rgb(40, 126, 150), Line = rgb(255, 255, 255), Tile = 25,
			Trees = { "FloatRock" }, Small = { "Crystal" }, Foot = { "Crystal" },
			TreeGap = 50, SmallGap = 54, HillGap = 40, HillScale = 2, CaveGap = 62.5,
			DripTop = 14, DripScale = 1.2,
			Landmarks = {},
			Sky = {
				Clock = 12.6, Brightness = 2, Ambient = rgb(104, 156, 180), Outdoor = rgb(110, 164, 188),
				Haze = 2, Density = 0.3, Air = rgb(70, 190, 220), Decay = rgb(16, 74, 150),
			},
		},
		{ -- Sky Temple
			Models = "Meadow",
			GroundA = rgb(255, 250, 238), GroundB = rgb(240, 224, 192),
			WallA = rgb(246, 236, 214), WallB = rgb(220, 200, 164),
			Hill = rgb(236, 242, 255), Line = rgb(255, 190, 50), Tile = 25,
			Trees = { "Tower" }, Small = { "Bush" }, Foot = { "Bush" },
			TreeGap = 50, SmallGap = 54, HillGap = 40, HillScale = 2, CaveGap = 62.5,
			DripTop = 14, DripScale = 1.2,
			Landmarks = {},
			Sky = {
				Clock = 10.5, Brightness = 2.6, Ambient = rgb(176, 160, 140), Outdoor = rgb(190, 172, 146),
				Haze = 0.8, Density = 0.14, Air = rgb(255, 236, 206), Decay = rgb(255, 206, 140),
			},
		},
	} :: { Style },
}

function BiomeConfig.getStyle(biomeIndex: number): Style
	return BiomeConfig.Styles[biomeIndex]
end

return BiomeConfig

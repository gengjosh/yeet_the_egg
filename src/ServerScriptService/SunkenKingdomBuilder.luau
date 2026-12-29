--!strict
-- SunkenKingdomBuilder: biome 8. For now only its floor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeBuilder = require(script.Parent.BiomeBuilder)
local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.BiomeConfig)

local SunkenKingdomBuilder = {}

local INDEX = 8
local style = Config.getStyle(INDEX)
local X0, X1 = GameConfig.Biomes[INDEX].Start / GameConfig.MetersPerStud, GameConfig.Biomes[INDEX].End / GameConfig.MetersPerStud
local LANE_Y = GameConfig.getGroundY(X0)
local WALL_Z = Config.LaneHalfWidth

function SunkenKingdomBuilder.build(parent: Instance, scenery: Instance): Folder
	local zone = Instance.new("Folder")
	zone.Name = `Biome{INDEX}_{GameConfig.Biomes[INDEX].Key}`
	local ground = BiomeBuilder.persistent(zone, "Ground")
	BiomeBuilder.checkerboard(ground, X0, X1, WALL_Z, LANE_Y, style, style.Tile)
	BiomeBuilder.solid(ground, "Floor", Vector3.new(X0, LANE_Y - 4, -WALL_Z - 1), Vector3.new(X1, LANE_Y, WALL_Z + 1))
	BiomeBuilder.buildSeam(ground, Config.getStyle(INDEX - 1), style, X0)
	zone.Parent = parent
	return zone
end

return SunkenKingdomBuilder

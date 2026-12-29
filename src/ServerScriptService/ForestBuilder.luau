--!strict
-- ForestBuilder: biome 2. Placeholder: the plain canyon in this biome's colours.
local BiomeBuilder = require(script.Parent.BiomeBuilder)

local ForestBuilder = {}

function ForestBuilder.build(parent: Instance, scenery: Instance): Folder
	return BiomeBuilder.build(parent, scenery, 2)
end

return ForestBuilder

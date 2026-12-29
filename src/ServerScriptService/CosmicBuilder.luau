--!strict
-- CosmicBuilder: biome 6. Placeholder: the plain canyon in this biome's colours.
local BiomeBuilder = require(script.Parent.BiomeBuilder)

local CosmicBuilder = {}

function CosmicBuilder.build(parent: Instance, scenery: Instance): Folder
	return BiomeBuilder.build(parent, scenery, 6)
end

return CosmicBuilder

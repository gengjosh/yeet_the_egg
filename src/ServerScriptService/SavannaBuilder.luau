--!strict
-- SavannaBuilder: biome 3. Placeholder: the plain canyon in this biome's colours.
local BiomeBuilder = require(script.Parent.BiomeBuilder)

local SavannaBuilder = {}

function SavannaBuilder.build(parent: Instance, scenery: Instance): Folder
	return BiomeBuilder.build(parent, scenery, 3)
end

return SavannaBuilder

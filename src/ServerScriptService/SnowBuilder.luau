--!strict
-- SnowBuilder: biome 4. Placeholder: the plain canyon in this biome's colours.
local BiomeBuilder = require(script.Parent.BiomeBuilder)

local SnowBuilder = {}

function SnowBuilder.build(parent: Instance, scenery: Instance): Folder
	return BiomeBuilder.build(parent, scenery, 4)
end

return SnowBuilder

--!strict
-- RainbowBuilder: biome 5. Placeholder: the plain canyon in this biome's colours.
local BiomeBuilder = require(script.Parent.BiomeBuilder)

local RainbowBuilder = {}

function RainbowBuilder.build(parent: Instance, scenery: Instance): Folder
	return BiomeBuilder.build(parent, scenery, 5)
end

return RainbowBuilder

--!strict
-- MeadowBuilder: biome 1, x -30 to 125. Map folder: YeetMap.Biome1_Backyard.
-- See docs/AGENTS.md.
local BiomeBuilder = require(script.Parent.BiomeBuilder)

local MeadowBuilder = {}

-- parent is YeetMap; scenery holds the chunks BiomeView shows near the camera.
-- Returns the folder it built.
function MeadowBuilder.build(parent: Instance, scenery: Instance): Folder
	return BiomeBuilder.build(parent, scenery, 1)
end

return MeadowBuilder

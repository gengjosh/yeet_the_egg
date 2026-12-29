--!strict
-- HatchProp: makes a part that is only there to be looked at. It stands on its own,
-- so HatchLook and HatchCracks can be tried out without the rest of the show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BiomeConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BiomeConfig"))

return function(size: Vector3, color: Color3, material: Enum.Material, wedge: boolean?): BasePart
	local part: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material, part.Color, part.Size = material, color, size
	if material == Enum.Material.SmoothPlastic then
		part.MaterialVariant = BiomeConfig.StudVariant
	end
	return part
end

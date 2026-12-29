--!strict
-- SlingshotModels: builds each slingshot. Used on the launch pad, in the shop
-- stall and in the shop's preview. See docs/AGENTS.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlingshotModels = {}

-- A new model standing at the origin on y = 0, facing +X. Everything is anchored
-- and collides with nothing. Parts that move have a "Pivot" attribute.
function SlingshotModels.create(id: string): Model
	local model = Instance.new("Model")
	model.Name = id
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local pads = assets and assets:FindFirstChild("Pads")
	local template = pads and pads:FindFirstChild("Catapult")
	for _, item in if template then template:GetChildren() else {} do
		if item:IsA("BasePart") and item.Name ~= "Collider" then
			local part = item:Clone()
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part:SetAttribute("Pivot", Vector3.zero)
			part.Parent = model
		end
	end
	model.WorldPivot = CFrame.identity
	return model
end

return SlingshotModels

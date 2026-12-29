--!strict
-- GuideArrow: yellow arrows on the ground that lead from the player to a place.
--   GuideArrow.set("Pen", position, 2)   show it; the highest priority wins
--   GuideArrow.set("Pen", nil)           done
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("GameConfig"))

local GuideArrow = {}

local COUNT, GAP, FIRST, SPEED = 9, 4.5, 5, 7 -- studs
local YELLOW, DARK = Color3.fromRGB(255, 226, 40), Color3.fromRGB(196, 140, 10)

local targets: { [string]: { At: Vector3, Priority: number } } = {}
local arrows: { { Top: WedgePart, Side: WedgePart } } = {}
local folder = Instance.new("Folder")
folder.Name = "GuideArrow"

function GuideArrow.set(name: string, at: Vector3?, priority: number?)
	targets[name] = if at then { At = at, Priority = priority or 1 } else nil
end

local function wedge(color: Color3): WedgePart
	local part = Instance.new("WedgePart")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = Vector3.new(0.3, 2, 1.5)
	part.Parent = folder
	return part
end

function GuideArrow.start()
	for index = 1, COUNT do
		arrows[index] = { Top = wedge(YELLOW), Side = wedge(DARK) }
	end
	RunService.RenderStepped:Connect(function()
		local best: any = nil
		for _, target in targets do
			if not best or target.Priority > best.Priority then
				best = target
			end
		end
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local away = if best and root then (best.At - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		local distance = away.Magnitude
		local camera = workspace.CurrentCamera :: Camera
		local show = root ~= nil and distance > FIRST + 3 and camera.CameraType == Enum.CameraType.Custom
		folder.Parent = if show then workspace else nil
		if not show or not root then
			return
		end
		local way = away.Unit
		for index, arrow in arrows do
			local along = FIRST + ((index - 1) * GAP + os.clock() * SPEED) % (COUNT * GAP)
			local visible = if along < distance then 0 else 1
			local at = root.Position + way * along
			local flat = CFrame.lookAlong(Vector3.new(at.X, GameConfig.getGroundY(at.X) + 0.7, at.Z), way)
			-- Two right-angled wedges lying down make one arrow head.
			for part, side in { [arrow.Top] = 1, [arrow.Side] = -1 } do
				part.Transparency = visible
				part.CFrame = flat * CFrame.new(side * 0.75, 0, 0) * CFrame.fromMatrix(Vector3.zero, Vector3.yAxis * side, -Vector3.zAxis, -Vector3.xAxis * side)
			end
		end
	end)
end

return GuideArrow

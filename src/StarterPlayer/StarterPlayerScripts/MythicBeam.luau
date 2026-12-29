--!strict
-- MythicBeam: the beam of light in the sky that everyone sees when a Mythical (or
-- rarer) has hatched. It swells in, stands and fades: no flashing. Far away it is drawn
-- closer to the camera, in the same direction, so neither fog nor distance can hide it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Beam = require(Modules:WaitForChild("HatchConfig")).Mythic.Beam
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local MythicBeam = {}

local WHITE = Color3.new(1, 1, 1)
local HIGH = 1100 -- studs; the top is lost in the sky
-- A bright core and two softer, wider layers around it.
local LAYERS = { { Wide = 0.28, Clear = 0.35 }, { Wide = 0.75, Clear = 0.72 }, { Wide = 1.8, Clear = 0.9 } }

local folder = Instance.new("Folder")
folder.Name = "MythicBeams"
folder.Parent = workspace

type Slot = { Parts: { Part }, At: Vector3, Started: number, On: boolean }
local slots: { Slot } = {}
local link: RBXScriptConnection? = nil

local function draw(slot: Slot, eye: Vector3, now: number)
	local age = now - slot.Started
	local rise, fall = math.clamp(age / Beam.Rise, 0, 1), math.clamp((Beam.Seconds - age) / Beam.Fall, 0, 1)
	-- Our own hatch has the sky to itself.
	local shown = if HatchCamera.busy() then 0 else rise * rise * (3 - 2 * rise) * fall * fall * (3 - 2 * fall)
	local away = ((slot.At - eye) * Vector3.new(1, 0, 1)).Magnitude
	local closer = if away > Beam.Reach then Beam.Reach / away else 1
	local width = if closer < 1 then math.max(Beam.Width * closer, Beam.MinWidth) else Beam.Width
	local foot = eye + (slot.At - eye) * closer
	-- A cylinder lies along X, so it is stood up.
	local cframe = CFrame.new(foot + Vector3.yAxis * HIGH / 2) * CFrame.Angles(0, 0, math.pi / 2)
	for index, layer in LAYERS do
		local part = slot.Parts[index]
		local wide = math.max(width * layer.Wide * (0.3 + 0.7 * shown), 0.1)
		part.Size = Vector3.new(HIGH, wide, wide)
		part.CFrame = cframe
		part.Transparency = 1 - (1 - layer.Clear) * shown
	end
end

local function step()
	local camera = workspace.CurrentCamera
	local now, busy = os.clock(), false
	for _, slot in slots do
		if slot.On then
			if now - slot.Started >= Beam.Seconds then
				slot.On = false
				for _, part in slot.Parts do
					part.Parent = nil
				end
			else
				busy = true
				if camera then
					draw(slot, camera.CFrame.Position, now)
				end
			end
		end
	end
	if not busy and link then
		link:Disconnect()
		link = nil
	end
end

-- pet: what hatched. landedAt: the ground where it did.
function MythicBeam.show(pet: any, landedAt: Vector3, _isMine: boolean)
	local tier = GameConfig.Tiers[pet.Tier]
	if not tier then
		return
	end
	-- A free one, a new one, or else the oldest.
	local slot: Slot? = nil
	for _, other in slots do
		if not other.On then
			slot = other
			break
		end
	end
	if not slot and #slots < Beam.Most then
		local parts: { Part } = {}
		for index = 1, #LAYERS do
			local part = prop(Vector3.one, WHITE, Enum.Material.Neon) :: Part
			part.Shape = Enum.PartType.Cylinder
			parts[index] = part
		end
		local made: Slot = { Parts = parts, At = landedAt, Started = 0, On = false }
		table.insert(slots, made)
		slot = made
	end
	if not slot then
		slot = slots[1]
		for _, other in slots do
			if other.Started < (slot :: Slot).Started then
				slot = other
			end
		end
	end
	local used = slot :: Slot
	used.At, used.Started, used.On = landedAt, os.clock(), true
	for index, part in used.Parts do
		part.Color = if index == 1 then WHITE:Lerp(tier.Color, 0.45) else tier.Color
		part.Transparency = 1
		part.Parent = folder
	end
	if not link then
		link = RunService.RenderStepped:Connect(step)
	end
end

return MythicBeam

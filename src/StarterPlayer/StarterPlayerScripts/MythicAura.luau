--!strict
-- MythicAura: the soft aura around every Mythical and rarer creature in the pens: rays
-- of light that turn slowly on the ground under it, and a few motes that rise from
-- there, in the colour of its entrance. Only the nearest few have one, and the same
-- parts are used again and again. Numbers are in HatchConfig.Mythic.Aura.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Aura = require(Modules:WaitForChild("HatchConfig")).Mythic.Aura
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local MythicEntrance = require(script.Parent:WaitForChild("MythicEntrance"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local MythicAura = {}

local WHITE = Color3.new(1, 1, 1)
local LOOK_EVERY = 0.5 -- seconds between two looks at who is near
local LIFT = 0.35 -- studs above the ground, so the grass doesn't cover it

type Ray = { Beam: Beam, Root: Attachment, Tip: Attachment, Turn: CFrame, Long: number }
type Slot = { Part: BasePart, Motes: ParticleEmitter, Rays: { Ray }, Model: Model?, Root: BasePart?, Feet: number, Spin: number }

local folder = Instance.new("Folder")
folder.Name = "MythicAura"
local slots: { Slot } = {}

local function newSlot(): Slot
	local part = prop(Vector3.one, WHITE, Enum.Material.SmoothPlastic)
	part.Transparency = 1
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.LightEmission = 0.7
	motes.Lifetime = NumberRange.new(2, 3.4)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(8, 8)
	motes.Enabled = false
	motes.Parent = part
	local rays: { Ray } = {}
	for index = 1, Aura.Rays do
		local root, tip = Instance.new("Attachment"), Instance.new("Attachment")
		root.Parent, tip.Parent = part, part
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = root, tip
		-- Not turned to the camera: X runs along it and Y is up, so it lies flat.
		beam.FaceCamera, beam.Segments, beam.Enabled = false, 1, false
		beam.LightEmission, beam.LightInfluence = 0.5, 0
		beam.Transparency = NumberSequence.new(Aura.Clear, 1)
		beam.Parent = part
		rays[index] = { Beam = beam, Root = root, Tip = tip, Turn = CFrame.Angles(0, index / Aura.Rays * math.pi * 2, 0), Long = if index % 2 == 0 then 0.75 else 1 }
	end
	part.Parent = folder
	return { Part = part, Motes = motes, Rays = rays, Model = nil, Root = nil, Feet = 0, Spin = 0 }
end

local function release(slot: Slot)
	slot.Model, slot.Root = nil, nil
	slot.Motes.Enabled = false
	for _, ray in slot.Rays do
		ray.Beam.Enabled = false
	end
end

local function place(slot: Slot, root: BasePart)
	slot.Part.CFrame = CFrame.new(root.Position + Vector3.yAxis * (LIFT - slot.Feet)) * CFrame.Angles(0, slot.Spin, 0)
end

local function give(slot: Slot, model: Model, root: BasePart)
	local height: number = model:GetAttribute("Height") or 60
	local tier = GameConfig.TierOrder[model:GetAttribute("Rank") or Aura.Rank] or "Mythic"
	local color: Color3 = MythicEntrance.themeOf(model.Name, tier).Glow
	slot.Model, slot.Root, slot.Feet = model, root, model:GetAttribute("Feet") or 0
	local wide = height * Aura.Size
	slot.Part.Size = Vector3.new(wide, 0.2, wide) -- motes rise from all of it
	place(slot, root)
	for _, ray in slot.Rays do
		local long = wide * ray.Long
		ray.Root.CFrame = ray.Turn * CFrame.new(long * 0.1, 0, 0)
		ray.Tip.CFrame = ray.Turn * CFrame.new(long, 0, 0)
		ray.Beam.Width0, ray.Beam.Width1 = long * 0.12, long * 0.5
		ray.Beam.Color = ColorSequence.new(color:Lerp(WHITE, 0.25), color)
		ray.Beam.Enabled = true
	end
	local size = Aura.MoteSize * math.clamp(height / 60, 0.8, 2)
	slot.Motes.Color = ColorSequence.new(WHITE:Lerp(color, 0.5), color)
	slot.Motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	slot.Motes.Speed = NumberRange.new(Aura.Rise * 0.6, Aura.Rise)
	slot.Motes.Rate = math.min(Aura.Motes, 12) * HatchCamera.detail()
	slot.Motes.Enabled = true
end

-- Still there, in a pen or behind it, and not in somebody's hands.
local function belongs(model: Model): boolean
	return model.Parent ~= nil and (model:GetAttribute("Rank") or 0) >= Aura.Rank and (model:GetAttribute("Pen") or 0) > 0
		and model:HasTag("Pet") and model.PrimaryPart ~= nil
end

-- The nearest ones, nearest first. Both lists are used again every time.
local near: { Model } = {}
local far: { number } = {}
local function look(eye: Vector3)
	table.clear(near)
	table.clear(far)
	for _, item in CollectionService:GetTagged("Pet") do
		if item:IsA("Model") and belongs(item) then
			local away = ((item.PrimaryPart :: BasePart).Position - eye).Magnitude
			if away < Aura.Range then
				local spot = #near + 1
				while spot > 1 and far[spot - 1] > away do
					spot -= 1
				end
				if spot <= Aura.Most then
					table.insert(near, spot, item)
					table.insert(far, spot, away)
					near[Aura.Most + 1], far[Aura.Most + 1] = nil, nil
				end
			end
		end
	end
	-- Who keeps its aura, and then who gets one that is free now.
	for _, slot in slots do
		local index = if slot.Model then table.find(near, slot.Model) else nil
		if index and slot.Root == near[index].PrimaryPart then
			table.remove(near, index)
		elseif slot.Model then
			release(slot)
		end
	end
	for _, model in near do
		local free: Slot? = nil
		for _, slot in slots do
			if not slot.Model then
				free = slot
				break
			end
		end
		if not free then
			free = newSlot()
			table.insert(slots, free :: Slot)
		end
		give(free :: Slot, model, model.PrimaryPart :: BasePart)
	end
end

function MythicAura.start()
	folder.Parent = workspace
	local nextLook = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		nextLook -= dt
		if nextLook <= 0 then
			nextLook = LOOK_EVERY
			look(camera.CFrame.Position)
		end
		for _, slot in slots do
			local model, root = slot.Model, slot.Root
			if model and root then
				if model.Parent and root.Parent then
					slot.Spin += dt * Aura.Turn
					place(slot, root)
				else
					release(slot)
				end
			end
		end
	end)
end

return MythicAura

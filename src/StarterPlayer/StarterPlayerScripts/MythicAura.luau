--!strict
-- MythicAura: the soft aura around every Mythical and rarer creature in the pens, in the
-- colour of its entrance: a glowing ring with a star in it that turns slowly around its
-- feet, a halo and a faint column of light behind it, and motes that rise around it.
-- It is seen from the other pens. Only the nearest few have one, and the same parts are
-- used again and again. Numbers are in HatchConfig.Mythic.Aura.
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

local ARCS = 4 -- the ring is made of this many curved beams
local CURVE = 4 / 3 * math.tan(math.pi / 2 / ARCS) -- what makes them a circle, in radii

type Ray = { Beam: Beam, Root: Attachment, Tip: Attachment, Turn: CFrame, Long: number }
type Arc = { Beam: Beam, From: Attachment, To: Attachment, Turn: CFrame, Next: CFrame, Wide: number }
-- Back: a second part that always stands behind the creature, for the halo and column.
type Slot = {
	Part: BasePart, Motes: ParticleEmitter, Rays: { Ray }, Arcs: { Arc },
	Back: BasePart, Foot: Attachment, Top: Attachment, Halo: Beam, Column: Beam,
	Model: Model?, Root: BasePart?, Feet: number, Spin: number, Behind: number,
}

local folder = Instance.new("Folder")
folder.Name = "MythicAura"
local slots: { Slot } = {}

-- A beam between two new attachments. Flat ones are not turned to the camera: X runs
-- along them and Y, which is their width, across them, so LIE puts them on the ground.
local LIE = CFrame.Angles(math.pi / 2, 0, 0)
local function newBeam(part: BasePart, flat: boolean, clear: NumberSequence): (Beam, Attachment, Attachment)
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = part, part
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, to
	beam.FaceCamera, beam.Segments, beam.Enabled = not flat, 1, false
	-- Little emission: on bright grass light alone would vanish, a colour does not.
	beam.LightEmission, beam.LightInfluence = 0.2, 0
	beam.Transparency = clear
	beam.Parent = part
	return beam, from, to
end
local function newHolder(): BasePart
	local part = prop(Vector3.one, WHITE, Enum.Material.SmoothPlastic)
	part.Transparency = 1
	part.Parent = folder
	return part
end

local function newSlot(): Slot
	local part, back = newHolder(), newHolder()
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.LightEmission = 0.4
	motes.LightInfluence = 0
	motes.Lifetime = NumberRange.new(2, 3.4)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(8, 8)
	motes.Enabled = false
	motes.Parent = part
	local rays: { Ray } = {}
	for index = 1, Aura.Rays do
		local beam, root, tip = newBeam(part, true, NumberSequence.new(Aura.RayClear, 0.85))
		rays[index] = { Beam = beam, Root = root, Tip = tip, Turn = CFrame.Angles(0, index / Aura.Rays * math.pi * 2, 0), Long = if index % 2 == 0 then 0.7 else 1 }
	end
	local arcs: { Arc } = {}
	for index = 1, ARCS * 2 do
		local soft = index > ARCS -- a second, wide and faint ring under the first
		local beam, from, to = newBeam(part, true, NumberSequence.new(if soft then Aura.Soft else Aura.Clear))
		beam.Segments = 12
		local turn = -index / ARCS * math.pi * 2
		arcs[index] = {
			Beam = beam, From = from, To = to, Wide = Aura.Ring * (if soft then 4.5 else 1),
			Turn = CFrame.Angles(0, turn, 0), Next = CFrame.Angles(0, turn - math.pi * 2 / ARCS, 0),
		}
	end
	-- The halo is one large soft cloud, the column plain light that ends in nothing.
	local halo, foot, top = newBeam(back, false, NumberSequence.new(Aura.HaloClear))
	halo.Texture, halo.TextureMode, halo.TextureLength, halo.TextureSpeed = "rbxasset://textures/particles/smoke_main.dds", Enum.TextureMode.Stretch, 1, 0
	local column = halo:Clone()
	column.Texture = ""
	column.Transparency = NumberSequence.new(Aura.ColumnClear, 1)
	column.Attachment0, column.Attachment1 = foot, top
	column.Parent = back
	return {
		Part = part, Motes = motes, Rays = rays, Arcs = arcs, Back = back, Foot = foot, Top = top, Halo = halo, Column = column,
		Model = nil, Root = nil, Feet = 0, Spin = 0, Behind = 0,
	}
end

local function show(slot: Slot, on: boolean)
	slot.Motes.Enabled, slot.Halo.Enabled, slot.Column.Enabled = on, on, on
	for _, ray in slot.Rays do
		ray.Beam.Enabled = on
	end
	for _, arc in slot.Arcs do
		arc.Beam.Enabled = on
	end
end
local function release(slot: Slot)
	slot.Model, slot.Root = nil, nil
	show(slot, false)
end

local function place(slot: Slot, root: BasePart, eye: Vector3)
	local ground = root.Position + Vector3.yAxis * (LIFT - slot.Feet)
	slot.Part.CFrame = CFrame.new(ground) * CFrame.Angles(0, slot.Spin, 0)
	local away = (ground - eye) * Vector3.new(1, 0, 1)
	slot.Back.CFrame = CFrame.new(ground + away / math.max(away.Magnitude, 1) * slot.Behind)
end

local function give(slot: Slot, model: Model, root: BasePart, eye: Vector3)
	local height: number = model:GetAttribute("Height") or 60
	local tier = GameConfig.TierOrder[model:GetAttribute("Rank") or Aura.Rank] or "Mythic"
	local color: Color3 = MythicEntrance.themeOf(model.Name, tier).Glow
	local plain, bright = ColorSequence.new(color), ColorSequence.new(color:Lerp(WHITE, 0.35), color)
	slot.Model, slot.Root, slot.Feet = model, root, model:GetAttribute("Feet") or 0
	-- Around all of it, or a wide creature would hide its own ring.
	local extents = model:GetExtentsSize()
	local wide = math.clamp(math.max(extents.X, extents.Z) * 0.55, height * Aura.Least, height * Aura.Largest)
	slot.Behind = wide * 0.8
	slot.Part.Size = Vector3.new(wide * 1.7, 0.2, wide * 1.7) -- motes rise from all of it
	place(slot, root, eye)
	for _, ray in slot.Rays do
		local long = wide * ray.Long
		-- Wide at its foot and pointed at its tip: together they are a star.
		ray.Root.CFrame = ray.Turn * CFrame.new(wide * 0.1, 0.1, 0) * LIE
		ray.Tip.CFrame = ray.Turn * CFrame.new(long, 0.1, 0) * LIE
		ray.Beam.Width0, ray.Beam.Width1 = wide * 0.3, 0
		ray.Beam.Color = bright
	end
	for index, arc in slot.Arcs do
		local lift = if index > ARCS then 0 else 0.2 -- in layers, so they don't flicker
		local out = CFrame.new(0, lift, -wide) * LIE -- X along the circle
		arc.From.CFrame, arc.To.CFrame = arc.Turn * out, arc.Next * out
		arc.Beam.CurveSize0, arc.Beam.CurveSize1 = wide * CURVE, wide * CURVE
		arc.Beam.Width0, arc.Beam.Width1 = wide * arc.Wide, wide * arc.Wide
		arc.Beam.Color = if index > ARCS then plain else bright
	end
	local halo = height * Aura.Halo
	slot.Foot.CFrame, slot.Top.CFrame = CFrame.new(0, height * 0.5 - halo / 2, 0), CFrame.new(0, height * 0.5 + halo / 2, 0)
	slot.Halo.Width0, slot.Halo.Width1 = halo, halo
	slot.Column.Width0, slot.Column.Width1 = height * Aura.Column, height * Aura.Column
	slot.Halo.Color, slot.Column.Color = plain, plain
	local size = Aura.MoteSize * math.clamp(height / 60, 0.8, 2)
	slot.Motes.Color = ColorSequence.new(WHITE:Lerp(color, 0.6), color)
	slot.Motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	slot.Motes.Speed = NumberRange.new(Aura.Rise * 0.6, Aura.Rise)
	slot.Motes.Rate = math.min(Aura.Motes, 12) * HatchCamera.detail()
	show(slot, true)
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
		give(free :: Slot, model, model.PrimaryPart :: BasePart, eye)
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
					place(slot, root, camera.CFrame.Position)
				else
					release(slot)
				end
			end
		end
	end)
end

return MythicAura

--!strict
-- PadFX: brings the launch pad, its catapults and the training pad to life.
-- Client only and purely cosmetic. The server tags the models; every part's
-- rest pose is read once when it arrives, and each effect ends by putting back
-- exactly that. VFX.launch draws the big burst and ClientController owns the
-- camera shake, so neither is repeated here.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))

local PadFX = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local ORANGE = Color3.fromRGB(255, 140, 30)
local DIM = Color3.fromRGB(150, 84, 46)
local DUST = Color3.fromRGB(235, 225, 210)

local RANGE = 500 -- the idle glow stops when the camera is further away
local CHEVRON_CYCLE = 1.2
local FLASH_TIME = 0.45
local PRESS, SPRING = 0.06, 0.35 -- seconds down, then back up
local SQUASH = 0.3
local SLING_REACH = 2.5 -- studs
local SLING_DEPTH = 3.8 -- studs from the hooks back to the rear of the cup
local PULL = -GameConfig.Launch.PullBack.X / SLING_DEPTH -- extra length at full charge
local PULL_DROP = 0.2
local WHIP = GameConfig.Launch.ReleaseHold + GameConfig.Launch.ReleaseTime
local BOUNCE_TIME, BOUNCE = 0.35, 0.14
local DUST_WAYS = 8

-- PARTS ----------------------------------------------------------------------
type Piece = { Part: BasePart, Model: Instance, CFrame: CFrame, Size: Vector3, Color: Color3, Pivot: Vector3, Order: number }
local chevrons: { Piece } = {} -- Order: 1 nearest the player
local edges: { Piece } = {}
local arms: { Piece } = {} -- the moving catapult parts. Order: lane
local glows: { Piece } = {}
local features: { Piece } = {}

local function add(list: { Piece }, part: BasePart, model: Instance, order: number)
	table.insert(list, {
		Part = part, Model = model, CFrame = part.CFrame, Size = part.Size, Color = part.Color,
		Pivot = part:GetAttribute("Pivot") or part.Position, Order = order,
	})
end

local function reset(piece: Piece)
	piece.Part.Size = piece.Size
	piece.Part.CFrame = piece.CFrame
	piece.Part.Color = piece.Color
end

-- Scales a part around its pivot along the world axes, then moves it.
local function pose(piece: Piece, scale: Vector3, shift: Vector3)
	local turn = piece.CFrame.Rotation
	piece.Part.Size = piece.Size * Vector3.new((turn.XVector * scale).Magnitude, (turn.YVector * scale).Magnitude, (turn.ZVector * scale).Magnitude)
	piece.Part.CFrame = turn + piece.Pivot + (piece.CFrame.Position - piece.Pivot) * scale + shift
end

-- Models may arrive after this script starts, so parts join as they appear.
local function watch(tag: string, sort: (part: BasePart, model: Instance) -> ())
	local links: { [Instance]: RBXScriptConnection } = {}
	local function track(model: Instance)
		if links[model] then
			return
		end
		local function consider(item: Instance)
			if item:IsA("BasePart") then
				sort(item, model)
			end
		end
		links[model] = model.DescendantAdded:Connect(consider)
		for _, item in model:GetDescendants() do
			consider(item)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(model)
		if links[model] then
			links[model]:Disconnect()
			links[model] = nil
		end
		for _, list in { chevrons, edges, arms, glows, features } do
			for index = #list, 1, -1 do
				if list[index].Model == model then
					reset(list[index])
					table.remove(list, index)
				end
			end
		end
	end)
	for _, model in CollectionService:GetTagged(tag) do
		track(model)
	end
end

watch("LaunchPad", function(part, model)
	local order = tonumber(string.match(part.Name, "^Chevron(%d+)$"))
	if order then
		add(chevrons, part, model, order)
	elseif part.Name == "EdgeOrange" or part.Name == "EdgeWhite" then
		add(edges, part, model, 0)
	end
end)
watch("Catapult", function(part, model)
	if part:GetAttribute("Pivot") then
		add(arms, part, model, model:GetAttribute("Lane") or 0)
	end
end)
watch("TrainingPad", function(part, model)
	if part.Name == "Glow" then
		add(glows, part, model, 0)
	elseif string.match(part.Name, "^Feature") and not string.match(part.Name, "^FeatureStand") then
		-- The dumbbell jumps; its stand stays on the floor.
		add(features, part, model, 0)
	end
end)

-- DUST: puffs that roll outward along the floor --------------------------------
local dustPart: Part? = nil
local dustEmitters: { ParticleEmitter } = {}
local function dust(position: Vector3, count: number)
	local part = dustPart
	if not part then
		part = Instance.new("Part")
		part.Name = "PadDust"
		part.Size = Vector3.one
		part.Transparency = 1
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		for index = 1, DUST_WAYS do
			local angle = index / DUST_WAYS * math.pi * 2
			local point = Instance.new("Attachment")
			-- Particles leave along the attachment's Y axis: outward, a touch up.
			point.CFrame = CFrame.Angles(0, angle, 0) * CFrame.Angles(0, 0, math.rad(-82)) * CFrame.new(0, 2, 0)
			local emitter = Instance.new("ParticleEmitter")
			emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
			emitter.Color = ColorSequence.new(DUST)
			emitter.LightEmission = 0.1
			emitter.Size = NumberSequence.new(1.4, 4)
			emitter.Transparency = NumberSequence.new(0.4, 1)
			emitter.Lifetime = NumberRange.new(0.45, 0.8)
			emitter.Speed = NumberRange.new(22, 38)
			emitter.SpreadAngle = Vector2.new(14, 14)
			emitter.Rotation = NumberRange.new(0, 360)
			emitter.RotSpeed = NumberRange.new(-90, 90)
			emitter.Drag = 4
			emitter.Rate = 0
			emitter.Parent = point
			point.Parent = part
			table.insert(dustEmitters, emitter)
		end
		dustPart = part
	end
	part.CFrame = CFrame.new(position)
	part.Parent = workspace:FindFirstChild("VFX") or workspace
	for _, emitter in dustEmitters do
		emitter:Emit(count)
	end
end

-- EVENTS ---------------------------------------------------------------------
local clock = 0 -- seconds into the chevron cycle
local flash = 0 -- 1 at a launch, fading to 0
local snaps: { [number]: number } = {} -- lane -> seconds since its launch
local pulls: { [number]: number } = {} -- lane -> charge its throw was released at
local stretchLane: number? = nil -- the lane our own player is pulling back
local stretch = 0
local bounceAge: number? = nil
local training = false
local effort = 0 -- 0 idle .. 1 training, eased
local beat = 0 -- phase of the training glow, in turns
local frame, calm = 0, false -- calm is refreshed while running; see VFX.calm

local function laneAt(z: number): number
	local lane = math.round((z - GameConfig.getLaneZ(1)) / GameConfig.Hub.PenSpacing) + 1
	return math.clamp(lane, 1, GameConfig.MaxPlayers)
end

local function slingScale(amount: number): Vector3
	return Vector3.new(1 + PULL * amount, 1 + PULL_DROP * amount, 1)
end

-- Holds the bands stretched behind the egg. Call every frame; 0 lets go.
function PadFX.stretch(z: number, amount: number)
	local lane = laneAt(z)
	if amount <= 0 and stretch <= 0 then
		return
	end
	for _, piece in arms do
		if piece.Part.Name == "Sling" and not snaps[piece.Order] then
			if piece.Order == lane and amount > 0 then
				pose(piece, slingScale(amount), Vector3.zero)
			elseif piece.Order == stretchLane then
				reset(piece)
			end
		end
	end
	stretchLane, stretch = lane, amount
end

function PadFX.launch(origin: Vector3, power: number, mine: boolean, charge: number)
	local gentle = VFX.calm()
	-- The edge and chevrons span every lane, so other players' throws only hint.
	flash = math.max(flash, (if mine then 1 else 0.3) * (if gentle then 0.3 else 1))
	local lane = laneAt(origin.Z)
	snaps[lane], pulls[lane] = 0, charge
	dust(Vector3.new(origin.X, GameConfig.getGroundY(origin.X) + 0.8, origin.Z), math.ceil(3 * power))
end

function PadFX.setTraining(active: boolean)
	training = active
end

function PadFX.rep()
	local gentle = VFX.calm()
	if not gentle then
		bounceAge = 0
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local glow = glows[1]
	if root and glow then
		local spot = Vector3.new(root.Position.X, glow.CFrame.Position.Y, root.Position.Z)
		VFX.burst(spot, glow.Color, if gentle then 5 else 12, 18, 0.9)
	end
end

-- UPDATE ---------------------------------------------------------------------
local function updateSnaps(dt: number)
	for lane, before in snaps do
		local age = before + dt
		local done = age >= WHIP + SPRING
		snaps[lane] = if done then nil else age
		local squash = age / PRESS
		if age >= PRESS then
			-- Crosses rest once, stretches past it, and settles.
			local s = math.min((age - PRESS) / SPRING, 1)
			squash = math.cos(s * math.pi * 1.5) * (1 - s)
		end
		local wide = 1 + squash * SQUASH * 0.4
		local scale = Vector3.new(wide, 1 - squash * SQUASH, wide)
		for _, piece in arms do
			if piece.Order == lane then
				if done then
					reset(piece)
				else
					if piece.Part.Name ~= "Sling" then
						pose(piece, if calm then Vector3.one else scale, Vector3.zero)
					elseif age < WHIP then
						local s = math.clamp((age - GameConfig.Launch.ReleaseHold) / GameConfig.Launch.ReleaseTime, 0, 1)
						pose(piece, slingScale((pulls[lane] or 0) * (1 - s * s)), Vector3.zero)
					else
						-- Overshoots forward once, then settles.
						local s = math.min((age - WHIP) / SPRING, 1)
						pose(piece, Vector3.one, Vector3.new(math.sin(math.sqrt(s) * math.pi) * (if calm then 0 else SLING_REACH), 0, 0))
					end
				end
			end
		end
	end
end

local function updateBounce(dt: number)
	if not bounceAge then
		return
	end
	local age = bounceAge + dt
	local s = age / BOUNCE_TIME
	bounceAge = if s >= 1 then nil else age
	local squash = math.sin(s * math.pi * 2) * (1 - s) * BOUNCE -- down, up, rest
	local scale = Vector3.new(1 + squash * 0.5, 1 - squash, 1 + squash * 0.5)
	for _, piece in features do
		if s >= 1 then
			reset(piece)
		else
			pose(piece, scale, Vector3.zero)
		end
	end
end

local function updateChevrons()
	local slots = #chevrons + 1 -- one dark beat before the wave starts again
	local head = clock / CHEVRON_CYCLE * slots
	for _, piece in chevrons do
		local behind = (head - piece.Order) % slots
		local light = 0
		if behind < 1.6 then
			light = 1 - behind / 1.6 -- fades slowly after the wave
		elseif behind > slots - 0.5 then
			light = 1 - (slots - behind) * 2 -- and lights quickly before it
		end
		light = math.max(light, flash)
		piece.Part.Color = if light < 0.5 then DIM:Lerp(ORANGE, light * 2) else ORANGE:Lerp(WHITE, light * 2 - 1)
	end
end

local function updateGlow(dt: number)
	effort += ((if training then 1 else 0) - effort) * math.min(dt * 6, 1)
	-- One slow breath every 2.8 s; while training, one per rep.
	beat = (beat + dt * (1 / 2.8 + (1 / GameConfig.Training.Interval - 1 / 2.8) * effort)) % 1
	local wave = (0.5 - 0.5 * math.cos(beat * math.pi * 2)) * (if calm then 0.5 else 1)
	for _, piece in glows do
		local idle = piece.Color:Lerp(BLACK, 0.4 * (1 - wave))
		local busy = piece.Color:Lerp(WHITE, 0.6 * wave)
		piece.Part.Color = idle:Lerp(busy, effort)
	end
end

function PadFX.step(dt: number)
	frame += 1
	if frame % 60 == 1 then
		calm = VFX.calm()
	end
	updateSnaps(dt)
	updateBounce(dt)
	if flash > 0 then
		flash = math.max(flash - dt / FLASH_TIME, 0)
		for _, piece in edges do -- orange and white trade places
			piece.Part.Color = piece.Color:Lerp(if piece.Part.Name == "EdgeWhite" then ORANGE else WHITE, flash)
		end
	end
	clock = (clock + dt) % CHEVRON_CYCLE
	local camera = workspace.CurrentCamera
	if camera and math.abs(camera.CFrame.X) < RANGE then
		updateChevrons()
		updateGlow(dt)
	end
end

return PadFX

--!strict
-- IntroPlayer: a copy of the player's avatar for the intro and the slingshot in its hands: the best
-- one while it lasts, then the one the player really owns. Local and cosmetic: nothing is given.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SlingshotModels = require(Modules:WaitForChild("SlingshotModels"))
local VFX = require(script.Parent:WaitForChild("VFX"))

local IntroPlayer = {}

local AWAY = CFrame.new(0, -500, 0)
local FACE = CFrame.Angles(0, math.rad(-90), 0) -- looks down the lane
local HOLD = Vector3.new(1.7, 1.4, -1.5) -- the slingshot's foot, from the player's feet, for a normal avatar
local DRAW = Vector3.new(-2.1, 0, 0.2) -- how far the cup is pulled back
local WHITE = Color3.new(1, 1, 1)

-- A slingshot whose cup and bands can move.
type Sling = { Model: Model, Scale: number, Parts: { any }, Egg: Vector3 }
local avatar: Model? = nil
local root: BasePart? = nil
local tall, grow = 3, 1 -- from the feet to the root; how big this avatar is
local grips: { Attachment } = {}
local arms: { Weld } = {}
local best: Sling, own: Sling = nil :: any, nil :: any
local home = Vector3.zero
local beams: { { Part: BasePart, Wide: number, Clear: number } } = {} -- the light that lifts the best slingshot
local bonkAt, lifted, shattered = -10, 0, false

local function makeSling(stage: Instance, id: string, scale: number): Sling
	local model = SlingshotModels.create(id)
	local parts = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanQuery, item.CanTouch = true, false, false, false
			local rest = item.CFrame
			item.Size *= scale
			local mesh = item:FindFirstChildWhichIsA("SpecialMesh")
			if mesh and mesh.MeshType == Enum.MeshType.FileMesh then
				mesh.Scale *= scale
			end
			local tie, tail = item:GetAttribute("Pivot"), item:GetAttribute("End")
			table.insert(parts, {
				Part = item, Rest = CFrame.new(rest.Position * scale) * rest.Rotation, Role = item:GetAttribute("Role"), Size = item.Size,
				Tie = if tie then (tie :: Vector3) * scale else nil, End = if tail then (tail :: Vector3) * scale else nil,
			})
		end
	end
	model.Parent = stage
	return { Model = model, Scale = scale, Parts = parts, Egg = SlingshotModels.Egg * scale }
end

-- pull: from 0 to 1. Returns where the egg sits.
local function placeSling(sling: Sling, base: CFrame, pull: number): Vector3
	local shift = DRAW * pull
	for _, item in sling.Parts do
		if item.Role == "Cup" then
			item.Part.CFrame = base * CFrame.new(shift) * item.Rest
		elseif item.Role == "Band" and item.Tie and item.End then
			local from, to = base * item.Tie, base * (item.End + shift)
			local length = math.max((to - from).Magnitude, 0.05)
			local thin = math.clamp(math.sqrt(item.Size.Z / length), 0.5, 1.15)
			item.Part.Size = Vector3.new(item.Size.X * thin, item.Size.Y * thin, length)
			item.Part.CFrame = CFrame.lookAt((from + to) / 2, to)
		else
			item.Part.CFrame = base * item.Rest
		end
	end
	return base * (sling.Egg + shift)
end

function IntroPlayer.build(stage: Instance, homeAt: Vector3)
	home, bonkAt, lifted, shattered = homeAt, -10, 0, false
	local character = Players.LocalPlayer.Character :: Model
	local before = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = before
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Sound") or item:IsA("ForceField") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanCollide, item.CanQuery, item.CanTouch, item.Anchored, item.LocalTransparencyModifier = false, false, false, false, 0
		elseif item:IsA("IKControl") or (item:IsA("Weld") and item.Name == "HoldArm") then
			item:Destroy()
		end
	end
	copy.Name = "IntroPlayer"
	local middle = copy:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = copy:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	middle.Anchored = true
	grow = middle.Size.Y / 2
	tall = if humanoid.RigType == Enum.HumanoidRigType.R15 then humanoid.HipHeight + middle.Size.Y / 2 else 3 * grow
	copy.Parent = stage
	avatar, root = copy, middle

	beams = {}
	for index, look in { { 5.6, 0.92, Color3.fromRGB(255, 214, 90) }, { 3.6, 0.9, Color3.fromRGB(255, 240, 170) }, { 7.4, 0.55, Color3.fromRGB(255, 200, 60) } } do
		local part = Instance.new("Part")
		part.Shape, part.Material, part.Color = Enum.PartType.Cylinder, Enum.Material.Neon, look[3]
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Size = Vector3.new(if index == 3 then 0.3 else 120, 1, 1)
		part.Transparency, part.CFrame = 1, AWAY
		part.Parent = stage
		table.insert(beams, { Part = part, Wide = look[1] * grow, Clear = look[2] })
	end

	-- The arms. R15 reaches with IK; R6 arms are welded straight out.
	table.clear(grips)
	table.clear(arms)
	local torso = copy:FindFirstChild("Torso")
	for _, side in { "Left", "Right" } do
		local upper, hand = copy:FindFirstChild(side .. "UpperArm"), copy:FindFirstChild(side .. "Hand")
		local shoulder = torso and torso:FindFirstChild(side .. " Shoulder")
		if upper and hand then
			local target = Instance.new("Attachment")
			target.Parent = middle
			local reach = Instance.new("IKControl")
			reach.Type = Enum.IKControlType.Position
			reach.ChainRoot, reach.EndEffector, reach.Target = upper, hand, target
			reach.Parent = humanoid
			table.insert(grips, target)
		elseif shoulder and shoulder:IsA("Motor6D") then
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C1 = shoulder.Part0, shoulder.Part1, shoulder.C1
			weld.C0 = shoulder.C0 * CFrame.Angles(0, 0, math.rad(if side == "Left" then -85 else 85))
			weld.Parent = torso
			shoulder.Enabled = false
			table.insert(arms, weld)
		end
	end
	pcall(function()
		local animate = character:FindFirstChild("Animate") :: Instance
		local idle = (animate:FindFirstChild("idle") :: Instance):FindFirstChildOfClass("Animation") :: Animation
		local track = (humanoid:FindFirstChildOfClass("Animator") :: Animator):LoadAnimation(idle)
		track.Looped = true
		track:Play(0)
	end)

	local mine = GameConfig.getSlingshot(Players.LocalPlayer:GetAttribute("Slingshot") or "Wooden")
	best = makeSling(stage, GameConfig.Slingshots[#GameConfig.Slingshots].Id, Config.SlingshotScale * grow)
	own = makeSling(stage, mine.Id, Config.SmallScale * grow)
end

-- The slingshots and signs on the launch pad would stand in the way of the first shots. The player's own
-- one comes back last: the small one has to get there first.
local function showStations(others: boolean, mine: boolean)
	for _, model in CollectionService:GetTagged("Slingshot") do
		local visible = if model:GetAttribute("Lane") == Players.LocalPlayer:GetAttribute("Pen") then mine else others
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if visible then 0 else 1
			end
		end
	end
	local map = workspace:FindFirstChild("YeetMap")
	local station = map and map:FindFirstChild("Station")
	for _, item in if station then station:GetDescendants() else {} do
		if item:IsA("BasePart") and string.sub(item.Name, 1, 4) == "Sign" then
			item.LocalTransparencyModifier = if others then 0 else 1
			local text = item:FindFirstChildOfClass("SurfaceGui")
			if text then
				text.Enabled = others
			end
		end
	end
end

function IntroPlayer.event(name: string, _index: number, late: boolean)
	if name == "Comet" then
		showStations(false, false)
	elseif name == "Bonk" and not late then
		bonkAt = 0
	elseif name == "Home" then
		showStations(true, false)
	elseif name == "Shatter" and not shattered then
		shattered = true
		if not late and best.Model.Parent then
			local at = placeSling(best, best.Model:GetPivot(), 0)
			VFX.shards(at, { GameConfig.Slingshots[#GameConfig.Slingshots].Color, WHITE }, 26, 26, 0.7, { Life = 0.9 })
			VFX.burst(at, GameConfig.Slingshots[#GameConfig.Slingshots].Color, 40, 24, 1.2)
		end
	end
end

local function smooth(s: number): number
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end

-- Poses everything. Returns where an egg in the slingshot would be, while there is one.
function IntroPlayer.step(dt: number, time: number): Vector3?
	local body = root
	if not body then
		return nil
	end
	local T = Config.Hands
	local feet = if time < T.Appear then nil elseif time < Config.Events.Freeze then Config.Pad elseif time < Config.Events.Home then Config.Stage else home
	local pull = if time < Config.Events.Release then smooth((time - T.DrawFrom) / (T.DrawTo - T.DrawFrom)) else 0
	if time > T.DrawTo and time < Config.Events.Release then
		pull += math.noise(time * 26, 3) * 0.05
	elseif time >= Config.Events.Release and time < Config.Events.Release + 1 then
		local after = time - Config.Events.Release
		pull = -math.sin(after * 24) * 0.3 * math.exp(-after * 6)
	end
	if not feet then
		body.CFrame = AWAY
		placeSling(best, AWAY, 0)
		placeSling(own, AWAY, 0)
		return nil
	end
	-- A step back under the pull, a squash from the bonk.
	bonkAt = if bonkAt >= 0 then bonkAt + dt else bonkAt
	local dip = if bonkAt >= 0 and bonkAt < 0.5 then math.sin(bonkAt / 0.5 * math.pi) * 0.5 * grow else 0
	local lean = if dip > 0 then dip * 0.35 else -0.14 * math.max(pull, 0)
	local base = CFrame.new(feet) * FACE
	body.CFrame = base * CFrame.new(0, tall - dip, 0) * CFrame.Angles(-lean, 0, 0)

	-- THE SLINGSHOTS
	local floor = CFrame.new(feet)
	local held = floor * CFrame.new(HOLD * grow - Vector3.new(0, dip, 0))
	local bestAt, ownAt = AWAY, AWAY
	local gripped = true -- hands on a slingshot
	local reach = 0 -- hands follow it up for a moment
	if time < Config.Events.Beam then
		bestAt = held
	elseif time < Config.Events.Shatter then
		local s = (time - Config.Events.Beam) / (Config.Events.Shatter - Config.Events.Beam)
		reach = math.min(s * 2.4, 1)
		bestAt = held * CFrame.new(0, (s * s * 0.7 + s * 0.3) * 6.5 * grow, 0) * CFrame.Angles(0, s * s * 7, 0)
		gripped = false
	elseif time < Config.Events.Bonk then
		-- It falls out of the sky, onto the head.
		local s = math.clamp((time - Config.Events.Shatter - 0.12) / (Config.Events.Bonk - Config.Events.Shatter - 0.12), 0, 1)
		ownAt = floor * CFrame.new(0, (tall + 1.9 * grow) + (1 - s * s) * 22, 0) * CFrame.Angles(0, 0, (1 - s) * 5)
		reach, gripped = 1 - s, false
		if s <= 0 then
			ownAt = AWAY
		end
	elseif time < Config.Events.Catch then
		local s = (time - Config.Events.Bonk) / (Config.Events.Catch - Config.Events.Bonk)
		local up = math.sin(s * math.pi) * 2.6 * grow
		ownAt = (floor * CFrame.new(0, tall + 1.9 * grow, 0)):Lerp(held, s) * CFrame.new(0, up, 0) * CFrame.Angles(0, 0, -s * math.pi * 2)
		gripped = s > 0.8
	else
		-- Then it hops to its place in the lane.
		local s = smooth((time - Config.Events.Curtain) / (Config.Length - Config.Events.Curtain - 0.05))
		if s > 0 then
			local goal = CFrame.new(0, 1, home.Z)
			ownAt = held:Lerp(goal, s) * CFrame.new(0, math.sin(s * math.pi) * 6, 0)
			gripped = false
			local size = 1 + (1 / own.Scale - 1) * s
			if math.abs(size - 1) > 0.01 then
				for _, item in own.Parts do
					item.Part.CFrame = ownAt * CFrame.new(item.Rest.Position * size) * item.Rest.Rotation
					item.Part.Size = item.Size * size
				end
				ownAt = CFrame.identity
			end
		else
			ownAt = held
		end
	end
	best.Model.WorldPivot = bestAt
	local egg = placeSling(best, bestAt, pull)
	if ownAt ~= CFrame.identity then
		placeSling(own, ownAt, 0)
	end
	-- The light comes down on it, narrows as it rises and is gone with it.
	local open = math.min(smooth((time - Config.Events.Beam + 0.2) / 0.25), 1 - smooth((time - Config.Events.Shatter) / 0.25))
	for index, beam in beams do
		beam.Part.Transparency = if open > 0 then 1 - (1 - beam.Clear) * open else 1
		if open > 0 then
			local wide = beam.Wide * (0.3 + 0.7 * open)
			beam.Part.Size = Vector3.new(beam.Part.Size.X, wide, wide)
			beam.Part.CFrame = CFrame.new(held.X, feet.Y + (if index == 3 then 0.15 else 60), held.Z) * CFrame.Angles(0, 0, math.pi / 2)
		end
	end
	-- Left hand on the handle, right hand on the cup.
	if #grips == 2 then
		local still = body.CFrame
		local handle, cup = held * Vector3.new(0.1, 1.5 * Config.SlingshotScale * grow, 0), egg
		if not gripped or time >= Config.Events.Beam then
			local rise = reach * 2.6 * grow
			handle = floor * Vector3.new(1.3 * grow, 2.6 * grow + rise, -0.7 * grow)
			cup = floor * Vector3.new(1.3 * grow, 2.6 * grow + rise, 0.7 * grow)
			if gripped then
				handle, cup = held * Vector3.new(0, 0.9 * grow, -0.25), held * Vector3.new(0, 0.9 * grow, 0.25)
			end
		end
		grips[1].WorldPosition, grips[2].WorldPosition = handle, cup
		grips[1].WorldCFrame = CFrame.new(handle) * still.Rotation
		grips[2].WorldCFrame = CFrame.new(cup) * still.Rotation
	end
	return if time < Config.Events.Release then egg else nil
end

function IntroPlayer.stop()
	showStations(true, true)
	avatar, root = nil, nil
	table.clear(beams)
end

return IntroPlayer

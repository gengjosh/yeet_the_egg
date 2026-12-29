--!strict
-- HatchPieces: the things a hatch is made of besides the egg and the creature:
-- crater, cracks, stones, shell pieces, and the light other players see. Hatch
-- decides when; nothing here knows about the camera or the words.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local BiomeConfig = require(Modules:WaitForChild("BiomeConfig"))
local Config = require(Modules:WaitForChild("HatchConfig"))
local BiomeView = require(script.Parent:WaitForChild("BiomeView"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))

local HatchPieces = {}

local EggMoves, Glow = Config.Egg, Config.Glow
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local UP = Vector3.yAxis
local CRACK_LINE = 4 -- pieces in one crack
local isCalm = HatchCamera.isCalm

local glowFolder = Instance.new("Folder")
glowFolder.Name = "HatchGlow"
glowFolder.Parent = workspace

-- PIECES -------------------------------------------------------------------------
-- A part that is only there to be looked at.
function HatchPieces.prop(size: Vector3, color: Color3, material: Enum.Material, wedge: boolean?): BasePart
	local part: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material, part.Color, part.Size = material, color, size
	if material == Enum.Material.SmoothPlastic then
		part.MaterialVariant = BiomeConfig.StudVariant
	end
	return part
end

local prop = HatchPieces.prop

function HatchPieces.floorAt(position: Vector3): CFrame
	return CFrame.new(position.X, GameConfig.getGroundY(position.X) + 0.7, position.Z)
end

-- A dent and a ring of thrown-up earth where the egg came down.
function HatchPieces.crater(position: Vector3, color: Color3, size: number, stage: Instance)
	local floor = GameConfig.getGroundY(position.X)
	local dark = color:Lerp(BLACK, 0.45)
	local function piece(shape: Enum.PartType, cframe: CFrame, full: Vector3, tone: Color3)
		local part = prop(full * 0.3, tone, Enum.Material.SmoothPlastic) :: Part
		part.Shape, part.CFrame = shape, cframe
		part.Parent = stage
		TweenService:Create(part, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = full }):Play()
	end
	piece(Enum.PartType.Cylinder, CFrame.new(position.X, floor + 0.05, position.Z) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.2, size * 1.7, size * 1.7), dark)
	for index = 1, 9 do
		local angle = index / 9 * math.pi * 2 + math.random() * 0.3
		local chunk = size * (0.16 + math.random() * 0.12)
		local spot = CFrame.new(position.X + math.cos(angle) * size * 0.95, floor + chunk * 0.25, position.Z + math.sin(angle) * size * 0.95)
		piece(Enum.PartType.Block, spot * CFrame.Angles(0, -angle, 0.5), Vector3.one * chunk, if index % 2 == 0 then color else dark)
	end
end

-- The egg as something soft: it rocks on its foot, squashes and springs back.
-- Set the fields, then call step every frame.
function HatchPieces.eggBody(egg: BasePart): any
	local size = egg.Size
	-- A welded glow layer changes size along with the shell.
	local layer = egg:FindFirstChild("Glow") :: BasePart?
	local weld = if layer then layer:FindFirstChildOfClass("Weld") else nil
	local layerSize = if layer then layer.Size else Vector3.one
	local offset = if weld then weld.C0 else CFrame.identity
	local body: any = {
		Size = size, Scale = 1, Ground = egg.Position, Lift = 0, Shift = Vector3.zero,
		Rock = 0, Speed = EggMoves.SpeedMin, -- how far and how fast it rocks
		Turn = 0, -- spun round its own axis, in radians
		Squash = 0, Push = 0, -- a spring; above 0 is flat, below 0 is stretched
	}
	local phase = 0
	function body.hit(amount: number)
		body.Push += amount * 34 -- squashes by about `amount` before it springs back
	end
	function body.step(dt: number)
		-- Short steps keep the spring steady at low frame rates.
		local left = math.min(dt, 0.25)
		while left > 0 do
			local short = math.min(left, 1 / 60)
			body.Push -= (body.Squash * 420 + body.Push * 15) * short
			body.Squash += body.Push * short
			left -= short
		end
		phase += dt * body.Speed
		local flat = math.clamp(body.Squash, -0.4, 0.5)
		local scale = Vector3.new(1 + flat * 0.55, 1 - flat, 1 + flat * 0.55) * math.max(body.Scale, 0.05)
		egg.Size = size * scale
		if layer and weld then
			layer.Size = layerSize * scale
			weld.C0 = offset.Rotation + offset.Position * scale
		end
		local tilt = CFrame.Angles(math.sin(phase * 0.83 + 1) * body.Rock * 0.6, 0, math.sin(phase) * body.Rock)
		egg.CFrame = CFrame.new(body.Ground + body.Shift + UP * body.Lift) * tilt * CFrame.new(0, size.Y * scale.Y / 2, 0) * CFrame.Angles(0, body.Turn, 0)
	end
	return body
end

-- Long jagged cracks in the side of the shell that faces `toward`, each with
-- shafts of light coming out. open(index, color) adds one and returns where it is.
function HatchPieces.shellCracks(egg: BasePart, toward: Vector3): any
	local natural = egg.Size
	local half = natural / 2
	local front = (toward + UP * 0.25).Unit
	local right = front:Cross(UP).Unit
	local up = right:Cross(front)
	local pieces: { any } = {}
	local shafts: { any } = {}
	local poppedAt = -10
	local cracks: any = { Light = 0 } -- how bright the shafts are

	-- The point on the shell that lies x to the right of and y above the middle,
	-- both in radians.
	local function onShell(x: number, y: number): Vector3
		local reach = math.sqrt(x * x + y * y)
		local way = front
		if reach > 0.001 then
			local far = math.min(reach, 1.35)
			way = front * math.cos(far) + (right * x + up * y) / reach * math.sin(far)
		end
		return way / math.max((way / half).Magnitude, 0.001)
	end
	local function piece(from: Vector3, to: Vector3, wide: number, color: Color3, wait: number)
		local middle = (from + to) / 2
		local long = (to - from).Magnitude
		if long < 0.02 then
			return
		end
		local offset = CFrame.lookAt(middle, to, middle.Unit)
		-- Deep enough to show even where the egg isn't a perfect ellipsoid. The dark
		-- rim is wider but lower, so the bright core always lies on top.
		for layer = 1, 2 do
			local rim = layer == 1
			local across = if rim then wide * 1.4 + half.X * 0.035 else wide
			local part = prop(Vector3.new(across, half.X * (if rim then 0.13 else 0.2), long + across * 0.6), if rim then color:Lerp(BLACK, 0.65) else color:Lerp(WHITE, 0.6), if rim then Enum.Material.SmoothPlastic else Enum.Material.Neon)
			part.Name = "Crack"
			part.Transparency = 1
			part.Anchored, part.Massless = false, true
			part.CFrame = egg.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = egg, part, offset
			weld.Parent = part
			part.Parent = egg
			table.insert(pieces, { Part = part, Weld = weld, Offset = offset, Wait = wait, Rim = rim })
		end
	end

	function cracks.open(index: number, color: Color3): Vector3
		-- All light turns to the newest colour.
		for _, item in pieces do
			if not item.Rim then
				item.Part.Color = color:Lerp(WHITE, 0.6)
			end
		end
		for _, shaft in shafts do
			shaft.Beam.Color = ColorSequence.new(color)
		end
		local angle = 0.8 + index * 2.4 -- spreads any number of them evenly
		local reach = if index == 1 then 0.08 else 0.3 + 0.32 * (index * 0.618 % 1)
		local x, y = math.cos(angle) * reach, math.sin(angle) * reach
		local heading = angle + 1.2 + math.random() * 0.7
		local alongX, alongY = math.cos(heading), math.sin(heading)
		local step = 0.24 + 0.018 * index
		local function corner(at: number): Vector3
			local along = (at - CRACK_LINE / 2) * step
			local jag = (if at % 2 == 0 then 1 else -1) * (0.05 + math.random() * 0.06)
			return onShell(x + alongX * along - alongY * jag, y + alongY * along + alongX * jag)
		end
		local from = corner(0)
		for at = 1, CRACK_LINE do
			local to = corner(at)
			local off = math.abs(at - 0.5 - CRACK_LINE / 2) -- from the middle outward
			piece(from, to, half.X * 0.085 * (1 - off * 0.24), color, off * 0.045)
			if at == 2 then
				piece(to, onShell(x - alongY * 0.38, y + alongX * 0.38), half.X * 0.05, color, 0.09)
			end
			from = to
		end
		local spot = onShell(x, y)
		-- When hurrying, the cracks come too fast for a burst of light each.
		local now = os.clock()
		local pop = if isCalm() or now - poppedAt < Config.Flash.StrikeGap then 0 else 1
		if pop > 0 then
			poppedAt = now
		end
		for side = -1, 1, 2 do
			-- Mostly sideways: a shaft aimed at the camera would hide the shell.
			local way = (spot.Unit + (right * math.cos(angle + side * 0.35) + up * math.sin(angle + side * 0.35)) * 1.5).Unit
			local root, tip = Instance.new("Attachment"), Instance.new("Attachment")
			root.Position, tip.Position = spot, spot + way * natural.Y * 1.5
			root.Parent, tip.Parent = egg, egg
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = root, tip
			beam.Color = ColorSequence.new(color)
			beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.6, 0, 1
			beam.FaceCamera = true
			beam.Transparency = NumberSequence.new(0.5, 1)
			beam.Width0, beam.Width1 = 0, 0
			beam.Parent = egg
			table.insert(shafts, { Beam = beam, Root = root, Tip = tip, Spot = spot, Way = way * natural.Y * 1.5, Pop = pop })
		end
		return egg.CFrame:PointToWorldSpace(spot)
	end
	function cracks.step(dt: number)
		-- The shell bulges and squashes; stay on top of it.
		local scale = egg.Size / natural
		for _, item in pieces do
			if item.Wait > 0 then
				item.Wait -= dt
			else
				item.Part.Transparency = 0
			end
			item.Weld.C0 = item.Offset.Rotation + item.Offset.Position * scale
		end
		for _, shaft in shafts do
			shaft.Pop *= math.exp(-dt * 5)
			local open = cracks.Light + shaft.Pop * 0.9
			shaft.Beam.Width0, shaft.Beam.Width1 = half.X * 0.14 * open, half.X * 1.3 * open
			shaft.Root.Position = shaft.Spot * scale
			shaft.Tip.Position = shaft.Spot * scale + shaft.Way
		end
	end
	return cracks
end

-- Dark jagged cracks in the ground with light in them, and slabs of earth pushed
-- up beside them. Returns set(progress 0..1), which spreads them outward.
function HatchPieces.groundCracks(center: Vector3, inner: number, reach: number, arms: number, color: Color3, earth: Color3, wallX: number, stage: Instance): (number) -> ()
	local floor = GameConfig.getGroundY(center.X)
	local middle = Vector3.new(center.X, floor, center.Z)
	local pieces: { any } = {}
	for arm = 1, arms do
		local angle = arm / arms * math.pi * 2 + math.random() * 0.5
		local from = middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * inner
		for part = 1, 3 do
			angle += (if (arm + part) % 2 == 0 then 1 else -1) * (0.25 + math.random() * 0.35)
			local long = (reach - inner) / 3 * (0.8 + math.random() * 0.4)
			local to = from + Vector3.new(math.cos(angle), 0, math.sin(angle)) * long
			-- Not under the platform, into the end wall or up the canyon.
			if to.X < GameConfig.PlatformEdge + 2 or to.X > wallX or math.abs(to.Z) > GameConfig.RunwayHalfWidth - 4 then
				break
			end
			local wide = math.max(inner * (0.55 - 0.12 * part), 0.3)
			local base = CFrame.lookAt(from, to)
			local lift = arm * 0.006 -- so crossing arms never flicker
			for layer = 1, 2 do
				local lit = layer == 2
				local piece = prop(Vector3.new(0.05, 0.3, 0.05), if lit then color else color:Lerp(BLACK, 0.88), if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
				piece.Transparency = 1
				piece.Parent = stage
				table.insert(pieces, { Part = piece, Base = base * CFrame.new(0, (if lit then 0.12 else 0.04) + lift, 0), Wide = if lit then wide * 0.45 else wide, Long = long + wide * 0.4, At = (part - 1) / 3 })
			end
			if part == 1 then
				local slab = prop(Vector3.new(0.05, 0.05, 0.05), earth:Lerp(BLACK, 0.2), Enum.Material.SmoothPlastic, true)
				slab.Transparency = 1
				slab.Parent = stage
				table.insert(pieces, { Part = slab, Base = base * CFrame.new(wide, 0, -long / 2) * CFrame.Angles(0, math.pi / 2, 0), Slab = Vector3.new(long * 0.6, inner * 0.3, inner * 0.5), At = 0.15 })
			end
			from = to
		end
	end
	return function(progress: number)
		for _, piece in pieces do
			local s = math.clamp((progress - piece.At) * 3, 0, 1)
			if s > 0 and piece.Done ~= s then
				piece.Done = s
				piece.Part.Transparency = 0
				if piece.Slab then
					local size = Vector3.new(piece.Slab.X, math.max(piece.Slab.Y * s, 0.05), piece.Slab.Z)
					piece.Part.Size = size
					piece.Part.CFrame = piece.Base * CFrame.new(0, size.Y / 2, 0)
				else
					local long = math.max(piece.Long * s, 0.05)
					piece.Part.Size = Vector3.new(piece.Wide * (0.4 + 0.6 * s), 0.3, long)
					piece.Part.CFrame = piece.Base * CFrame.new(0, 0, -long / 2)
				end
			end
		end
	end
end

-- Stones that come loose and circle the egg. Returns set(progress 0..1, dt).
function HatchPieces.floatingStones(center: Vector3, radius: number, height: number, count: number, earth: Color3, stage: Instance): (number, number) -> ()
	local stones: { any } = {}
	for index = 1, count do
		local size = radius * (0.14 + math.random() * 0.16)
		local part = prop(Vector3.new(size, size * 0.8, size * 1.2), if index % 2 == 0 then earth else earth:Lerp(BLACK, 0.35), Enum.Material.SmoothPlastic)
		part.CFrame = CFrame.new(center)
		part.Parent = stage
		stones[index] = { Part = part, Angle = index / count * math.pi * 2, Far = radius * (1.15 + math.random() * 0.5), High = height * (0.15 + math.random() * 0.75), Turn = math.random() * 6 }
	end
	return function(progress: number, dt: number)
		local up = progress * progress * (3 - 2 * progress)
		for _, stone in stones do
			stone.Angle += dt * (0.3 + 1.6 * progress)
			stone.Turn += dt * 2
			local spot = center + Vector3.new(math.cos(stone.Angle) * stone.Far, stone.High * up, math.sin(stone.Angle) * stone.Far)
			stone.Part.CFrame = CFrame.new(spot) * CFrame.Angles(stone.Turn, stone.Turn * 0.7, 0)
		end
	end
end

-- The broken shell. It runs on the show's own clock, unlike VFX.shards, so it can
-- hang in the air in slow motion. Returns step(dt).
function HatchPieces.shellChunks(center: Vector3, spread: Vector3, colors: { Color3 }, count: number, size: number, speed: number, stage: Instance): (number) -> ()
	local chunks: { any } = {}
	for index = 1, count do
		local turn, y = index * 2.399, 1 - 1.7 * (index - 0.5) / count
		local around = math.sqrt(math.max(1 - y * y, 0))
		local way = Vector3.new(math.cos(turn) * around, y, math.sin(turn) * around)
		local wide = size * (0.6 + math.random() * 0.8)
		local full = Vector3.new(wide, size * 0.28, wide * (0.6 + math.random() * 0.6))
		local part = prop(full, colors[index % #colors + 1], Enum.Material.SmoothPlastic, index % 3 == 0)
		-- Lying on the shell, the way they did before it burst.
		part.CFrame = CFrame.lookAt(center + way * spread / 2, center + way * spread) * CFrame.Angles(math.pi / 2, math.random() * 6, 0)
		part.Parent = stage
		chunks[index] = {
			Part = part, Size = full, Age = 0, Life = 1.2 + math.random() * 0.6,
			Speed = (way + UP * 0.45) * speed * (0.55 + math.random() * 0.6),
			Spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16,
		}
	end
	return function(dt: number)
		for index = #chunks, 1, -1 do
			local chunk = chunks[index]
			chunk.Age += dt
			if chunk.Age >= chunk.Life then
				chunk.Part:Destroy()
				table.remove(chunks, index)
			else
				chunk.Speed -= UP * 70 * dt
				local position = chunk.Part.Position + chunk.Speed * dt
				local floor = GameConfig.getGroundY(position.X) + 0.3
				if position.Y < floor and chunk.Speed.Y < 0 then
					position = Vector3.new(position.X, floor, position.Z)
					chunk.Speed *= Vector3.new(0.6, -0.4, 0.6)
				end
				local spin = chunk.Spin * dt
				chunk.Part.CFrame = CFrame.new(position) * chunk.Part.CFrame.Rotation * CFrame.Angles(spin.X, spin.Y, spin.Z)
				local left = (chunk.Life - chunk.Age) * 3
				if left < 1 then
					chunk.Part.Size = chunk.Size * math.max(left, 0.05)
				end
			end
		end
	end
end

-- A pillar of light that everyone on the server can see, even from the hub. Fog
-- and draw distance would hide it from far away, so there it is drawn closer to
-- the camera, in the same direction and just as big. It ends by itself.
function HatchPieces.skyGlow(position: Vector3, color: Color3, seconds: number, tintSky: boolean)
	-- A bright core and two softer, wider layers around it.
	local layers: { any } = {
		{ Wide = 0.3, Clear = 0.35, Color = WHITE:Lerp(color, 0.35) },
		{ Wide = 0.8, Clear = 0.72, Color = color },
		{ Wide = 2, Clear = 0.9, Color = color },
	}
	for index, layer in layers do
		local part = prop(Vector3.one, layer.Color, Enum.Material.Neon) :: Part
		part.Name = "Glow" .. index
		part.Shape = Enum.PartType.Cylinder
		part.Transparency = 1
		part.Parent = glowFolder
		layer.Part = part
	end
	if tintSky then
		BiomeView.setMood(glowFolder, { Color = color, Tint = Glow.Tint, Dark = 0.12, Seconds = seconds - 1 })
	end
	local startedAt = os.clock()
	local link: RBXScriptConnection
	link = RunService.RenderStepped:Connect(function()
		local age = os.clock() - startedAt
		local camera = workspace.CurrentCamera
		if age >= seconds or not camera then
			link:Disconnect()
			for _, layer in layers do
				layer.Part:Destroy()
			end
			return
		end
		local eye = camera.CFrame.Position
		local away = Vector3.new(position.X - eye.X, 0, position.Z - eye.Z).Magnitude
		local closer = if away > Glow.Reach then Glow.Reach / away else 1
		local width = Glow.Width * closer
		if closer < 1 then
			width = math.max(width, Glow.MinWidth)
		end
		local shown = math.min(age / 0.5, 1) * math.clamp((seconds - age) / 1.5, 0, 1)
		local foot = eye + (position - eye) * closer
		local cframe = CFrame.new(foot + UP * 500) * CFrame.Angles(0, 0, math.pi / 2)
		for _, layer in layers do
			local wide = math.max(width * layer.Wide * (0.4 + 0.6 * shown), 0.1)
			layer.Part.Size = Vector3.new(1000, wide, wide)
			layer.Part.CFrame = cframe
			layer.Part.Transparency = 1 - (1 - layer.Clear) * shown
		end
	end)
end

-- Somebody else's light no longer colours our sky: our own show begins.
function HatchPieces.clearSky()
	BiomeView.setMood(glowFolder, nil)
end

return HatchPieces

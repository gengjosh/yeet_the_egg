--!strict
-- HatchSky: what is behind our own hatch: planets and stars, and the light rays
-- that turn behind the creature. Colours and planets are in HatchConfig.Eggs (Sky).
-- Everything is built in the folder it is given.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("HatchConfig"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local prop = require(script.Parent:WaitForChild("HatchProp"))

local HatchSky = {}

local WHITE = Color3.new(1, 1, 1)
local PLASTIC, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local RAYS = 10
local ease = HatchCamera.ease

-- Where planets sit: across and up as shares of half the screen, then their size
-- as a share of its height. They leave the middle free for the egg.
local PLANETS = { { -0.66, 0.46, 0.34 }, { 0.6, 0.62, 0.2 }, { 0.86, 0.22, 0.12 } }

-- floor: the spot on the ground where it hatches. away: from the camera to it.
function HatchSky.new(floor: Vector3, away: Vector3, folder: Instance, amount: number): any
	local set: any = {
		Far = 130, -- how far from the camera the planets are; keep them behind the creature
		Rays = 0, RayCenter = floor, RayReach = 20, -- strength 0 to 1, place and length of the rays
	}
	local far, strength = 130, 0
	local tone, age = WHITE, 0

	-- THE SKY BEHIND IT. It keeps its place around the camera, so it always looks far
	-- away; the canyon stands in front of it.
	local yaw = math.atan2(-away.X, -away.Z)
	local bodies: { any } = {}
	local function clearSky()
		for _, body in bodies do
			for _, part in body.Parts do
				part:Destroy()
			end
		end
		table.clear(bodies)
	end
	function set.setSky(name: string)
		clearSky()
		local sky = Config.Eggs[name] and Config.Eggs[name].Sky
		if not sky then
			return
		end
		for index, look in sky.Planets or {} do
			local slot = PLANETS[index]
			if slot then
				local ball = prop(Vector3.one, look.Color, PLASTIC) :: Part
				ball.Shape, ball.MaterialVariant = Enum.PartType.Ball, "Stud16"
				local parts = { ball }
				if look.Ring then
					local ring = prop(Vector3.one, look.Ring, PLASTIC) :: Part
					ring.Shape, ring.MaterialVariant = Enum.PartType.Cylinder, ""
					table.insert(parts, ring)
				end
				table.insert(bodies, { Parts = parts, X = slot[1], Y = slot[2], Size = slot[3], Phase = index * 2 })
			end
		end
		for index = 1, math.floor((sky.Stars or 0) * amount) do
			local star = prop(Vector3.one, if index % 3 == 0 then sky.Color:Lerp(WHITE, 0.5) else WHITE, NEON)
			local x, y = (index * 0.618 % 1) * 2.4 - 1.2, 0.05 + (index * 0.382 % 1) * 1.05
			table.insert(bodies, { Parts = { star }, X = x, Y = y, Size = 0.008 + 0.01 * (index % 4) / 3, Phase = index, Star = true })
		end
		for _, body in bodies do
			for _, part in body.Parts do
				part.Parent = folder
			end
		end
	end

	function set.setColor(color: Color3)
		tone = color
	end

	-- THE RAYS: wide soft beams from one point, turning in the picture.
	local hub = prop(Vector3.one, WHITE, PLASTIC)
	hub.Transparency = 1
	hub.CFrame = CFrame.new(floor)
	hub.Parent = folder
	local middle = Instance.new("Attachment")
	middle.Parent = hub
	local rays: { any } = {}
	for index = 1, RAYS do
		local tip = Instance.new("Attachment")
		tip.Parent = hub
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = middle, tip
		beam.LightEmission, beam.LightInfluence = 0.5, 0
		beam.FaceCamera, beam.Enabled, beam.Width0 = true, false, 0
		beam.Parent = hub
		local angle = index / RAYS * math.pi * 2
		rays[index] = { Beam = beam, Tip = tip, Way = Vector3.new(math.cos(angle), math.sin(angle), 0), Long = if index % 2 == 0 then 1 else 0.78 }
	end

	-- After the camera has moved.
	function set.step(dt: number)
		age += dt
		local camera = workspace.CurrentCamera :: Camera
		local eye = camera.CFrame.Position
		if #bodies > 0 then
			-- It follows slow turns of the camera a little late.
			local look = camera.CFrame.LookVector
			local turn = (math.atan2(-look.X, -look.Z) - yaw + math.pi) % (math.pi * 2) - math.pi
			yaw += turn * ease(dt, 0.8)
			far += (set.Far - far) * ease(dt, 3)
			local tall = math.tan(math.rad(HatchCamera.fov() / 2)) * far
			local wide = tall * math.min(camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1), 2)
			local base = CFrame.new(eye) * CFrame.Angles(0, yaw, 0)
			for _, body in bodies do
				local spot = base * CFrame.new(body.X * wide, body.Y * tall, -far)
				local across = math.max(body.Size * tall * 2, 0.1)
				local part = body.Parts[1]
				if math.abs(part.Size.X - across) > across * 0.01 then
					part.Size = Vector3.one * across
				end
				part.CFrame = spot * CFrame.Angles(0.35, age * 0.06 + body.Phase, if body.Star then 0.8 else 0.3)
				local ring = body.Parts[2]
				if ring then
					if math.abs(ring.Size.Y - across * 1.9) > across * 0.01 then
						ring.Size = Vector3.new(across * 0.03, across * 1.9, across * 1.9)
					end
					ring.CFrame = spot * CFrame.Angles(0.32, 0, math.pi / 2 - 0.35)
				end
			end
		end

		strength += (set.Rays - strength) * ease(dt, 4)
		local on = strength > 0.02
		if on then
			hub.CFrame = CFrame.lookAt(set.RayCenter, eye) * CFrame.Angles(0, 0, age * 0.45)
		end
		for _, ray in rays do
			ray.Beam.Enabled = on
			if on then
				local long = set.RayReach * ray.Long
				ray.Tip.Position = ray.Way * long
				ray.Beam.Width1 = long * 0.34
				ray.Beam.Color = ColorSequence.new(tone:Lerp(WHITE, 0.45), tone)
				ray.Beam.Transparency = NumberSequence.new(1 - 0.7 * strength, 1)
			end
		end
	end
	return set
end

return HatchSky

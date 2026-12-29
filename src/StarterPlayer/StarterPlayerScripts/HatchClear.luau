--!strict
-- HatchClear: the widest giants are wider than the lane, so their wings reach into
-- the canyon. While our own giant stands there, the scenery in front of any part of it
-- is invisible on our screen. What is beside or behind it stays, so nothing looks
-- torn open. Nobody else sees a difference, and HatchCamera puts it all back when it
-- lets go of the camera, also when something broke.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local HatchClear = {}

local BUDGET = 0.002 -- seconds of work in one frame
local MARGIN = 3 -- studs around a piece of scenery that count as part of it
-- These span the lane, so they go as a whole: half a gate would hang in the air.
local WHOLE = { Gateway = true, Bridge = true }
local POLE = 9 -- studs from the middle to the side: thinner than this is a pole
local LANE = 60 -- nothing stands closer than this to the middle of the lane

local hidden: { [Instance]: boolean } = {}

function HatchClear.restore()
	for item in hidden do
		(item :: any).LocalTransparencyModifier = 0
	end
	table.clear(hidden)
end

local function reachOf(part: BasePart): Vector3
	local r, u, l, size = part.CFrame.RightVector * part.Size.X, part.CFrame.UpVector * part.Size.Y, part.CFrame.LookVector * part.Size.Z, Vector3.zero
	for _, side in { r, u, l } do
		size += side:Abs()
	end
	return size / 2
end

-- Does the line from a to b go through this part?
local function between(a: Vector3, b: Vector3, part: BasePart): boolean
	local from = part.CFrame:PointToObjectSpace(a)
	local way = part.CFrame:PointToObjectSpace(b) - from
	local half = part.Size / 2 + Vector3.one * MARGIN
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local start, along, wide = (from :: any)[axis], (way :: any)[axis], (half :: any)[axis]
		if math.abs(along) < 1e-5 then
			if math.abs(start) > wide then
				return false
			end
		else
			local s, e = (-wide - start) / along, (wide - start) / along
			enter, leave = math.max(enter, math.min(s, e)), math.min(leave, math.max(s, e))
			if enter > leave then
				return false
			end
		end
	end
	return true
end

-- Looks for scenery in the way of `model`, which stands as it will in the end, seen
-- from each of `eyes`. Call the function this returns every frame; it does a little each time.
-- It returns false once there is nothing left to do.
-- finish() does the rest at once and hides what it found.
function HatchClear.new(model: Model, eyes: { Vector3 }): (() -> boolean, () -> ())
	local points: { Vector3 } = {}
	local small, large = Vector3.one * math.huge, Vector3.one * -math.huge -- the corners of the creature
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local reach = reachOf(part)
			small, large = small:Min(part.Position - reach), large:Max(part.Position + reach)
			if reach.Magnitude > 2.5 then
				table.insert(points, part.Position)
				-- Both ends of long pieces, such as feathers.
				local size = part.Size
				local long = if size.X >= size.Y and size.X >= size.Z then Vector3.new(size.X, 0, 0) elseif size.Y >= size.Z then Vector3.new(0, size.Y, 0) else Vector3.new(0, 0, size.Z)
				if long.Magnitude > 4 then
					table.insert(points, part.CFrame * (long * 0.5))
					table.insert(points, part.CFrame * (long * -0.5))
				end
			end
		end
	end
	local low, high = small, large -- and of all the space up to the camera
	for _, eye in eyes do
		low, high = low:Min(eye), high:Max(eye)
	end
	-- A quick look first: how far up and to the sides the creature can be seen there.
	local function near(eye: Vector3, part: BasePart, reach: Vector3): boolean
		local face = if eye.X < small.X then small.X - eye.X else eye.X - large.X
		local share = math.min((math.abs(part.Position.X - eye.X) + reach.X) / math.max(face, 1), 1)
		local a, b = eye:Lerp(small, share):Min(eye), eye:Lerp(large, share):Max(eye)
		return part.Position.Z + reach.Z + MARGIN > a.Z and part.Position.Z - reach.Z - MARGIN < b.Z
			and part.Position.Y + reach.Y + MARGIN > a.Y and part.Position.Y - reach.Y - MARGIN < b.Y
	end
	local function blocks(part: BasePart, reach: Vector3): boolean
		for _, eye in eyes do
			if not near(eye, part, reach) then
				continue
			end
			for _, point in points do
				if between(eye, point, part) then
					return true
				end
			end
		end
		return false
	end
	local found: { BasePart } = {}
	local work = coroutine.create(function()
		local stopAt = os.clock() + BUDGET
		local function rest()
			if os.clock() > stopAt then
				coroutine.yield()
				stopAt = os.clock() + BUDGET
			end
		end
		if math.max(-low.Z, high.Z) < LANE then
			return -- it fits between the walls
		end
		local lists: { { Instance } } = {}
		for _, name in { "NearScenery", "YeetMap" } do
			local root = workspace:FindFirstChild(name)
			for _, item in if root then root:GetChildren() else {} do
				local from, to = item:GetAttribute("From"), item:GetAttribute("To")
				if not (from and to) or (to :: number) > low.X and (from :: number) < high.X then
					table.insert(lists, item:GetDescendants())
					rest()
				end
			end
		end
		for _, list in lists do
			for _, item in list do
				if item:IsA("BasePart") and item.Transparency < 1 then
					local reach = reachOf(item)
					local a, b = item.Position - reach, item.Position + reach
					if b.X > low.X and a.X < high.X and b.Z > low.Z and a.Z < high.Z and a.Y < high.Y
						and b.Y > GameConfig.getGroundY(item.Position.X) + 0.6 then
						if blocks(item, reach) then
							table.insert(found, item)
						end
					end
				end
				rest()
			end
		end
	end)
	local function step(): boolean
		if coroutine.status(work) == "suspended" then
			local ok, problem = coroutine.resume(work)
			if not ok then
				warn("[HatchClear] " .. tostring(problem))
			end
		end
		return coroutine.status(work) == "suspended"
	end
	return step, function()
		while coroutine.status(work) == "suspended" do
			step()
		end
		local function hide(item: Instance)
			if item:IsA("BasePart") or item:IsA("Decal") then
				hidden[item] = true;
				(item :: any).LocalTransparencyModifier = 1
			end
		end
		-- What stands on a pole goes with it. The list grows while it is read, up to the top.
		local listed: { [Instance]: boolean } = {}
		for _, part in found do
			listed[part] = true
		end
		local index = 1
		while index <= #found do
			local pole = found[index]
			local wide = reachOf(pole)
			index += 1
			if math.max(wide.X, wide.Z) > POLE or not pole.Parent then
				continue
			end
			for _, item in pole.Parent:GetChildren() do
				if item:IsA("BasePart") and not listed[item] and item.Position.Y > pole.Position.Y then
					local off, reach = item.Position - pole.Position, reachOf(item)
					if math.abs(off.X) < wide.X + 3 and math.abs(off.Z) < wide.Z + 3 and math.max(reach.X, reach.Z) < POLE * 2
						and off.Y - reach.Y < wide.Y + 3 then
						listed[item] = true
						table.insert(found, item)
					end
				end
			end
		end
		for _, part in found do
			local owner = part.Parent
			local whole: Instance = if owner and WHOLE[owner.Name] then owner else part
			if hidden[part] then
				continue
			end
			local gone: { Instance } = { whole }
			if whole.Name == "Bridge" and whole.Parent then
				-- And the train that rides over it.
				for _, item in whole.Parent:GetChildren() do
					if item.Name == "Engine" or string.find(item.Name, "^Wagon%d") then
						table.insert(gone, item)
					end
				end
			end
			for _, root in gone do
				hide(root)
				for _, item in root:GetDescendants() do
					hide(item)
				end
			end
		end
	end
end

return HatchClear

--!strict
-- PenLife: the creatures in the pens walk about. Every client moves them by
-- itself, only on its own screen; the server never hears of it.
--
-- Where a creature wants to be follows from the server clock, its pen and its
-- slot, so it is the same for everyone, and somebody who joins late sees it
-- where it should be. Only how it gets around the others is worked out here, so
-- two screens may differ by a few studs on the way. They agree again when it
-- arrives. Animator turns the same numbers into legs, hops and wings.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Animator = require(script.Parent:WaitForChild("Animator"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local VFX = require(script.Parent:WaitForChild("VFX"))

local PenLife = {}

-- TUNING ---------------------------------------------------------------------------
-- How a creature moves follows from its legs: four walk, two waddle, none hover.
-- These are the exceptions.
local GAITS: { [string]: string } = {
	["Yolk Chick"] = "Hop", ["Egg Bunny"] = "Hop", ["Moss Frog"] = "Hop", ["Magma Toad"] = "Hop", ["Breeze Finch"] = "Hop",
	["Circuit Owl"] = "Hover", ["Synth Serpent"] = "Hover", ["Cryo Leviathan"] = "Hover", ["Stormfeather Phoenix"] = "Hover",
	["Solar Roc"] = "Hover", ["Ash Vulture"] = "Hover",
}
local PERIOD, GIANT_PERIOD = 10, 28 -- seconds between two walks
local COLUMNS, ROWS = 4, 3 -- the pen as a grid: each creature goes to a square of its own
local WAIT_NEW = 2.5 -- seconds a new one stays where it was put down
local HOP_GROUND = 0.4 -- the same as in Animator
local STAND_NEAR = 60 -- studs. Closer pens keep going behind the camera's back
local ASLEEP = 1.5 -- seconds without an update after which it starts from where it should be by now
local LABELS, GIANT_LABELS = 5, 5 -- the most name labels shown at once
local CROWDED = 0.4 -- share of the room creatures may fill before they squeeze up
local THUD_RANGE = 170 -- studs from which the steps of a giant are heard

type Creature = {
	Model: Model, Root: BasePart, Pet: Animator.Pet?, Walk: Animator.Walk, Label: BillboardGui?,
	Uid: string, Owner: number, Pen: number, Slot: number, Giant: boolean, Group: { any },
	HalfW: number, HalfD: number, Height: number,
	Reach: number, Radius: number, -- how wide it is, and how much of that it keeps free of others
	Lift: number, -- from the ground to the root
	Shift: number, -- from the root forward to the middle of the footprint
	Pace: number, -- studs a second (hoppers: hops a second)
	TurnRate: number,
	Offset: number, -- share of a period its walks are out of step with the clock
	X: number, Z: number, Yaw: number, Speed: number, HopSize: number, -- X and Z are the middle of the footprint
	GoalX: number, GoalZ: number, Cycle: number, LeaveAt: number, Done: boolean,
	CheckAt: number, CheckGap: number, -- is it still getting closer?
	AsideAt: number, -- when it next looks whether it stands in somebody
	Hold: number, -- server time until which a new one stays put
	Attend: number, -- os.clock() until which it stands still for its owner
	ActAt: number, Last: number, Beat: number, Key: number, Seen: boolean,
	Far: boolean, -- it was too far away to be moved
	LabelX: number, LabelY: number, LabelW: number, LabelH: number, -- where its label is on the screen
}

local player = Players.LocalPlayer
local all: { Creature } = {}
local byModel: { [Model]: Creature } = {}
local waiting: { [Model]: boolean } = {} -- arrived without their root so far
local groups: { [number]: { Creature } } = {} -- by pen; all giants share group 0
local low: { [number]: Vector3 }, high: { [number]: Vector3 } = {}, {} -- where a group may walk

-- ROOM: PenBuilder writes it on the map as attributes. ---------------------------------
-- The corners of the floor of a pen, or of the giants' field (0). Nil while the
-- map is still arriving.
function PenLife.room(group: number): (Vector3?, Vector3?)
	if not low[group] then
		local map = workspace:FindFirstChild("YeetMap")
		local pens = map and map:FindFirstChild("Pens")
		local place = pens and pens:FindFirstChild(if group == 0 then "GiantFence" else "Pen" .. group)
		local a, b = place and place:GetAttribute("RoomLow"), place and place:GetAttribute("RoomHigh")
		if not a or not b then
			return nil, nil
		end
		low[group], high[group] = a, b
	end
	return low[group], high[group]
end

-- Keeps a box of this reach inside; one that is too big stays in the middle.
local function keep(at: number, from: number, to: number, reach: number): number
	if to - from <= reach * 2 then
		return (from + to) / 2
	end
	return math.clamp(at, from + reach, to - reach)
end

-- CHANCE that is the same on every client: a small number generator started from
-- the pen, the slot and the number of the walk.
local seed = 1
local function reseed(a: number, b: number, c: number)
	seed = (a * 7919 + b * 104729 + c * 611953 + 12345) % 2147483647
	if seed == 0 then
		seed = 1
	end
	for _ = 1, 3 do
		seed = seed * 48271 % 2147483647
	end
end
local function chance(): number
	seed = seed * 48271 % 2147483647
	return seed / 2147483647
end

local squares: { number } = table.create(COLUMNS * ROWS, 0)

-- Where the creature goes on walk number `cycle`.
local function goalOf(c: Creature, cycle: number): (number, number)
	local a, b = low[if c.Giant then 0 else c.Pen], high[if c.Giant then 0 else c.Pen]
	local x, z
	if c.Giant then
		-- Around the place the server gave it on the field.
		local home: Vector3 = c.Model:GetAttribute("Home") or c.Root.Position
		local roam: number = c.Model:GetAttribute("Roam") or 8
		reseed(c.Pen, c.Slot, cycle)
		x, z = home.X + (chance() * 2 - 1) * roam, home.Z + (chance() * 2 - 1) * roam
	else
		-- The squares are dealt out like cards, so no two get the same one.
		reseed(c.Pen, 77, cycle)
		local count = COLUMNS * ROWS
		for index = 1, count do
			squares[index] = index - 1
		end
		for index = count, 2, -1 do
			local other = 1 + math.floor(chance() * index)
			squares[index], squares[other] = squares[other], squares[index]
		end
		local square = squares[(c.Slot - 1) % count + 1]
		reseed(c.Pen, c.Slot, cycle)
		x = a.X + (square % COLUMNS + 0.5 + (chance() - 0.5) * 0.6) / COLUMNS * (b.X - a.X)
		z = a.Z + (math.floor(square / COLUMNS) + 0.5 + (chance() - 0.5) * 0.6) / ROWS * (b.Z - a.Z)
	end
	local reach = math.max(c.HalfW, c.HalfD)
	return keep(x, a.X, b.X, reach), keep(z, a.Z, b.Z, reach)
end

-- How many studs a second it covers on average.
local function average(c: Creature): number
	return if c.Walk.Gait == "Hop" then c.Pace * c.Walk.Stride * 0.9 else c.Pace * 0.85
end

local function setGoal(c: Creature, cycle: number)
	c.GoalX, c.GoalZ = goalOf(c, cycle)
	c.Cycle, c.Done = cycle, false
	c.CheckAt, c.CheckGap = 0, math.huge
	-- goalOf left the generator seeded by this creature and walk.
	local period = if c.Giant then GIANT_PERIOD else PERIOD
	c.LeaveAt = (cycle - c.Offset + chance() * 0.2) * period
end

-- Puts it where it should be by now, as if it had been walking all along.
local function settle(c: Creature, clock: number)
	local period = if c.Giant then GIANT_PERIOD else PERIOD
	local cycle = math.floor(clock / period + c.Offset)
	local fromX, fromZ = goalOf(c, cycle - 1)
	setGoal(c, cycle)
	local x, z = c.GoalX - fromX, c.GoalZ - fromZ
	local length = math.sqrt(x * x + z * z)
	local walked = math.max(clock - c.LeaveAt - 0.6, 0) * average(c)
	local share = if length > 0.1 then math.min(walked / length, 1) else 1
	c.X, c.Z = fromX + x * share, fromZ + z * share
	if length > 0.1 then
		c.Yaw = math.atan2(-x, -z)
	end
	c.Done = share >= 1
	c.Speed, c.Walk.Go, c.Walk.Step, c.Walk.Phase, c.HopSize = 0, 0, 0, 0, 0
end

-- Ten big ones can't stand in one pen side by side. Then everybody counts as
-- narrower, so they squeeze past each other instead of standing jammed.
local function shareRoom(group: { Creature }, key: number)
	local a, b = low[key], high[key]
	if not a or not b then
		return
	end
	local filled = 0
	for _, c in group do
		filled += c.Reach * c.Reach * math.pi
	end
	local squeeze = math.min(math.sqrt((b.X - a.X) * (b.Z - a.Z) * CROWDED / math.max(filled, 1)), 1)
	for _, c in group do
		c.Radius = c.Reach * squeeze
	end
end

-- Takes a creature over from Animator once all of it is here.
local function adopt(c: Creature, clock: number, now: number): boolean
	local pet = Animator.get(c.Model)
	if not pet or not PenLife.room(if c.Giant then 0 else c.Pen) then
		return false
	end
	local model, walk = c.Model, c.Walk
	local width: number, depth: number = model:GetAttribute("Width") or 4, model:GetAttribute("Depth") or 4
	local height = pet.Height
	c.HalfW, c.HalfD, c.Height = width / 2, depth / 2, height
	c.Reach = (width + depth) / 4 * 0.85
	c.Shift = (model:GetAttribute("Front") or depth / 2) - depth / 2
	local floor = low[if c.Giant then 0 else c.Pen]
	c.Lift = floor.Y + pet.Feet

	local gait = GAITS[model.Name] or (if pet.Legs == 0 then "Hover" elseif pet.Legs >= 4 then "Walk" else "Waddle")
	-- Old four-legged models have two feet, but a frog's four feet still hop.
	if gait ~= "Hover" and pet.Legs == 0 then
		gait = "Hover"
	end
	walk.Gait = gait
	if gait == "Hop" then
		walk.Stride = 0.35 * height + 0.7
		c.Pace = 2.6 / math.sqrt(height)
	elseif gait == "Hover" then
		walk.Stride = height
		c.Pace = if c.Giant then 2 + height * 0.05 else 1.6 + height * 0.16
	else
		-- The longest step the legs can take, and slower steps for bigger animals.
		walk.Stance = if c.Giant then 0.66 else 0.56
		walk.Stride = 2 * pet.Length * math.sin(math.rad(if c.Giant then 23 else 33)) / walk.Stance
		c.Pace = walk.Stride * (if c.Giant then 2.4 else 3.4) / math.sqrt(height)
	end
	c.TurnRate = if c.Giant then 2.6 / math.sqrt(height) else 7 / math.sqrt(height)

	local at = c.Root.CFrame
	local look = at.LookVector
	c.X, c.Z = at.X + look.X * c.Shift, at.Z + look.Z * c.Shift
	c.Yaw = math.atan2(-look.X, -look.Z)
	setGoal(c, math.floor(clock / (if c.Giant then GIANT_PERIOD else PERIOD) + c.Offset))
	local placed = model:GetAttribute("PlacedAt")
	c.Hold = if placed then placed + WAIT_NEW else 0
	if clock > c.Hold + 6 then
		settle(c, clock)
	end
	c.ActAt = now + 3 + math.random() * 4
	c.Label = c.Root:FindFirstChild("PetLabel") :: BillboardGui?
	c.Pet, pet.Walk = pet, walk
	shareRoom(c.Group, if c.Giant then 0 else c.Pen)
	return true
end

-- MOVING ---------------------------------------------------------------------------
local lastThud = 0

-- A giant's foot comes down: a dull thud and a little dust, never a shaking camera.
local function thud(c: Creature, now: number, distance: number, calm: boolean)
	if now - lastThud < 0.22 or distance > THUD_RANGE + c.Height then
		return
	end
	lastThud = now
	local near = 1 - distance / (THUD_RANGE + c.Height)
	Audio.play("Land", 0.42, 0.35 * near * math.clamp(c.Height / 50, 0.35, 1))
	if not calm and distance < 120 + c.Height then
		local side = if c.Beat % 2 == 0 then -1 else 1
		local x, z = math.cos(c.Yaw) * side * c.HalfW * 0.35, -math.sin(c.Yaw) * side * c.HalfW * 0.35
		VFX.burst(Vector3.new(c.X + x, c.Lift - (c.Pet :: Animator.Pet).Feet + 0.6, c.Z + z), Color3.fromRGB(214, 226, 170), 5, 6 + c.Height * 0.1, 1 + c.Height * 0.03, "Smoke")
	end
end

local function move(c: Creature, dt: number, clock: number, now: number, distance: number, calm: boolean)
	local walk = c.Walk
	local period = if c.Giant then GIANT_PERIOD else PERIOD
	local cycle = math.floor(clock / period + c.Offset)
	if cycle ~= c.Cycle then
		setGoal(c, cycle)
	end
	local toX, toZ = c.GoalX - c.X, c.GoalZ - c.Z
	local gap = math.sqrt(toX * toX + toZ * toZ)
	local going = not c.Done and clock >= c.LeaveAt and clock >= c.Hold and now >= c.Attend
	if going and gap < math.max(0.5, c.Radius * 0.15) then
		c.Done, going = true, false
	end

	local turn, straight = 0, 0
	if going then
		local x, z = toX / gap, toZ / gap
		local pushX, pushZ = 0, 0
		for _, o in c.Group :: { Creature } do
			if o ~= c and o.Pet then
				local awayX, awayZ = c.X - o.X, c.Z - o.Z
				local need = c.Radius + o.Radius
				local near = need * 1.7
				local square = awayX * awayX + awayZ * awayZ
				if square < near * near then
					local apart = math.sqrt(square) + 0.01
					awayX /= apart
					awayZ /= apart
					local ahead = -(x * awayX + z * awayZ) -- 1 when it stands right in the way
					if ahead > 0.6 and apart < need * 1.15 and gap < need * 1.3 then
						c.Done = true -- somebody is there already: close enough
					end
					if ahead > -0.2 or apart < need then
						local push = (near - apart) / (near - need)
						-- Around it, on the side that is shorter
						local sideX, sideZ = -awayZ, awayX
						if sideX * x + sideZ * z < 0 then
							sideX, sideZ = awayZ, -awayX
						end
						pushX += (awayX * 0.8 + sideX * 1.1) * push
						pushZ += (awayZ * 0.8 + sideZ * 1.1) * push
					end
				end
			end
		end
		x += pushX
		z += pushZ
		local want = math.atan2(-x, -z)
		local off = (want - c.Yaw + math.pi) % (math.pi * 2) - math.pi
		turn = math.clamp(off * 3, -c.TurnRate, c.TurnRate)
		straight = math.max(math.cos(off), 0) ^ 2
		-- Not getting any closer: stay here until the next walk.
		if math.abs(off) > 0.8 then
			c.CheckAt = math.max(c.CheckAt, now + 1) -- still turning round
		elseif now >= c.CheckAt then
			if gap > c.CheckGap - average(c) * 0.25 then
				c.Done = true
			end
			c.CheckAt, c.CheckGap = now + (if c.Giant then 5 else 1.6), gap
		end
	end

	-- Hoppers turn in the air and only move there, so their feet never slide.
	local stepX = 0
	if walk.Gait == "Hop" then
		local active = going or walk.Phase > 0
		if active then
			local before = walk.Phase
			local phase = before + dt * c.Pace
			if before < HOP_GROUND and phase >= HOP_GROUND then
				c.HopSize = if going then math.min(walk.Stride, gap) * straight else 0
			end
			if phase >= 1 then
				phase = if going then phase - 1 else 0
			elseif not going and before < HOP_GROUND then
				phase = 0 -- never took off
			end
			if before >= HOP_GROUND or phase >= HOP_GROUND then
				stepX = c.HopSize * dt * c.Pace / (1 - HOP_GROUND)
			else
				turn *= 0.25
			end
			walk.Phase = phase
		else
			turn = 0
		end
		local goGoal = if going or walk.Phase >= HOP_GROUND then 1 else 0
		walk.Go += (goGoal - walk.Go) * math.min(dt * 12, 1)
		if walk.Go < 0.01 then
			walk.Go = 0
		end
		walk.Step = walk.Go
	else
		local top = if going then c.Pace * straight * math.clamp(gap / (c.Pace * 0.7), 0.3, 1) else 0
		c.Speed += (top - c.Speed) * math.min(dt * (if c.Giant then 2.2 else 7), 1)
		if c.Speed < 0.02 * c.Pace then
			c.Speed = 0
		end
		stepX = c.Speed * dt
		walk.Go = math.min(c.Speed / (c.Pace * 0.35), 1)
		local step = math.max(walk.Go, math.min(math.abs(turn) / c.TurnRate * 1.5, 1))
		walk.Step += (step - walk.Step) * math.min(dt * 8, 1)
		if walk.Step < 0.02 and step == 0 then
			walk.Step = 0
		end
		if walk.Gait ~= "Hover" and walk.Step > 0 then
			-- Turning on the spot takes steps too.
			local walked = stepX + math.abs(turn) * dt * (c.HalfW + c.HalfD) * 0.22 * (1 - walk.Go)
			walk.Phase = (walk.Phase + walked / walk.Stride) % 1
			local beat = math.floor(walk.Phase * 2)
			if beat ~= c.Beat then
				c.Beat = beat
				if c.Giant and walk.Step > 0.5 then
					thud(c, now, distance, calm)
				end
			end
		end
	end
	walk.Turn += (turn / c.TurnRate - walk.Turn) * math.min(dt * 6, 1)
	c.Yaw = (c.Yaw + turn * dt) % (math.pi * 2)

	local sin, cos = math.sin(c.Yaw), math.cos(c.Yaw)
	local s, k = math.abs(sin), math.abs(cos)
	local group = if c.Giant then 0 else c.Pen
	local a, b = low[group], high[group]
	c.X = keep(c.X - sin * stepX, a.X, b.X, c.HalfD * s + c.HalfW * k)
	c.Z = keep(c.Z - cos * stepX, a.Z, b.Z, c.HalfD * k + c.HalfW * s)

	-- Two that ended up inside each other: the one with the higher slot steps aside.
	if c.Done and now >= c.AsideAt and now >= c.Attend and clock >= c.Hold then
		c.AsideAt = now + (if c.Giant then 6 else 1.5)
		for _, o in c.Group :: { Creature } do
			if o ~= c and o.Pet and (o.Done or clock < o.LeaveAt) and (o.Slot < c.Slot or (o.Slot == c.Slot and o.Pen < c.Pen)) then
				local awayX, awayZ = c.X - o.X, c.Z - o.Z
				local apart = math.sqrt(awayX * awayX + awayZ * awayZ) + 0.01
				local need = c.Radius + o.Radius
				if apart < need * 0.85 then
					local most = math.max(c.HalfW, c.HalfD)
					c.GoalX = keep(o.X + awayX / apart * need * 1.2, a.X, b.X, most)
					c.GoalZ = keep(o.Z + awayZ / apart * need * 1.2, a.Z, b.Z, most)
					c.Done, c.LeaveAt, c.CheckAt, c.CheckGap = false, clock, 0, math.huge
					break
				end
			end
		end
	end

	-- Something to do while it waits.
	if c.Done and now >= c.ActAt then
		c.ActAt = now + (if c.Giant then 7 else 3) + math.random() * 4
		if distance < 110 + c.Height * 3 then
			local pick = math.random()
			if c.Giant then
				Animator.pose(c.Model, if pick < 0.15 then "Signature" else "Look", if pick < 0.15 then 3 else 5)
			elseif pick < 0.4 then
				Animator.pose(c.Model, "Look", 2.4)
			elseif pick < 0.7 then
				Animator.pose(c.Model, "Nibble", 2)
			elseif pick < 0.85 then
				Animator.pose(c.Model, "Shake", 0.8)
			else
				Animator.pose(c.Model, "Joy", 1.1)
			end
		end
	end
end

-- COMING AND GOING ---------------------------------------------------------------------
local function add(item: Instance)
	local pen = item:GetAttribute("Pen")
	if not pen or not item:IsA("Model") or byModel[item] then
		return -- in someone's hands, or part of a hatch
	end
	local model = item :: Model
	local root = model.PrimaryPart
	waiting[model] = if root then nil else true
	if not root then
		return -- its parts are still streaming in
	end
	local giant = model:GetAttribute("Giant") == true
	local slot: number = model:GetAttribute("Slot") or 1
	local key = if giant then 0 else pen
	local group = groups[key] or {}
	groups[key] = group
	local walk: Animator.Walk = { Gait = "Hover", Frame = 0, Phase = 0, Go = 0, Step = 0, Stride = 1, Stance = 0.56, Turn = 0, Still = false }
	local c: Creature = {
		Model = model, Root = root, Pet = nil, Walk = walk, Label = nil,
		Uid = model:GetAttribute("Uid") or "", Owner = model:GetAttribute("OwnerUserId") or 0, Pen = pen, Slot = slot, Giant = giant, Group = group,
		HalfW = 2, HalfD = 2, Reach = 2, Radius = 2, Height = model:GetAttribute("Height") or 4, Lift = 0, Shift = 0, Pace = 1, TurnRate = 1,
		Offset = (slot * 0.3 + pen * 0.17) % 1, -- they don't all set off at once
		X = root.Position.X, Z = root.Position.Z, Yaw = 0, Speed = 0, HopSize = 0,
		GoalX = 0, GoalZ = 0, Cycle = 0, LeaveAt = 0, Done = true, CheckAt = 0, CheckGap = math.huge, AsideAt = 0,
		Hold = 0, Attend = 0, ActAt = 0, Last = os.clock(), Beat = 0, Key = 0, Seen = false, Far = false,
		LabelX = 0, LabelY = 0, LabelW = 0, LabelH = 0,
	}
	byModel[model] = c
	table.insert(all, c)
	table.insert(group, c)
	-- The server gave it another place on the field: it walks there.
	model:GetAttributeChangedSignal("Home"):Connect(function()
		if c.Pet then
			setGoal(c, c.Cycle)
		end
	end)
end

local function remove(item: Instance)
	waiting[item :: Model] = nil
	local c = byModel[item :: Model]
	if c then
		byModel[item :: Model] = nil
		for _, list in { all, c.Group :: { Creature } } do
			local index = table.find(list, c)
			if index then
				table.remove(list, index)
			end
		end
		shareRoom(c.Group, if c.Giant then 0 else c.Pen)
	end
end

-- EVERY FRAME ------------------------------------------------------------------------
local parts: { BasePart }, goals: { CFrame } = {}, {} -- reused, never made anew
local nextLabels = 0

-- Shows the labels of the nearest few that don't cover each other. The rest are
-- switched off: ten names in one pen are a wall of letters.
local shown: { Creature } = {}
local function refreshLabels(camera: Camera, view: CFrame)
	table.clear(shown)
	local screen = camera.ViewportSize
	local zoom = screen.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2))) -- pixels of one stud, one stud away
	for _, c in all do
		local label = c.Label
		if label and c.Pet then
			local gap = (c.Root.Position - view.Position).Magnitude
			c.Key = if c.Seen and gap < label.MaxDistance then gap * (if label.Enabled then 0.8 else 1) else math.huge
			if c.Key < math.huge then
				-- Sorted in, nearest first
				local index = #shown + 1
				while index > 1 and shown[index - 1].Key > c.Key do
					shown[index] = shown[index - 1]
					index -= 1
				end
				shown[index] = c
			elseif label.Enabled then
				label.Enabled = false
			end
		end
	end
	local small, giants, kept = 0, 0, 0
	for _, c in shown do
		local label = c.Label :: BillboardGui
		local room = if c.Giant then giants < GIANT_LABELS else small < LABELS
		local at = view:PointToObjectSpace(c.Root.Position + label.StudsOffsetWorldSpace)
		local depth = math.max(-at.Z, 1)
		local distance = math.clamp(at.Magnitude, label.DistanceLowerLimit, if label.DistanceUpperLimit > 0 then label.DistanceUpperLimit else math.huge)
		local x, y = at.X * zoom / depth, at.Y * zoom / depth
		local w, h = label.Size.X.Scale * zoom / distance * 0.42, label.Size.Y.Scale * zoom / distance * 0.42
		if room then
			for index = 1, kept do
				local other = shown[index]
				if math.abs(other.LabelX - x) < other.LabelW + w and math.abs(other.LabelY - y) < other.LabelH + h then
					room = false
					break
				end
			end
		end
		if label.Enabled ~= room then
			label.Enabled = room
		end
		if room then
			kept += 1
			shown[kept] = c -- kept never passes the place being read
			c.LabelX, c.LabelY, c.LabelW, c.LabelH = x, y, w, h
			if c.Giant then
				giants += 1
			else
				small += 1
			end
		end
	end
end

local function step(now: number, view: CFrame, frame: number, calm: boolean)
	if frame % 10 == 0 then
		for model in waiting do
			add(model)
		end
	end
	if #all == 0 then
		return
	end
	local camera = workspace.CurrentCamera :: Camera
	local clock = workspace:GetServerTimeNow()
	local screen = camera.ViewportSize
	-- How wide the picture is at one stud, corner to corner
	local slope = math.tan(math.rad(camera.FieldOfView / 2)) * math.sqrt(1 + (screen.X / math.max(screen.Y, 1)) ^ 2)
	local from, ahead = view.Position, view.LookVector
	table.clear(parts)
	table.clear(goals)
	for index, c in all do
		local pet = c.Pet
		local away = c.Root.Position - from
		local distance = away.Magnitude
		local reach = 110 + c.Height * 8 -- further away you can't make out what it does
		if distance > reach then
			c.Seen, c.Far = false, true
			continue
		end
		if not pet then
			if (frame + index) % 6 == 0 then
				adopt(c, clock, now) -- moves from the next frame on
			end
			continue
		end
		local front = away:Dot(ahead)
		local aside = math.sqrt(math.max(distance * distance - front * front, 0))
		local size = c.Height + c.HalfW
		local seen = front > -size and aside < size + math.max(front, 0) * slope
		c.Seen = seen
		-- How often: every frame up close, less when it is further away. Behind the
		-- camera only those near enough to walk back into view, a few times a second.
		local every
		if not seen then
			if distance > STAND_NEAR then
				continue
			end
			every = 10
		else
			local share = distance / (45 + c.Height * 2.5)
			every = if share < 1 then 1 elseif share < 2 then 2 else 3
		end
		if (frame + index) % every ~= 0 then
			continue
		end
		local dt = now - c.Last
		c.Last = now
		if dt > ASLEEP and clock > c.Hold then
			if not (seen and c.Far) then
				settle(c, clock)
			end -- else you were watching it from afar, so it walks there instead of jumping
			dt = 0
		end
		c.Far = false
		move(c, math.min(dt, 0.25), clock, now, distance, calm)
		c.Walk.Frame = if seen then frame else 0
		local count = #parts + 1
		parts[count] = c.Root
		goals[count] = CFrame.new(c.X + math.sin(c.Yaw) * c.Shift, c.Lift, c.Z + math.cos(c.Yaw) * c.Shift) * CFrame.Angles(0, c.Yaw, 0)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, goals, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if now >= nextLabels then
		nextLabels = now + 0.25
		refreshLabels(camera, view)
	end
end

-- FOR HOLDCONTROLLER -------------------------------------------------------------------
-- The record of a creature standing in a pen: Model, Uid, X, Z, HalfW, HalfD, Height, Giant.
function PenLife.find(uid: string?): Creature?
	if uid then
		for _, c in all do
			if c.Uid == uid then
				return c
			end
		end
	end
	return nil
end

-- The height its feet are at.
function PenLife.ground(c: Creature): number
	local at = low[if c.Giant then 0 else c.Pen]
	return if at then at.Y else 1
end

-- Our own creature whose footprint is closest to this position, and how far off that is.
function PenLife.nearest(position: Vector3, range: number): (Creature?, number)
	local best: Creature?, bestAt = nil, range
	for _, c in all do
		if c.Owner == player.UserId and c.Pet then
			local x, z = position.X - c.X, position.Z - c.Z
			local gap = math.max(math.sqrt(x * x + z * z) - c.Reach, 0)
			if gap < bestAt then
				best, bestAt = c, gap
			end
		end
	end
	return best, bestAt
end

-- Our own creature a ray points at. Small ones count a little past their edge.
function PenLife.pick(ray: Ray): Creature?
	local best: Creature?, bestAt = nil, math.huge
	for _, c in all do
		if c.Owner == player.UserId and c.Pet then
			local half = c.Reach * 0.9 + 0.5
			local bottom = PenLife.ground(c)
			local a = (Vector3.new(c.X - half, bottom, c.Z - half) - ray.Origin) / ray.Direction
			local b = (Vector3.new(c.X + half, bottom + c.Height + 0.5, c.Z + half) - ray.Origin) / ray.Direction
			local near, far = a:Min(b), a:Max(b)
			local enter = math.max(near.X, near.Y, near.Z)
			if math.min(far.X, far.Y, far.Z) >= math.max(enter, 0) and enter < bestAt then
				best, bestAt = c, enter
			end
		end
	end
	return best
end

-- It stands still for a moment: its owner is busy with it. Call it again to go on.
function PenLife.attend(c: Creature)
	c.Attend = os.clock() + 0.5
end

function PenLife.start(_ui: any)
	CollectionService:GetInstanceAddedSignal("Pet"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Pet"):Connect(remove)
	for _, model in CollectionService:GetTagged("Pet") do
		add(model)
	end
	Animator.before = step
end

return PenLife

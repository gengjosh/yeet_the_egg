--!strict
-- Decides where every giant stands on the field behind the pens. A new one takes
-- the best free spot; those already there stay put unless there is no room left.

export type Spot = {
	Pen: number, Height: number,
	Reach: number, -- about how far it sticks out from its middle
	Half: number, -- half of its longest side
	X: number?, Z: number?, -- its middle. Without them it is new
}

local GiantField = {}

local GRID = 12 -- studs between the spots that are tried
local BIG = 60 -- from this height on they stand at the back, so they hide nobody
local BIG_BACK = 170 -- studs behind the front for those
local GAP, WALK_GAP = 3, 16 -- the least room between two, and what is wanted so walks don't cross
local ROUNDS = 80

-- Keeps something this wide inside; one that is too big goes in the middle.
local function keep(at: number, from: number, to: number, half: number): number
	if to - from <= half * 2 then
		return (from + to) / 2
	end
	return math.clamp(at, from + half, to - half)
end

-- The free spot nearest to where it belongs, or the least crowded one.
local function findSpot(giant: Spot, placed: { Spot }, low: Vector3, high: Vector3, laneZ: number): (number, number)
	local wantX = high.X - giant.Half - (if giant.Height >= BIG then BIG_BACK else 0)
	local bestX, bestZ, best = wantX, laneZ, math.huge
	for x = high.X - giant.Half, math.min(low.X + giant.Half, high.X - giant.Half), -GRID do
		for z = low.Z, high.Z, GRID do
			local atZ = keep(z, low.Z, high.Z, giant.Half)
			local cost = math.abs(x - wantX) + math.abs(atZ - laneZ) * 0.3
			for _, other in placed do
				local gapX, gapZ = x - (other.X :: number), atZ - (other.Z :: number)
				local apart = math.sqrt(gapX * gapX + gapZ * gapZ) - giant.Reach - other.Reach
				if apart < GAP then
					cost += 2000 + (GAP - apart) * 100
				elseif apart < WALK_GAP then
					cost += (WALK_GAP - apart) * 12
				end
			end
			if cost < best then
				bestX, bestZ, best = x, atZ, cost
			end
		end
	end
	return bestX, bestZ
end

-- Fills in X and Z of every giant. low and high are the corners of the field.
function GiantField.arrange(giants: { Spot }, low: Vector3, high: Vector3, getLaneZ: (number) -> number)
	local placed: { Spot }, new: { Spot } = {}, {}
	for _, giant in giants do
		table.insert(if giant.X then placed else new, giant)
	end
	-- The biggest first: they are the hardest to fit in.
	table.sort(new, function(a, b)
		return a.Height > b.Height
	end)
	for _, giant in new do
		giant.X, giant.Z = findSpot(giant, placed, low, high, getLaneZ(giant.Pen))
		table.insert(placed, giant)
	end
	-- Only when it is crowded: push those that touch apart, the small one more.
	for _ = 1, ROUNDS do
		local touching = false
		for index, a in placed do
			for other = index + 1, #placed do
				local b = placed[other]
				local x, z = (b.X :: number) - (a.X :: number), (b.Z :: number) - (a.Z :: number)
				local need, apart = a.Reach + b.Reach + GAP, math.sqrt(x * x + z * z)
				if apart < need - 0.5 then
					touching = true
					if apart < 0.1 then
						x, z, apart = -1, 0, 1
					end
					local push = (need - apart) / apart * 0.5
					local share = a.Height / (a.Height + b.Height)
					a.X, a.Z = (a.X :: number) - x * push * (1 - share), (a.Z :: number) - z * push * (1 - share)
					b.X, b.Z = (b.X :: number) + x * push * share, (b.Z :: number) + z * push * share
				end
			end
		end
		if not touching then
			break
		end
		for _, giant in placed do
			giant.X = keep(giant.X :: number, low.X, high.X, giant.Half)
			giant.Z = keep(giant.Z :: number, low.Z, high.Z, giant.Half)
		end
	end
end

return GiantField

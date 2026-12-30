--!strict
-- EffectPath: turns the few points of a path in EffectLooks into a smooth, even curve
-- around a creature. CreatureEffects looks up places on it; nothing is worked out twice.
local EffectPath = {}

local STEPS = 96 -- places on a finished path
local FINE = 288 -- points it is measured with
EffectPath.Steps = STEPS

local function smooth(a: number, b: number, c: number, d: number, t: number): number
	return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
end

-- strand: see EffectLooks. wide and deep: studs that reach 1 is to its side and in front
-- of it; tall: its height; middle: how far the middle of the creature is behind its root.
-- Returns STEPS + 1 places in the space of the ground under it, the same distance apart,
-- and how long the path is. -X of a place is the way ahead, +Z away from the creature.
function EffectPath.new(strand: any, wide: number, deep: number, tall: number, middle: number): ({ CFrame }, number)
	local points, open, loops = strand.Path, strand.Open == true, strand.Loops or 1
	local count = #points
	-- One value of a point; past the last one it starts again, whole turns further.
	local function value(index: number, field: number): number
		if open then
			return points[math.clamp(index, 1, count)][field]
		end
		local turns = math.floor((index - 1) / count)
		return points[(index - 1) % count + 1][field] + (if field == 1 then turns * loops * 360 else 0)
	end
	local function at(share: number): Vector3
		local along = share * (if open then count - 1 else count)
		local index = math.min(math.floor(along), if open then count - 2 else count)
		local t = along - index
		local function read(field: number): number
			return smooth(value(index, field), value(index + 1, field), value(index + 2, field), value(index + 3, field), t)
		end
		local angle, reach, high = math.rad(read(1)), read(2), read(3)
		local x, z = math.sin(angle), -math.cos(angle)
		if strand.Square then
			reach /= math.max(math.abs(x), math.abs(z))
		end
		return Vector3.new(x * reach * wide, high * tall, z * reach * deep + middle)
	end

	local fine: { Vector3 }, sums: { number } = { at(0) }, { 0 }
	for index = 1, FINE do
		fine[index + 1] = at(index / FINE)
		sums[index + 1] = sums[index] + (fine[index + 1] - fine[index]).Magnitude
	end
	local length = math.max(sums[FINE + 1], 0.01)

	local places: { CFrame } = table.create(STEPS + 1)
	local behind = 1
	for step = 0, STEPS do
		local goal = step / STEPS * length
		while behind < FINE and sums[behind + 1] < goal do
			behind += 1
		end
		local a, b = fine[behind], fine[behind + 1]
		local position = a:Lerp(b, math.clamp((goal - sums[behind]) / math.max(sums[behind + 1] - sums[behind], 1e-4), 0, 1))
		-- The way ahead, over a few points, so corners are round.
		local before, after = behind - 2, behind + 3
		if open then
			before, after = math.max(before, 1), math.min(after, FINE + 1)
		else
			before, after = (before - 1) % FINE + 1, (after - 1) % FINE + 1
		end
		local ahead = fine[after] - fine[before]
		ahead = if ahead.Magnitude > 1e-4 then ahead.Unit else Vector3.xAxis
		local out = (position - Vector3.new(0, 0, middle)) * Vector3.new(1, 0, 1)
		out -= ahead * out:Dot(ahead)
		if out.Magnitude < 1e-3 then
			out = Vector3.yAxis - ahead * ahead.Y -- it points straight at the creature
		end
		if out.Magnitude < 1e-3 then
			out = Vector3.zAxis
		end
		out = out.Unit
		local place = CFrame.fromMatrix(position, -ahead, out:Cross(-ahead), out)
		if strand.Twist then
			place *= CFrame.Angles(step / STEPS * strand.Twist * math.pi * 2, 0, 0)
		end
		places[step + 1] = place
	end
	return places, length
end

return EffectPath

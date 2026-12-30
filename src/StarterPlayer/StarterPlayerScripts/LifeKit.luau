--!strict
-- LifeKit: moves a biome's scenery on this client only. See docs/AGENTS.md.
-- The server tags parts and describes their motion in attributes; a biome's Life
-- module turns that into a pose. Every pose follows from the clock alone, so
-- nothing drifts and all players see the same thing at the same moment.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local LifeClock = require(script.Parent:WaitForChild("LifeClock"))
local VFX = require(script.Parent:WaitForChild("VFX"))

local LifeKit = {}

export type Mover = {
	Part: BasePart,
	Base: CFrame, -- where the server put it
	Motion: string, -- its "Motion" attribute
	Seed: number, -- its "Seed" attribute, or 0
	Data: { [string]: any }, -- all its attributes, read once
}
-- calm is 1, or 0.3 for players with reduced motion: multiply sways and shakes by it.
export type Pose = (mover: Mover, now: number, calm: number) -> CFrame

local PICK_EVERY = 20 -- frames between looking which movers are close enough
local FAR = 280 -- studs along the lane; beyond it a part moves every other frame

-- Parts moved together, in the same order. Reused every frame.
type Batch = { Movers: { Mover }, Parts: { BasePart }, Goals: { CFrame } }

-- Moves every part tagged `tag` while the camera is between minX and maxX. A
-- part further than `reach` from the camera along the lane rests, unless its
-- attribute "Always" is true (for things that travel far or are very big).
function LifeKit.run(tag: string, minX: number, maxX: number, reach: number, pose: Pose)
	local movers: { [BasePart]: Mover } = {}
	-- A part that leaves and comes back must not start from mid-swing.
	local rest: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
	local near: Batch = { Movers = {}, Parts = {}, Goals = {} }
	local far: Batch = { Movers = {}, Parts = {}, Goals = {} }
	local stale = true

	local function add(item: Instance)
		if item:IsA("BasePart") and not movers[item] then
			local base = rest[item] or item.CFrame
			rest[item] = base
			local data = item:GetAttributes()
			movers[item] = { Part = item, Base = base, Motion = data.Motion or "", Seed = data.Seed or 0, Data = data }
			stale = true
		end
	end
	local function remove(item: Instance)
		movers[item :: BasePart] = nil
		stale = true
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, item in CollectionService:GetTagged(tag) do
		add(item)
	end

	local frame, calm = 0, 1
	local function moveAll(batch: Batch)
		if #batch.Parts > 0 then
			local now = LifeClock.now(tag)
			for index, mover in batch.Movers do
				batch.Goals[index] = pose(mover, now, calm)
			end
			workspace:BulkMoveTo(batch.Parts, batch.Goals, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local x = camera.CFrame.X
		if x < minX or x > maxX then
			return
		end
		frame += 1
		if stale or frame % PICK_EVERY == 0 then
			stale = false
			calm = if VFX.calm() then 0.3 else 1
			for _, batch in { near, far } do
				table.clear(batch.Movers)
				table.clear(batch.Parts)
				table.clear(batch.Goals)
			end
			for part, mover in movers do
				if mover.Data.Always or math.abs(mover.Base.X - x) < reach then
					local batch = if math.abs(part.Position.X - x) < FAR then near else far
					table.insert(batch.Movers, mover)
					table.insert(batch.Parts, part)
					table.insert(batch.Goals, mover.Base)
				end
			end
		end
		moveAll(near)
		if frame % 2 == 0 then
			moveAll(far)
		end
	end)
end

return LifeKit

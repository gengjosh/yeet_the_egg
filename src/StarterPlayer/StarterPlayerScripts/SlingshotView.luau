--!strict
-- SlingshotView: how slingshots move, sound and glow on this client.
-- Client only and cosmetic. StationBuilder tags the models "Slingshot" and gives
-- them a Lane; SlingshotModels builds them. See docs/AGENTS.md.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local SlingshotView = {}

local PRESS, SPRING, SQUASH = 0.06, 0.35, 0.3
local SLING_REACH = 2.5 -- studs
local SLING_DEPTH = 3.8 -- studs from the hooks back to the rear of the cup
local PULL = -GameConfig.Launch.PullBack.X / SLING_DEPTH -- extra length at full charge
local PULL_DROP = 0.2
local WHIP = GameConfig.Launch.ReleaseHold + GameConfig.Launch.ReleaseTime

type Piece = { Part: BasePart, Model: Instance, CFrame: CFrame, Size: Vector3, Pivot: Vector3, Order: number }
local arms: { Piece } = {} -- Order: lane
local snaps: { [number]: number } = {} -- lane -> seconds since its launch
local pulls: { [number]: number } = {} -- lane -> charge its throw was released at
local stretchLane: number? = nil -- the lane our own player is pulling back
local stretch = 0

local function reset(piece: Piece)
	piece.Part.Size, piece.Part.CFrame = piece.Size, piece.CFrame
end
-- Scales a part around its pivot along the world axes, then moves it.
local function pose(piece: Piece, scale: Vector3, shift: Vector3)
	local turn = piece.CFrame.Rotation
	piece.Part.Size = piece.Size * Vector3.new((turn.XVector * scale).Magnitude, (turn.YVector * scale).Magnitude, (turn.ZVector * scale).Magnitude)
	piece.Part.CFrame = turn + piece.Pivot + (piece.CFrame.Position - piece.Pivot) * scale + shift
end

local links: { [Instance]: RBXScriptConnection } = {}
local function track(model: Instance)
	if links[model] then
		return
	end
	local function consider(part: Instance)
		if part:IsA("BasePart") and part:GetAttribute("Pivot") then
			table.insert(arms, { Part = part, Model = model, CFrame = part.CFrame, Size = part.Size, Pivot = part:GetAttribute("Pivot") :: Vector3, Order = model:GetAttribute("Lane") or 0 })
		end
	end
	links[model] = model.DescendantAdded:Connect(consider)
	for _, part in model:GetDescendants() do
		consider(part)
	end
end
CollectionService:GetInstanceAddedSignal("Slingshot"):Connect(track)
CollectionService:GetInstanceRemovedSignal("Slingshot"):Connect(function(model)
	if links[model] then
		links[model]:Disconnect()
		links[model] = nil
	end
	for index = #arms, 1, -1 do
		if arms[index].Model == model then
			table.remove(arms, index)
		end
	end
end)
for _, model in CollectionService:GetTagged("Slingshot") do
	track(model)
end

local function laneAt(z: number): number
	local lane = math.round((z - GameConfig.getLaneZ(1)) / GameConfig.Hub.PenSpacing) + 1
	return math.clamp(lane, 1, GameConfig.MaxPlayers)
end

local function slingScale(amount: number): Vector3
	return Vector3.new(1 + PULL * amount, 1 + PULL_DROP * amount, 1)
end

-- Holds the bands stretched behind the egg. Call every frame; 0 lets go.
function SlingshotView.stretch(z: number, amount: number)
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

-- A launch leaves this lane. Snaps the bands and plays the slingshot's sound.
function SlingshotView.launch(z: number, _id: string, _power: number, mine: boolean, charge: number)
	local lane = laneAt(z)
	snaps[lane], pulls[lane] = 0, charge
	if mine then
		Audio.play("Whoosh", 0.8, 1)
		Audio.play("Boom", 1.8, 0.35)
	end
end

-- Dresses a flying egg in the slingshot's own trail. Call stop() at the landing.
function SlingshotView.decorate(_egg: BasePart, _id: string): { stop: () -> () }
	return { stop = function() end }
end

function SlingshotView.step(dt: number)
	local calm = next(snaps) ~= nil and VFX.calm()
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

return SlingshotView

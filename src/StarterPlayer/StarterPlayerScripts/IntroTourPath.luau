--!strict
-- IntroTourPath: about where the egg will be at a time, from the config. Only to put scenery and
-- creatures beside its way; where the egg really is comes from Intro.luau every frame.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("IntroConfig"))

return function(time: number): Vector3
	local Coaster = Config.Coaster
	if time >= Coaster.Start and time <= Coaster.End then
		local track = CollectionService:GetTagged("RainbowTrack")[1]
		local s = (time - Coaster.Start) / (Coaster.End - Coaster.Start)
		local rail = track and track:GetAttribute(`P{math.floor(Coaster.From + (Coaster.To - Coaster.From) * s)}`)
		if rail then
			return (rail :: CFrame).Position
		end
	end
	local before, after = Config.Egg.Path[1], Config.Egg.Path[1]
	for _, point in Config.Egg.Path do
		if point.At <= time then
			before = point
		end
		after = point
		if point.At > time then
			break
		end
	end
	local s = math.clamp((time - before.At) / math.max(after.At - before.At, 0.001), 0, 1)
	return Vector3.new(before.X, before.Y, before.Z):Lerp(Vector3.new(after.X, after.Y, after.Z), s)
end

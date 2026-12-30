--!strict
-- IntroFinale: the explosion at the end of the lane and the four creatures that rise from it.
-- Local and cosmetic: these creatures belong to nobody.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))

local IntroFinale = {}

type Star = { Model: Model, Spot: any, Height: number }
local stars: { Star } = {}

function IntroFinale.build(stage: Instance)
	stars = {}
	for index, spot in Config.Creatures do
		local pet = { Name = spot.Name, Tier = spot.Tier, Size = "Normal", Mutation = "Normal", OneIn = 1, Uid = "Intro" .. index }
		local model = PetFactory.createPet(pet)
		PetFactory.placeOnGround(model, CFrame.new(spot.At.X, -600, spot.At.Z))
		model:SetAttribute("NoPop", true)
		model.Parent = stage
		table.insert(stars, { Model = model, Spot = spot, Height = PetFactory.getHeight(pet) })
		task.wait()
	end
end

-- For the camera: how tall creature `index` is, in studs.
function IntroFinale.height(index: number): number
	return if stars[index] then stars[index].Height else 100
end

function IntroFinale.event(_name: string, _index: number, _late: boolean) end

function IntroFinale.step(_dt: number, time: number)
	for _, star in stars do
		local spot = star.Spot
		local s = math.clamp((time - spot.Rise) / 0.55, 0, 1)
		local up = 1 - (1 - s) ^ 3
		local down = if time < spot.Rise or time >= 29 then 600 else (1 - up) * star.Height * 1.1
		PetFactory.placeOnGround(star.Model, CFrame.new(spot.At - Vector3.new(0, down, 0)) * CFrame.Angles(0, math.rad(90 + spot.Turn), 0))
	end
end

function IntroFinale.stop()
	table.clear(stars)
end

return IntroFinale

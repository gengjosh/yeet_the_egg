--!strict
-- Hatch: everything from the egg's landing to "Click to continue": the climb
-- through the rarities, the cracks, the burst, the creature. Flight plays the
-- launch before it. The clock and camera are in HatchCamera, what the egg wears in
-- HatchLook, the loose pieces in HatchPieces, the words in RevealUI and all
-- amounts in HatchConfig. The server has already decided it all; this only plays it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PetFactory = require(Modules:WaitForChild("PetFactory"))
local BiomeConfig = require(Modules:WaitForChild("BiomeConfig"))
local Config = require(Modules:WaitForChild("HatchConfig"))
local VFX = require(script.Parent:WaitForChild("VFX"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Animator = require(script.Parent:WaitForChild("Animator"))
local BiomeView = require(script.Parent:WaitForChild("BiomeView"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local HatchPieces = require(script.Parent:WaitForChild("HatchPieces"))
local HatchLook = require(script.Parent:WaitForChild("HatchLook"))

local Hatch = {}

local Timing, Shake, EggMoves, Lens, Amounts = Config.Timing, Config.Shake, Config.Egg, Config.Camera, Config.Amounts
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local CASH, GOLD = Color3.fromRGB(96, 220, 90), Color3.fromRGB(255, 214, 70)
local UP = Vector3.yAxis
local OTHERS = 0.4 -- effect quality of other players' hatches
local OTHERS_RANGE = 450 -- studs from the camera; further away their big effects are skipped

local ui: any = nil
local reveal: any = nil

local tick, during, ease = HatchCamera.tick, HatchCamera.during, HatchCamera.ease
local shoot, frame, hold, isCalm = HatchCamera.shoot, HatchCamera.frame, HatchCamera.hold, HatchCamera.isCalm
local addShake, kick, flash = HatchCamera.addShake, HatchCamera.kick, HatchCamera.flash
local floorAt = HatchPieces.floorAt

-- The sky behind the egg at this rarity: HatchConfig.Eggs says how. The colour
-- goes all around the camera as a dome.
local function setSky(key: Instance, name: string, share: number)
	local sky = Config.Eggs[name] and Config.Eggs[name].Sky
	if sky then
		BiomeView.setMood(key, { Color = sky.Color, Tint = sky.Tint * share, Dark = sky.Dark * share, Dome = sky.Tint * share, Seconds = 40 })
	end
end

-- Animator owns every creature's joints; an older one may not know poses yet.
local function pose(model: Model, kind: string, seconds: number)
	local play = (Animator :: any).pose
	if play then
		local ok, problem = pcall(play, model, kind, math.max(seconds, 0.2))
		if not ok then
			warn("[Hatch] " .. tostring(problem))
		end
	end
end

-- THE SHOW -----------------------------------------------------------------------
-- Everything both versions of the show need to know about this hatch.
-- given: { Info, Stage, Egg, Light, BiomeIndex, Side, X, WallX }
local function prepare(given: any): any
	local info, egg = given.Info, given.Egg
	local pet = info.Pet
	local show = table.clone(given)
	local tier = GameConfig.Tiers[pet.Tier]
	show.Pet, show.Tiers, show.Color, show.Rank = pet, info.Reveal.Tiers, tier.Color, tier.Rank
	show.Look = Config.Rarities[pet.Tier] or Config.Rarities.Common
	show.Earth = BiomeConfig.getStyle(given.BiomeIndex).GroundA
	show.Landing = Vector3.new(math.min(given.X, given.WallX), GameConfig.getGroundY(given.X), info.Origin.Z)
	show.Height = GameConfig.getPetHeight(pet)
	local width, depth, _, front = PetFactory.getFootprint(pet)
	show.Width, show.Depth, show.Front = width, depth, front
	local size = egg.Size

	-- Keeps something this wide off the platform and out of the canyon walls.
	function show.clearSpot(reachX: number, reachZ: number): Vector3
		local room = math.max(HatchCamera.SAFE_Z - reachZ, 0)
		local x = math.max(math.min(show.Landing.X, given.WallX + 6 - reachX), GameConfig.PlatformEdge + 2 + reachX)
		return Vector3.new(x, show.Landing.Y, math.clamp(show.Landing.Z, -room, room))
	end
	show.Nest = show.clearSpot(size.X / 2, size.Z / 2) -- where the egg stands
	show.Home = show.clearSpot(math.max(front, depth - front), width / 2)

	-- Close to the hub there is no room behind the egg, and the slingshots would
	-- block the view. Then the camera cuts to the other side and looks back.
	local farthest = math.max(
		HatchCamera.standOff(size.Y, size.X, Lens.Egg, Lens.Fov),
		HatchCamera.standOff(show.Height, width, HatchCamera.creatureShare(show.Height), HatchCamera.creatureFov(show.Height))
	)
	show.Back = if show.Landing.X - farthest < GameConfig.PlatformEdge + 8 then -1 else 1
	show.Angle = 0.3 * given.Side
	return show
end

-- Puts the creature in the world, leaping out of the egg at `spot`. Returns the
-- model and present(dt), which moves it and tells how big it is now (0 to 1), how
-- high above the ground, and whether it has landed.
local function hatchCreature(show: any, spot: Vector3, tall: number, leap: number): (Model, (number) -> (number, number, boolean))
	local pet, height, home = show.Pet, show.Height, show.Home
	local model = PetFactory.createPet(pet)
	local rise = PetFactory.getHeight(pet)
	local giant, fullScale = GameConfig.isGiant(pet), model:GetScale()
	-- Pets look along -Z; this turns them to the camera.
	local facing = math.atan2(show.Back * math.cos(show.Angle), -math.sin(show.Angle))
	-- Giants start as big as the egg was and grow in the air. Animator only takes
	-- over once they have landed, so it never learns a half-grown pose.
	local small = if giant then math.clamp(tall / height, 0.05, 0.6) else 1
	model:SetAttribute("NoPop", true)
	if giant then
		model:RemoveTag("Pet")
		model:ScaleTo(fullScale * small)
	end
	model:PivotTo(CFrame.new(spot + UP * rise * small) * CFrame.Angles(0, facing, 0))
	model.Parent = show.Stage

	local born, shown, size, landed, scaledAt = os.clock(), 0, small, false, 0
	-- Animator drops a new small creature in from 7 x this high in 0.6 seconds.
	-- Taking that off again leaves its twirl, on top of our jump out of the shell.
	local dropIn = 7 * math.max(model:GetAttribute("Scale") or 1, height / 6)
	local arc = if giant then math.min(height * 0.3, 18) else height * 0.9
	return model, function(dt: number): (number, number, boolean)
		shown += dt
		local s = math.min(shown / leap, 1)
		local lift = 4 * s * (1 - s) * arc
		local now = os.clock()
		if giant and not landed and (s >= 1 or now - scaledAt >= 1 / 30) then
			scaledAt = now -- rescaling a whole model is too costly for every frame
			size = small + (1 - small) * (1 - (1 - s) ^ 3)
			model:ScaleTo(fullScale * size)
		end
		local taken = 0
		if not giant then
			local left = math.max(1 - (os.clock() - born) / 0.6, 0)
			taken = left * left * dropIn
		end
		local turn = CFrame.Angles(0, facing + math.sin(shown * 0.8) * 0.22 * s, 0)
		model:PivotTo(CFrame.new(spot:Lerp(home, s) + UP * (rise * size + lift - taken)) * turn)
		if s >= 1 and not landed then
			landed = true
			if giant then
				model:AddTag("Pet")
			end
		end
		return size, lift, landed
	end
end

-- Another player's hatch: the same story in three seconds, without touching our
-- camera, screen or ears.
local function playOthers(show: any)
	local stage, spot, color, rank = show.Stage, show.Landing, show.Color, show.Rank
	local function near(): boolean
		return ((workspace.CurrentCamera :: Camera).CFrame.Position - spot).Magnitude < OTHERS_RANGE
	end
	HatchPieces.crater(spot, show.Earth, EggMoves.CraterSize, stage)
	if near() then
		VFX.burst(spot + UP, show.Earth:Lerp(WHITE, 0.6), 10, 30, 4, "Smoke")
		VFX.shock(floorAt(spot), WHITE, 30, 0.6, 3)
		VFX.shards(spot + UP * 2, { show.Earth }, 9, 46, 1.6, { Material = Enum.Material.SmoothPlastic })
	end
	local egg: BasePart = show.Egg
	local body = HatchPieces.eggBody(egg)
	local look = HatchLook.new(egg, stage, OTHERS)
	body.Ground = show.Nest
	body.hit(EggMoves.Squash)
	-- One jump, straight to the rarity it really is.
	local changed = false
	during(Timing.OthersGrow, function(dt, s)
		body.Lift = 4 * s * (1 - s) * body.Size.Y * 0.4
		body.Turn = math.pi * 2 * s
		if s > 0.5 and not changed then
			changed = true
			look.set(show.Pet.Tier)
		end
		body.step(dt)
		look.step(dt)
	end)
	body.hit(EggMoves.Squash)

	local tall = body.Size.Y
	local middle = body.Ground + UP * (tall / 2)
	local rays = Instance.new("Folder")
	rays.Name = "Rays"
	rays.Parent = stage
	local setRays = VFX.crack(middle, color, rays, 4)
	local setGround = if show.Look.GroundCracks > 0 and near()
		then HatchPieces.groundCracks(body.Ground, tall * 0.35, tall * 0.35 + 24, show.Look.GroundCracks, color, show.Earth, show.WallX + 8, stage)
		else nil
	during(Timing.OthersShake, function(dt, s)
		body.Rock = EggMoves.RockMin + (EggMoves.RockMax - EggMoves.RockMin) * s
		body.Speed = EggMoves.SpeedMin + (EggMoves.SpeedMax - EggMoves.SpeedMin) * s
		body.step(dt)
		look.step(dt)
		setRays(s)
		if setGround then
			setGround(s)
		end
	end)
	rays:Destroy()
	look.destroy()
	local shell = egg.Color
	egg:Destroy()

	if show.Look.Glow > 0 then
		HatchPieces.skyGlow(show.Home, color, show.Look.Glow, not HatchCamera.busy())
	end
	if near() then
		VFX.shards(middle, { shell, shell:Lerp(BLACK, 0.2), shell:Lerp(WHITE, 0.5) }, 20, 30 + tall * 2.6, 0.7 + tall * 0.17, {
			Material = Enum.Material.SmoothPlastic, Spread = body.Size * 0.7, Life = 1.6,
		})
		VFX.reveal(middle, color, rank, shell, OTHERS)
	end
	local model, present = hatchCreature(show, body.Ground, tall, show.Look.Leap)
	local shown, posed = 0, false
	while shown < Timing.OthersCreature do
		local dt = tick()
		shown += dt
		local _, _, landed = present(dt)
		if landed and not posed then
			posed = true
			if near() then
				VFX.shock(floorAt(show.Home), color, math.clamp(show.Height * 1.2, 8, 70), 0.6, 2)
			end
			task.delay(0.15, pose, model, "Signature", Timing.Signature)
		end
	end
end

-- Our own hatch, in full.
local function playMine(show: any)
	local info, look, stage, tiers = show.Info, show.Look, show.Stage, show.Tiers
	local egg, light, rank, back = show.Egg, show.Light, show.Rank, show.Back
	local size = egg.Size
	local tall: number = size.Y
	local amount = HatchCamera.detail()
	local function some(count: number): number
		return math.max(math.floor(count * amount + 0.5), 1)
	end

	-- Things that happen a moment later. They run on the show's clock, so they
	-- keep up when the player hurries it.
	local later: { { Wait: number, Run: () -> () } } = {}
	local function after(wait: number, run: () -> ())
		table.insert(later, { Wait = wait, Run = run })
	end
	local function stepLater(dt: number)
		for index = #later, 1, -1 do
			local item = later[index]
			item.Wait -= dt
			if item.Wait <= 0 then
				table.remove(later, index)
				item.Run()
			end
		end
	end
	-- How long this much of the show takes in real seconds, for sounds.
	local function real(seconds: number): number
		return seconds / math.max(reveal.speed(), 0.1)
	end
	local function jolt(strength: number)
		addShake(strength * look.Shake)
	end

	local tone = WHITE -- the colour of the rarity it has reached
	local body = HatchPieces.eggBody(egg)
	body.Ground = show.Nest
	local dress = HatchLook.new(egg, stage, amount)
	local cracks: any = nil
	-- Goals the egg eases toward: how wild it is, and how far the camera is in.
	local wild, tension, tensionNow = 0, 0, 0
	local wander, angle = 0.05, show.Angle

	local function frameEgg(dt: number, rate: number)
		angle -= show.Side * dt * wander -- never quite still
		local share = Lens.Egg + Lens.Push * tensionNow
		-- It looks up a little when the egg leaves the ground.
		local feet = body.Ground + UP * body.Lift * 0.5
		shoot(frame(feet, tall, size.X, back, angle, share, 0.02, Lens.Fov), Lens.Fov, dt, rate)
	end
	-- One frame of the egg being alive.
	local function live(dt: number)
		stepLater(dt)
		tensionNow += (tension - tensionNow) * ease(dt, 3)
		local k = ease(dt, 10)
		body.Rock += (EggMoves.RockMin + (EggMoves.RockMax - EggMoves.RockMin) * wild - body.Rock) * k
		body.Speed += (EggMoves.SpeedMin + (EggMoves.SpeedMax - EggMoves.SpeedMin) * wild - body.Speed) * k
		body.step(dt)
		dress.step(dt)
		if cracks then
			cracks.step(dt)
		end
		frameEgg(dt, 9)
	end
	-- The egg comes back down: dust, stones, a thud.
	local function slam(strength: number)
		local ground = body.Ground
		body.hit(EggMoves.Squash * math.min(0.5 + strength * 0.2, 1.3))
		VFX.shock(floorAt(ground), tone, 12 + strength * 2, 0.45, 1.2)
		VFX.burst(ground + UP * 0.6, show.Earth:Lerp(WHITE, 0.6), some(Amounts.SlamDust + strength * 2), 18, 2.4, "Smoke")
		VFX.shards(ground + UP, { show.Earth, show.Earth:Lerp(WHITE, 0.3) }, some(Amounts.SlamChunks + strength), 26, 0.7, {
			Material = Enum.Material.SmoothPlastic, Spread = Vector3.new(size.X, 0, size.Z),
		})
	end

	-- 1. IT LANDS: a frozen beat, squashed flat, then it wobbles upright.
	local landing = show.Landing
	HatchPieces.crater(landing, show.Earth, EggMoves.CraterSize, stage)
	VFX.burst(landing + UP, show.Earth:Lerp(WHITE, 0.6), some(Amounts.LandDust), 30, 4, "Smoke")
	VFX.shock(floorAt(landing), WHITE, 28, 0.55, 2.8)
	VFX.shards(landing + UP * 2, { show.Earth, show.Earth:Lerp(WHITE, 0.25) }, some(Amounts.LandChunks), 46, 1.6, { Material = Enum.Material.SmoothPlastic })
	Audio.wind(0)
	Audio.cue("EggLand")
	ui.setDistance(info.Total)
	addShake(Shake.Land)
	-- Low on the screen and gone before the egg's own words come.
	if info.NewBest or info.FirstThrow then
		ui.lowerCallouts(true)
	end
	if info.NewBest then
		ui.setNewBest()
		ui.callout("NEW DISTANCE RECORD!", Color3.fromRGB(255, 226, 60), 0.4)
		Audio.cue("NewBest")
	elseif info.FirstThrow then
		ui.callout("BEGINNER'S LUCK!", Color3.fromRGB(140, 255, 120), 0.4)
	end
	if back < 0 then
		local wide = Lens.Fov + 12
		HatchCamera.cutTo(frame(body.Ground, tall, size.X, back, angle, 0.24, 0.02, wide), wide, 0)
	end
	body.Squash = 0.42
	body.step(0)
	during(Timing.LandHold, hold)
	body.Rock = 0.24
	body.Speed = 26
	during(Timing.Settle, live)
	ui.callout("", WHITE, 0) -- in fast mode one may still be up
	ui.lowerCallouts(false)

	-- 2. IT CLIMBS, one rarity per step, up to the real one: it jumps, spins and
	-- comes down as something rarer. Nobody knows until it stops.
	for index, step in tiers do
		local seconds = Timing.Climb + Timing.ClimbGrow * (index - 1)
		local turnedAt = Timing.ClimbChange
		local changed, down = false, false
		local hop = tall * EggMoves.Hop * (0.8 + index * 0.12)
		reveal.showStage(index, seconds * turnedAt)
		Audio.cue("Riser", real(seconds * turnedAt))
		wild, tension = 0.04 + index * 0.05, 0.05 + index * 0.07
		body.hit(0.14) -- crouches before it jumps
		during(seconds, function(dt, s)
			local p = math.min(s / Timing.ClimbHit, 1)
			body.Lift = 4 * p * (1 - p) * hop
			body.Turn = math.pi * 2 * p * p * (3 - 2 * p)
			if s >= turnedAt and not changed then
				changed = true
				tone = GameConfig.Tiers[step.Name].Color
				dress.set(step.Name)
				setSky(stage, step.Name, 1)
				light.Color, light.Brightness, light.Range = tone, 0.6 + index * 0.12, math.min(24 + index * 4, 56)
				local spot = egg.Position
				VFX.burst(spot, tone, some(Amounts.ClimbSparks + index * 4), 20 + index * 2, 1.1 + index * 0.08)
				VFX.streaks(spot, tone, some(Amounts.ClimbStreaks + index * 3), 40 + index * 6, 1.4)
				VFX.shock(CFrame.new(spot), tone, 9 + index * 1.5, 0.45, 1.2)
				if index > 1 then
					flash(0.1 + index * 0.02)
				end
				kick(Lens.ClimbPunch)
				Audio.cue("TierUp", index)
			end
			if p >= 1 and not down then
				down = true
				slam(index * 0.6)
				jolt(Shake.Climb + Shake.ClimbGrow * index)
			end
			live(dt)
		end)
		body.Lift, body.Turn = 0, 0
	end
	during(Timing.ClimbEnd, live)

	-- 3. IT CRACKS, in the colour of its rarity.
	local lastStrike = -10
	cracks = HatchPieces.shellCracks(egg, Vector3.new(-back * math.cos(angle), 0, math.sin(angle)))
	local function strike(wide: number): boolean
		local now = os.clock()
		if isCalm() or now - lastStrike < Config.Flash.StrikeGap then
			return false
		end
		lastStrike = now
		-- Behind the egg and to its sides, never in front of it.
		local way = math.atan2(-math.sin(angle), back * math.cos(angle)) + (math.random() - 0.5) * 2.6
		local far = tall * 0.7 + 6 + math.random() * 8
		local spot = body.Ground + Vector3.new(math.cos(way) * far, 0.3, math.sin(way) * far)
		spot = Vector3.new(spot.X, spot.Y, math.clamp(spot.Z, -70, 70)) -- not inside the canyon wall
		VFX.lightning(spot + Vector3.new(math.random() * 20 - 10, 70 + tall, math.random() * 20 - 10), spot, tone, wide, 5)
		VFX.shock(floorAt(spot), tone, 9 + tall * 0.3, 0.35, 1.4)
		VFX.burst(spot, tone, some(8), 26, 1.4)
		Audio.cue("Bolt")
		jolt(0.7)
		return true
	end
	local shell = egg.Color
	local shellColors = { shell, shell:Lerp(BLACK, 0.2), shell:Lerp(WHITE, 0.5) }
	for index = 1, look.Cracks do
		local force = 1 + (index - 1) * Shake.CrackGrow
		wild = 0.2 + 0.6 * index / look.Cracks
		tension = math.max(tension, 0.4 + 0.5 * index / look.Cracks)
		cracks.Light = 0.12 + 0.05 * index
		local spot = cracks.open(index, tone)
		reveal.crack(index)
		Audio.cue("Crack", index)
		VFX.burst(spot, tone, some(Amounts.CrackSparks + index), 22, 0.9)
		VFX.shards(spot, shellColors, some(Amounts.CrackChunks + index * 0.5), 24, 0.5, { Material = Enum.Material.SmoothPlastic, Life = 1 })
		body.hit(-0.1 - 0.02 * index)
		jolt(Shake.Crack * force)
		kick(Lens.CrackPunch * math.min(force, 1.8))
		during(Timing.CrackGaps[index] or 0.6, function(dt, _, time)
			if look.Glitch and index == look.Cracks and not isCalm() then
				body.Shift = if math.noise(time * 9, 3) > 0.2 then Vector3.new(0, 0, math.noise(time * 40, 5) * tall * 0.5) else Vector3.zero
			end
			live(dt)
		end)
		body.Shift = Vector3.zero
	end

	-- 4. MYTHIC AND UP: the ground splits, stones float, the egg rises.
	if look.Omen > 0 then
		local setGround = HatchPieces.groundCracks(body.Ground, tall * 0.35, tall * 0.35 + 12, look.GroundCracks, tone, show.Earth, show.WallX + 8, stage)
		local stones = Instance.new("Folder")
		stones.Name = "Stones"
		stones.Parent = stage
		local setStones = HatchPieces.floatingStones(body.Ground, size.X * 0.9, tall * 1.2, math.max(some(Amounts.Rocks), 3), show.Earth, stones)
		Audio.cue("Riser", real(look.Omen * 0.84))
		wild, tension = 0.3, 0.8
		cracks.Light = 0.55
		wander = 0.16
		local dropped, kicked = false, 0
		during(look.Omen, function(dt, s, time)
			setGround(s * 1.35)
			if s < 0.84 then
				local up = math.min(s / 0.6, 1)
				body.Lift = tall * 0.42 * up * up * (3 - 2 * up)
				wild = 0.2 + 0.5 * s
				setStones(math.min(s / 0.7, 1), dt)
				if s > 0.2 then
					strike(0.85)
				end
				local beat = math.floor(time / Shake.FinalEvery)
				if beat > kicked then
					kicked = beat
					jolt(0.3 + s * 0.6) -- the ground rumbles
				end
			else
				-- It hangs for a blink, then comes down like a hammer.
				local fall = math.clamp((s - 0.84) / 0.1, 0, 1)
				body.Lift = tall * 0.42 * (1 - fall * fall)
				if fall >= 1 and not dropped then
					dropped = true
					stones:Destroy()
					slam(4)
					jolt(Shake.Land)
					VFX.shock(floorAt(body.Ground), tone, 46, 0.7, 4)
					VFX.shards(body.Ground + UP * tall * 0.6, { show.Earth, show.Earth:Lerp(BLACK, 0.35) }, some(12), 34, 1, { Material = Enum.Material.SmoothPlastic, Spread = Vector3.new(tall * 1.6, tall * 0.5, tall * 1.6) })
					Audio.cue("EggLand")
				end
			end
			if look.Glitch and not isCalm() then
				body.Shift = if math.noise(time * 7, 8) > 0.25 then Vector3.new(0, 0, math.noise(time * 38, 2) * tall * 0.6) else Vector3.zero
			end
			live(dt)
		end)
		body.Lift, body.Shift = 0, Vector3.zero
		wander = 0.05
	end

	-- 5. THE LAST SHAKE, in kicks that come harder, up to white.
	local cover = Instance.new("Highlight")
	cover.FillColor, cover.FillTransparency, cover.OutlineTransparency = WHITE, 1, 1
	cover.DepthMode = Enum.HighlightDepthMode.Occluded
	cover.Parent = egg
	wild, tension = 1, 1
	local kicked, struck, final = -1, 0, look.Final
	Audio.cue("Riser", real(final))
	during(final, function(dt, s, time)
		cracks.Light = 0.35 + s * 0.65
		light.Brightness = 0.8 + s * 0.8
		body.Scale = 1 + s * s * EggMoves.Swell
		local beat = math.floor(time / Shake.FinalEvery)
		if beat > kicked then
			kicked = beat
			jolt(Shake.Final * (0.4 + 0.6 * s))
			body.hit(-0.06)
		end
		if struck < look.Bolts and s >= struck / math.max(look.Bolts, 1) and strike(0.8) then
			struck += 1
		end
		local last = math.clamp((time - final + Timing.WhiteOut) / Timing.WhiteOut, 0, 1)
		cover.FillTransparency = 1 - last * last * (if isCalm() then 0.3 else 0.75)
		live(dt)
	end)

	-- 6. THE SILENT BEAT: no sound, no movement at all.
	HatchCamera.setShake(0)
	Audio.hush(real(Timing.Hush))
	during(Timing.Hush, hold)

	-- 7. IT BURSTS.
	local spot, middle = body.Ground, body.Ground + UP * (tall / 2)
	show.Angle = angle -- the creature faces the camera, wherever it drifted to
	table.clear(later)
	dress.destroy()
	egg:Destroy()
	tone = show.Color
	setSky(stage, show.Pet.Tier, 0.6) -- lighter again, so the creature shows
	flash(look.Flash)
	reveal.burst()
	local stepShells = HatchPieces.shellChunks(middle, size, shellColors, math.max(some(look.Shells), 8), tall * 0.2, 20 + tall * 2.4, stage)
	VFX.shock(floorAt(spot), WHITE, 16 + tall * 1.5, 0.6, 2 + tall * 0.1)
	Audio.cue("Burst", rank)
	jolt(Shake.Burst)
	kick(-Lens.BurstPunch)

	local model, present = hatchCreature(show, spot, tall, look.Leap)
	local height = show.Height
	local function frameCreature(dt: number, grown: number, lift: number, along: number, orbit: number, rate: number)
		local fov = HatchCamera.creatureFov(height)
		-- The jump is part of the picture, so its head never leaves the screen.
		shoot(frame(spot:Lerp(show.Home, along), height * grown + lift, show.Width * grown, back, orbit, HatchCamera.creatureShare(height), 0.03, fov), fov, dt, rate)
	end
	if look.SlowMotion > 0 then
		-- The shell hangs around it while the camera glides past.
		during(look.SlowMotion, function(dt, s)
			local slow = 0.1 + 0.12 * s * s
			stepShells(dt * slow)
			local grown, lift = present(dt * slow)
			if isCalm() then
				hold(dt)
			else
				HatchCamera.setGrey(0.55 * math.min(s * 6, (1 - s) * 5, 1))
				angle -= show.Side * dt * 0.22
				frameCreature(dt, grown, lift, 0, angle, 4)
			end
		end)
		HatchCamera.setGrey(0)
		jolt(Shake.Burst * 1.2)
		kick(-Lens.BurstPunch * 0.6)
	end

	-- Time snaps back: everything at once.
	VFX.burst(middle, tone, some(look.Sparks), 34 + tall * 1.5 + rank * 4, 1.4 + tall * 0.05)
	VFX.streaks(middle, tone, some(look.Streaks), 60 + tall * 2 + rank * 8, 1.8 + tall * 0.06)
	VFX.burst(spot + UP, show.Earth:Lerp(WHITE, 0.6), some(look.Dust), 18 + tall, 2.4 + tall * 0.15, "Smoke")
	if not isCalm() then
		VFX.flare(middle, tone, 30 + rank * 4, 0.5)
	end
	for ring = 1, look.Rings do
		after((ring - 1) * 0.11, function()
			VFX.shock(floorAt(spot), if ring % 2 == 0 then WHITE else tone, 16 + tall * 1.4 + ring * 8, 0.65, 1.6 + tall * 0.12)
		end)
	end
	-- Behind the creature, so the light draws its outline and not its face.
	local far = (show.Depth + show.Width) / 2 + math.max(height * look.Pillar, Config.Glow.Width) * 0.6
	local behind = show.Home + Vector3.new(back * math.cos(angle), 0, -math.sin(angle)) * far
	if look.Pillar > 0 then
		VFX.pillar(behind, tone, math.clamp(height * look.Pillar, 5, 40), look.Leap + 0.9)
	end
	if look.Glow > 0 then
		HatchPieces.skyGlow(behind, tone, look.Glow, false)
	end
	if look.Glitch then
		VFX.glitch(1.1)
	end

	-- 8. THE CREATURE leaps, lands hard and shows off.
	local shown, landed = 0, false
	local function perform(dt: number)
		stepLater(dt)
		stepShells(dt)
		shown += dt
		local grown, lift, down = present(dt)
		local along = math.min(shown / look.Leap, 1)
		if down and not landed then
			landed = true
			local home = show.Home
			local weight = math.clamp(height / 30, 0.4, 2)
			VFX.shock(floorAt(home), tone, math.clamp(height * 1.3, 8, 80), 0.6, math.clamp(height * 0.08, 0.8, 4.5))
			VFX.burst(home + UP * 0.6, show.Earth:Lerp(WHITE, 0.6), some(Amounts.CreatureDust), 16 + height * 0.8, 1.6 + math.min(height * 0.08, 5), "Smoke")
			jolt(Shake.Creature * weight)
			kick(-2)
			Audio.cue("CreatureLand", rank)
			-- A giant only joins Animator now, so give it a moment.
			local speed = math.max(reveal.speed(), 1)
			after(0.06, function()
				pose(model, "Land", Timing.SignatureDelay / speed)
			end)
			after(0.06 + Timing.SignatureDelay, function()
				pose(model, "Signature", Timing.Signature / speed)
				Audio.cue("Melody", rank)
			end)
		end
		frameCreature(dt, grown, lift, along, angle + math.sin(shown * 0.4) * 0.1, 7)
	end
	during(look.Leap, perform)
	if not landed then
		perform(0.001) -- rounding must never leave it hanging in the air
	end

	-- 9. THE PAYOFF: RevealUI slams the name in and counts the money up.
	reveal.showCreature()
	local crown = show.Home + UP * (height * 0.75)
	local toCamera = Vector3.new(-back * math.cos(angle), 0, math.sin(angle))
	local reach = math.max(height, 6)
	local function party(colors: { Color3 }, count: number, piece: number)
		-- From beside and above it, so the pieces rain past and not over its face.
		for side = -1, 1, 2 do
			local across = toCamera:Cross(UP) * side * (show.Width / 2 + reach * 0.25)
			VFX.shards(crown + across, colors, math.max(some(count / 2), 2), 10 + reach * 0.8, piece, {
				Flat = true, Gravity = 20 + reach * 0.35, Life = 2.2, Drift = Vector3.new(0, 6 + reach * 0.35, 0), Material = Enum.Material.SmoothPlastic,
			})
		end
	end
	local piece = 0.35 + reach * 0.028
	after(0.02, function()
		party({ tone, WHITE, GOLD, tone:Lerp(BLACK, 0.2) }, look.Confetti, piece)
	end)
	after(look.Payoff * (Config.Words.Count + Config.Words.CountFor), function()
		party({ CASH, CASH:Lerp(BLACK, 0.25), CASH:Lerp(WHITE, 0.4) }, look.Cash, piece * 1.5)
		jolt(0.6)
	end)
	during(look.Payoff, perform)

	-- The words wait for a click in their own thread, so the camera and the
	-- creature keep moving meanwhile. They step themselves: no tick() here.
	local done = false
	task.spawn(function()
		local ok, problem = pcall(reveal.waitForContinue)
		if not ok then
			warn("[Hatch] " .. tostring(problem))
		end
		done = true
	end)
	local waited = 0
	while not done and waited < Timing.AutoContinue + 1 do
		local dt = RunService.RenderStepped:Wait()
		waited += dt
		perform(dt)
	end
end

-- Plays the hatch and yields until it is over. Flight calls clear(stage) after
-- it, also when something broke.
function Hatch.play(isMine: boolean, given: any)
	local show = prepare(given)
	if isMine then
		playMine(show)
	else
		playOthers(show)
	end
end
function Hatch.clear(stage: Instance)
	BiomeView.setMood(stage, nil)
end

-- Flight calls this around our own launch, from the thread that plays it.
function Hatch.takeCamera()
	HatchCamera.take()
	HatchPieces.clearSky() -- somebody else's light ends where our show begins
end

function Hatch.start(givenUi: any)
	ui, reveal = givenUi, givenUi.reveal
	HatchCamera.start(reveal)
end

return Hatch

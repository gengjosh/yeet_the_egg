--!strict
-- Hatch: everything from the egg's landing to "Click to continue": the climb
-- through the rarities, the cracks, the burst, the creature, its size and its skin.
-- Flight plays the launch before it. The clock and camera are in HatchCamera, the
-- sky and the light rays behind it in HatchSky, the clear view of giants in HatchClear,
-- what the egg wears in HatchLook, its cracks and broken shell in HatchCracks, other
-- pieces in HatchPieces, what a Mythical arrives with in MythicEntrance, the words in
-- RevealUI and all amounts in HatchConfig. The server has already decided it all; this
-- only plays it.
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
local CreatureEffects = require(script.Parent:WaitForChild("CreatureEffects"))
local HatchCamera = require(script.Parent:WaitForChild("HatchCamera"))
local HatchPieces = require(script.Parent:WaitForChild("HatchPieces"))
local HatchLook = require(script.Parent:WaitForChild("HatchLook"))
local HatchCracks = require(script.Parent:WaitForChild("HatchCracks"))
local HatchClear = require(script.Parent:WaitForChild("HatchClear"))
local HatchSky = require(script.Parent:WaitForChild("HatchSky"))
local MythicEntrance = require(script.Parent:WaitForChild("MythicEntrance"))
local HatchProp = require(script.Parent:WaitForChild("HatchProp"))

local Hatch = {}

local Timing, Shake, EggMoves, Lens, Amounts, Lightning = Config.Timing, Config.Shake, Config.Egg, Config.Camera, Config.Amounts, Config.Lightning
local Mythic = Config.Mythic
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local CASH, GOLD = Color3.fromRGB(96, 220, 90), Color3.fromRGB(255, 214, 70)
local UP = Vector3.yAxis
local OTHERS = 0.4 -- effect quality of other players' hatches
local ARCS = { { 1, 5 }, { 6, 2 }, { 1, 2 }, { 5, 2 }, { 1, 6 } } -- starts of cracks on the near side of the egg
local MOST_TICKS = 8 -- no sound comes more often than this in a row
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

-- A Mythical's sky is nearly black, with a hint of its own colour (`own`), whatever
-- rarity its egg shows by now. light: Mythic.Night until the burst, Mythic.Dusk after it.
local function setDarkSky(key: Instance, own: Color3, light: any)
	BiomeView.setMood(key, { Color = BLACK:Lerp(own, light.Hint), Tint = 1, Dark = light.Dark, Dome = 1, Seconds = 60 })
	HatchCamera.setDim(light.Dim)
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

-- The camera's circle starts on the other side of the lane from where it ends.
local function startSide(finish: number): number
	return if finish >= 0 then -1 else 1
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

	-- Keeps something this wide off the launch platform and out of the canyon walls.
	function show.clearSpot(reachX: number, reachZ: number): Vector3
		local room = math.max(HatchCamera.SAFE_Z - reachZ, 0)
		local x = math.max(math.min(show.Landing.X, given.WallX + 6 - reachX), GameConfig.PlatformEdge + 2 + reachX)
		return Vector3.new(x, show.Landing.Y, math.clamp(show.Landing.Z, -room, room))
	end
	show.Nest = show.clearSpot(size.X / 2, size.Z / 2) -- where the egg stands
	show.Home = show.clearSpot(math.max(front, depth - front), width / 2)
	-- Mythical and up: how it arrives. nil for everything below.
	show.Theme = if tier.Rank >= GameConfig.Tiers.Mythic.Rank then MythicEntrance.themeOf(pet.Name, pet.Tier) else nil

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

-- Pets look along -Z; this turns them to the camera.
local function facingOf(show: any): number
	return math.atan2(show.Back * math.cos(show.Angle), -math.sin(show.Angle))
end

-- Puts the creature in the world, leaping out of the egg at `spot`. It lands at
-- `first` of its full size (0 to 1); grow makes it larger. Animator only takes over
-- at wake(), when it has its full size, so it never learns a half-grown pose.
--   creature.Size   how big it is now     .Lift   how high above the ground
--   creature.Landed                       .step(dt)   every frame
--   creature.Turn   how far it is turned away from the camera, in radians
local function hatchCreature(show: any, spot: Vector3, first: number, tall: number, leap: number): any
	local pet, height, home = show.Pet, show.Height, show.Home
	local model: Model = show.Model or PetFactory.createPet(pet)
	local setSkin = show.SetSkin or PetFactory.getPainter()
	local rise, fullScale = PetFactory.getHeight(pet), model:GetScale()
	local facing = facingOf(show)
	-- It starts small enough to have been in the egg.
	local small = math.clamp(tall * 0.8 / height, 0.02, first)
	model:RemoveTag("Pet")
	model:SetAttribute("NoPop", true)
	model:ScaleTo(fullScale * small)
	model:PivotTo(CFrame.new(spot + UP * rise * small) * CFrame.Angles(0, facing, 0))
	model.Parent = show.Stage

	local creature: any = { Model = model, SetSkin = setSkin, Size = small, Lift = 0, Landed = false, Turn = 0 }
	local from, to, growFor, grown = first, first, 1, 1
	local shown, set, scaledAt = 0, small, 0
	local arc = if GameConfig.isGiant(pet) then math.min(height * first * 0.3, 18) else height * first * 0.9
	function creature.grow(size: number, seconds: number)
		from, to, growFor, grown = creature.Size, size, math.max(seconds, 0.05), 0
	end
	function creature.wake()
		if set ~= to then
			set, creature.Size = to, to
			model:ScaleTo(fullScale * to)
		end
		model:AddTag("Pet")
	end
	function creature.step(dt: number)
		shown += dt
		local s = math.min(shown / leap, 1)
		if s < 1 then
			creature.Size = small + (first - small) * (1 - (1 - s) ^ 3)
		else
			-- A little too far and back again, like something soft.
			grown = math.min(grown + dt / growFor, 1)
			local e = grown - 1
			local over = if isCalm() then 1 + e ^ 3 else 1 + 2.4 * e ^ 3 + 1.4 * e ^ 2
			creature.Size = from + (to - from) * over
		end
		creature.Lift = 4 * s * (1 - s) * arc
		local now = os.clock()
		local done = s >= 1 and grown >= 1
		if set ~= creature.Size and (done or now - scaledAt >= 1 / 30) then
			scaledAt, set = now, creature.Size -- rescaling a whole model is too costly for every frame
			model:ScaleTo(fullScale * set)
		end
		local turn = CFrame.Angles(0, facing + creature.Turn + math.sin(shown * 0.8) * 0.22 * s, 0)
		model:PivotTo(CFrame.new(spot:Lerp(home, s) + UP * (rise * set + creature.Lift)) * turn)
		creature.Landed = s >= 1
	end
	return creature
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
	local cracks = HatchCracks.new(egg, show.BiomeIndex, stage, Vector3.xAxis, false)
	cracks.Light = 0.2
	cracks.grow(3, color, 3 / Timing.OthersShake)
	local setGround = if show.Look.GroundCracks > 0 and near()
		then HatchPieces.groundCracks(body.Ground, tall * 0.35, tall * 0.35 + 24, show.Look.GroundCracks, color, show.Earth, show.WallX + 8, stage)
		else nil
	during(Timing.OthersShake, function(dt, s)
		body.Rock = EggMoves.RockMin + (EggMoves.RockMax - EggMoves.RockMin) * s
		body.Speed = EggMoves.SpeedMin + (EggMoves.SpeedMax - EggMoves.SpeedMin) * s
		body.step(dt)
		look.step(dt)
		cracks.step(dt)
		if setGround then
			setGround(s)
		end
	end)
	local shell = egg.Color
	local stepShell = if near() then cracks.shatter(HatchCracks.colors(egg), 20 + tall * 2, 0) else nil
	if not stepShell then
		cracks.destroy()
	end
	look.destroy()
	egg:Destroy()

	if show.Look.Glow > 0 then
		HatchPieces.skyGlow(show.Home, color, show.Look.Glow, not HatchCamera.busy())
	end
	if near() then
		VFX.reveal(middle, color, rank, shell, OTHERS)
	end
	local creature = hatchCreature(show, body.Ground, 1, tall, show.Look.Leap)
	local shown, posed = 0, false
	while shown < Timing.OthersCreature do
		local dt = tick()
		shown += dt
		creature.step(dt)
		if stepShell then
			stepShell(dt)
		end
		if creature.Landed and not posed then
			posed = true
			creature.wake()
			CreatureEffects.burst(creature.Model, false)
			if near() then
				VFX.shock(floorAt(show.Home), color, math.clamp(show.Height * 1.2, 8, 70), 0.6, 2)
			end
			task.delay(0.15, pose, creature.Model, "Signature", Timing.Signature)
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
	local wander, angle = 0.05, show.Angle
	local function toCamera(): Vector3
		return Vector3.new(-back * math.cos(angle), 0, math.sin(angle))
	end
	local sky = HatchSky.new(show.Nest, -toCamera(), stage, amount)
	local body = HatchPieces.eggBody(egg)
	body.Ground = show.Nest
	local dress = HatchLook.new(egg, stage, amount)
	local cracks: any = nil
	local cover = Instance.new("Highlight") -- turns the egg white before it bursts
	cover.FillColor, cover.FillTransparency, cover.OutlineTransparency = WHITE, 1, 1
	cover.DepthMode = Enum.HighlightDepthMode.Occluded

	-- A MYTHICAL'S EGG is dark from the start, and its veins glow with its heartbeat. The
	-- world goes dark around it; its rim and its light keep it readable.
	local theme = show.Theme
	local shine = if theme then Mythic.Light else 1
	local stepHeart: ((number) -> ())? = nil
	if theme then
		dress.omen(theme.Glow)
		setDarkSky(stage, theme.Glow, Mythic.Night)
		cover.OutlineColor, cover.OutlineTransparency = theme.Glow, Mythic.Outline
		cover.Parent = egg
		light.Color, light.Brightness = theme.Glow, 0.8 * shine
		local Heart = Mythic.Heart
		-- The heart speeds up on the way to the burst, which is this far away.
		local untilBurst = Timing.Settle + Timing.ClimbEnd + look.Omen + look.Final + Mythic.Split.Time
		for index = 1, #tiers do
			untilBurst += Timing.Climb + Timing.ClimbGrow * (index - 1)
		end
		for index = 1, look.Cracks do
			untilBurst += Timing.CrackGaps[index] or 0.6
		end
		local time, phase, beatAt = 0, 0.6, -10
		stepHeart = function(dt: number)
			time += dt
			local s = math.min(time / untilBurst, 1)
			phase += dt * (Heart.Slow + (Heart.Fast - Heart.Slow) * s * s) / 60
			local now = os.clock()
			if phase >= 1 and now - beatAt >= Heart.Gap then
				phase, beatAt = 0, now
				body.hit(-Mythic.Egg.Throb)
				Audio.cue("Heartbeat", 1 + math.floor(s * 4))
			end
			-- The veins swell up and die away softly: a beat is never a flash.
			local since = now - beatAt
			dress.pulse((if since < 0.14 then since / 0.14 else math.exp((0.14 - since) * 4)) * (if isCalm() then 0.45 else 1))
		end
	end
	-- Goals the egg eases toward: how wild it is, and how far the camera is in.
	local wild, tension, tensionNow = 0, 0, 0

	local function frameEgg(dt: number, rate: number)
		angle -= show.Side * dt * wander -- never quite still
		local share = Lens.Egg + Lens.Push * tensionNow
		-- It looks up a little when the egg leaves the ground.
		local feet = body.Ground + UP * body.Lift * 0.5
		shoot(frame(feet, tall, size.X, back, angle, share, 0.02, Lens.Fov), Lens.Fov, dt, rate)
	end
	local stepClear: (() -> ())? = nil
	-- One frame of the egg being alive. slow: how fast time goes for the egg, not for
	-- the camera.
	local function live(dt: number, slow: number?)
		stepLater(dt)
		if stepClear then
			stepClear()
		end
		tensionNow += (tension - tensionNow) * ease(dt, 3)
		if stepHeart then
			stepHeart(dt)
		end
		local own = dt * (slow or 1)
		local k = ease(dt, 10)
		body.Rock += (EggMoves.RockMin + (EggMoves.RockMax - EggMoves.RockMin) * wild - body.Rock) * k
		body.Speed += (EggMoves.SpeedMin + (EggMoves.SpeedMax - EggMoves.SpeedMin) * wild - body.Speed) * k
		body.step(own)
		dress.step(own)
		if cracks then
			cracks.step(own)
		end
		frameEgg(dt, 9)
		sky.step(dt)
	end
	-- The egg comes back down: dust, stones, a thud.
	local function slam(strength: number)
		local ground = body.Ground
		body.hit(EggMoves.Squash * math.min(0.5 + strength * 0.2, 1.3))
		VFX.shock(floorAt(ground), tone, 12 + strength * 2, 0.45, 0.7)
		VFX.burst(ground + UP * 0.6, show.Earth:Lerp(WHITE, 0.6), some(Amounts.SlamDust + strength * 2), 18, 2.4, "Smoke")
		VFX.shards(ground + UP, { show.Earth, show.Earth:Lerp(WHITE, 0.3) }, some(Amounts.SlamChunks + strength), 26, 0.7, {
			Material = Enum.Material.SmoothPlastic, Spread = Vector3.new(size.X, 0, size.Z),
		})
	end

	-- 1. IT LANDS: a frozen beat, squashed flat, then it wobbles upright.
	local landing = show.Landing
	VFX.burst(landing + UP, show.Earth:Lerp(WHITE, 0.6), some(Amounts.LandDust), 30, 4, "Smoke")
	VFX.shock(floorAt(landing), WHITE, 28, 0.55, 0.9)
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
	during(Timing.Settle, function(dt)
		live(dt)
	end)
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
				if not theme then
					setSky(stage, step.Name, 1)
				end
				sky.setSky(step.Name)
				sky.setColor(tone)
				light.Color, light.Brightness, light.Range = tone, (0.6 + index * 0.12) * shine, math.min(24 + index * 4, 56)
				local spot = egg.Position
				VFX.burst(spot, tone, some(Amounts.ClimbSparks + index * 4), 20 + index * 2, 1.1 + index * 0.08)
				VFX.streaks(spot, tone, some(Amounts.ClimbStreaks + index * 3), 40 + index * 6, 1.4)
				VFX.shock(floorAt(spot), tone, 9 + index * 1.5, 0.45, 0.6) -- on the ground: around the egg it would look like a bar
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
	during(Timing.ClimbEnd, function(dt)
		live(dt)
	end)

	-- LIGHTNING. A strike is a flash, big or small, so they all share one clock, and
	-- it runs on real time: clicking can't make them come faster. They are silent: the
	-- whole hatch has three lightning sounds, and Audio picks them by rank.
	local lastStrike = -10
	local function mayStrike(): boolean
		local now = os.clock()
		if isCalm() or now - lastStrike < Config.Flash.StrikeGap then
			return false
		end
		lastStrike = now
		return true
	end
	-- One bolt beside or behind the egg or the creature, never in front. side: -1 left to 1 right.
	local struckAt, halfWide = show.Nest, size.X / 2 -- what stands there now
	local function bolt(side: number, high: number)
		local way = math.atan2(-math.sin(angle), back * math.cos(angle)) + side * 1.4
		local far = halfWide + Lightning.Near + math.random() * (Lightning.Far - Lightning.Near)
		local spot = struckAt + Vector3.new(math.cos(way) * far, 0.3, math.sin(way) * far)
		spot = Vector3.new(spot.X, spot.Y, math.clamp(spot.Z, -70, 70)) -- not inside the canyon wall
		HatchPieces.bolt(spot, 70 + high, tone, math.floor(Lightning.Branches * math.min(amount * 1.4, 1) + 0.5))
		VFX.shock(floorAt(spot), tone, 9 + tall * 0.3, 0.35, 0.6)
		VFX.burst(spot, tone, some(8), 26, 1.4)
	end
	local function strike(high: number): boolean
		if not mayStrike() then
			return false
		end
		bolt(math.random() * 2 - 1, high)
		jolt(0.7)
		return true
	end
	-- A small arc over the shell.
	local function zap(): boolean
		if not mayStrike() then
			return false
		end
		local pair = ARCS[math.random(#ARCS)]
		HatchPieces.shellArc(egg, cracks, pair[1], pair[2], tone)
		return true
	end

	-- A creature wider than the lane is made ahead of time, to see what will stand in
	-- front of it.
	local finishClear: (() -> ())? = nil
	local share, fov = HatchCamera.creatureShare(show.Height), HatchCamera.creatureFov(show.Height)
	local widest = HatchCamera.widestAngle(HatchCamera.standOff(show.Height, show.Width, share, fov))
	local settled: number? = nil -- the angle it will be seen from
	-- A Mythical is also seen from the side and from behind, so its length counts too.
	local long = if theme then math.max(show.Front, show.Depth - show.Front) else 0
	if math.max(show.Width / 2, long) > HatchCamera.SAFE_Z - 5 then
		settled = -show.Side * math.min(widest * 0.6, 0.2) -- the way the camera is drifting
		local model = PetFactory.createPet(show.Pet)
		show.Model, show.SetSkin, show.Angle = model, PetFactory.getPainter(), settled
		model:PivotTo(CFrame.new(show.Home + UP * PetFactory.getHeight(show.Pet)) * CFrame.Angles(0, facingOf(show), 0))
		local eyes: { Vector3 } = {}
		for index = -1, 1 do -- it sways this far to both sides
			eyes[index + 2] = frame(show.Home, show.Height, show.Width, back, (settled :: number) + index * 0.1, share, 0.03, fov).Position
		end
		local nextClear = 1
		local steps, finishes = {}, {}
		steps[1], finishes[1] = HatchClear.new(model, eyes)
		if theme then
			-- And what stands in front of it on the way around: at the start, and side on.
			for _, s in { 0, 0.5 } do
				local shot, turn = HatchCamera.circle(show.Home, show.Height, show.Width, back, settled :: number, startSide(settled :: number), s, 0, fov)
				model:PivotTo(CFrame.new(show.Home + UP * PetFactory.getHeight(show.Pet)) * CFrame.Angles(0, facingOf(show) + turn, 0))
				local step, finish = HatchClear.new(model, { shot.Position })
				table.insert(steps, step)
				table.insert(finishes, finish)
			end
		end
		stepClear = function()
			if steps[nextClear] and not steps[nextClear]() then
				nextClear += 1
			end
		end
		finishClear = function()
			for _, finish in finishes do
				finish()
			end
		end
	end

	-- 3. IT CRACKS, in the colour of its rarity: first two small ones, then all around
	-- the egg. What the egg wears falls off where a crack runs through it.
	cracks = HatchCracks.new(egg, show.BiomeIndex, stage, toCamera(), amount > Amounts.LowQuality or isCalm())
	local shellColors = HatchCracks.colors(egg)
	local function shed()
		dress.shed(cracks.touches)
	end
	Audio.cue("CrackleSpread", rank)
	for index = 1, look.Cracks do
		local force = 1 + (index - 1) * Shake.CrackGrow
		local along = (index - 1) / math.max(look.Cracks - 1, 1)
		wild = 0.2 + 0.6 * index / look.Cracks
		tension = math.max(tension, 0.4 + 0.5 * index / look.Cracks)
		cracks.Light = 0.1 + 0.04 * index
		-- More cracks get further: 2 end at stage 2, 7 almost at stage 3.
		cracks.grow(1 + along * math.min(1 + (look.Cracks - 2) * 0.14, 1.7), tone, 7)
		after(0.14, shed)
		local spot = cracks.point((index - 1) % cracks.open() + 1)
		reveal.crack(index)
		Audio.cue("Crack", index)
		VFX.burst(spot, tone, some(Amounts.CrackSparks + index), 22, 0.9)
		VFX.shards(spot, shellColors, some(Amounts.CrackChunks + index * 0.5), 24, 0.5, { Material = Enum.Material.SmoothPlastic, Life = 1 })
		body.hit(-0.1 - 0.02 * index)
		jolt(Shake.Crack * force)
		kick(Lens.CrackPunch * math.min(force, 1.8))
		local arcs = 0
		during(Timing.CrackGaps[index] or 0.6, function(dt, _, time)
			if look.Glitch and index == look.Cracks and not isCalm() then
				body.Shift = if math.noise(time * 9, 3) > 0.2 then Vector3.new(0, 0, math.noise(time * 40, 5) * tall * 0.5) else Vector3.zero
			end
			live(dt)
			if index > 1 and arcs < look.Arcs and zap() then
				arcs += 1
			end
		end)
		body.Shift = Vector3.zero
	end

	-- 4. MYTHIC AND UP: the ground starts to split, stones float, the egg rises.
	local Split = Mythic.Split
	local setGround: any = nil
	if theme then
		setGround = HatchPieces.groundCracks(body.Ground, tall * 0.35, tall * 0.35 + Split.Reach, math.max(some(look.GroundCracks + Split.Arms), 5), tone, show.Earth, show.WallX + 8, stage, tall * 0.4, Split.Sections)
	end
	if look.Omen > 0 then
		local stones = Instance.new("Folder")
		stones.Name = "Stones"
		stones.Parent = stage
		local setStones = HatchPieces.floatingStones(body.Ground, size.X * 0.9, tall * 1.2, math.max(some(Amounts.Rocks), 3), show.Earth, stones)
		Audio.cue("Riser", real(look.Omen * 0.84))
		wild, tension = 0.3, 0.8
		cracks.Light = 0.4
		wander = 0.16
		local dropped, kicked = false, 0
		during(look.Omen, function(dt, s, time)
			if setGround then
				setGround(s * Split.Before, 0.25 * s)
			end
			if s < 0.84 then
				local up = math.min(s / 0.6, 1)
				body.Lift = tall * 0.42 * up * up * (3 - 2 * up)
				wild = 0.2 + 0.5 * s
				setStones(math.min(s / 0.7, 1), dt)
				if s > 0.2 then
					strike(tall)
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
					VFX.shock(floorAt(body.Ground), tone, 46, 0.7, 1.4)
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

	-- 5. THE LAST SHAKE: the cracks join up, and the kicks come harder and faster, up
	-- to white.
	cover.Parent = egg
	wild, tension = 1, 1
	local nextKick, struck, final = 0, 0, look.Final
	cracks.grow(3, tone, (3 - cracks.Level) / (final * 0.6))
	after(final * 0.35, shed)
	after(final * 0.65, shed)
	Audio.cue("Riser", real(final))
	local function whiten(left: number) -- seconds until the silent beat, below 0
		local last = math.clamp((left + Timing.WhiteOut) / Timing.WhiteOut, 0, 1)
		cover.FillTransparency = 1 - last * last * (if isCalm() then 0.3 else 0.75)
	end
	during(final, function(dt, s, time)
		cracks.Light = 0.3 + s * 0.6
		light.Brightness = (0.8 + s * 0.8) * shine
		body.Scale = 1 + s * s * EggMoves.Swell
		if time >= nextKick then
			nextKick = time + Shake.FinalEvery + (Shake.FinalLast - Shake.FinalEvery) * s
			jolt(Shake.Final * (0.4 + 0.6 * s))
			body.hit(-0.06)
		end
		if not theme then
			whiten(time - final)
		end
		live(dt)
		-- Not right before the burst, which is a flash itself.
		if final - time > Config.Flash.StrikeGap then
			if struck < look.Bolts and s >= struck / look.Bolts then
				struck += if strike(tall) then 1 else 0
			elseif look.Arcs > 0 then
				zap()
			end
		end
	end)

	-- Mythic and up: TIME SLOWS and the ground splits wide open, with light in it.
	local entrance: any = nil
	local stepCrust: ((number) -> ())? = nil
	if theme and setGround then
		local ground = body.Ground
		Audio.cue("GroundSplit")
		Audio.cue("Riser", real(Split.Time))
		jolt(Shake.Land)
		VFX.shock(floorAt(ground), tone, 40, 0.8, 1)
		stepCrust = HatchPieces.shellChunks(ground + UP * 0.6, Vector3.new(tall * 2, 0.6, tall * 2), { show.Earth, show.Earth:Lerp(BLACK, 0.35) }, some(Split.Rocks), tall * 0.17, 30, stage)
		wild, tension = 0.5, Split.Push
		during(Split.Time, function(dt, s, time)
			local slow = 1 + (Split.Slow - 1) * math.min(s * 6, 1)
			setGround(Split.Before + (1.05 - Split.Before) * math.min(s * 1.25, 1), 0.25 + 0.75 * s)
			if stepCrust then
				stepCrust(dt * slow)
			end
			if not isCalm() then
				HatchCamera.setGrey(Split.Grey * math.min(s * 5, 1))
			end
			whiten(time - Split.Time)
			live(dt, slow)
		end)
	end

	-- 6. THE SILENT BEAT: no sound, no movement at all.
	HatchCamera.setShake(0)
	dress.still()
	local hush = if theme then Mythic.Hush else Timing.Hush
	Audio.hush(real(hush))
	if theme then
		entrance = MythicEntrance.new(show, theme, stage, toCamera(), amount) -- while nothing moves, nobody sees the work
	end
	during(hush, hold)
	if theme then
		HatchCamera.setGrey(0)
	end

	-- 7. IT BURSTS: a flash, a ring, bolts all around, and one frozen blink in which the
	-- shell only just comes apart.
	local spot, middle = body.Ground, body.Ground + UP * (tall / 2)
	angle = settled or math.clamp(angle, -widest, widest)
	show.Angle = angle -- the creature faces the camera, wherever it drifted to
	table.clear(later)
	tone = show.Color
	-- Lighter again, so the creature shows.
	local lamp: BasePart? = nil
	if theme then
		setDarkSky(stage, theme.Glow, Mythic.Dusk)
		local holder = HatchProp(Vector3.one, WHITE, Enum.Material.SmoothPlastic)
		holder.Transparency = 1
		local front = Instance.new("PointLight")
		front.Range, front.Brightness = 60, Mythic.Lamp
		front.Parent = holder
		holder.CFrame = CFrame.new(show.Home + toCamera() * (show.Front + 12) + UP * show.Height * 0.6)
		holder.Parent = stage
		lamp = holder
	else
		setSky(stage, show.Pet.Tier, 0.6)
	end
	reveal.burst()
	if finishClear then
		finishClear() -- the flash hides the change
	end
	local stepShell = cracks.shatter(shellColors, 22 + tall * 2.6, tall * 0.04)
	local stepCrumbs = HatchPieces.shellChunks(middle, size, shellColors, some(look.Shells), tall * 0.1, 24 + tall * 3, stage)
	dress.scatter()
	after(1.7, dress.destroy)
	egg:Destroy()
	Audio.cue("Burst", rank)
	Audio.cue("CrackleBurst", rank)
	flash(look.Flash)
	VFX.shock(floorAt(spot), WHITE, 16 + tall * 1.5, 0.6, 0.5 + tall * 0.03) -- thin: the camera is close
	if look.Burst > 0 and not isCalm() then
		lastStrike = os.clock() -- together with the flash they are one
		for index = 1, look.Burst do
			bolt(if look.Burst > 1 then 2 * (index - 1) / (look.Burst - 1) - 1 else 0, tall)
		end
	end

	-- The creature is a glowing shape until it lands, and has its first size and no
	-- skin yet. Its own particles wait too, because they would give the skin away.
	local height = show.Height
	local sizes = info.Reveal.Sizes
	local function shareOf(name: string): number
		return GameConfig.getPetHeight({ Name = show.Pet.Name, Tier = show.Pet.Tier, Size = name }) / height
	end
	local creature = hatchCreature(show, spot, shareOf(sizes[1].Name), tall, look.Leap)
	local auras: { any } = {}
	for _, item in creature.Model:GetDescendants() do
		if (item:IsA("ParticleEmitter") or item:IsA("Light") or item:IsA("Beam") or item:IsA("Trail")) and (item :: any).Enabled then
			(item :: any).Enabled = false
			table.insert(auras, item)
		end
	end
	local painted, paintedAt = show.Pet.Mutation, 0
	local function paint(name: string)
		if painted ~= name then
			painted, paintedAt = name, os.clock()
			creature.SetSkin(name)
		end
	end
	paint("Normal")
	local shape = Instance.new("Highlight")
	shape.FillColor, shape.OutlineColor = tone:Lerp(WHITE, 0.55), WHITE
	shape.FillTransparency, shape.OutlineTransparency = 0, 0
	shape.DepthMode = Enum.HighlightDepthMode.Occluded
	shape.Parent = creature.Model

	local raise = 0.08 -- the creature stands above the words at the bottom
	local raiseNow = raise
	local circle: any = nil -- the camera's way around a Mythical: { Time, Shot, Cut }
	local function frameCreature(dt: number, along: number, orbit: number, rate: number)
		local tallNow, wideNow = height * creature.Size, show.Width * creature.Size
		local fov = HatchCamera.creatureFov(tallNow)
		raiseNow += (raise - raiseNow) * ease(dt, 4)
		-- The jump is part of the picture, so its head never leaves the screen.
		if circle and circle.Cut then
			circle.Cut = false
			HatchCamera.cutTo(circle.Shot, fov, dt)
		elseif circle then
			shoot(circle.Shot, fov, dt, rate)
		else
			shoot(frame(spot:Lerp(show.Home, along), tallNow + creature.Lift, wideNow, back, orbit, HatchCamera.creatureShare(tallNow), raiseNow, fov), fov, dt, rate)
		end
		-- The planets stay behind it, and so do the rays.
		sky.Far = math.clamp(HatchCamera.standOff(tallNow, wideNow, HatchCamera.creatureShare(tallNow), fov) + show.Depth * creature.Size + 60, 130, 420)
		sky.RayCenter = spot:Lerp(show.Home, along) + UP * (tallNow * 0.5 + creature.Lift) - (if circle then circle.Way else toCamera()) * (math.max(show.Depth, show.Width) * creature.Size * 0.6 + 1)
		if lamp then
			-- Between it and the camera, all the way around.
			lamp.CFrame = CFrame.new(show.Home + (if circle then circle.Way else toCamera()) * (math.max(show.Front, show.Width / 2) * creature.Size + 12) + UP * (tallNow * 0.6 + creature.Lift))
		end
		sky.RayReach = math.max(tallNow, 6) * Config.RayLength
		sky.step(dt)
	end

	during(Timing.BurstFreeze, hold)
	jolt(Shake.Burst)
	kick(-Lens.BurstPunch)
	if look.SlowMotion > 0 then
		-- The shell hangs around it while the camera glides past.
		during(look.SlowMotion, function(dt, s)
			local slow = 0.1 + 0.12 * s * s
			stepShell(dt * slow)
			stepCrumbs(dt * slow)
			if stepCrust then
				stepCrust(dt * slow)
			end
			dress.step(dt * slow)
			creature.step(dt * slow)
			if isCalm() then
				hold(dt)
			else
				HatchCamera.setGrey(0.55 * math.min(s * 6, (1 - s) * 5, 1))
				if not settled then
					angle = math.clamp(angle - show.Side * dt * 0.22, -widest, widest)
				end
				frameCreature(dt, 0, angle, 4)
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
	for ring = 1, look.Rings do
		after((ring - 1) * 0.11, function()
			VFX.shock(floorAt(spot), if ring % 2 == 0 then WHITE else tone, 16 + tall * 1.4 + ring * 8, 0.65, 0.5 + tall * 0.03)
		end)
	end
	-- Behind the creature, so the light draws its outline and not its face.
	local far = (show.Depth + show.Width) / 2 + math.max(height * look.Pillar, Config.Glow.Width) * 0.6
	local behind = show.Home - toCamera() * far
	if look.Pillar > 0 then
		VFX.pillar(behind, tone, math.clamp(height * look.Pillar, 5, 40), look.Leap + 0.9)
	end
	if look.Glow > 0 then
		HatchPieces.skyGlow(behind, tone, look.Glow, false)
	end
	if look.Glitch then
		VFX.glitch(1.1)
	end

	-- 8. THE CREATURE rises as a bright shape, lands hard, and its colours flood in.
	local shown, landedAt, storms, nextStorm = 0, -1, 0, 0.5
	local mostStorms = look.Storm
	sky.Rays = look.Rays * (if isCalm() then 0.6 else 1)
	-- Bolts keep their distance from it as it grows.
	local function widen(share: number)
		struckAt, halfWide = show.Home, math.max(show.Width, show.Depth) * share / 2
	end
	local function thud(share: number, strength: number)
		local high = height * share
		VFX.shock(floorAt(show.Home), tone, math.clamp(high * 1.3, 8, 80), 0.6, math.clamp(high * 0.08, 0.8, 4.5))
		VFX.burst(show.Home + UP * 0.6, show.Earth:Lerp(WHITE, 0.6), some(Amounts.CreatureDust), 16 + high * 0.8, 1.6 + math.min(high * 0.08, 5), "Smoke")
		jolt(strength * math.clamp(high / 30, 0.4, 2))
	end
	-- The earthquake some of them bring: a few soft jolts that die away.
	local function rumble()
		for index = 1, if entrance.Quake > 0 then 5 else 0 do
			after(index * 0.38, function()
				jolt(entrance.Quake * (1.1 - index * 0.18))
			end)
		end
	end
	-- One frame of the circle. The last one is exactly the usual shot, so it hands over
	-- without a jump, however fast the player hurries through it.
	local function goAround(dt: number)
		circle.Time += dt
		local s = math.min(circle.Time / Mythic.Circle.Time, 1)
		local fov = HatchCamera.creatureFov(height)
		circle.Shot, creature.Turn = HatchCamera.circle(show.Home, height, show.Width, back, angle + math.sin(shown * 0.4) * 0.1, circle.Side, s, raiseNow, fov)
		circle.Way = ((circle.Shot.Position - show.Home) * Vector3.new(1, 0, 1)).Unit
		if s >= 1 then
			circle, creature.Turn = nil, 0
		end
	end
	local function perform(dt: number)
		stepLater(dt)
		stepShell(dt)
		stepCrumbs(dt)
		if stepCrust then
			stepCrust(dt)
		end
		if circle then
			goAround(dt)
		end
		if entrance then
			entrance.step(dt, creature.Turn)
		end
		dress.step(dt)
		shown += dt
		creature.step(dt)
		if creature.Landed and landedAt < 0 then
			landedAt = shown
			widen(creature.Size)
			thud(creature.Size, Shake.Creature)
			kick(-2)
			Audio.cue("CreatureLand", rank)
			Audio.cue("Thunder", rank)
			if entrance then
				entrance.land()
				rumble()
			end
		end
		if landedAt >= 0 and shape.Parent then
			local s = (shown - landedAt) / Timing.Flood
			shape.FillTransparency, shape.OutlineTransparency = math.min(s, 1), math.min(s, 1)
			if s >= 1 then
				shape.Parent = nil
			end
		end
		frameCreature(dt, math.min(shown / look.Leap, 1), angle + math.sin(shown * 0.4) * 0.1, 7)
		if storms < mostStorms and shown > nextStorm and strike(height * creature.Size * 0.6) then
			storms += 1
			nextStorm = shown + 0.45 + math.random() * 0.6
		end
	end
	during(look.Leap, perform)
	if not creature.Landed then
		perform(0.001) -- rounding must never leave it hanging in the air
	end
	local pace = look.Pace
	during(Timing.Show * pace, perform)

	-- HOW BIG IS IT? It grows through every size it reached. Each one is bigger, so
	-- there is never a step back.
	reveal.askSize()
	Audio.cue("SizeUp", 1)
	during(Timing.AskSize * pace, perform)
	for index = 2, #sizes do
		local seconds = Timing.Grow * pace
		local share = shareOf(sizes[index].Name)
		reveal.showSize(index)
		Audio.cue("SizeUp", index)
		creature.grow(share, seconds * 0.6)
		widen(share)
		thud(share, Shake.Grow * (0.8 + index * 0.15))
		kick(-2)
		VFX.streaks(show.Home + UP * height * share * 0.5, GameConfig.findByName(GameConfig.Sizes, sizes[index].Name).Color, some(8 + index * 4), 30 + height * share, 1.6 + height * share * 0.03)
		during(seconds, perform)
	end
	creature.wake()

	-- WHICH SKIN? See HatchConfig.Timing for the order and why.
	reveal.askSkin()
	during(Timing.AskSkin * pace, perform)
	local skins: { string } = {}
	for _, item in GameConfig.Mutations do
		if item.Weight > 0 then
			table.insert(skins, item.Name)
		end
	end
	local own = show.Pet.Mutation
	local place = table.find(skins, own) or 1
	local ticks, ticked = look.Rounds * #skins + place - 1, 0
	local every = math.ceil(ticks / MOST_TICKS) -- with many skins only every second one ticks
	local function flick(name: string, seconds: number)
		ticked += 1
		reveal.showSkin(name, false)
		if (ticks - ticked) % every == 0 then
			Audio.cue("SkinTick", ticked / ticks)
		end
		-- A big creature changing colour is close to a flash. At normal speed one round
		-- is one change from light to dark; when hurried, most of them are skipped.
		local gap = if reveal.speed() > 1 then Config.Flash.StrikeGap else 0
		if not isCalm() and os.clock() - paintedAt >= gap then
			paint(name)
		end
		during(seconds, perform)
	end
	for _ = 1, look.Rounds do
		for _, name in skins do
			flick(name, Timing.SkinTick)
		end
	end
	for index = 1, place - 1 do
		flick(skins[index], (Timing.SkinSlow + Timing.SkinSlower * (index - 1)) * pace)
	end
	paint(own)
	for _, item in auras do
		item.Enabled = true
	end
	CreatureEffects.burst(creature.Model, true) -- its own effect shoots out of it, and stays
	reveal.showSkin(own, true)
	Audio.cue("SkinLock", place)
	local skinColor = GameConfig.findByName(GameConfig.Mutations, own).Color
	VFX.streaks(show.Home + UP * height * 0.5, skinColor, some(6 + place * 8), 30 + height, 1.6 + height * 0.03)
	VFX.shock(floorAt(show.Home), skinColor, math.clamp(height * 1.2, 8, 80), 0.6, math.clamp(height * 0.06, 0.8, 4))
	jolt(0.4 + place * 0.3)
	during(Timing.SkinLock * pace, perform)

	-- MYTHIC AND UP: the camera goes all the way around it, and the rest of what it
	-- brings breaks loose. The name comes before the circle is closed.
	if theme then
		reveal.hideWords()
		raise = 0
		circle = { Time = 0, Cut = true, Shot = CFrame.identity, Way = toCamera(), Side = startSide(angle) }
		entrance.rise()
		rumble()
		mostStorms, nextStorm = storms + entrance.Bolts, shown + 0.8
		Audio.cue("MythicCircle")
		VFX.shock(floorAt(show.Home), theme.Glow, math.clamp(height * 1.3, 8, 90), 0.9, math.clamp(height * 0.05, 0.8, 4))
		during(Mythic.Circle.Time * Mythic.Circle.NameAt, perform)
	end

	-- 9. THE PAYOFF: RevealUI slams the name in and counts the money up.
	raise = if theme then -Mythic.Name.Low else 0.03 -- the name needs the top of the screen
	reveal.showCreature()
	pose(creature.Model, "Signature", Timing.Signature / math.max(reveal.speed(), 1))
	if theme and theme.Tune then
		Audio.cue("MythicName", theme.Tune) -- its own tune, instead of the usual one
	else
		Audio.cue("Melody", rank)
	end
	if theme then
		after(Mythic.Name.Slam * 0.4, function() -- as the name hits
			jolt(Mythic.Name.Shake)
			kick(-3)
			if mayStrike() then
				flash(Mythic.Name.Flash) -- on the lightning's clock, so the two never add up
			end
		end)
	end
	local crown = show.Home + UP * (height * 0.75)
	local reach = math.max(height, 6)
	local function party(colors: { Color3 }, count: number, piece: number)
		-- From beside and above it, so the pieces rain past and not over its face.
		for side = -1, 1, 2 do
			local across = toCamera():Cross(UP) * side * (show.Width / 2 + reach * 0.25)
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

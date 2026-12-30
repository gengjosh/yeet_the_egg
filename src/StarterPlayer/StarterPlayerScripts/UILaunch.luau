--!strict
-- UILaunch: the launch bar, the YEET button and the flight readout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local INK, WHITE, BASE = Kit.INK, Kit.WHITE, Kit.BASE
local make, calm, steps, spring, punch, springFrom = Kit.make, Kit.calm, Kit.steps, Kit.spring, Kit.punch, Kit.springFrom
local round, outline, text, plain, button = Kit.round, Kit.outline, Kit.text, Kit.plain, Kit.button
local rgb = Color3.fromRGB
type Spring = Kit.Spring

return function(ui: any, screen: ScreenGui)
	-- LAUNCH BAR: a tall meter beside the character. It pops up while you hold,
	-- runs red to green, and ends in a rainbow overcharge cap.
	local Zones = GameConfig.Launch.Zones -- everything here is drawn from them
	local good, great, best, tip = Zones[1], Zones[2], Zones[3], Zones[4]
	local BAR_WIDTH, BAR_HEIGHT = 64, 306
	local meter = make("Frame", { Name = "Meter", Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 215, 0.5, -62), Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT), ZIndex = 10 }, screen)
	local meterSpring = spring(meter)
	local back = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK }, meter)
	round(back, 12)
	outline(back, 6)
	local rimStroke = back:FindFirstChildOfClass("UIStroke") :: UIStroke
	local bar = make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, meter)
	-- Its own frame: a gradient on the group would tint the bands too.
	local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar)
	round(bar, 12)
	-- Gradients run top to bottom, so a charge of c sits at 1 - c.
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(40, 225, 190)),
			ColorSequenceKeypoint.new(1 - best.From, rgb(50, 225, 150)),
			ColorSequenceKeypoint.new(1 - great.From, great.Color),
			ColorSequenceKeypoint.new(1 - great.From + 0.03, rgb(255, 215, 50)),
			ColorSequenceKeypoint.new(0.7, good.Color),
			ColorSequenceKeypoint.new(1, rgb(255, 70, 70)),
		}),
	}, fill)
	Kit.stripes(fill, INK, 0.2, 0, 62, true)
	local function band(from: number, to: number, color: Color3): Frame
		return make("Frame", { Position = UDim2.fromScale(0, 1 - to), Size = UDim2.fromScale(1, to - from), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 2 }, bar)
	end
	local cap = band(best.From, 1, WHITE)
	make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(190, 60, 255)), ColorSequenceKeypoint.new(0.3, rgb(255, 60, 90)),
			ColorSequenceKeypoint.new(0.5, rgb(255, 170, 40)), ColorSequenceKeypoint.new(0.7, rgb(240, 240, 60)),
			ColorSequenceKeypoint.new(1, rgb(60, 235, 120)),
		}),
	}, cap)
	band(best.From - 0.008, best.From + 0.008, INK)
	band(tip.From, 1, tip.Color)
	-- What the zones are worth, beside the middle of each.
	local function mark(at: number, caption: string, color: Color3): Spring
		local label = plain(meter, 24, { Text = caption, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 32, 1 - at, 0), Size = UDim2.fromOffset(190, 28), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color }, 4)
		return spring(label)
	end
	local marks: { [any]: Spring } = {}
	for index, zone in Zones do
		if zone.Label then
			local above = if zone.LetGo then nil else Zones[index + 1] -- the rainbow runs to the top
			marks[zone] = mark((zone.From + (if above then above.From else 1)) / 2, `{zone.Label} {zone.Multiplier}x`, zone.Color)
		end
	end
	local needle = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 32, 0, 20), BackgroundColor3 = WHITE, ZIndex = 5 }, meter)
	round(needle, 8)
	outline(needle, 5)
	local prompt = plain(meter, 32, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 20), Size = UDim2.fromOffset(240, 38) }, 5)
	local promptSpring = spring(prompt)
	-- On phones the YEET button is where the prompt would be, so it goes above the bar.
	function ui.placeLaunch(phone: boolean)
		prompt.AnchorPoint = Vector2.new(0.5, if phone then 1 else 0)
		prompt.Position = if phone then UDim2.new(0.5, 0, 0, -10) else UDim2.new(0.5, 0, 1, 20)
	end

	-- YEET BUTTON: gold, with a big egg popping out of its left side.
	local yeet, yeetLabel = button(screen, { Name = "YeetButton", Visible = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 24, 1, -72), Size = UDim2.fromOffset(372, 96) }, "YEET!", rgb(255, 160, 20))
	ui.YeetButton = yeet
	local face = yeet:FindFirstChild("Face") :: Frame
	Kit.stripes(face, WHITE, 0.14, 12, 45)
	yeetLabel.Position, yeetLabel.Size = UDim2.new(0, 104, 0, 12), UDim2.new(1, -206, 1, -24)
	local keyChip = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(80, 54), BackgroundColor3 = rgb(70, 42, 12), BackgroundTransparency = 0.15, ZIndex = 3 }, face)
	round(keyChip, 10)
	plain(keyChip, 15, { Text = "HOLD", Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 20), TextColor3 = rgb(255, 226, 150) })
	local keyText = plain(keyChip, 18, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 22) })
	local function showKey()
		local input = UserInputService.PreferredInput
		keyText.Text = if input == Enum.PreferredInput.Touch then "HERE" elseif input == Enum.PreferredInput.Gamepad then "R2" else "SPACE"
	end
	showKey()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showKey)
	local eggView = UIIcons.make("Egg", 146, { Position = UDim2.new(0, 38, 0.5, -10), ZIndex = 6 }, yeet, { Outline = 5 })
	local eggSpring = spring(eggView)

	-- The bar can linger after release, so it hides itself.
	local charge, lingerUntil, lastZone = 0, 0, nil :: any
	function ui.isCharging(): boolean
		return charge > 0
	end
	function ui.setLaunchVisible(visible: boolean)
		yeet.Visible = visible
		if not visible then
			ui.setCharge(0)
		end
	end
	-- Sparks fly off the marker as it nears overcharge. Pooled, never created live.
	local sparks: { any } = {}
	for index = 1, 16 do
		local dot = make("Frame", { Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Rotation = 45, ZIndex = 6 }, meter)
		sparks[index] = { Dot = dot, Age = 1, Life = 1, X = 0, Y = 0, VX = 0, VY = 0 }
	end
	local nextSpark = 0
	table.insert(steps, function(dt, now)
		if yeet.Visible then
			-- The egg idles with a lazy sway, then shakes harder as it charges.
			eggView.Rotation = if calm() then 0
				elseif charge > 0 then math.sin(now * 46) * (2 + charge * 9)
				else math.sin(now * 2.4) * 5
		end
		if meter.Visible and charge <= 0 and now > lingerUntil then
			meter.Visible = false
			for _, spark in sparks do
				spark.Age = spark.Life
				spark.Dot.Visible = false
			end
		end
		if not meter.Visible then
			return
		end
		local heat = math.clamp((charge - 0.62) / 0.38, 0, 1)
		local spawn = heat > 0 and not calm() and now >= nextSpark
		if spawn then
			nextSpark = now + 0.09 - heat * 0.065
		end
		for _, spark in sparks do
			if spark.Age < spark.Life then
				spark.Age += dt
				spark.VY += 620 * dt
				spark.X += spark.VX * dt
				spark.Y += spark.VY * dt
				local left = math.max(1 - spark.Age / spark.Life, 0)
				spark.Dot.Position = UDim2.fromOffset(spark.X, spark.Y)
				spark.Dot.Size = UDim2.fromOffset(4 + left * 10, 4 + left * 10)
				spark.Dot.BackgroundTransparency = 1 - left
				spark.Dot.Visible = left > 0
			elseif spawn then
				spawn = false
				local side = if math.random() < 0.5 then -1 else 1
				spark.Age, spark.Life = 0, 0.3 + math.random() * 0.3
				spark.X, spark.Y = BAR_WIDTH / 2 + side * 46, (1 - math.clamp(charge, 0, 1)) * BAR_HEIGHT
				spark.VX, spark.VY = side * math.random(60, 260), math.random(-260, -60)
				spark.Dot.BackgroundColor3 = rgb(255, 240, 130):Lerp(rgb(255, 80, 30), math.random())
			end
		end
	end)
	function ui.setCharge(amount: number)
		if amount <= 0 then
			if charge > 0 then
				-- Freeze on the release point for a moment, so you see where you hit.
				charge = 0
				lingerUntil = os.clock() + 0.45
				meter.Rotation = 0
				prompt.Text = ""
				punch(meterSpring, 0.12)
				punch(eggSpring, 0.3)
			end
			return
		end
		if charge <= 0 then
			meter.Visible = true
			lastZone = nil
			prompt.Text = ""
			springFrom(meterSpring, 0.3)
		end
		charge = amount
		needle.Position = UDim2.fromScale(0.5, 1 - math.clamp(amount, 0, 1))
		local zone = GameConfig.getLaunchZone(amount)
		local hot = zone.LetGo == true
		if zone ~= lastZone then
			lastZone = zone
			local message = if hot then "LET GO!" else "HOLD..."
			if message ~= prompt.Text then
				prompt.Text = message
				prompt.TextColor3 = if hot then zone.Color else WHITE
				springFrom(promptSpring, 0.5)
			end
			if marks[zone] then
				punch(marks[zone], 0.35)
			end
		end
		local pulse = if hot then 0.5 + 0.5 * math.sin(os.clock() * 13) else 0
		rimStroke.Color = INK:Lerp(rgb(255, 70, 30), if hot then 0.55 + pulse * 0.45 else 0)
		meter.Rotation = if hot and not calm() then math.sin(os.clock() * 55) * 1.6 else 0
	end

	-- FLIGHT READOUT (top)
	local distance = text(screen, { Name = "Distance", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(520, 92), Text = "0m" }, 6)
	local biomeName = text(screen, { Name = "Biome", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 98), Size = UDim2.fromOffset(420, 38) }, 4)
	local distanceSpring, biomeSpring = spring(distance), spring(biomeName)
	-- How far through this biome the egg is.
	local track = make("Frame", { Name = "BiomeTrack", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 142), Size = UDim2.fromOffset(300, 14), BackgroundColor3 = BASE }, screen)
	round(track, 7)
	outline(track, 3)
	local trackFill = make("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, track)
	round(trackFill, 7)
	local trackStart, trackEnd = 0, 1
	local nextMilestone, lastPunch, distanceGlow = 100, 0, 0
	local function milestoneAfter(meters: number): number
		local step = if meters < 500 then 100 elseif meters < 2000 then 250 elseif meters < 5000 then 500 else 1000
		return (math.floor(meters / step) + 1) * step
	end
	ui.Distance = distance
	function ui.hideFlight()
		distance.Visible, biomeName.Visible, track.Visible = false, false, false
	end
	function ui.setFlight(visible: boolean)
		distance.Visible = visible
		biomeName.Visible = visible
		track.Visible = visible
		ui.slideHud(visible)
		nextMilestone = 100
		distanceGlow = 0
		distance.TextColor3 = WHITE
	end
	function ui.setDistance(meters: number)
		distance.Text = GameConfig.commas(meters) .. "m"
		trackFill.Size = UDim2.fromScale(math.clamp((meters - trackStart) / (trackEnd - trackStart), 0, 1), 1)
		if meters >= nextMilestone then
			nextMilestone = milestoneAfter(meters)
			if os.clock() - lastPunch > 0.28 then -- early flight passes several a second
				lastPunch = os.clock()
				distanceGlow = 1
				punch(distanceSpring, 0.16)
			end
		end
	end
	table.insert(steps, function(dt)
		if distanceGlow > 0 then
			distanceGlow = math.max(distanceGlow - dt * 3, 0)
			distance.TextColor3 = WHITE:Lerp(rgb(255, 226, 60), distanceGlow)
		end
	end)
	function ui.setNewBest()
		distanceGlow = 0
		distance.TextColor3 = rgb(255, 226, 60)
		punch(distanceSpring, 0.45)
	end
	function ui.setBiome(biome: any)
		biomeName.Text = string.upper(biome.Name)
		biomeName.TextColor3 = biome.Glow
		trackFill.BackgroundColor3 = biome.Glow
		trackStart, trackEnd = biome.Start, math.min(biome.End or GameConfig.MaxDistance, GameConfig.MaxDistance)
		punch(distanceSpring, 0.35)
		springFrom(biomeSpring, 0.2)
	end
end

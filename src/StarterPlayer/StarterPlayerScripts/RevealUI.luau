--!strict
-- RevealUI: every word, number and sound of the luck roll and the egg reveal.
-- Flight and Hatch own the clock and the 3D scene and call these in order. Their
-- timing is in HatchConfig. Everything here moves on reveal.step, so it always keeps up with the camera.
-- See docs/AGENTS.md.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local HatchConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("HatchConfig"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes") :: any

local INK, WHITE = Kit.INK, Kit.WHITE
local make, calm, text, plain = Kit.make, Kit.calm, Kit.text, Kit.plain
local rgb = Color3.fromRGB
local player = Players.LocalPlayer
local DIE_TIME = GameConfig.Reveal.Timing.Die
local Timing, Words = HatchConfig.Timing, HatchConfig.Words

local BAR = 0.085 -- height of a cinema bar, as a share of the screen
local BAR_TIME = 0.3
local DIM = 0.4 -- how dark the world gets behind the die
local HURRY_TIME = 0.6 -- real seconds one click speeds the show up for
local CONTINUE_GUARD = 0.4 -- a press this soon after the show still meant "hurry"

local GREEN, MONEY = rgb(130, 255, 130), rgb(96, 240, 90)
-- One per die result, calm to loud. false = rainbow.
local DIE_COLORS: { Color3 | false } = { rgb(214, 218, 232), rgb(120, 235, 120), rgb(90, 190, 255), rgb(200, 120, 255), false, false }
local STAGE_COLORS = { rgb(240, 244, 255), rgb(116, 200, 255), rgb(196, 130, 255), rgb(255, 206, 70), rgb(255, 96, 130) }
-- Where things sit, on the 1280 x 720 layout.
local LUCK_HOME, LUCK_CORNER = UDim2.new(0.5, 0, 0, 38), UDim2.new(0, 176, 0, 34)
local TIMES_Y, DIE_Y = 142, 264
local CASH_HOME = UDim2.new(0.5, 0, 1, -202)
local ICONS = 10
local WORD_GAP = 36 -- between the mutation and the size

type Word = { Frame: Frame, Scale: UIScale, Back: TextLabel, Front: TextLabel, Gradient: UIGradient, Base: number }
type Job = { At: number, Time: number, Run: (s: number) -> () }

-- Luck to two decimals, without trailing zeros.
local function amount(value: number): string
	if value >= 1000 then
		return GameConfig.format(value)
	end
	return (string.gsub(string.format("%.2f", value), "%.?0+$", ""))
end

-- One decimal under 10: "1 in 1.4" means something, "1 in 1" doesn't.
local function oneIn(value: number): string
	return "1 in " .. (if value < 9.95 then GameConfig.format(value) else GameConfig.commas(value))
end

local function easeOut(s: number): number
	return 1 - (1 - s) * (1 - s)
end
-- Comes in huge, hits, squashes a little and settles at 1.
local function slam(s: number): number
	if calm() then
		return 1
	elseif s < 0.4 then
		local left = 1 - s / 0.4
		return 1 + 1.8 * left * left
	end
	local after = (s - 0.4) / 0.6
	return 1 - 0.14 * math.sin(after * math.pi) * (1 - after)
end
-- A quick swell that dies away.
local function swell(s: number, size: number): number
	return if calm() then 1 else 1 + size * (1 - s) * (1 - s)
end

-- THE DIE ----------------------------------------------------------------------
-- Turns that bring each face to the viewer (+Z). Opposite faces add up to 7.
local FACES = {
	CFrame.new(),
	CFrame.Angles(0, math.rad(-90), 0),
	CFrame.Angles(math.rad(90), 0, 0),
	CFrame.Angles(math.rad(-90), 0, 0),
	CFrame.Angles(0, math.rad(90), 0),
	CFrame.Angles(0, math.rad(180), 0),
}
local PIPS: { { { number } } } = {
	{ { 0, 0 } },
	{ { -1, 1 }, { 1, -1 } },
	{ { -1, 1 }, { 0, 0 }, { 1, -1 } },
	{ { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } },
	{ { -1, 1 }, { 1, 1 }, { 0, 0 }, { -1, -1 }, { 1, -1 } },
	{ { -1, 1 }, { 1, 1 }, { -1, 0 }, { 1, 0 }, { -1, -1 }, { 1, -1 } },
}
local DIE_TILT = CFrame.Angles(math.rad(20), math.rad(-22), 0)
local DIE_AXIS = Vector3.new(1, 0.7, 0.3).Unit
local DIE_LIGHT = Vector3.new(0.5, -1.2, -1)
local DIE_LENS = CFrame.new(0, 0, 13)

local function dieBody(parent: Instance)
	-- Three crossed blocks: a cube with stepped, toy-like edges.
	for _, size in { Vector3.new(2.2, 1.9, 1.9), Vector3.new(1.9, 2.2, 1.9), Vector3.new(1.9, 1.9, 2.2) } do
		make("Part", { Anchored = true, Material = Enum.Material.SmoothPlastic, Color = WHITE, Size = size, CFrame = CFrame.new() }, parent)
	end
end

-- Returns the frame and a function that turns the die. The die itself stays
-- put and the camera goes round it, so only the cameras change each frame.
local function makeDie(parent: Instance): (Frame, UIScale, (CFrame) -> ())
	local frame = make("Frame", { Name = "Die", Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(180, 180), ZIndex = 3 }, parent)
	local function viewport(share: number, z: number, tone: Color3): (ViewportFrame, Camera)
		local view = make("ViewportFrame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(share, share), ZIndex = z, ImageColor3 = tone, Ambient = rgb(165, 165, 190), LightColor = WHITE }, frame)
		local camera = make("Camera", { FieldOfView = 20, CFrame = DIE_LENS }, view)
		view.CurrentCamera = camera
		return view, camera
	end
	-- A slightly bigger black copy behind it makes the outline.
	local shadow, shadowCamera = viewport(1.13, 1, Color3.new())
	dieBody(shadow)
	local view, camera = viewport(1, 2, WHITE)
	dieBody(view)
	for number, spots in PIPS do
		local face = FACES[number]:Inverse()
		local wide = if number == 1 then 0.74 else 0.46
		for _, spot in spots do
			make("Part", {
				Anchored = true, Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic,
				Color = if number == 1 then rgb(255, 60, 90) else rgb(38, 34, 58), Size = Vector3.new(0.1, wide, wide),
				CFrame = face * CFrame.new(spot[1] * 0.55, spot[2] * 0.55, 1.1) * CFrame.Angles(0, math.rad(90), 0),
			}, view)
		end
	end
	local function turn(rotation: CFrame)
		local lens = rotation:Inverse() * DIE_LENS
		camera.CFrame, shadowCamera.CFrame = lens, lens
		view.LightDirection = rotation:VectorToObjectSpace(DIE_LIGHT)
	end
	return frame, make("UIScale", {}, frame), turn
end

return function(ui: any, screen: ScreenGui)
	local reveal = {}
	ui.reveal = reveal
	local info: any = nil

	-- CINEMA BARS: their own gui, so they reach the very edges of the screen.
	local cinema = make("ScreenGui", { Name = "YeetCinema", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = -1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, screen.Parent)
	local dim = make("Frame", { Name = "Dim", Visible = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, BorderSizePixel = 0 }, cinema)
	local function cinemaBar(name: string, y: number): Frame
		return make("Frame", { Name = name, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, BAR), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, ZIndex = 2 }, cinema)
	end
	local topBar, bottomBar = cinemaBar("Top", -BAR), cinemaBar("Bottom", 1)
	local prompt = text(bottomBar, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.6), Text = "" }, 2)
	local promptScale = make("UIScale", {}, prompt)
	local barTweens: { Tween } = {}
	local barsIn = 0

	-- WORDS: big lettering with a thick dark lip under it.
	local root = make("Frame", { Name = "Reveal", Visible = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 15 }, screen)
	local rootScale = make("UIScale", {}, root)
	-- Phones enlarge the UI for fingers; the show's words don't need that.
	function ui.fitReveal(enlarged: number)
		rootScale.Scale = 1 / enlarged
		root.Size = UDim2.fromScale(enlarged, enlarged)
	end
	local words: { Word } = {}
	local function makeWord(name: string, position: UDim2, width: number, base: number): Word
		-- Text can't be larger than 100, so Base scales it up from there.
		local frame = make("Frame", { Name = name, Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(width, 100), ZIndex = 4 }, root)
		-- UIScale leaves outlines alone, so small words need thinner ones.
		local thin = math.clamp(base, 0.45, 1)
		local back = text(frame, { Text = "", Position = UDim2.fromOffset(0, 5), TextColor3 = INK }, 9 * thin)
		local front = text(frame, { Text = "", ZIndex = 2 }, 6 * thin)
		local word: Word = { Frame = frame, Scale = make("UIScale", { Scale = base }, frame), Back = back, Front = front, Gradient = make("UIGradient", { Rotation = 90 }, front), Base = base }
		table.insert(words, word)
		return word
	end
	local function write(word: Word, message: string)
		word.Back.Text, word.Front.Text = message, message
	end
	local function paint(word: Word, color: Color3 | false)
		local gradient = word.Gradient
		if color then
			Kit.rainbowGradients[gradient] = nil
			gradient.Rotation, gradient.Offset = 90, Vector2.zero
			gradient.Color = ColorSequence.new(color:Lerp(WHITE, 0.45), color:Lerp(INK, 0.06))
		else
			gradient.Rotation, gradient.Offset = 0, Vector2.zero
			gradient.Color = Kit.RAINBOW
			Kit.rainbowGradients[gradient] = true
		end
	end
	local function setScale(word: Word, size: number)
		word.Scale.Scale = math.max(word.Base * size, 0.01)
	end

	local times = makeWord("Times", UDim2.new(0.5, 0, 0, TIMES_Y), 520, 1)
	local odds = makeWord("Odds", UDim2.new(0.5, 0, 0, 50), 900, 0.72)
	local label = makeWord("Label", UDim2.new(0.5, 0, 1, -165), 700, 1)
	local name = makeWord("PetName", UDim2.new(0.5, 0, 0, 44), 900, 0.95)
	local rarity = makeWord("Rarity", UDim2.new(0.5, 0, 0, 104), 700, 0.56)
	local final = makeWord("FinalOdds", UDim2.new(0.5, 0, 0, 145), 900, 0.42)
	local size = makeWord("Size", UDim2.new(0.5, 0, 1, -120), 600, 1)
	local mutation = makeWord("Mutation", UDim2.new(0.5, 0, 1, -120), 600, 1)
	local income = makeWord("Income", CASH_HOME, 700, 0.8)

	-- "Luck x1" between two clovers.
	local luckRow = make("Frame", { Name = "Luck", Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = LUCK_HOME, Size = UDim2.fromOffset(460, 60), ZIndex = 4 }, root)
	local luckScale = make("UIScale", {}, luckRow)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, luckRow)
	UIIcons.make("Luck", 54, { LayoutOrder = 1 }, luckRow)
	local luckText = plain(luckRow, 44, { Text = "", LayoutOrder = 2, Size = UDim2.fromOffset(0, 54), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = GREEN }, 5)
	UIIcons.make("Luck", 54, { LayoutOrder = 3 }, luckRow)

	local dieFrame, dieScale, turnDie = makeDie(root)

	-- Pooled cash that flies out of the $/s. No outlines: that is 12 copies each.
	local cash: { Frame } = {}
	for index = 1, ICONS do
		cash[index] = UIIcons.make("Cash", 62, { Name = "FlyingCash", Visible = false, Position = CASH_HOME, ZIndex = 5 }, root, { Outline = 0 })
	end

	-- SETTINGS. Middle of the right side: clear of the jump button and leaderboard.
	-- 90 high, so they are still 45 pixels on the smallest phone.
	local OFF, ON = rgb(128, 122, 156), rgb(70, 215, 50)
	local buttons: { TextButton } = {}
	local function settingButton(name: string, y: number, setting: string, words: { [boolean]: string })
		local item, caption = Kit.button(root, { Name = name, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, y), Size = UDim2.fromOffset(196, 90), ZIndex = 6 }, "", OFF)
		local function show()
			local on = player:GetAttribute(setting) == true
			caption.Text = words[on]
			Kit.tint(item, if on then ON else OFF)
		end
		show()
		player:GetAttributeChangedSignal(setting):Connect(show)
		item.Activated:Connect(function()
			Remotes.SetSetting:FireServer(setting, player:GetAttribute(setting) ~= true)
		end)
		table.insert(buttons, item)
	end
	settingButton("FastMode", -51, "FastReveal", { [true] = "FAST: ON", [false] = "FAST: OFF" })
	settingButton("ReduceEffects", 51, "ReduceEffects", { [true] = "LESS SHAKE\nAND FLASH: ON", [false] = "LESS SHAKE\nAND FLASH: OFF" })

	-- CLOCK: a list of small jobs, all run by reveal.step. Each gets 0 to 1 and
	-- always ends with exactly 1, in the order added, however long a frame was.
	-- A job must not add jobs.
	local clock, stepCount = 0, 0
	local jobs: { Job } = {}
	local muted = false
	local function play(at: number, seconds: number, run: (s: number) -> ())
		table.insert(jobs, { At = clock + at, Time = seconds, Run = run })
	end
	-- Jumps to the end of whatever is still moving, without its sounds.
	local function settle()
		muted = true
		for _, job in jobs do
			job.Run(1)
		end
		table.clear(jobs)
		muted = false
	end
	local function sound(kind: string, pitch: number, volume: number)
		if not muted then
			Audio.play(kind, pitch, volume)
		end
	end
	local function fanfare(rank: number)
		if not muted then
			Audio.fanfare(rank)
		end
	end
	-- Shows a word with a slam; onHit runs as it lands.
	local function slamWord(word: Word, at: number, seconds: number, onHit: () -> ())
		play(at, 0, function()
			word.Frame.Visible = true
		end)
		play(at, seconds, function(s)
			setScale(word, slam(s))
		end)
		play(at + (if calm() then 0 else seconds * 0.4), 0, onHit)
	end
	-- Counts a "1 in X" up through the zeros, so huge odds feel huge.
	local function climb(word: Word, at: number, seconds: number, from: number, to: number, pitch: number)
		from = math.clamp(from, 1, math.max(to, 1))
		write(word, oneIn(from))
		local ticked = 0
		play(at, seconds, function(s)
			local shown = if s >= 1 then to else from * (to / from) ^ easeOut(s)
			write(word, oneIn(shown))
			local step = math.floor(s * 7)
			if step > ticked and to > from then
				ticked = step
				sound("Tick", pitch + step * 0.07, 0.5)
			end
		end)
		play(at + seconds, 0.2, function(s)
			setScale(word, swell(s, 0.22))
		end)
	end

	-- PRESSES: a click, tap, Space or gamepad A hurries the show, and continues
	-- once it is over.
	local links: { RBXScriptConnection } = {}
	local held: { [any]: boolean } = {}
	local hurryUntil = 0
	local waitingSince: number? = nil
	local continued = false
	local function typing(): boolean
		local chat = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
		return UserInputService:GetFocusedTextBox() ~= nil or (chat ~= nil and chat.IsFocused)
	end
	local function onButton(position: Vector3): boolean
		for _, item in buttons do
			local corner, span, slack = item.AbsolutePosition, item.AbsoluteSize, 10
			if position.X >= corner.X - slack and position.X <= corner.X + span.X + slack
				and position.Y >= corner.Y - slack and position.Y <= corner.Y + span.Y + slack then
				return true
			end
		end
		return false
	end
	-- What to remember this press by, or nil if it isn't one of ours.
	local function pressKey(input: InputObject): any
		if input.UserInputType == Enum.UserInputType.Touch then
			return input
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			return input.UserInputType
		elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			return input.KeyCode
		end
		return nil
	end
	local function pressed(input: InputObject)
		local key = pressKey(input)
		if not key or GuiService.MenuIsOpen then
			return
		end
		if key == Enum.KeyCode.Space then
			if typing() then
				return
			end
		elseif key == Enum.KeyCode.ButtonA then
			local selected = GuiService.SelectedObject
			if selected and table.find(buttons, selected :: any) then
				return
			end
		elseif onButton(input.Position) then
			return
		end
		if waitingSince then
			continued = continued or os.clock() - waitingSince >= CONTINUE_GUARD
		else
			held[key] = true
			hurryUntil = os.clock() + HURRY_TIME
		end
	end
	local function listen()
		table.insert(links, UserInputService.InputBegan:Connect(pressed))
		table.insert(links, UserInputService.InputEnded:Connect(function(input)
			local key = pressKey(input)
			if key then
				held[key] = nil
			end
		end))
		table.insert(links, UserInputService.WindowFocusReleased:Connect(function()
			table.clear(held)
		end))
	end
	local function setPrompt(action: string)
		local input = UserInputService.PreferredInput
		local verb = if input == Enum.PreferredInput.Touch then "TAP" elseif input == Enum.PreferredInput.Gamepad then "PRESS A" else "CLICK"
		prompt.Text = `{verb} TO {action}`
	end

	-- Puts everything away. Used before a show and after it.
	local function clear()
		table.clear(jobs)
		for _, link in links do
			link:Disconnect()
		end
		table.clear(links)
		table.clear(held)
		hurryUntil, waitingSince, continued = 0, nil, false
		for _, word in words do
			word.Frame.Visible = false
			Kit.rainbowGradients[word.Gradient] = nil
		end
		for _, icon in cash do
			icon.Visible = false
		end
		luckRow.Visible, dieFrame.Visible, dim.Visible, root.Visible = false, false, false, false
	end

	-- A new launch of our own. info is what the server sent; see docs/AGENTS.md.
	function reveal.begin(given: any)
		clear()
		info = given
		clock, barsIn = 0, 0
		for _, tween in barTweens do
			tween:Cancel()
		end
		table.clear(barTweens)
		root.Visible = true
		promptScale.Scale, prompt.TextTransparency = 0.8, 0.35
		setPrompt("SPEED UP")
		-- The top of the screen belongs to the luck roll until the egg flies.
		ui.slideHud(true)
		ui.hideFlight()
		ui.lowerCallouts(true)
		ui.holdBanners(true)
		listen()
	end

	function reveal.rollDie()
		if not info then
			return
		end
		settle()
		local luck, T = info.Luck, DIE_TIME
		local face = 1
		for index, side in GameConfig.LuckDie do
			if side.Multiplier == luck.Die then
				face = index
			end
		end
		luckText.Text = "Luck x" .. amount(luck.Base)
		luckText.TextColor3 = GREEN
		luckRow.Position, luckRow.Visible = LUCK_HOME, true
		dim.BackgroundTransparency, dim.Visible = 1, true
		play(0, T * 0.1, function(s)
			dim.BackgroundTransparency = 1 - DIM * s
			luckScale.Scale = swell(s, 0.5)
		end)

		-- It bounces in from the right and slows down onto the winning face.
		local spin = math.pi * 2 * (if calm() then 0.5 else 2.75)
		local facing, rolled = FACES[face], -1
		dieFrame.Visible = true
		play(0, T * 0.5, function(s)
			local along = easeOut(s)
			turnDie(DIE_TILT * CFrame.fromAxisAngle(DIE_AXIS, spin * (1 - along)) * facing)
			local x = if calm() then 0 else 330 * (1 - along)
			local hop = if calm() then 0 else math.abs(math.sin(along * math.pi * 3)) * 80 * (1 - along)
			dieFrame.Position = UDim2.new(0.5, x, 0, TIMES_Y + 20 - hop)
			dieScale.Scale = 0.4 + 0.6 * math.min(s * 5, 1)
			local quarter = math.floor(spin * along / (math.pi / 2))
			if quarter > rolled then
				rolled = quarter
				sound("Tick", 0.75 + s * 0.6, 0.8)
			end
		end)

		-- The multiplier slams on and the die drops out from under it.
		times.Base = 0.75 + 0.18 * face
		write(times, "x" .. luck.Die)
		paint(times, DIE_COLORS[face] or false)
		times.Frame.Rotation = 0
		times.Frame.Position = UDim2.new(0.5, 0, 0, TIMES_Y)
		play(T * 0.5, T * 0.07, function(s)
			dieFrame.Position = UDim2.new(0.5, 0, 0, TIMES_Y + 20 + (DIE_Y - TIMES_Y - 20) * easeOut(s))
			dieScale.Scale = 1 - 0.4 * s
			luckText.Text = "Luck"
		end)
		slamWord(times, T * 0.5, T * 0.13, function()
			sound("Land", 0.9 + face * 0.1, 0.5 + face * 0.08)
			if face >= 3 then
				sound("Boom", 1.7 - face * 0.12, 0.2 + face * 0.13)
				fanfare(face)
			end
		end)
		if face >= 4 and not calm() then
			play(T * 0.6, T * 0.14, function(s)
				times.Frame.Rotation = math.sin(s * math.pi * 6) * face * (1 - s)
			end)
		end

		-- It jumps up into the luck, which becomes the total.
		play(T * 0.75, T * 0.07, function(s)
			setScale(times, 1 - 0.75 * s)
			times.Frame.Position = UDim2.new(0.5, 0, 0, TIMES_Y + (LUCK_HOME.Y.Offset - TIMES_Y) * s * s)
			dieScale.Scale = math.max(0.6 * (1 - s), 0.01)
			if s >= 1 then
				times.Frame.Visible, dieFrame.Visible = false, false
			end
		end)
		play(T * 0.82, 0, function()
			luckText.Text = "Luck x" .. amount(luck.Total)
			luckText.TextColor3 = if face >= 5 then rgb(255, 214, 60) elseif face >= 3 then rgb(150, 225, 255) else GREEN
			sound("Tick", 1.2 + face * 0.1, 0.7 + face * 0.05)
		end)
		play(T * 0.82, T * 0.08, function(s)
			luckScale.Scale = swell(s, 0.08 + face * 0.08)
		end)
		-- Out of the way: the egg is about to fly, and the distance goes up top.
		play(T * 0.92, T * 0.07, function(s)
			luckRow.Position = LUCK_HOME:Lerp(LUCK_CORNER, easeOut(s))
			luckScale.Scale = 1 - 0.25 * s
			dim.BackgroundTransparency = 1 - DIM * (1 - s)
			if s >= 1 then
				dim.Visible = false
			end
		end)
		play(T * 0.99, 0, function()
			ui.lowerCallouts(false)
			ui.setDistance(0)
			ui.setFlight(true)
		end)
	end

	function reveal.showStage(index: number)
		local stage = info and info.Stages[index]
		if not stage then
			return
		end
		settle()
		ui.hideFlight()
		local T = Timing.Stage
		local color = STAGE_COLORS[math.min(index, #STAGE_COLORS)]
		local before = if index > 1 then info.Stages[index - 1].OneIn else 1
		odds.Frame.Visible = true
		paint(odds, color)
		setScale(odds, 1)
		climb(odds, 0, T * 0.5, before, stage.OneIn, 0.8 + index * 0.12)

		label.Frame.Visible = false
		label.Base = 1 + 0.14 * index
		label.Frame.Rotation = if index % 2 == 0 then -3 else 3
		write(label, stage.Label)
		paint(label, color)
		sound("Whoosh", 0.8 + index * 0.15, 0.3 + index * 0.1)
		-- The word hits in the same moment as the egg slams down.
		local hitAt, slamFor = T * Timing.StageHit, T * 0.4
		local function hit()
			sound("Boom", 0.9 + index * 0.17, 0.25 + index * 0.15)
			sound("Land", 0.9 + index * 0.15, 0.4 + index * 0.12)
		end
		if stage.Label ~= "" then
			slamWord(label, math.max(hitAt - (if calm() then 0 else slamFor * 0.4), 0), slamFor, hit)
		else
			play(hitAt, 0, hit)
		end
	end

	-- One crack in the shell: the odds jump. Hatch makes the noise.
	function reveal.crack(index: number)
		if not info then
			return
		end
		settle()
		ui.hideFlight()
		label.Frame.Visible = false
		play(0, 0.25, function(s)
			setScale(odds, swell(s, 0.1 + 0.03 * index))
		end)
	end

	-- The egg is open: its rarity slams on while the creature is in the air.
	function reveal.burst()
		if not info then
			return
		end
		settle()
		local tierName = info.Pet.Tier
		local rank: number = GameConfig.Tiers[tierName].Rank
		odds.Frame.Visible = false
		label.Base = 1.1 + 0.06 * rank
		label.Frame.Rotation = 0
		write(label, string.upper(tierName))
		paint(label, if tierName == "Secret" then false else GameConfig.Tiers[tierName].Color)
		slamWord(label, 0, 0.36, function()
			fanfare(rank)
		end)
		if rank >= 4 and not calm() then
			play(0.2, 0.4, function(s)
				label.Frame.Rotation = math.sin(s * math.pi * 7) * (rank - 2) * (1 - s)
			end)
		end
	end

	-- The creature has landed: name, rarity, odds, size and what it earns.
	function reveal.showCreature()
		if not info then
			return
		end
		settle()
		ui.hideFlight()
		local pet = info.Pet
		local tier = GameConfig.Tiers[pet.Tier]
		local rank: number = tier.Rank
		local tone: Color3 | false = if pet.Tier == "Secret" then false else tier.Color
		local T: number = HatchConfig.Rarities[pet.Tier].Payoff
		local slamFor = T * Words.Slam
		label.Frame.Visible, odds.Frame.Visible, luckRow.Visible = false, false, false

		-- NAME
		write(name, string.upper(pet.Name))
		paint(name, if rank >= 5 then tone else WHITE)
		slamWord(name, T * Words.Name, math.max(slamFor, 0.3), function()
			sound("Boom", 1.25 - rank * 0.07, 0.45 + rank * 0.08)
			sound("Land", 1.2, 0.9)
		end)

		-- RARITY
		write(rarity, pet.Tier)
		paint(rarity, tone)
		slamWord(rarity, T * Words.Rarity, slamFor, function()
			sound("Land", 1.5, 0.7)
			fanfare(rank + 1)
		end)

		-- FINAL ODDS, up from the last stage's
		local last = info.Stages[#info.Stages]
		paint(final, WHITE)
		setScale(final, 1)
		play(T * Words.Odds, 0, function()
			final.Frame.Visible = true
		end)
		-- Pet.OneIn is rounded, so it can be a hair under the last stage. Never go down.
		local reached = if last then last.OneIn else 1
		climb(final, T * Words.Odds, T * 0.12, reached, math.max(pet.OneIn, reached), 1.1)

		-- SIZE AND MUTATION, side by side when it has both
		local sizeLabel = if last then last.Label else ""
		local mutated = pet.Mutation ~= "Normal"
		local sizeX, mutationX = 0, 0
		if mutated and sizeLabel ~= "" then
			-- The pair is centred as one line.
			local sizeWide, mutationWide = ui.textWidth(sizeLabel, 100), ui.textWidth(string.upper(pet.Mutation), 100)
			sizeX, mutationX = (mutationWide + WORD_GAP) / 2, -(sizeWide + WORD_GAP) / 2
		end
		if sizeLabel ~= "" then
			size.Frame.Position = UDim2.new(0.5, sizeX, 1, -120)
			write(size, sizeLabel)
			paint(size, STAGE_COLORS[math.min(#info.Stages, #STAGE_COLORS)])
			slamWord(size, T * Words.Size, slamFor, function()
				sound("Land", 0.8, 0.9)
				sound("Boom", 1.6 - #info.Stages * 0.12, 0.2 + #info.Stages * 0.1)
			end)
		end
		if mutated then
			mutation.Frame.Position = UDim2.new(0.5, mutationX, 1, -120)
			write(mutation, string.upper(pet.Mutation))
			paint(mutation, GameConfig.findByName(GameConfig.Mutations, pet.Mutation).Color:Lerp(WHITE, 0.2))
			slamWord(mutation, T * Words.Mutation, slamFor, function()
				sound("Whoosh", 1.7, 0.8)
				sound("Splat", 1.6, 0.6)
			end)
		end

		-- $/s counts up with ticks that climb, then cash flies out of it
		local from, span = T * Words.Count, T * Words.CountFor
		local ticks, ticked = 7 + rank, 0
		local function perSecond(value: number)
			write(income, `+{GameConfig.format(value)}/s`)
		end
		perSecond(0)
		paint(income, MONEY)
		play(from, 0, function()
			income.Frame.Visible = true
		end)
		play(from, span, function(s)
			local value = info.Income * s
			perSecond(if s < 1 and info.Income >= 20 then math.floor(value) else value)
			-- It grows and bumps with every tick.
			setScale(income, if s < 1 then (0.8 + 0.2 * s) * swell(s * ticks % 1, 0.12) else 1)
			local step = math.floor(s * ticks)
			if step > ticked then
				ticked = step
				sound("Tick", 0.8 + 1.4 * s, 0.6 + 0.4 * s)
			end
		end)
		play(from + span, T * 0.08, function(s)
			setScale(income, swell(s, 0.3 + rank * 0.05))
		end)
		play(from + span, 0, function()
			sound("Land", 1.7, 0.6 + rank * 0.07)
			sound("Boom", 1.7, 0.3 + rank * 0.05)
			sound("Tick", 2.4, 1)
			fanfare(2 + rank)
		end)
		local count = math.min(3 + rank, ICONS)
		for index = 1, count do
			local icon = cash[index]
			local angle = index * 2.4 -- spreads any number of them evenly
			local farX, high = math.cos(angle) * 420, 90 + 70 * (index % 3)
			play(from + span, 0.75, function(s)
				icon.Visible = s < 1 and not calm()
				-- Up and out, then down off the screen.
				icon.Position = CASH_HOME + UDim2.fromOffset(farX * easeOut(s), -4 * high * s * (1 - s) + 260 * s * s)
				icon.Rotation = s * (if index % 2 == 0 then 260 else -260)
			end)
		end
	end

	-- Yields until the player clicks, taps or presses a button, or a while.
	-- Only a new press counts: one that is still down from hurrying doesn't.
	function reveal.waitForContinue()
		if not info then
			return
		end
		waitingSince, continued = os.clock(), false
		table.clear(held)
		prompt.TextTransparency = 0
		setPrompt("CONTINUE")
		local waited = 0
		while info and not continued and waited < Timing.AutoContinue do
			-- Flight is waiting for us, so the clock is ours unless it still steps.
			local before = stepCount
			local dt = RunService.RenderStepped:Wait()
			waited += dt
			if stepCount == before then
				reveal.step(dt)
			end
			if not calm() then
				local pulse = 0.5 + 0.5 * math.sin(waited * 5)
				promptScale.Scale = 1 + 0.1 * pulse
				prompt.TextTransparency = 0.35 * (1 - pulse)
			end
		end
		if continued then
			Audio.play("Tick", 1.4, 0.8)
		end
	end

	-- The show is over, or it broke halfway. Hides everything.
	function reveal.finish()
		info = nil
		ui.slideHud(false)
		ui.hideFlight()
		clear()
		prompt.Text = ""
		-- Nobody steps us after this, so the bars leave on a tween.
		local slide = TweenInfo.new(if calm() then 0 else 0.25)
		barTweens = {
			TweenService:Create(topBar, slide, { Position = UDim2.fromScale(0, -BAR) }),
			TweenService:Create(bottomBar, slide, { Position = UDim2.fromScale(0, 1) }),
		}
		for _, tween in barTweens do
			tween:Play()
		end
		ui.lowerCallouts(false)
		ui.holdBanners(false)
	end

	-- How fast the show runs right now: 1, faster in fast mode or while clicking.
	function reveal.speed(): number
		if waitingSince then
			return 1
		elseif next(held) ~= nil or os.clock() < hurryUntil then
			return GameConfig.Reveal.ClickSpeed
		end
		return if player:GetAttribute("FastReveal") then GameConfig.Reveal.FastSpeed else 1
	end

	-- Called every frame of our own launch with the already sped up time.
	function reveal.step(dt: number)
		if not info then
			return
		end
		stepCount += 1
		clock += dt
		if barsIn < 1 then
			barsIn = if calm() then 1 else math.min(barsIn + dt / BAR_TIME, 1)
			local shown = BAR * easeOut(barsIn)
			topBar.Position = UDim2.fromScale(0, shown - BAR)
			bottomBar.Position = UDim2.fromScale(0, 1 - shown)
		end
		muted = dt > 0.5 -- after a freeze, don't play everything we missed at once
		local kept, total = 0, #jobs
		for index = 1, total do
			local job = jobs[index]
			local s = if clock < job.At then -1 elseif job.Time <= 0 then 1 else math.min((clock - job.At) / job.Time, 1)
			if s >= 0 then
				job.Run(s)
			end
			if s < 1 then
				kept += 1
				jobs[kept] = job
			end
		end
		for index = total, kept + 1, -1 do
			jobs[index] = nil
		end
		muted = false
	end
end

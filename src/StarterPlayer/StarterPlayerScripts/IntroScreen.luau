--!strict
-- IntroScreen: what the intro draws on the screen: loading screen, black bars, names, logo and
-- the Skip button. IntroLogo builds the logo; IntroSound hears the same events.
-- Everything follows from the time that step() is given, so there is nothing to undo after a jump.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("IntroConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local Logo = require(script.Parent:WaitForChild("IntroLogo"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local make, INK, WHITE = Kit.make, Kit.INK, Kit.WHITE
local rgb = Color3.fromRGB
local MIDDLE = Vector2.new(0.5, 0.5)
local Events = Config.Events

-- TUNING. Sizes are for a screen 720 high and shrink with it.
local BAR = 0.125 -- height of each black bar, as a share of the screen
local OPEN = 0.5 -- seconds in which the bars slide away
-- The logo: how much of the screen it may fill, and where its middle is.
local LOAD_LOGO = { Width = 0.86, Height = 0.46, Y = 0.42 }
local END_LOGO = { Width = 0.8, Height = 0.33, Y = 0.19 } -- above the four heads, over the upper bar
local SKY_LIFT = 0.35 -- seconds in which the loading sky slides up off the Meadow

-- The biome's name, small, in the left corner of the lower bar.
local PLACES = {
	rgb(156, 238, 98), rgb(66, 206, 98), rgb(255, 190, 64), rgb(178, 230, 255), rgb(255, 120, 210),
	rgb(196, 134, 255), rgb(255, 116, 52), rgb(64, 218, 224), rgb(255, 226, 128),
}
local RAINBOW = 5 -- this one gets all the colours
local PLACE = { Size = 44, Smallest = 24, In = 0.2, Out = 0.1 } -- text sizes, and seconds to slide in and out
-- The names of the creatures are in the lower bar, tinted like their owner.
local NAME_SIZE, TAG_SIZE = 82, 30
local TINTS = { rgb(255, 150, 90), rgb(90, 225, 215), rgb(214, 160, 255), rgb(120, 170, 255) } -- in the order of IntroConfig.Creatures
local NAME_SECONDS = 0.96
local SLAM, FROM, LEAVE, FADE = 0.13, 2.3, 0.1, 0.2 -- FADE: in and out with the calm setting

local SKIP_MIN = 44 -- pixels; a finger needs that much

local IntroScreen = {}
IntroScreen.onSkip = function() end

-- Built in steps, so that no single frame gets slow: 1 a plain sky, 2 the loading screen, 3 the rest.
local gui: ScreenGui? = nil
local safe: ScreenGui -- what must stay clear of notches
local built, calls = 0, 0
local calm = false
local cover: Frame
local loadingText: TextLabel
local clouds: { { Frame: Frame, X: number, Y: number, Speed: number, Scale: UIScale, Size: number } } = {}
local ground: Frame
local egg: Frame, eggScale: UIScale, shadow: Frame
local rail: Frame, railScale: UIScale, fill: Frame, percent: TextLabel
local top: Frame, bottom: Frame
type Word = { Root: any, Scale: UIScale, Fit: number, Text: string }
local place: any, placeText: TextLabel, placeBrick: Frame, placePaint: UIGradient
local placeIndex, placeSize = 0, 0
local placeAt = UDim2.new()
local names: { { Word: Word, Tag: Frame, TagScale: UIScale } } = {}
local logo: any = nil
local skip: TextButton, skipScale: UIScale, skipFace: Frame, skipText: TextLabel
local skipSince: number? = nil

local laid = Vector2.zero
local unit = 1 -- of the sizes above, in pixels
local shown = 0 -- of the progress bar
local lastLoad, liftSince = 0, nil :: number?

-- PIECES -----------------------------------------------------------------------------
local function border(item: Instance, pixels: number, height: number)
	-- Strokes that are a share of their owner shrink and grow with it.
	make("UIStroke", { Color = INK, Thickness = pixels / height, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, item)
end
local function label(parent: Instance, text: string, size: number, color: Color3, zIndex: number, stroke: number?): TextLabel
	local made = make("TextLabel", {
		BackgroundTransparency = 1, FontFace = Kit.FONT, Text = text, TextSize = size, TextColor3 = color,
		AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = zIndex,
	}, parent)
	if stroke then
		make("UIStroke", { Color = INK, Thickness = stroke, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize }, made)
	end
	return made
end

-- A thick, shiny word: outline and side below, the coloured face on top.
local function newWord(parent: Instance, text: string, light: Color3, color: Color3, zIndex: number): Word
	-- No TextSize can be over 100, so words are made at 100 and scaled. There is room around them
	-- because a canvas group cuts off what sticks out.
	local size = UDim2.fromOffset(Logo.textWidth(text, 100) + 100, 140)
	local root = make(if calm then "CanvasGroup" else "Frame", { BackgroundTransparency = 1, AnchorPoint = MIDDLE, Size = size, Visible = false, ZIndex = zIndex }, nil)
	local labels = {
		label(root, text, 100, INK, 1, 0.075), label(root, text, 100, INK, 1, 0.075),
		label(root, text, 100, color:Lerp(INK, 0.45), 2), label(root, text, 100, WHITE, 3),
	}
	labels[2].Position, labels[3].Position = UDim2.fromScale(0.5, 0.545), UDim2.fromScale(0.5, 0.54)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, light), ColorSequenceKeypoint.new(0.46, light:Lerp(color, 0.4)),
		ColorSequenceKeypoint.new(0.47, color), ColorSequenceKeypoint.new(1, color:Lerp(INK, 0.1)),
	}) }, labels[4])
	local word: Word = { Root = root, Scale = make("UIScale", {}, root), Fit = 1, Text = text }
	root.Parent = parent
	return word
end
-- pixels: the text size wanted. widest: it shrinks to stay narrower than this.
local function fitWord(word: Word, pixels: number, widest: number, at: UDim2)
	word.Fit = math.min(pixels / 100, widest / Logo.textWidth(word.Text, 100))
	word.Root.Position = at
end
-- age: seconds since it came. lasts: seconds until it is gone.
local function poseWord(word: Word, age: number, lasts: number): boolean
	local visible = age >= 0 and age < lasts
	word.Root.Visible = visible
	if visible then
		if calm then
			word.Scale.Scale = word.Fit
			word.Root.GroupTransparency = 1 - math.clamp(math.min(age, lasts - age) / FADE, 0, 1)
		else
			local leave = math.clamp((age - lasts + LEAVE) / LEAVE, 0, 1)
			word.Scale.Scale = math.max(word.Fit * (Logo.slam(age, SLAM, FROM) + 0.05 * age) * (1 - leave * leave), 0.01)
		end
	end
	return visible
end

-- BUILDING ---------------------------------------------------------------------------
-- 1: everybody who joins sees this for a moment, so it is only a sky.
local function buildPlain()
	local parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	calm = Kit.calm()
	local made = make("ScreenGui", { Name = "YeetIntro", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50 }, nil)
	cover = make("Frame", { Name = "Sky", BackgroundColor3 = WHITE, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 10, Active = true }, made)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(44, 142, 240), rgb(166, 226, 255)) }, cover)
	loadingText = label(cover, "LOADING", 40, WHITE, 5, 0.09)
	loadingText.Position = UDim2.fromScale(0.5, 0.5)
	made.Parent = parent
	gui = made
	built = 1
end

-- A cloud of bricks with studs on top: x, y, width, height of each brick.
local BRICKS = { { 0, 46, 250, 44 }, { 34, 10, 120, 46 }, { 128, 24, 84, 40 }, { -46, 62, 90, 28 }, { 226, 58, 70, 32 } }
local CLOUDS = { { 0.08, 0.16, 1.15, 0.011 }, { 0.4, 0.09, 0.7, 0.007 }, { 0.72, 0.2, 1.3, 0.013 }, { 0.93, 0.42, 0.8, 0.009 }, { 0.2, 0.44, 0.75, 0.008 } }
local GROUND, SQUARES = 0.24, 16 -- height of the lawn, and its squares from left to right

-- 2: the loading screen.
local function buildLoading()
	built = 2
	for _, row in CLOUDS do
		local cloud = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(250, 90), ZIndex = 1 }, nil)
		local scale = make("UIScale", {}, cloud)
		for index, brick in BRICKS do
			for stud = 0, brick[3] // 34 - 1 do
				local step = brick[3] / (brick[3] // 34)
				local cap = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(brick[1] + (stud + 0.5) * step, brick[2] - 7), Size = UDim2.fromOffset(20, 14), BackgroundColor3 = rgb(236, 246, 255), BorderSizePixel = 0, ZIndex = if index == 1 then 1 else 0 }, cloud)
				Kit.round(cap, 3)
			end
			local block = make("Frame", { Position = UDim2.fromOffset(brick[1], brick[2]), Size = UDim2.fromOffset(brick[3], brick[4]), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2 }, cloud)
			Kit.round(block, 6)
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, rgb(196, 224, 250)) }, block)
		end
		cloud.Parent = cover
		table.insert(clouds, { Frame = cloud, X = row[1], Y = row[2], Scale = scale, Size = row[3], Speed = row[4] })
	end

	ground = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, GROUND), BackgroundColor3 = rgb(58, 176, 66), BorderSizePixel = 0, ZIndex = 2 }, cover)
	for index = 0, SQUARES - 1 do
		local light = index % 2 == 0
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((index + 0.5) / SQUARES, 0), Size = UDim2.new(0.5 / SQUARES, 0, 0.09, 0), BackgroundColor3 = if light then rgb(150, 236, 96) else rgb(120, 218, 84), BorderSizePixel = 0 }, ground)
		make("Frame", { Position = UDim2.fromScale(index / SQUARES, 0), Size = UDim2.fromScale(1 / SQUARES + 0.001, 0.3), BackgroundColor3 = if light then rgb(128, 224, 84) else rgb(98, 204, 74), BorderSizePixel = 0, ZIndex = 2 }, ground)
	end

	shadow = make("Frame", { AnchorPoint = MIDDLE, BackgroundColor3 = rgb(24, 92, 44), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 3 }, cover)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, shadow)
	egg = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(230, 230), ZIndex = 4 }, cover)
	eggScale = make("UIScale", {}, egg)
	UIIcons.make("Egg", 230, nil, egg, { Outline = 9 })

	-- The bar, in the style of the buttons.
	rail = make("Frame", { AnchorPoint = MIDDLE, Position = UDim2.fromScale(0.5, 0.9), Size = UDim2.fromOffset(620, 46), BackgroundColor3 = Kit.BASE, BorderSizePixel = 0, ZIndex = 5 }, cover)
	railScale = make("UIScale", {}, rail)
	Kit.round(rail, 14)
	border(rail, 6, 46)
	fill = make("Frame", { Position = UDim2.fromOffset(5, 5), Size = UDim2.new(0, 0, 1, -10), BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = true }, rail)
	Kit.round(fill, 10)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(255, 240, 110)), ColorSequenceKeypoint.new(0.46, rgb(255, 214, 60)),
		ColorSequenceKeypoint.new(0.47, rgb(255, 184, 20)), ColorSequenceKeypoint.new(1, rgb(250, 138, 14)),
	}) }, fill)
	percent = label(rail, "0%", 34, WHITE, 3, 0.1)
	loadingText.Parent = rail
	loadingText.TextSize = 38
	loadingText.Position = UDim2.new(0.5, 0, 0, -28)
end

-- 3: all that is seen after loading.
local function buildShow()
	built = 3
	local parent = gui :: ScreenGui
	local function bar(at: number): Frame
		return make("Frame", { Name = "Bar", BackgroundColor3 = Color3.new(), BorderSizePixel = 0, AnchorPoint = Vector2.new(0, at), Position = UDim2.fromScale(0, at), Size = UDim2.fromScale(1, BAR), Visible = false, ZIndex = 2 }, parent)
	end
	top, bottom = bar(0), bar(1)
	local pink = GameConfig.Tiers.Mythic.Color
	for index, creature in Config.Creatures do
		local word = newWord(parent, string.upper(creature.Name), WHITE, TINTS[index] or WHITE, 5)
		local tag = make("Frame", { AnchorPoint = MIDDLE, Size = UDim2.fromOffset(196, 34), BorderSizePixel = 0, Visible = false, ZIndex = 6 }, parent)
		Kit.round(tag, 9)
		Kit.shade(tag, pink)
		border(tag, 5, 34)
		label(tag, "MYTHICAL", TAG_SIZE, WHITE, 2, 0.1)
		names[index] = { Word = word, Tag = tag, TagScale = make("UIScale", {}, tag) }
	end
	logo = Logo.make(parent, calm)
	logo.Root.ZIndex = 12

	-- On a layer of its own that stays clear of notches and rounded corners.
	safe = make("ScreenGui", { Name = "YeetIntro", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 51 }, nil)
	local color = rgb(46, 150, 255)
	skip = make("TextButton", { Name = "Skip", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 1), BackgroundColor3 = color:Lerp(INK, 0.45), BorderSizePixel = 0, Visible = false }, safe)
	make("UICorner", { CornerRadius = UDim.new(0.24, 0) }, skip)
	border(skip, 4, 50)
	skipScale = make("UIScale", {}, skip)
	skipFace = make("Frame", { Size = UDim2.fromScale(1, 0.88), BorderSizePixel = 0, Active = false }, skip)
	make("UICorner", { CornerRadius = UDim.new(0.26, 0) }, skipFace)
	Kit.shade(skipFace, color)
	skipText = label(skipFace, "SKIP »", 30, WHITE, 2, 0.1)
	-- Pressing pushes the face down onto its lip, like every other button here.
	skip.MouseButton1Down:Connect(function()
		skipFace.Position = UDim2.fromScale(0, 0.1)
	end)
	skip.MouseLeave:Connect(function()
		skipFace.Position = UDim2.new()
	end)
	skip.Activated:Connect(function()
		IntroScreen.onSkip()
	end)

	place = make(if calm then "CanvasGroup" else "Frame", { Name = "Place", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Visible = false }, safe)
	placeBrick = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.54), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2 }, place)
	make("UICorner", { CornerRadius = UDim.new(0.2, 0) }, placeBrick)
	local stud = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.1), Size = UDim2.fromScale(0.5, 0.26), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, placeBrick)
	make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, stud)
	placeText = label(place, "", 40, WHITE, 1) -- on black: it needs no outline
	placeText.TextXAlignment = Enum.TextXAlignment.Left
	placePaint = make("UIGradient", {}, placeText)
	safe.Parent = parent.Parent
end

-- Everything that depends on the size of the screen. Only runs when that changes.
local function layout()
	local size = (gui :: ScreenGui).AbsoluteSize
	if size.X < 1 or (size == laid and built == 1) then
		return
	end
	laid = size
	unit = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.4, 3)
	if built >= 2 then
		for _, cloud in clouds do
			cloud.Scale.Scale = unit * cloud.Size
		end
		eggScale.Scale = unit
		railScale.Scale = math.max(unit, 0.6)
		shadow.Size = UDim2.fromOffset(170 * unit, 26 * unit)
	end
	if built >= 3 then
		local all, clear = GuiService:GetInsetArea(Enum.ScreenInsets.None), GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
		local bar = size.Y * BAR
		local high = math.max(SKIP_MIN, 50 * unit)
		local wide = high * 2.5
		skip.Size = UDim2.fromOffset(wide, high)
		skip.Position = UDim2.new(1, -math.max(14 * unit, 8), 1, -math.max((bar - high) / 2 - math.max(all.Max.Y - clear.Max.Y, 0), 2)) -- in the middle of the bar, if that is clear
		skipText.TextSize = high * 0.62
		placeSize = math.clamp(PLACE.Size * unit, PLACE.Smallest, 100)
		local block = placeSize * 0.5
		place.Size = UDim2.fromOffset(Logo.textWidth("SUNKEN KINGDOM", placeSize) + placeSize * 1.2, placeSize * 1.3)
		placeAt = UDim2.new(0, math.max(16 * unit, 10), 1, -math.max(bar / 2 - math.max(all.Max.Y - clear.Max.Y, 0), placeSize * 0.6))
		placeBrick.Size = UDim2.fromOffset(block, block)
		placeText.Position = UDim2.new(0.5, placeSize * 0.8, 0.5, 0)
		placeText.TextSize = placeSize
		-- Between two Skip buttons, so that a long name stays in the middle and clear of it.
		-- What a notch takes on the right counts too.
		local widest = size.X - 2 * (wide + 44 * unit + math.max(all.Max.X - clear.Max.X, 0))
		for _, name in names do
			fitWord(name.Word, math.min(NAME_SIZE * unit, bar * 0.86), widest, UDim2.new(0.5, 0, 1, -bar * 0.4))
			name.Tag.Position = UDim2.new(0.5, 0, 1, -bar)
		end
	end
end
local function build(upTo: number)
	local before = built
	if built < 1 then
		buildPlain()
	end
	if built < 2 and upTo >= 2 then
		buildLoading()
	end
	if built < 3 and upTo >= 3 then
		buildShow()
	end
	if built ~= before or (gui :: ScreenGui).AbsoluteSize ~= laid then
		layout()
	end
end

local function placeLogo(spot: any)
	logo.fit(laid.X * spot.Width, laid.Y * spot.Height)
	logo.Root.Position = UDim2.fromScale(0.5, spot.Y)
end

-- LOADING ----------------------------------------------------------------------------
-- The loading screen. share: 0 to 1. withLogo: the Meadow shows behind the logo.
-- Only someone who gets to see the intro makes it past the first call, the plain sky.
function IntroScreen.loading(share: number, withLogo: boolean)
	calls += 1
	build(if withLogo or calls > 4 then 3 elseif calls > 1 then 2 else 1)
	local now = os.clock()
	local dt = math.min(now - lastLoad, 0.1)
	lastLoad = now
	if not withLogo then
		liftSince = nil
		cover.Visible = true
		cover.Position = UDim2.new()
	else
		local since = now - (liftSince or now)
		liftSince = liftSince or now
		-- The sky slides up and away, and the logo lands on what was behind it.
		local s = math.clamp(since / SKY_LIFT, 0, 1)
		cover.Position = UDim2.fromScale(0, -s * s * 1.02)
		cover.Visible = s < 1
		top.Visible, bottom.Visible = true, true
		placeLogo(LOAD_LOGO)
		logo.pose(since - SKY_LIFT * 0.7, 0)
	end
	if built < 2 or not cover.Visible then
		return
	end
	-- Glides to the real number and never goes back.
	shown = if withLogo then 1 else math.max(shown, shown + (math.clamp(share, 0, 1) - shown) * (1 - math.exp(-dt * 7)))
	fill.Size = UDim2.new(shown, -10 * shown, 1, -10)
	percent.Text = math.floor(shown * 100 + 0.5) .. "%"
	for _, cloud in clouds do
		cloud.Frame.Position = UDim2.fromScale((cloud.X + now * cloud.Speed) % 1.3 - 0.2, cloud.Y)
	end
	-- The egg hops.
	local lift = if calm then 0 else math.abs(math.sin(now * 3.4)) * 46 * unit
	egg.Position = UDim2.new(0.5, 0, 1 - GROUND * 0.8, -lift)
	egg.Rotation = math.sin(now * 1.7) * 7
	shadow.Position = UDim2.fromScale(0.5, 1 - GROUND * 0.82)
	shadow.BackgroundTransparency = 0.45 + 0.3 * lift / (46 * unit)
end
function IntroScreen.loaded()
	if gui then
		build(3)
		cover.Visible = false
		logo.pose(-1, 1)
		top.Visible, bottom.Visible = true, true
	end
end

function IntroScreen.showSkip()
	if gui then
		build(3)
		skip.Visible = true
		skipSince = os.clock()
	end
end
function IntroScreen.hideSkip()
	if gui and built >= 3 then
		skip.Visible = false
	end
end

-- PLAYING ----------------------------------------------------------------------------
-- Nothing to remember: step() works everything out from the time.
function IntroScreen.event(_name: string, _index: number, _late: boolean) end

function IntroScreen.step(_dt: number, time: number)
	if not gui then
		return
	end
	build(3)
	local s = math.clamp((time - Events.Curtain) / OPEN, 0, 1)
	local bar = UDim2.fromScale(1, BAR * (1 - s * s * (3 - 2 * s)))
	top.Size, bottom.Size = bar, bar
	top.Visible, bottom.Visible = s < 1, s < 1

	-- Which biome the egg is in. Its name slides in from the edge, and out again for the next.
	local index, tour = 0, Config.Tour
	while tour[index + 1] and time >= tour[index + 1].Enter do
		index += 1
	end
	place.Visible = index > 0 and time < Events.Impact
	if place.Visible then
		if index ~= placeIndex then
			placeIndex = index
			placeText.Text = string.upper(tour[index].Biome)
			local color = PLACES[index] or WHITE
			placePaint.Color = if index == RAINBOW then Kit.RAINBOW else ColorSequence.new(color)
			placeBrick.BackgroundColor3 = color;
			(placeBrick:FindFirstChildOfClass("Frame") :: Frame).BackgroundColor3 = color:Lerp(WHITE, 0.35)
		end
		local age = time - tour[index].Enter
		local left = (if tour[index + 1] then tour[index + 1].Enter else Events.Impact) - time
		local s = math.clamp(math.min(age / PLACE.In, left / PLACE.Out), 0, 1)
		if calm then
			place.GroupTransparency = 1 - s
			place.Position = placeAt
		else
			place.Position = placeAt - UDim2.fromOffset((1 - s) ^ 2 * place.Size.X.Offset * 1.1, 0)
		end
	end
	for index, name in names do
		local age = time - Config.Creatures[index].Rise
		-- The last one stays until all four are seen together.
		local lasts = if index == #names then Events.Wide - Config.Creatures[index].Rise else NAME_SECONDS
		name.Tag.Visible = poseWord(name.Word, age, lasts) and (calm or age > 0.12)
		name.TagScale.Scale = math.max(math.max(unit, 0.55) * (if calm then 1 else Logo.back((age - 0.12) / 0.16)), 0.01)
	end

	if time >= Events.Logo and time < Events.Home then
		placeLogo(END_LOGO)
		logo.pose(time - Events.Logo, math.clamp((time - Events.LogoOut) / (Events.Home - Events.LogoOut), 0, 1))
	else
		logo.Root.Visible = false
	end
	if skipSince then
		skipScale.Scale = if calm then 1 else math.max(Logo.back((os.clock() - skipSince) / 0.2), 0.01)
	end
end

function IntroScreen.stop()
	if gui then
		gui:Destroy()
		if built >= 3 then
			safe:Destroy()
		end
	end
	gui, logo = nil, nil
	table.clear(clouds)
	table.clear(names)
	built, calls, shown, lastLoad, laid = 0, 0, 0, 0, Vector2.zero
	skipSince, liftSince, placeIndex = nil, nil, 0
end

return IntroScreen

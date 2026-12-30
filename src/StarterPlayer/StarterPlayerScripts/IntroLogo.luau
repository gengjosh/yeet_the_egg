--!strict
-- IntroLogo: the big YEET AN EGG FOR MYTHICS, built only from frames and letters. IntroScreen
-- shows it on the loading screen and over the four creatures.
--   IntroLogo.make(parent, calm) -> logo    logo.fit(width, height)   logo.pose(age, leaving)
-- pose follows from its two numbers alone, so the intro can jump to any moment.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local make, INK, WHITE = Kit.make, Kit.INK, Kit.WHITE
local rgb = Color3.fromRGB
local MIDDLE = Vector2.new(0.5, 0.5)

-- LOOK, in pixels of its own small canvas; fit() scales all of it up. (No TextSize can be over 100.)
local WIDTH, HEIGHT = 565, 130
local LINE_Y = 46 -- middle of the big letters
local BEND, LEAN = 8, 5 -- the row curves: outer letters are this much lower, and turned this many degrees
local DEPTH = 5.5 -- how thick the letters are
local BIG, SMALL = 98, 52 -- text sizes
local WORDS = {
	{ Text = "YEET", Size = BIG, X = 17, Drop = 0, Color = rgb(255, 184, 20), Light = rgb(255, 238, 96), Side = rgb(198, 84, 8) },
	{ Text = "AN", Size = SMALL, X = 241, Drop = 9, Color = rgb(206, 226, 255), Light = WHITE, Side = rgb(92, 112, 190) },
	{ Text = "EGG", Size = BIG, X = 310, Drop = 0, Color = rgb(64, 208, 66), Light = rgb(186, 255, 112), Side = rgb(14, 112, 56) },
}
local EGG = { Size = 88, X = 520, Y = 42, Turn = 16 }
local PLATE = { X = 260, Y = 104, Width = 250, Height = 39, Text = "FOR MYTHICS", TextSize = 34 }

-- MOTION, seconds
local SLAM, FROM = 0.15, 2.5 -- it flies in this fast, starting this many times too big
local PLATE_AT, EGG_AT, POP = 0.17, 0.24, 0.2
local HOP, HOP_GAP, HOP_TIME = 10, 0.035, 0.26 -- a wave through the letters after the slam
local FADE = 0.35 -- instead of all that, with the calm setting

local IntroLogo = {}

-- Montserrat Black: how wide each letter is, as a share of the letter size. (A TextSize is the
-- height of the whole line, 1.219 times the letter size.)
local LINE = 1.219
local WIDTHS: { [string]: number } = {
	[" "] = 0.3, A = 0.806, B = 0.773, C = 0.744, D = 0.826, E = 0.673, F = 0.644, G = 0.769, H = 0.804, I = 0.35, J = 0.574,
	K = 0.765, L = 0.617, M = 0.954, N = 0.804, O = 0.848, P = 0.743, Q = 0.848, R = 0.745, S = 0.657, T = 0.654, U = 0.784,
	V = 0.786, W = 1.206, X = 0.762, Y = 0.71, Z = 0.687,
}
function IntroLogo.textWidth(text: string, size: number): number
	local total = 0
	for index = 1, #text do
		total += WIDTHS[string.sub(text, index, index)] or 0.7
	end
	return total * size / LINE
end

-- 0 to 1 with a little too much on the way.
function IntroLogo.back(s: number): number
	s = math.clamp(s, 0, 1) - 1
	return 1 + 2.9 * s ^ 3 + 1.9 * s ^ 2
end
-- The size of something that slams onto the screen: huge, normal, then a short wobble.
function IntroLogo.slam(age: number, seconds: number, from: number): number
	if age < seconds then
		return from + (1 - from) * (math.max(age, 0) / seconds) ^ 2
	end
	local after = age - seconds
	return 1 - 0.09 * math.exp(-11 * after) * math.cos(34 * after)
end

local function letter(parent: Instance, text: string, size: number, color: Color3, y: number, stroke: number?): TextLabel
	local label = make("TextLabel", {
		BackgroundTransparency = 1, FontFace = Kit.FONT, Text = text, TextSize = size, TextColor3 = color,
		AnchorPoint = MIDDLE, Position = UDim2.new(0.5, 0, 0.5, y), Size = UDim2.fromScale(1, 1),
	}, parent)
	if stroke then
		make("UIStroke", { Color = color, Thickness = stroke, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize }, label)
	end
	return label
end

type Letter = { Holders: { Frame }, X: number, Y: number }

function IntroLogo.make(parent: Instance, calm: boolean): any
	-- A canvas group can fade as a whole; without fading a plain frame is cheaper and sharper.
	local root = make(if calm then "CanvasGroup" else "Frame", {
		Name = "Logo", BackgroundTransparency = 1, AnchorPoint = MIDDLE, Size = UDim2.fromOffset(WIDTH, HEIGHT), Visible = false,
	}, nil)
	local rootScale = make("UIScale", {}, root)

	-- Three sheets, so that no outline ever covers the letter next to it.
	local sheets: { Frame } = {}
	for index = 1, 3 do
		sheets[index] = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = index + 2 }, root)
	end
	local letters: { Letter } = {}
	for _, word in WORDS do
		local x = word.X
		for at = 1, #word.Text do
			local text = string.sub(word.Text, at, at)
			local wide = IntroLogo.textWidth(text, word.Size) - 1.5
			local middle = x + wide / 2
			x += wide
			local side = (middle - EGG.X / 2) / (EGG.X / 2)
			local item: Letter = { Holders = {}, X = middle, Y = LINE_Y + word.Drop + BEND * side * side }
			for index = 1, 3 do
				item.Holders[index] = make("Frame", {
					BackgroundTransparency = 1, AnchorPoint = MIDDLE, Position = UDim2.fromOffset(item.X, item.Y),
					Size = UDim2.fromOffset(word.Size, word.Size), Rotation = side * LEAN,
				}, sheets[index])
			end
			local depth = DEPTH * word.Size / BIG
			letter(item.Holders[1], text, word.Size, INK, 0, 0.082)
			letter(item.Holders[1], text, word.Size, INK, depth, 0.082)
			letter(item.Holders[2], text, word.Size, word.Side, depth)
			letter(item.Holders[2], text, word.Size, word.Side, depth / 2)
			local face = letter(item.Holders[3], text, word.Size, WHITE, 0)
			-- Light above, a hard edge, then the colour: a shiny toy.
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, word.Light), ColorSequenceKeypoint.new(0.46, word.Light:Lerp(word.Color, 0.35)),
				ColorSequenceKeypoint.new(0.47, word.Color), ColorSequenceKeypoint.new(1, word.Color:Lerp(word.Side, 0.25)),
			}) }, face)
			table.insert(letters, item)
		end
	end

	-- A brick in the colour of Mythicals, with studs along its top.
	local pink = GameConfig.Tiers.Mythic.Color
	local plate = make("Frame", { BackgroundTransparency = 1, AnchorPoint = MIDDLE, Position = UDim2.fromOffset(PLATE.X, PLATE.Y), Size = UDim2.fromOffset(PLATE.Width, PLATE.Height), ZIndex = 2 }, root)
	local plateScale = make("UIScale", {}, plate)
	for index = 0, 6 do
		local stud = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new((index + 0.5) / 7, 0, 0, -6), Size = UDim2.fromOffset(22, 13), BackgroundColor3 = pink:Lerp(WHITE, 0.35), BorderSizePixel = 0 }, plate)
		Kit.round(stud, 3)
		make("UIStroke", { Color = INK, Thickness = 3 / 13, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize }, stud)
	end
	local lip = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = pink:Lerp(INK, 0.45), BorderSizePixel = 0, ZIndex = 2 }, plate)
	Kit.round(lip, 7)
	make("UIStroke", { Color = INK, Thickness = 4 / PLATE.Height, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize }, lip)
	local face = make("Frame", { Size = UDim2.new(1, 0, 1, -5), BorderSizePixel = 0, ZIndex = 3 }, plate)
	Kit.round(face, 7)
	Kit.shade(face, pink)
	letter(face, PLATE.Text, PLATE.TextSize, INK, 2, 0.07)
	local words = letter(face, PLATE.Text, PLATE.TextSize, WHITE, 0, nil)
	words.ZIndex = 3
	make("UIStroke", { Color = INK, Thickness = 0.07, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize }, words)

	-- The egg, just yeeted: it leaves three streaks behind.
	local flying = make("Frame", { BackgroundTransparency = 1, AnchorPoint = MIDDLE, Position = UDim2.fromOffset(EGG.X, EGG.Y), Size = UDim2.fromOffset(EGG.Size, EGG.Size), ZIndex = 6 }, root)
	local eggScale = make("UIScale", {}, flying)
	for index, streak in { { -28, 30, 33 }, { -8, 43, 42 }, { 13, 39, 29 } } do
		local line = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, streak[1], 0.5, streak[2]), Size = UDim2.fromOffset(7, streak[3]), Rotation = 22, BackgroundColor3 = if index == 2 then WHITE else WORDS[1].Light, BorderSizePixel = 0 }, flying)
		Kit.round(line, 4)
		make("UIStroke", { Color = INK, Thickness = 2.5 / 7, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize }, line)
	end
	local egg = UIIcons.make("Egg", EGG.Size, { Rotation = EGG.Turn, ZIndex = 2 }, flying, { Outline = 4.5 })
	root.Parent = parent

	local fitted = 1
	local logo = { Root = root }
	-- As large as it can be within this many pixels.
	function logo.fit(width: number, height: number)
		fitted = math.min(width / WIDTH, height / HEIGHT)
	end
	-- age: seconds since it came. leaving: 0 to 1, how far it is gone again.
	function logo.pose(age: number, leaving: number)
		root.Visible = age >= 0 and leaving < 1
		if not root.Visible then
			return
		end
		if calm then
			root.GroupTransparency = 1 - math.clamp(age / FADE, 0, 1) * (1 - leaving)
			rootScale.Scale = fitted
			return
		end
		rootScale.Scale = math.max(fitted * IntroLogo.slam(age, SLAM, FROM) * (1 - leaving * leaving), 0.01)
		root.Rotation = -7 * (1 - math.clamp(age / SLAM, 0, 1))
		for index, item in letters do
			local s = math.clamp((age - SLAM - 0.06 - index * HOP_GAP) / HOP_TIME, 0, 1)
			local y = item.Y - math.sin(s * math.pi) * HOP
			for _, holder in item.Holders do
				holder.Position = UDim2.fromOffset(item.X, y)
			end
		end
		plateScale.Scale = math.max(IntroLogo.back((age - PLATE_AT) / POP), 0.01)
		plate.Visible = age > PLATE_AT
		-- The egg shoots up out of the word and keeps floating a little.
		local s = math.clamp((age - EGG_AT) / POP, 0, 1)
		flying.Visible = s > 0
		eggScale.Scale = math.max(IntroLogo.back(s), 0.01)
		flying.Position = UDim2.fromOffset(EGG.X - (1 - s) * 45, EGG.Y + (1 - s) * 45 + math.sin(age * 3.2) * 2 * s)
		egg.Rotation = EGG.Turn + math.sin(age * 2.6) * 4
	end
	return logo
end

return IntroLogo

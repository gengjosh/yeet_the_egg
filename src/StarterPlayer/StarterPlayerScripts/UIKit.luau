--!strict
-- UIKit: the look every screen shares. Heavy lettering, thick black outlines,
-- squared-off corners, bright gradients, chunky buttons and springy motion.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local rgb = Color3.fromRGB
local INK, WHITE = rgb(10, 8, 20), Color3.new(1, 1, 1)
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
-- Surfaces: the navy panels sit on, a lighter card on top, and quiet text.
local BASE, CARD, SOFT = rgb(38, 34, 74), rgb(58, 52, 108), rgb(214, 208, 242)

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 60, 120)), ColorSequenceKeypoint.new(0.25, rgb(255, 220, 60)),
	ColorSequenceKeypoint.new(0.5, rgb(60, 255, 140)), ColorSequenceKeypoint.new(0.75, rgb(60, 180, 255)),
	ColorSequenceKeypoint.new(1, rgb(230, 70, 255)),
})
local rainbowGradients: { [UIGradient]: boolean } = {}

local function make(className: string, props: any, parent: Instance?): any
	local item = Instance.new(className) :: any
	for key, value in props do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function calm(): boolean
	return GuiService.ReducedMotionEnabled or Players.LocalPlayer:GetAttribute("ReduceEffects") == true
end

-- One RenderStepped loop (in build) runs all of these.
local steps: { (dt: number, now: number) -> () } = {}

-- SPRINGS: punchy UIScales. They sleep once they settle.
export type Spring = { Scale: UIScale, X: number, V: number, Goal: number, Awake: boolean }
local springs: { Spring } = {}
local function spring(item: Instance): Spring
	local new: Spring = { Scale = make("UIScale", {}, item), X = 1, V = 0, Goal = 1, Awake = false }
	table.insert(springs, new)
	return new
end
local function punch(target: Spring, amount: number)
	if not calm() then
		target.X = math.max(target.X, 1 + amount)
		target.Awake = true
	end
end
local function springFrom(target: Spring, from: number)
	target.X, target.V, target.Awake = if calm() then target.Goal else from, 0, true
end
table.insert(steps, function(dt)
	dt = math.min(dt, 1 / 30)
	for _, item in springs do
		if item.Awake then
			item.V += ((item.Goal - item.X) * 420 - item.V * 20) * dt
			item.X += item.V * dt
			if math.abs(item.Goal - item.X) < 0.002 and math.abs(item.V) < 0.02 then
				item.X, item.V, item.Awake = item.Goal, 0, false
			end
			item.Scale.Scale = math.max(item.X, 0.01)
		end
	end
end)

-- SHINE: a soft white band that sweeps across every few seconds.
local shines: { { Gradient: UIGradient, Host: GuiObject, Period: number, Delay: number } } = {}
local function addShine(host: GuiObject, radius: number, period: number, zIndex: number?)
	local sheen = make("Frame", { Name = "Shine", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Active = false, ZIndex = zIndex or 1 }, nil)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, sheen)
	local gradient = make("UIGradient", {
		Rotation = 18, Offset = Vector2.new(-1, 0),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.38, 1), NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(0.62, 1), NumberSequenceKeypoint.new(1, 1),
		}),
	}, sheen)
	sheen.Parent = host
	table.insert(shines, { Gradient = gradient, Host = host, Period = period, Delay = #shines * 0.17 })
end
table.insert(steps, function(_, now)
	local still = calm()
	for _, item in shines do
		if item.Host.Visible then
			local t = ((now - item.Delay) % item.Period) / 0.9
			item.Gradient.Offset = Vector2.new(if still or t > 1 then -1 else t * 2 - 1, 0)
		end
	end
end)

-- UIScale doesn't resize strokes, so build() rescales these with the screen.
local strokes: { [UIStroke]: number } = setmetatable({}, { __mode = "k" }) :: any
local strokeScale = 1
local function addStroke(props: any, parent: Instance)
	local thickness = props.Thickness
	props.Thickness = thickness * strokeScale
	strokes[make("UIStroke", props, parent)] = thickness
end

local function round(item: GuiObject, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, item)
end

local function outline(item: GuiObject, thickness: number, color: Color3?)
	addStroke({ Thickness = thickness, Color = color or INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, item)
end

local function shade(item: GuiObject, color: Color3): UIGradient
	item.BackgroundColor3 = WHITE
	return make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(WHITE, 0.3), color:Lerp(Color3.new(), 0.08)) }, item)
end

local function text(parent: Instance, props: any, thickness: number?): TextLabel
	local label = make("TextLabel", {
		BackgroundTransparency = 1, FontFace = FONT, TextColor3 = WHITE, TextScaled = true, Size = UDim2.fromScale(1, 1),
	}, nil)
	for key, value in props do
		label[key] = value
	end
	addStroke({ Thickness = thickness or 3, Color = INK }, label)
	label.Parent = parent
	return label
end

-- Text at a fixed size, so neighbouring labels match.
local function plain(parent: Instance, size: number, props: any, thickness: number?): TextLabel
	props.TextScaled = false
	props.TextSize = size
	return text(parent, props, thickness or 2)
end

local function paintRarity(gradient: UIGradient, tierName: string)
	if GameConfig.Tiers[tierName].Rank == #GameConfig.TierOrder then
		gradient.Color = RAINBOW
		gradient.Rotation = 0
		rainbowGradients[gradient] = true
	else
		rainbowGradients[gradient] = nil
		local color = GameConfig.Tiers[tierName].Color
		gradient.Rotation = 90
		gradient.Offset = Vector2.zero
		gradient.Color = ColorSequence.new(color:Lerp(WHITE, 0.25), color:Lerp(Color3.new(), 0.16))
	end
end

-- Crisp diagonal stripes, like the launch bar's. The canvas group clips them to
-- the host's rounded shape.
local GAP = 34
local function stripes(host: GuiObject, color: Color3, opacity: number, radius: number, turn: number?, tall: boolean?)
	local clip = make("CanvasGroup", { Name = "Stripes", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Active = false }, nil)
	round(clip, radius)
	local length = if host.Size.X.Offset > 0 and not tall then host.Size.X.Offset elseif tall then 330 else 820
	for at = 0, length + 40, GAP do
		local position = if tall then UDim2.new(0.5, 0, 0, at) else UDim2.new(0, at, 0.5, 0)
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(12, 320), Rotation = turn or 30, BackgroundColor3 = color, BackgroundTransparency = 1 - opacity, BorderSizePixel = 0, Active = false }, clip)
	end
	clip.Parent = host
end

-- A thin light rim just inside the outline.
local function rim(host: GuiObject, radius: number, color: Color3?, transparency: number?)
	local edge = make("Frame", { Name = "Rim", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), Active = false }, host)
	round(edge, math.max(radius - 3, 0))
	addStroke({ Thickness = 2, Color = color or WHITE, Transparency = transparency or 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, edge)
end

-- Chunky buttons: a bright face on a darker lip. Pressing pushes the face down.
-- Put extra children on item.Face so they move with it.
local LIP, RADIUS = 6, 12
local faces: { [Instance]: UIGradient } = {}
local function tint(item: GuiObject, color: Color3)
	item.BackgroundColor3 = color:Lerp(INK, 0.42)
	faces[item].Color = ColorSequence.new(color:Lerp(WHITE, 0.2), color:Lerp(INK, 0.05))
end
local function button(parent: Instance?, props: any, caption: string, color: Color3): (TextButton, TextLabel)
	local item = make("TextButton", { Text = "", AutoButtonColor = false }, nil)
	for key, value in props do
		item[key] = value
	end
	round(item, RADIUS)
	outline(item, 4)
	local face = make("Frame", { Name = "Face", Size = UDim2.new(1, 0, 1, -LIP), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, item)
	round(face, RADIUS)
	faces[item] = make("UIGradient", { Rotation = 90 }, face)
	tint(item, color)
	rim(face, RADIUS)
	addShine(face, RADIUS, 4.2)
	local scale = make("UIScale", {}, item)
	local label = text(face, { Text = caption, Size = UDim2.new(1, -20, 1, -18), Position = UDim2.fromOffset(10, 9), Name = "Caption", ZIndex = 3 }, 4)
	local function pop(target: number, drop: number)
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = target }):Play()
		TweenService:Create(face, TweenInfo.new(0.07), { Position = UDim2.fromOffset(0, drop) }):Play()
	end
	item.MouseEnter:Connect(function() pop(1.05, 0) end)
	item.MouseLeave:Connect(function() pop(1, 0) end)
	item.MouseButton1Down:Connect(function() pop(0.97, LIP - 1) end)
	item.MouseButton1Up:Connect(function() pop(1.05, 0) end)
	item.Parent = parent
	return item, label
end

-- Called when the screen changes size.
local function setStrokeScale(scale: number)
	strokeScale = scale
	for stroke, thickness in strokes do
		stroke.Thickness = thickness * scale
	end
end

local function start()
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		for _, step in steps do
			step(dt, now)
		end
		if not calm() then
			for gradient in rainbowGradients do
				gradient.Rotation = (now * 90) % 360
				gradient.Offset = Vector2.new(math.noise(now * 3) * 0.3, 0)
			end
		end
	end)
end

return {
	INK = INK, WHITE = WHITE, FONT = FONT, BASE = BASE, CARD = CARD, SOFT = SOFT, RAINBOW = RAINBOW,
	rainbowGradients = rainbowGradients, steps = steps,
	make = make, calm = calm, spring = spring, punch = punch, springFrom = springFrom, addShine = addShine,
	addStroke = addStroke, round = round, outline = outline, shade = shade, text = text, plain = plain,
	stripes = stripes, rim = rim, button = button, tint = tint, paintRarity = paintRarity,
	setStrokeScale = setStrokeScale, start = start,
}

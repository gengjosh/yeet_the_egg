--!strict
-- UIReveal: callouts, toasts and the server banner. The egg reveal is in RevealUI.
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local INK, WHITE, FONT, BASE = Kit.INK, Kit.WHITE, Kit.FONT, Kit.BASE
local make, calm, steps, spring, springFrom = Kit.make, Kit.calm, Kit.steps, Kit.spring, Kit.springFrom
local addShine, addStroke, round, outline, shade = Kit.addShine, Kit.addStroke, Kit.round, Kit.outline, Kit.shade
local text, plain, stripes, rim, paintRarity = Kit.text, Kit.plain, Kit.stripes, Kit.rim, Kit.paintRarity
local rgb = Color3.fromRGB

return function(ui: any, screen: ScreenGui, _flashGui: ScreenGui)
	-- CALLOUT ("PERFECT!"): every letter pops in, then rides a wave.
	-- Outlines sit on their own layer so they never cover a neighbouring letter.
	local CALLOUT_SIZE, CALLOUT_WIDTH, LETTERS = 100, 760, 40
	local callout = make("Frame", { Name = "Callout", Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromOffset(CALLOUT_WIDTH, 120), ZIndex = 20 }, screen)
	local calloutBack = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, callout)
	local calloutFront = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, callout)
	local letters: { any } = {}
	for index = 1, LETTERS do
		local props = { Text = "", Visible = false, BackgroundTransparency = 1, FontFace = FONT, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(200, 200) }
		local back, front = make("TextLabel", props, calloutBack), make("TextLabel", props, calloutFront)
		back.TextColor3 = INK
		addStroke({ Thickness = 10, Color = INK }, back)
		letters[index] = {
			Back = back, Front = front, Stroke = back:FindFirstChildOfClass("UIStroke"), X = 0,
			BackScale = make("UIScale", {}, back), FrontScale = make("UIScale", {}, front),
		}
	end
	-- Letter widths at CALLOUT_SIZE. Measuring yields, so it happens once up front;
	-- a callout that beats it uses a close guess instead of waiting.
	local letterWidths: { [string]: number } = {}
	task.spawn(function()
		local function measure(sample: string): number?
			local params = Instance.new("GetTextBoundsParams")
			params.Text, params.Font, params.Size, params.Width = sample, FONT, CALLOUT_SIZE, 10000
			local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
			return if ok then bounds.X else nil
		end
		for code = 33, 126 do
			letterWidths[string.char(code)] = measure(string.char(code))
		end
		local spaced, tight = measure("n n"), measure("nn")
		if spaced and tight then
			letterWidths[" "] = spaced - tight
		end
	end)
	local function letterWidth(letter: string): number
		local width = letterWidths[letter]
		if width then
			return width
		elseif letter == " " then
			return 28
		elseif string.find(letter, "^[%.,!'|:;iIlj]$") then
			return 36
		end
		return if string.find(letter, "^[MWmw]$") then 98 else 72
	end
	local function textWidth(message: string, size: number): number
		local total = 0
		for _, code in utf8.codes(message) do
			total += letterWidth(utf8.char(code))
		end
		return total * size / CALLOUT_SIZE
	end
	ui.textWidth = textWidth -- RevealUI lines words up with it
	local calloutAt, calloutHold, calloutCount = 0, 0, 0
	-- The luck roll needs the middle of the screen, so callouts sit low during it.
	-- One already showing moves down too, but never jumps back up.
	local HOME, LOW = UDim2.fromScale(0.5, 0.34), UDim2.new(0.5, 0, 1, -130)
	local lowered = false
	-- Lower on phones, where the distance and biome name take up more height.
	function ui.placeCallout(phone: boolean)
		HOME = UDim2.fromScale(0.5, if phone then 0.5 else 0.34)
	end
	function ui.lowerCallouts(low: boolean)
		lowered = low
		if low then
			callout.Position = LOW
		end
	end
	function ui.callout(message: string, color: Color3, hold: number?)
		local characters, total = {}, 0
		for _, code in utf8.codes(message) do
			if #characters < LETTERS then
				local letter = utf8.char(code)
				table.insert(characters, letter)
				total += letterWidth(letter)
			end
		end
		local fitScale = math.min(1, CALLOUT_WIDTH / math.max(total, 1))
		local x = (CALLOUT_WIDTH - total * fitScale) / 2
		for index, letter in letters do
			local character = characters[index]
			letter.Back.Visible, letter.Front.Visible = false, false
			if character then
				local width = letterWidth(character) * fitScale
				letter.X = x + width / 2
				x += width
				for _, label in { letter.Back, letter.Front } do
					label.Text = character
					label.TextSize = CALLOUT_SIZE * fitScale
				end
				letter.Front.TextColor3 = color:Lerp(WHITE, if index % 2 == 0 then 0.22 else 0)
			end
		end
		calloutAt, calloutHold, calloutCount = os.clock(), hold or 0.8, #characters
		callout.Position = if lowered then LOW else HOME
		callout.Visible = true
	end
	table.insert(steps, function(_, now)
		if not callout.Visible then
			return
		end
		local age, still = now - calloutAt, calm()
		local fade = math.clamp((age - calloutHold) / 0.25, 0, 1)
		if fade >= 1 then
			callout.Visible = false
			return
		end
		local gap = math.min(0.028, 0.26 / math.max(calloutCount, 1))
		for index = 1, calloutCount do
			local letter = letters[index]
			local s = if still then 1 else math.clamp((age - index * gap) / 0.24, 0, 1)
			local shown = s > 0
			letter.Back.Visible, letter.Front.Visible = shown, shown
			if shown then
				local back = s - 1
				local size = math.max(1 + 3.2 * back ^ 3 + 2.2 * back ^ 2, 0.05) -- overshoots, then settles
				local y = if still then 60 else 60 + math.sin(age * 8 - index * 0.55) * 7 * s - fade * 40
				local turn = if still then 0 else (1 - s) * (if index % 2 == 0 then 35 else -35)
				letter.BackScale.Scale, letter.FrontScale.Scale = size, size
				letter.Back.Position, letter.Front.Position = UDim2.fromOffset(letter.X, y), UDim2.fromOffset(letter.X, y)
				letter.Back.Rotation, letter.Front.Rotation = turn, turn
				letter.Back.TextTransparency, letter.Front.TextTransparency = fade, fade
				letter.Stroke.Transparency = fade
			end
		end
	end)

	-- TOASTS
	local toastToken = 0
	local TOAST_WIDTH, TOAST_TEXT, TOAST_LEFT = 620, 22, 62
	local toast = make("Frame", { Name = "Toast", Visible = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -270), Size = UDim2.fromOffset(300, 48), BackgroundColor3 = BASE, ZIndex = 45 }, screen) -- above open panels
	round(toast, 11)
	outline(toast, 4)
	rim(toast, 11, WHITE, 0.75)
	-- A green tick or a red "!" on a coloured block.
	local function toastBlock(name: string, color: Color3): Frame
		local block = make("Frame", { Name = name, Size = UDim2.new(0, 48, 1, 0) }, toast)
		round(block, 11)
		outline(block, 4)
		shade(block, color)
		rim(block, 11)
		return block
	end
	local goodBlock, badBlock = toastBlock("Good", rgb(70, 215, 80)), toastBlock("Bad", rgb(255, 60, 70))
	for _, bar in { { 16.5, 27, 14, 45 }, { 28, 23.5, 25, -45 } } do
		round(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(bar[1], bar[2]), Size = UDim2.fromOffset(bar[3], 7), Rotation = bar[4], BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3 }, goodBlock), 3)
	end
	plain(badBlock, 32, { Text = "!", ZIndex = 3 }, 3)
	local toastText = plain(toast, TOAST_TEXT, { Position = UDim2.fromOffset(TOAST_LEFT, 0), Size = UDim2.new(1, -TOAST_LEFT, 1, 0), TextXAlignment = Enum.TextXAlignment.Left }, 3)
	local toastSpring = spring(toast)
	function ui.toast(message: string, good: boolean)
		toastToken += 1
		local token = toastToken
		-- Long messages shrink to stay on one line.
		local wide, room = textWidth(message, TOAST_TEXT), TOAST_WIDTH - TOAST_LEFT - 20
		local shrink = math.min(1, room / math.max(wide, 1))
		toastText.Text = message
		toastText.TextSize = math.floor(TOAST_TEXT * shrink)
		toast.Size = UDim2.fromOffset(TOAST_LEFT + math.ceil(wide * shrink) + 20, 48)
		goodBlock.Visible, badBlock.Visible = good, not good
		toast.Visible = true
		springFrom(toastSpring, 0.6)
		task.delay(2.6, function()
			if token == toastToken then
				toast.Visible = false
			end
		end)
	end

	-- SERVER BANNER
	local bannerToken = 0
	local banner = make("Frame", { Name = "Banner", Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -120), Size = UDim2.fromOffset(640, 80), BackgroundColor3 = WHITE, ZIndex = 30 }, screen)
	round(banner, 13)
	outline(banner, 6)
	local bannerGradient = make("UIGradient", {}, banner)
	stripes(banner, INK, 0.1, 13)
	rim(banner, 13, WHITE, 0.3)
	addShine(banner, 13, 1.7)
	UIIcons.make("Egg", 104, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 34, 0.5, 0), Rotation = -12, ZIndex = 3 }, banner)
	local bannerSpring = spring(banner)
	local bannerText = text(banner, { Size = UDim2.new(1, -112, 1, -20), Position = UDim2.fromOffset(92, 10), ZIndex = 4, TextWrapped = true }, 4)
	-- The offer card shares this spot, so it steps aside while a banner shows.
	local function hideOffer(hidden: boolean)
		if ui.setOfferHidden then
			ui.setOfferHidden(hidden)
		end
	end
	-- During our own reveal the top of the screen is taken: the newest banner waits.
	local held, waiting = false, nil :: { string }?
	function ui.holdBanners(hold: boolean)
		held = hold
		if hold and banner.Visible then
			bannerToken += 1
			banner.Visible = false
			hideOffer(false)
		end
		local missed = waiting
		if not hold and missed then
			waiting = nil
			ui.banner(missed[1], missed[2])
		end
	end
	function ui.banner(message: string, tierName: string)
		if held then
			waiting = { message, tierName }
			return
		end
		bannerToken += 1
		local token = bannerToken
		paintRarity(bannerGradient, tierName)
		bannerText.Text = message
		hideOffer(true)
		banner.Position = UDim2.new(0.5, 0, 0, -120)
		banner.Visible = true
		TweenService:Create(banner, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 12) }):Play()
		springFrom(bannerSpring, 0.5)
		task.delay(5, function()
			if token == bannerToken then
				TweenService:Create(banner, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -120) }):Play()
				task.wait(0.3)
				if token == bannerToken then
					banner.Visible = false
					hideOffer(false)
				end
			end
		end)
	end
end

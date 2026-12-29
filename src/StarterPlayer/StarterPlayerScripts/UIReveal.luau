--!strict
-- UIReveal: callouts, toasts, the hatch card and the server banner.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local INK, WHITE, FONT, BASE = Kit.INK, Kit.WHITE, Kit.FONT, Kit.BASE
local make, calm, steps, spring, punch, springFrom = Kit.make, Kit.calm, Kit.steps, Kit.spring, Kit.punch, Kit.springFrom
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
	local calloutAt, calloutHold, calloutCount = 0, 0, 0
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

	-- HATCH CARD
	-- The sunburst is 8 long bars crossing behind the card (Epic and up).
	local sunburst = make("Frame", { Name = "Sunburst", Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -168), Size = UDim2.fromOffset(1000, 1000), ZIndex = 0 }, screen)
	local sunburstSpring = spring(sunburst)
	local rays: { Frame } = {}
	for index = 1, 8 do
		local ray = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1000, 74), Rotation = index * 22.5, BorderSizePixel = 0 }, sunburst)
		make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) }) }, ray)
		rays[index] = ray
	end
	-- A bright banner in the rarity's colours; the odds sit on a dark strip along the bottom.
	-- Everything that springs is anchored at its centre, so it grows in place.
	local CARD_WIDTH, CARD_HEIGHT, NAME_Y = 560, 232, 54
	local card = make("Frame", { Name = "HatchCard", Visible = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT), BackgroundColor3 = WHITE }, screen)
	round(card, 14)
	outline(card, 6)
	local cardGradient = make("UIGradient", {}, card)
	stripes(card, INK, 0.1, 14)
	rim(card, 14, WHITE, 0.3)
	addShine(card, 14, 2.6)
	round(make("Frame", { Name = "Strip", Position = UDim2.fromOffset(9, 155), Size = UDim2.new(1, -18, 0, 68), BackgroundColor3 = INK, BackgroundTransparency = 0.3, BorderSizePixel = 0 }, card), 9)
	local cardSpring = spring(card)
	-- Magenta and cyan copies behind the name: the Secret tier's split colours.
	local ghosts = {}
	for index, color in { rgb(255, 0, 170), rgb(0, 255, 225) } do
		ghosts[index] = make("TextLabel", { Visible = false, BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, TextColor3 = color, TextTransparency = 0.25, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, NAME_Y), Size = UDim2.new(1, -48, 0, 46), ZIndex = 2 }, card)
	end
	local cardName = text(card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, NAME_Y), Size = UDim2.new(1, -48, 0, 46), ZIndex = 3 }, 6)
	local cardStats = make("Frame", { Name = "Stats", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 115), Size = UDim2.new(1, -24, 0, 56), ZIndex = 3 }, card)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 14), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, cardStats)
	-- Stat tiles: dark, with a glowing coloured rim.
	local stats = {}
	for index, icon in { "Star", "Egg", "Cash" } do
		local holder = make("Frame", { LayoutOrder = index, Size = UDim2.fromOffset(166, 56), BackgroundTransparency = 1 }, cardStats)
		local glow = make("Frame", { Position = UDim2.fromOffset(-5, -5), Size = UDim2.new(1, 10, 1, 10), BackgroundTransparency = 0.55, BorderSizePixel = 0 }, holder)
		round(glow, 14)
		local face = make("Frame", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 2 }, holder)
		round(face, 10)
		outline(face, 3)
		UIIcons.make(icon, 42, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 29, 0.5, 0), ZIndex = 2 }, face)
		local value = text(face, { Position = UDim2.fromOffset(56, 6), Size = UDim2.new(1, -64, 0, 26), ZIndex = 3 }, 3)
		local caption = text(face, { Position = UDim2.fromOffset(56, 34), Size = UDim2.new(1, -64, 0, 15), ZIndex = 3 }, 2)
		stats[index] = { Holder = holder, Glow = glow, Face = face, Edge = face:FindFirstChildOfClass("UIStroke"), Value = value, Caption = caption }
	end
	local function setStat(index: number, value: string?, caption: string, color: Color3)
		local stat = stats[index]
		stat.Holder.Visible = value ~= nil
		stat.Value.Text, stat.Caption.Text = value or "", string.upper(caption)
		stat.Glow.BackgroundColor3 = color
		stat.Edge.Color = color:Lerp(WHITE, 0.25)
		stat.Face.BackgroundColor3 = color:Lerp(INK, 0.68)
	end
	local cardOdds = text(card, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 189), Size = UDim2.new(1, -48, 0, 54), TextColor3 = rgb(255, 214, 50), ZIndex = 3 }, 6)
	-- The rarity tag hangs off the top edge at a tilt.
	local cardTier = make("Frame", { Name = "Tier", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(234, 46), Rotation = -3, BackgroundColor3 = WHITE, ZIndex = 5 }, card)
	round(cardTier, 11)
	outline(cardTier, 5)
	local tierGradient = make("UIGradient", {}, cardTier)
	rim(cardTier, 11, WHITE, 0.3)
	local tierText = text(cardTier, { Position = UDim2.fromOffset(14, 7), Size = UDim2.new(1, -28, 1, -14), ZIndex = 3 }, 4)
	local cardLines = {}
	for index, label in { cardTier, cardName, cardStats, cardOdds } :: { any } do
		cardLines[index] = { Label = label, Spring = spring(label), At = ({ 0.05, 0.18, 0.36, 0.52 })[index], Shown = false }
	end
	local GLYPHS = { "#", "%", "&", "?", "0", "1", "_", "/" }
	local ROLL_START, ROLL_TIME = 0.52, 0.75
	local hatch: any = nil -- what the card is showing, or nil
	local function hideCard()
		card.Visible = false
		sunburst.Visible = false
	end
	function ui.showHatch(pet: any)
		-- Clear the top of the screen so the banner never covers the new pet.
		ui.hideFlight()
		local tier = GameConfig.Tiers[pet.Tier]
		local secret = pet.Tier == "Secret"
		paintRarity(cardGradient, pet.Tier)
		paintRarity(tierGradient, pet.Tier)
		tierText.Text = string.upper(pet.Tier)
		cardName.Text = pet.Name
		cardName.Position = UDim2.new(0.5, 0, 0, NAME_Y)
		local mutation = GameConfig.findByName(GameConfig.Mutations, pet.Mutation)
		local size = GameConfig.findByName(GameConfig.Sizes, pet.Size)
		setStat(1, if pet.Mutation ~= "Normal" then `x{mutation.Multiplier}` else nil, pet.Mutation, mutation.Color:Lerp(WHITE, 0.2))
		setStat(2, if pet.Size ~= "Normal" then `x{size.Multiplier}` else nil, pet.Size, rgb(90, 205, 255))
		setStat(3, `+${GameConfig.format(GameConfig.getPetIncome(pet))}`, "per second", rgb(90, 235, 100))
		local final = "1 in " .. GameConfig.commas(pet.OneIn)
		cardOdds.Text = if calm() then final else "1 in ..."
		hatch = { At = os.clock(), Name = pet.Name, OneIn = pet.OneIn, Final = final, Rolling = not calm(), Secret = secret, NextTick = 0 }
		for _, line in cardLines do
			line.Shown = calm()
			line.Label.Visible = line.Shown
		end
		for index, ghost in ghosts do
			ghost.Visible = false
			ghost.Text = pet.Name
			ghost.Position = UDim2.new(0.5, if index == 1 then -4 else 4, 0, NAME_Y)
		end
		cardSpring.Goal = 1
		springFrom(cardSpring, 0.2)
		card.Rotation = if calm() then 0 else 6
		card.Visible = true
		TweenService:Create(card, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
		sunburst.Visible = tier.Rank >= 4
		if sunburst.Visible then
			for index, ray in rays do
				ray.BackgroundColor3 = if secret then Color3.fromHSV(index / 8, 0.8, 1) else tier.Color:Lerp(WHITE, if index % 2 == 0 then 0.45 else 0)
			end
			springFrom(sunburstSpring, 0.05)
		end
	end
	function ui.hideHatch()
		hatch = nil
		hideCard()
	end
	table.insert(steps, function(_, now)
		local show = hatch
		if not show then
			return
		end
		local age, still = now - show.At, calm()
		for index, line in cardLines do
			if not line.Shown and age >= line.At then
				line.Shown = true
				line.Label.Visible = true
				springFrom(line.Spring, 0.1)
			end
			if index == 2 and show.Secret then
				ghosts[1].Visible, ghosts[2].Visible = line.Shown, line.Shown
			end
		end
		if show.Rolling and age >= ROLL_START then
			local s = math.min((age - ROLL_START) / ROLL_TIME, 1)
			if s >= 1 then
				show.Rolling = false
				cardOdds.Text = show.Final
				punch(cardLines[4].Spring, 0.35)
				punch(cardSpring, 0.07)
			else
				-- Climbs through the zeros, so huge odds feel huge.
				cardOdds.Text = "1 in " .. GameConfig.commas(math.max(show.OneIn, 1) ^ (1 - (1 - s) ^ 2))
			end
		end
		if sunburst.Visible and not still then
			sunburst.Rotation = (age * 24) % 360
			if show.Secret then
				for index, ray in rays do
					ray.BackgroundColor3 = Color3.fromHSV((index / 8 + age * 0.15) % 1, 0.8, 1)
				end
			end
		end
		if show.Secret and not still and age >= show.NextTick then
			show.NextTick = age + 0.16
			local broken, shift = show.Name, 0
			if math.random() < 0.4 then
				local spot = math.random(#show.Name)
				broken = string.sub(show.Name, 1, spot - 1) .. GLYPHS[math.random(#GLYPHS)] .. string.sub(show.Name, spot + 1)
				shift = math.random(-7, 7)
			end
			cardName.Text = broken
			cardName.Position = UDim2.new(0.5, shift, 0, NAME_Y)
			ghosts[1].Position = UDim2.new(0.5, -4 - shift, 0, NAME_Y + math.random(-2, 2))
			ghosts[2].Position = UDim2.new(0.5, 4 - shift, 0, NAME_Y + math.random(-2, 2))
		end
	end)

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
	function ui.banner(message: string, tierName: string)
		bannerToken += 1
		local token = bannerToken
		paintRarity(bannerGradient, tierName)
		bannerText.Text = message
		hideOffer(true)
		banner.Position = UDim2.new(0.5, 0, 0, -120)
		banner.Visible = true
		TweenService:Create(banner, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, if ui.Distance.Visible then 170 else 12) }):Play()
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

--!strict
-- RevealUI: every word and number of the dice and the egg reveal. Flight, DiceShow
-- and Hatch own the clock and the 3D scene and call these in order. Their timing
-- is in HatchConfig. Everything here moves on reveal.step, so it always keeps up
-- with the camera. Every number shown comes from the server.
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
local Timing, Words, MythicName = HatchConfig.Timing, HatchConfig.Words, HatchConfig.Mythic.Name

local BAR = 0.085 -- height of a cinema bar, as a share of the screen
local BAR_TIME = 0.3
local HURRY_TIME = 0.6 -- real seconds one click speeds the show up for
local CONTINUE_GUARD = 0.4 -- a press this soon after the show still meant "hurry"

local GREEN, MONEY, FIRE = rgb(130, 255, 130), rgb(96, 240, 90), rgb(255, 140, 40)
-- Where things sit, on the 1280 x 720 layout.
local LUCK_HOME, LUCK_CORNER = UDim2.new(0.5, 0, 0, 38), UDim2.new(0, 176, 0, 34)
local TOTAL_HOME = UDim2.fromScale(0.5, HatchConfig.Dice.TotalAt) -- DiceShow aims its meteor here
local BADGE_HOME = UDim2.new(0.22, 0, 0, 214)
local CASH_HOME = UDim2.new(0.5, 0, 1, -202)
local ICONS = 10
local MOST_DICE = 7
local TOTAL_WIDTH, METEOR_GROW = 560, 1.12
local MOST_TICKS = 8 -- of the $/s; more would rattle
-- A die's number, by what it shows, and the counter as it grows. Our own rainbow comes last.
local FACE = { rgb(236, 240, 255), rgb(120, 220, 255), rgb(120, 245, 140), rgb(255, 224, 80), rgb(255, 150, 60), rgb(255, 90, 190) }
local WILD = { rgb(130, 255, 130), rgb(255, 228, 80), rgb(255, 160, 50), rgb(255, 90, 90), rgb(255, 90, 210), rgb(170, 110, 255) }

type Word = { Frame: Frame, Scale: UIScale, Back: TextLabel, Front: TextLabel, Gradient: UIGradient, Base: number }
type Job = { At: number, Time: number, Run: (s: number) -> () }

local function easeOut(s: number): number
	return 1 - (1 - s) * (1 - s)
end
-- Comes in huge, hits, squashes a little and settles at 1. from: how much larger it starts.
local function slam(s: number, from: number?): number
	if calm() then
		return 1
	elseif s < 0.4 then
		local left = 1 - s / 0.4
		return 1 + (from or 1.8) * left * left
	end
	local after = (s - 0.4) / 0.6
	return 1 - 0.14 * math.sin(after * math.pi) * (1 - after)
end
-- A quick swell that dies away.
local function swell(s: number, size: number): number
	return if calm() then 1 else 1 + size * (1 - s) * (1 - s)
end

-- The colour a rarity's words are painted in. false = rainbow.
local function toneOf(tierName: string): Color3 | false
	return if tierName == "Eternal" then false else GameConfig.Tiers[tierName].Color
end

return function(ui: any, screen: ScreenGui)
	local reveal = {}
	ui.reveal = reveal
	local info: any = nil

	-- CINEMA BARS: their own gui, so they reach the very edges of the screen.
	local cinema = make("ScreenGui", { Name = "YeetCinema", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None, DisplayOrder = -1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, screen.Parent)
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
	local function shadeText(gradient: UIGradient, color: Color3 | false)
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
	local function paint(word: Word, color: Color3 | false)
		shadeText(word.Gradient, color)
	end
	local function setScale(word: Word, size: number)
		word.Scale.Scale = math.max(word.Base * size, 0.01)
	end

	local total = makeWord("Total", TOTAL_HOME, TOTAL_WIDTH, 1)
	local numbers: { Word } = {}
	for index = 1, MOST_DICE do
		numbers[index] = makeWord("Number" .. index, TOTAL_HOME, 240, 0.6)
	end
	local shower = makeWord("Shower", UDim2.new(0.5, 0, 1, -130), 900, 0.62)
	-- While the egg climbs: the rarity on top, its odds below the egg.
	local climbing = makeWord("Climbing", UDim2.new(0.5, 0, 0, 62), 800, 0.9)
	local odds = makeWord("Odds", UDim2.new(0.5, 0, 1, -122), 1100, 0.9)
	local name = makeWord("PetName", UDim2.new(0.5, 0, 0, 44), 1150, 0.95)
	local rarity = makeWord("Rarity", UDim2.new(0.5, 0, 0, 104), 700, 0.56)
	local final = makeWord("FinalOdds", UDim2.new(0.5, 0, 0, 150), 900, 0.5)
	-- Mythical and up get a larger name, and the lines under it are smaller and further down.
	local function placeNames(large: boolean)
		name.Base = if large then MythicName.Size else 0.95
		name.Frame.Size = UDim2.fromOffset(if large then MythicName.Width else 1150, 100)
		name.Frame.Position = UDim2.new(0.5, 0, 0, if large then MythicName.At else 44)
		rarity.Base, final.Base = if large then MythicName.Rarity else 0.56, if large then MythicName.Odds else 0.5
		rarity.Frame.Position = UDim2.new(0.5, 0, 0, if large then MythicName.RarityAt else 104)
		final.Frame.Position = UDim2.new(0.5, 0, 0, if large then MythicName.OddsAt else 150)
	end
	-- The two questions about the creature on top, the answers above the odds.
	local question = makeWord("Question", UDim2.new(0.5, 0, 0, 62), 1000, 0.8)
	local answer = makeWord("Answer", UDim2.new(0.5, 0, 1, -196), 800, 0.9)
	local income = makeWord("Income", CASH_HOME, 700, 0.8)

	-- "Luck x1" between two clovers. The number has its own colour, up to rainbow.
	local luckRow = make("Frame", { Name = "Luck", Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = LUCK_HOME, Size = UDim2.fromOffset(460, 60), ZIndex = 4 }, root)
	local luckScale = make("UIScale", {}, luckRow)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, luckRow)
	UIIcons.make("Luck", 54, { LayoutOrder = 1 }, luckRow)
	local luckText = plain(luckRow, 44, { Text = "", LayoutOrder = 2, Size = UDim2.fromOffset(0, 54), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = GREEN }, 5)
	UIIcons.make("Luck", 54, { LayoutOrder = 4 }, luckRow)
	local luckNumber = plain(luckRow, 44, { Text = "", LayoutOrder = 3, Size = UDim2.fromOffset(0, 54), AutomaticSize = Enum.AutomaticSize.X }, 5)
	local luckGradient = make("UIGradient", { Rotation = 90 }, luckNumber)

	-- "NEW BEST!": a tilted plate that slams in for a personal record.
	local badge = make("Frame", { Name = "NewBest", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = BADGE_HOME, Size = UDim2.fromOffset(330, 92), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 8 }, root)
	Kit.round(badge, 14)
	Kit.outline(badge, 7)
	Kit.shade(badge, rgb(255, 60, 130))
	Kit.stripes(badge, WHITE, 0.16, 14, 45)
	Kit.rim(badge, 14, rgb(255, 230, 110), 0)
	Kit.addShine(badge, 14, 1.6, 3)
	text(badge, { Text = "NEW BEST!", Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 1, -28), TextColor3 = rgb(255, 236, 90), ZIndex = 4 }, 5)
	local badgeScale = make("UIScale", {}, badge)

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
	-- The big moments: a cue is several light sounds, see SoundConfig.
	local function cue(kind: string, value: number?)
		if not muted then
			Audio.cue(kind, value)
		end
	end
	-- Shows a word with a slam; onHit runs as it lands.
	local function slamWord(word: Word, at: number, seconds: number, onHit: (() -> ())?, from: number?)
		play(at, 0, function()
			word.Frame.Visible = true
		end)
		play(at, seconds, function(s)
			setScale(word, slam(s, from))
		end)
		if onHit then
			play(at + (if calm() then 0 else seconds * 0.4), 0, onHit)
		end
	end
	-- Counts a "1 in X" up through the zeros, so huge odds feel huge. It never goes
	-- past `to`, the real number. What is certain has no odds to show, so nothing ever
	-- reads "1 in 1": the word stays hidden, and a count starts at the first real odds.
	local function climb(word: Word, at: number, seconds: number, from: number, to: number, swellBy: number)
		local real = GameConfig.isChance(to)
		play(at, 0, function()
			word.Frame.Visible = real
		end)
		if not real then
			return
		end
		from = if GameConfig.isChance(from) then math.min(from, to) else to
		play(at, seconds, function(s)
			write(word, GameConfig.oneIn(if s >= 1 then to else from * (to / from) ^ easeOut(s)))
		end)
		play(at + seconds, 0.22, function(s)
			setScale(word, swell(s, swellBy))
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
		Kit.rainbowGradients[luckGradient] = nil
		for _, icon in cash do
			icon.Visible = false
		end
		luckRow.Visible, badge.Visible, root.Visible = false, false, false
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

	-- THE DICE, called by DiceShow. The counter only ever multiplies what the dice
	-- have shown so far, and the total is the server's own.
	local product = 1
	-- How many pixels one step of the 1280 x 720 layout is on this screen. The luck
	-- row is 60 steps high.
	local function pixels(): number
		return math.max(luckRow.AbsoluteSize.Y / (60 * math.max(luckScale.Scale, 0.01)), 0.1)
	end
	local function showLuck(value: number?, color: Color3 | false)
		luckNumber.Text = if value then "x" .. GameConfig.commas(value) else ""
		shadeText(luckGradient, color)
	end
	-- "Luck x1" pops up in the middle and slides to the top.
	function reveal.rollDice()
		if not info then
			return
		end
		settle()
		product = 1
		luckText.Text = "Luck"
		luckText.TextColor3 = GREEN
		showLuck(1, GREEN)
		play(0.26, 0.16, function(s)
			luckRow.Position, luckRow.Visible = TOTAL_HOME, true
			luckScale.Scale = if calm() then 1.5 else 1.5 * (0.3 + 0.7 * easeOut(s)) + 0.35 * math.sin(s * math.pi)
		end)
		play(0.5, 0.14, function(s)
			luckRow.Position = TOTAL_HOME:Lerp(LUCK_HOME, s * s)
			luckScale.Scale = 1.5 - 0.5 * s
		end)
		play(0.55, 0, function()
			ui.callout("", WHITE, 0) -- the grade of the throw makes way for the dice
		end)
	end
	-- Die `index` shows `value`. x and y: where on the screen its number pops out, in
	-- pixels, and high: how many pixels high the die is.
	function reveal.diceResult(index: number, value: number, x: number, y: number, high: number)
		local word = numbers[index]
		if not info or not word then
			return
		end
		local inset, corner, span = GuiService:GetGuiInset(), root.AbsolutePosition, root.AbsoluteSize
		local from = UDim2.fromScale((x - inset.X - corner.X) / math.max(span.X, 1), (y - inset.Y - corner.Y) / math.max(span.Y, 1))
		word.Base = math.clamp(high * 0.62 / (100 * pixels()), 0.25, 0.9)
		write(word, "x" .. value)
		paint(word, FACE[value] or WHITE)
		word.Frame.Position, word.Frame.Visible = from, true
		play(0, 0.18, function(s)
			setScale(word, if calm() then 1 else 0.4 + 0.6 * s + 0.5 * math.sin(s * math.pi))
		end)
		local Dice = HatchConfig.Dice
		play(Dice.NumberStay, Dice.NumberFly, function(s)
			word.Frame.Position = from:Lerp(LUCK_HOME, s * s)
			setScale(word, 1 - 0.35 * s)
		end)
		play(Dice.NumberStay + Dice.NumberFly, 0, function()
			word.Frame.Visible = false
			product *= value
			local wild = math.clamp(math.floor(math.log10(product) * 1.4) + 1, 1, #WILD)
			showLuck(product, if index == #info.Luck.Dice then false else WILD[wild])
		end)
		play(Dice.NumberStay + Dice.NumberFly, 0.15, function(s)
			luckScale.Scale = swell(s, 0.3 + 0.04 * index)
		end)
	end
	-- All dice are in: the total leaves the counter and slams into the middle.
	function reveal.diceTotal()
		if not info then
			return
		end
		settle()
		showLuck(nil, GREEN)
		-- Never wider than the screen, also after a meteor made it larger.
		total.Base = math.min(1.7, root.AbsoluteSize.X / pixels() * 0.94 / (TOTAL_WIDTH * METEOR_GROW))
		write(total, "x" .. GameConfig.commas(info.Luck.Total / info.Luck.Boost))
		paint(total, false)
		total.Frame.Position, total.Frame.Rotation = TOTAL_HOME, 0
		slamWord(total, 0, 0.3)
	end
	-- A meteor hit it: it is worth more now.
	function reveal.diceBoosted()
		if not info then
			return
		end
		settle()
		total.Base *= METEOR_GROW
		write(total, "x" .. GameConfig.commas(info.Luck.Total))
		slamWord(total, 0, 0.3)
		write(shower, `METEOR SHOWER x{info.Luck.Boost}`)
		paint(shower, FIRE)
		slamWord(shower, 0.06, 0.26)
		if not calm() then
			play(0.1, 0.4, function(s)
				total.Frame.Rotation = math.sin(s * math.pi * 6) * 6 * (1 - s)
			end)
		end
	end
	-- It shrinks back up into the counter. As time goes on, the counter moves aside
	-- for the distance and stays until the egg lands.
	function reveal.diceDone(shrink: number, wait: number)
		if not info then
			return
		end
		settle()
		shower.Frame.Visible = false
		play(0, shrink, function(s)
			setScale(total, 1 - 0.7 * s)
			total.Frame.Position = TOTAL_HOME:Lerp(LUCK_HOME, s * s)
		end)
		play(shrink, 0, function()
			total.Frame.Visible = false
			showLuck(info.Luck.Total, false)
		end)
		play(shrink, wait * 0.9, function(s)
			luckScale.Scale = swell(s, 0.35)
		end)
		play(shrink + wait, 0.12, function(s)
			luckRow.Position = LUCK_HOME:Lerp(LUCK_CORNER, easeOut(s))
			luckScale.Scale = 1 - 0.25 * s
		end)
		play(shrink + wait + 0.05, 0, function()
			ui.lowerCallouts(false)
			ui.setDistance(0)
			ui.setFlight(true)
		end)
	end

	-- THE CLIMB: the egg turns into the next rarity it reached. The name slams in
	-- as the egg changes (`at` seconds from now) while the odds race up from the
	-- last rarity's to this one's.
	function reveal.showStage(index: number, at: number)
		local step = info and info.Reveal.Tiers[index]
		if not step then
			return
		end
		settle()
		ui.hideFlight()
		luckRow.Visible = false
		local before = if index > 1 then info.Reveal.Tiers[index - 1].OneIn else 1
		local rank: number = GameConfig.Tiers[step.Name].Rank
		play(at, 0, function()
			write(climbing, string.upper(step.Name))
			climbing.Base = 0.8 + 0.05 * rank
			paint(climbing, toneOf(step.Name))
			paint(odds, toneOf(step.Name))
			odds.Base = 0.8 + 0.035 * rank
			if index == 1 then
				setScale(odds, 1)
			end
		end)
		slamWord(climbing, at, 0.3)
		climb(odds, at, 0.3, before, step.OneIn, 0.12 + 0.02 * rank)
	end

	-- One crack in the shell. Hatch makes the noise.
	function reveal.crack(index: number)
		if not info then
			return
		end
		settle()
		ui.hideFlight()
		play(0, 0.25, function(s)
			setScale(odds, swell(s, 0.06 + 0.02 * index))
		end)
	end

	-- The egg is open: the words make room for the creature.
	function reveal.burst()
		if not info then
			return
		end
		settle()
		odds.Frame.Visible, climbing.Frame.Visible = false, false
	end

	-- HOW BIG IS IT? Starts at the first size it has; showSize brings the next ones.
	-- The odds under it are the real ones of this creature in that size.
	function reveal.askSize()
		if not info then
			return
		end
		odds.Base = 0.62
		reveal.showSize(1)
		-- After showSize, which finishes whatever is still moving.
		write(question, "HOW BIG IS IT?")
		paint(question, WHITE)
		slamWord(question, 0, 0.26)
	end
	function reveal.showSize(index: number)
		local step = info and info.Reveal.Sizes[index]
		if not step then
			return
		end
		settle()
		local color: Color3 = GameConfig.findByName(GameConfig.Sizes, step.Name).Color
		write(answer, string.upper(step.Name))
		answer.Base = 0.75 + 0.07 * index
		paint(answer, color)
		slamWord(answer, 0, 0.26)
		paint(odds, color)
		climb(odds, 0, 0.25, if index > 1 then info.Reveal.Sizes[index - 1].OneIn else info.Reveal.Creature, step.OneIn, 0.1 + 0.03 * index)
	end

	-- WHICH SKIN? showSkin flicks through them; the last call, with locked, is its own.
	function reveal.askSkin()
		if not info then
			return
		end
		settle()
		write(question, "WHICH SKIN?")
		slamWord(question, 0, 0.26)
		answer.Frame.Visible = false
	end
	function reveal.showSkin(skinName: string, locked: boolean)
		if not info then
			return
		end
		settle()
		local color: Color3 | false = if skinName == "Rainbow" then false else GameConfig.findByName(GameConfig.Mutations, skinName).Color
		write(answer, string.upper(skinName))
		paint(answer, color)
		answer.Frame.Visible = true
		answer.Base = if locked then 1 else 0.75
		setScale(answer, 1)
		if locked then
			slamWord(answer, 0, 0.26)
			paint(odds, color)
			local sizes = info.Reveal.Sizes
			climb(odds, 0, 0.25, sizes[#sizes].OneIn, info.Reveal.Skin, 0.22)
		end
	end

	-- Nothing but the creature, while the camera goes around a Mythical.
	function reveal.hideWords()
		settle()
		question.Frame.Visible, answer.Frame.Visible, odds.Frame.Visible = false, false, false
	end

	-- The end: its full name, rarity, final odds and what it earns.
	function reveal.showCreature()
		if not info then
			return
		end
		settle()
		ui.hideFlight()
		local pet = info.Pet
		local rank: number = GameConfig.Tiers[pet.Tier].Rank
		local tone = toneOf(pet.Tier)
		local T: number = (HatchConfig.Rarities[pet.Tier] or HatchConfig.Rarities.Common).Payoff
		local slamFor = math.max(T * Words.Slam, 0.24)
		odds.Frame.Visible, climbing.Frame.Visible, luckRow.Visible = false, false, false
		question.Frame.Visible, answer.Frame.Visible = false, false

		-- FULL NAME, such as TITANIC GOLDEN and then the creature's own name
		local full = string.upper(pet.Name)
		if pet.Mutation ~= "Normal" then
			full = string.upper(pet.Mutation) .. " " .. full
		end
		if pet.Size ~= "Normal" then
			full = string.upper(pet.Size) .. " " .. full
		end
		write(name, full)
		paint(name, if rank >= 5 then tone else WHITE)
		local large = rank >= GameConfig.Tiers.Mythic.Rank
		placeNames(large)
		if large then
			slamWord(name, T * Words.Name, MythicName.Slam, nil, MythicName.From)
		else
			slamWord(name, T * Words.Name, math.max(slamFor, 0.3))
		end
		write(rarity, pet.Tier)
		paint(rarity, tone)
		slamWord(rarity, T * Words.Rarity, slamFor)

		-- FINAL ODDS: creature, size and skin together
		if GameConfig.isChance(info.Reveal.Skin) then
			write(final, GameConfig.oneIn(info.Reveal.Skin))
			paint(final, WHITE)
			slamWord(final, T * Words.Odds, slamFor)
		end

		-- $/s counts up with ticks that climb, then cash flies out of it
		local from, span = T * Words.Count, T * Words.CountFor
		local ticks, ticked = math.min(4 + rank, MOST_TICKS), 0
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
				cue("CashTick", s)
			end
		end)
		play(from + span, T * 0.08, function(s)
			setScale(income, swell(s, 0.3 + rank * 0.05))
		end)
		play(from + span, 0, function()
			cue("ChaChing")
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

		if info.NewRarest then
			local at = T * Words.NewBest
			play(at, 0, function()
				badge.Visible = true
			end)
			play(at, 0.34, function(s)
				badgeScale.Scale = math.max(slam(s) + (if s < 0.4 and not calm() then 1.2 * (1 - s / 0.4) else 0), 0.01)
				badge.Rotation = -9 + (if calm() then 0 else 16 * (1 - math.min(s / 0.4, 1)))
			end)
			play(at + (if calm() then 0 else 0.14), 0, function()
				cue("NewBest")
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

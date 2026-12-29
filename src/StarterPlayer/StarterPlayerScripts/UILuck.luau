--!strict
-- UILuck: the Lucky Meter, the next goal bar, and the popups for bounces and the meteor bonus.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Balance = require(Modules:WaitForChild("Balance") :: ModuleScript) :: any
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local INK, WHITE, BASE = Kit.INK, Kit.WHITE, Kit.BASE
local make, calm, steps, spring, punch, springFrom = Kit.make, Kit.calm, Kit.steps, Kit.spring, Kit.punch, Kit.springFrom
local round, outline, text, plain = Kit.round, Kit.outline, Kit.text, Kit.plain
local rgb = Color3.fromRGB
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local YELLOW, GOLD = rgb(255, 232, 70), rgb(255, 190, 30)
local player = Players.LocalPlayer

-- LUCKY METER (design pixels). The first bar is tall, the others are slim.
local WIDTH, MAIN, SLIM, STEP = 156, 46, 19, 22
local BIG = 1.3 -- how much larger it is on anything but a phone
local PARTY = 1.6 -- seconds a filled meter says "GOT RARE!"
local SPARKS = 8
-- NEXT GOAL
local BEAT = 1.8 -- seconds of "NEW BIOME!"
-- BOUNCES: text size and colour by index; a MEGA BOUNCE has its own.
local POPUP_TIME, POPUP_RISE = 1.1, 34
local POPUPS = { { 38, rgb(255, 250, 200) }, { 44, rgb(255, 228, 80) }, { 50, rgb(255, 170, 50) }, { 54, rgb(255, 120, 50) } } :: { { any } }
local MEGA = 58
local SIDE = 262 -- popups keep this far from the middle: the distance counter is there

local function shades(color: Color3): ColorSequence
	return ColorSequence.new(color:Lerp(WHITE, 0.3), color:Lerp(Color3.new(), 0.08))
end

return function(ui: any, screen: ScreenGui)
	-- After a flight the numbers wait until the HUD is back, so you see them move.
	local backAt = 0
	table.insert(steps, function(_, now)
		if ui.HudAway then
			backAt = now + 0.5
		end
	end)
	local function isWatched(now: number): boolean
		return now >= backAt and ui.OpenPanel == nil
	end

	-- LUCKY METER ----------------------------------------------------------------
	type Slot = {
		Frame: Frame, Fill: Frame, Paint: UIGradient, Stroke: UIStroke, Name: TextLabel, Left: TextLabel?, Spring: any, Y: number,
		Tier: string, Glow: Color3, Late: boolean, X: number, V: number, Goal: number,
	}
	local meters = GameConfig.Meters
	local meter = make("Frame", { Name = "LuckyMeter", Visible = false, BackgroundTransparency = 1, Active = false, Size = UDim2.fromOffset(WIDTH, MAIN + 4 + STEP * (#meters - 1)) }, screen)
	local meterScale = make("UIScale", {}, meter)
	ui.addHudPart(meter, function(kind: string, bottom: number): (UDim2, UDim2)
		-- Phones: beside the gear, above where toasts and callouts appear.
		local phone = kind == "Phone"
		meterScale.Scale = if phone then 1 else BIG
		meter.AnchorPoint = Vector2.new(1, if phone then 0 else 1)
		return if phone then UDim2.new(1, -104, 0, 70) else UDim2.new(1, -14, 1, -bottom), UDim2.fromOffset(460, 0)
	end)
	local slots: { Slot } = {}
	for index = 1, #meters do
		local main = index == 1
		local y, height = if main then 0 else MAIN + 4 + STEP * (index - 2), if main then MAIN else SLIM
		local radius = if main then 10 else 6
		local frame = make("Frame", { Name = "Bar" .. index, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, y + height / 2), Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = BASE, BorderSizePixel = 0 }, meter)
		round(frame, radius)
		outline(frame, if main then 4 else 3)
		local fill = make("Frame", { Name = "Fill", Visible = false, Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, frame)
		round(fill, radius)
		local name: TextLabel, left: TextLabel? = nil :: any, nil
		if main then
			Kit.stripes(fill, WHITE, 0.16, radius, 30)
			UIIcons.make("Luck", 50, { Position = UDim2.new(0, 14, 0.5, 0), ZIndex = 3 }, frame)
			plain(frame, 14, { Text = "GUARANTEED", Position = UDim2.fromOffset(40, 4), Size = UDim2.new(1, -46, 0, 14), TextColor3 = YELLOW, ZIndex = 2 }, 3)
			name = text(frame, { Position = UDim2.fromOffset(40, 18), Size = UDim2.new(1, -46, 0, 26), ZIndex = 2 }, 3)
		else
			name = plain(frame, 16, { Position = UDim2.fromOffset(7, 0), Size = UDim2.new(1, -14, 1, 0), TextXAlignment = LEFT, ZIndex = 2 }, 3)
			left = plain(frame, 16, { Position = UDim2.fromOffset(7, 0), Size = UDim2.new(1, -14, 1, 0), TextXAlignment = RIGHT, TextColor3 = YELLOW, ZIndex = 2 }, 3)
		end
		slots[index] = {
			Frame = frame, Fill = fill, Paint = make("UIGradient", { Rotation = 90 }, fill), Stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke,
			Name = name, Left = left, Spring = spring(frame), Y = y + height / 2,
			Tier = "", Glow = WHITE, Late = false, X = 0, V = 0, Goal = 0,
		}
	end

	local function drawFill(slot: Slot)
		local shown = math.clamp(slot.X, 0, 1)
		slot.Fill.Size = UDim2.fromScale(shown, 1)
		slot.Fill.Visible = shown > 0.01
	end

	local sparks: { Frame } = {}
	for index = 1, SPARKS do
		sparks[index] = make("Frame", { Name = "Spark", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BorderSizePixel = 0, Rotation = 45, ZIndex = 5 }, meter)
	end
	local sparkAt, sparkY = -10, 0

	local counts: { [string]: number }? = nil -- what the bars show
	local waiting: { [string]: number }? = nil -- what they should show next
	local partyUntil = 0

	local function showCounts(new: { [string]: number })
		local first = counts == nil
		counts = new
		-- The big bar is for whatever comes first; when two come together, the better one.
		local soonest, least = 1, math.huge
		for index, item in meters do
			local left = math.max(item.Throws - (new[item.Tier] or 0), 1)
			if left <= least then
				soonest, least = index, left
			end
		end
		local spot = 1
		for index, item in meters do
			local slot
			if index == soonest then
				slot = slots[1]
			else
				spot += 1
				slot = slots[spot]
			end
			local count = new[item.Tier] or 0
			local left = math.max(item.Throws - count, 1)
			local part = math.clamp(count / item.Throws, 0, 1)
			if slot.Tier ~= item.Tier then
				local color = GameConfig.Tiers[item.Tier].Color
				slot.Tier, slot.Glow = item.Tier, color:Lerp(WHITE, 0.25)
				slot.Paint.Color = shades(color)
				-- Another rarity's bar doesn't grow from the last one's.
				slot.X, slot.V = if first then 0 else part, 0
				drawFill(slot)
			elseif part > slot.Goal then
				punch(slot.Spring, if slot == slots[1] then 0.1 else 0.05)
			end
			slot.Goal = part
			-- The odds climb over the last quarter: that's when it glows.
			slot.Late = (count + 1) / item.Throws > 1 - Balance.MeterQuarter
			if not slot.Late then
				slot.Stroke.Color = INK
			end
			local caption = string.upper(item.Tier)
			if slot.Left then
				slot.Name.Text = caption
				slot.Left.Text = if left == 1 then "NEXT!" else tostring(left)
			else
				slot.Name.Text = if left == 1 then `{caption} NEXT!` else `{caption} IN {left}`
			end
			slot.Name.TextColor3 = WHITE
		end
	end
	-- They got the rarity: that bar fills up, says so, and starts again.
	local function celebrate(tier: string, now: number)
		partyUntil = now + PARTY
		for _, slot in slots do
			if slot.Tier == tier then
				slot.Goal, slot.Late = 1, false
				slot.Stroke.Color = GOLD
				-- The highest meter also starts again for anything better.
				slot.Name.Text = `GOT {string.upper(tier)}{if tier == meters[#meters].Tier then "+" else ""}!`
				slot.Name.TextColor3 = YELLOW
				if slot.Left then
					slot.Left.Text = ""
				end
				punch(slot.Spring, 0.16)
				if not calm() then
					sparkAt, sparkY = now, slot.Y
					for index, spark in sparks do
						spark.BackgroundColor3 = if index % 2 == 0 then YELLOW else slot.Glow
					end
				end
			end
		end
	end
	table.insert(steps, function(dt, now)
		local phone = ui.HudKind == "Phone"
		-- On a phone the launch bar and the server banner need this spot for a moment.
		meter.Visible = counts ~= nil and ui.OpenPanel == nil and not (phone and (ui.BannerUp or ui.isCharging()))
		local new = waiting
		if new and now >= partyUntil and isWatched(now) then
			local got: string? = nil
			if counts and partyUntil == 0 then
				for _, item in meters do -- lowest first, so the best one stays
					if (new[item.Tier] or 0) < (counts[item.Tier] or 0) then
						got = item.Tier
					end
				end
			end
			if got then
				celebrate(got, now)
			else
				waiting, partyUntil = nil, 0
				showCounts(new)
			end
		end
		dt = math.min(dt, 1 / 30)
		for _, slot in slots do
			if slot.X ~= slot.Goal or slot.V ~= 0 then
				slot.V += ((slot.Goal - slot.X) * 130 - slot.V * 13) * dt
				slot.X += slot.V * dt
				if calm() or (math.abs(slot.Goal - slot.X) < 0.002 and math.abs(slot.V) < 0.02) then
					slot.X, slot.V = slot.Goal, 0
				end
				drawFill(slot)
			end
			if slot.Late and meter.Visible then
				slot.Stroke.Color = INK:Lerp(slot.Glow, if calm() then 0.6 else 0.5 + 0.35 * math.sin(now * 3))
			end
		end
		if sparkAt > 0 then
			local s = (now - sparkAt) / 0.7
			for index, spark in sparks do
				local angle = index / SPARKS * math.pi * 2
				local reach = 1 - (1 - math.min(s, 1)) ^ 2
				spark.Position = UDim2.new(0.5, math.cos(angle) * (40 + 44 * reach), 0, sparkY + math.sin(angle) * (12 + 24 * reach))
				spark.BackgroundTransparency = math.clamp(s, 0, 1)
				spark.Visible = s < 1
			end
			if s >= 1 then
				sparkAt = -10
			end
		end
	end)

	-- NEXT GOAL ------------------------------------------------------------------
	local goalHolder = make("Frame", { Name = "NextGoal", Visible = false, BackgroundTransparency = 1, Active = false, AnchorPoint = Vector2.new(0.5, 0) }, screen)
	local goalBar = make("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = BASE, BorderSizePixel = 0 }, goalHolder)
	round(goalBar, 11)
	outline(goalBar, 5)
	local goalFill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, goalBar)
	round(goalFill, 11)
	local goalPaint = make("UIGradient", { Rotation = 90 }, goalFill)
	Kit.stripes(goalFill, WHITE, 0.16, 11, 45)
	Kit.addShine(goalFill, 11, 3.4)
	Kit.rim(goalBar, 11, WHITE, 0.7)
	local goalText = text(goalBar, { Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -24, 1, -10), ZIndex = 3 }, 4)
	local goalNote = plain(goalHolder, 17, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 18), TextColor3 = YELLOW }, 3)
	local goalSpring = spring(goalBar)
	ui.addHudPart(goalHolder, function(kind: string): (UDim2, UDim2)
		-- Phones: a little left of the middle, clear of the launch bar.
		local phone = kind == "Phone"
		local width, height = if phone then 330 else 380, if phone then 34 else 42
		goalHolder.Size = UDim2.fromOffset(width, height + 21)
		goalBar.Size, goalBar.Position = UDim2.fromOffset(width, height), UDim2.new(0.5, 0, 0, height / 2)
		return UDim2.new(0.5, if phone then -14 else 24, 0, if phone then 6 else 10), UDim2.fromOffset(0, -170)
	end)

	local best: number? = nil
	local goal: any, part = nil, 0 -- the biome on the bar (nil = all reached) and how full it is
	local started, settled = false, true
	local beatUntil: number? = nil
	local function writeGoal()
		goalFill.Size = UDim2.fromScale(part, 1)
		if goal then
			-- Never "100%" before they are really there.
			goalText.Text = `{string.upper(goal.Name)}: {math.floor(part * 100 + 1e-6)}%`
			goalNote.Text = `{GameConfig.commas(math.ceil(goal.Start * (1 - part) - 1e-6))}m TO GO`
		else
			goalText.Text, goalNote.Text = "ALL BIOMES REACHED!", ""
		end
	end
	local function setGoal(biome: any, from: number)
		goal, part = biome, if biome then from else 1
		goalPaint.Color = shades(if biome then biome.Glow else GOLD)
		goalText.TextColor3 = WHITE
		writeGoal()
	end
	table.insert(steps, function(dt, now)
		goalHolder.Visible = started and ui.OpenPanel == nil and not ui.BannerUp
		local reachedBest = best
		if settled or not reachedBest or not isWatched(now) then
			return
		end
		local biome, progress = GameConfig.getNextGoal(reachedBest)
		if not started then
			started, settled = true, true
			setGoal(biome, progress)
			return
		end
		if beatUntil then
			if now < beatUntil then
				return
			end
			beatUntil = nil
			setGoal(biome, 0)
			springFrom(goalSpring, 0.8)
		end
		-- Reached: fill it to the end first, then the beat, then the next biome.
		local reached = biome ~= goal
		local target = if reached then 1 else progress
		part += (target - part) * (1 - math.exp(-dt * 5))
		if calm() or math.abs(target - part) < 0.001 then
			part = target
		end
		writeGoal()
		if part ~= target then
			return
		end
		if reached then
			beatUntil = now + BEAT
			goalText.Text, goalText.TextColor3 = "NEW BIOME!", YELLOW
			goalNote.Text = string.upper(GameConfig.Biomes[GameConfig.getBiomeIndex(reachedBest)].Name) .. " REACHED"
			punch(goalSpring, 0.16)
		else
			settled = true
		end
	end)

	-- Called with the player's numbers whenever one changes (see ui.refresh).
	local lastKey = ""
	function ui.refreshLuck(data: any)
		if not player:GetAttribute("Loaded") then
			return -- still the defaults: a save arriving isn't progress
		end
		if data.BestDistance ~= best then
			best, settled = data.BestDistance, false
		end
		local key = ""
		for _, item in meters do
			key ..= `{data.Luck.Meters[item.Tier] or 0} `
		end
		if key ~= lastKey then
			lastKey = key
			waiting = table.clone(data.Luck.Meters)
		end
	end

	-- BOUNCES --------------------------------------------------------------------
	-- To the right of the distance counter and above the callouts.
	local popup = make("Frame", { Name = "Bounce", Visible = false, BackgroundTransparency = 1, Active = false, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(270, 92), ZIndex = 12 }, screen)
	local popupText = plain(popup, 40, { Size = UDim2.new(1, 0, 0, 62), TextXAlignment = LEFT }, 6)
	local popupNote = plain(popup, 28, { Text = "MEGA BOUNCE!", Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 32), TextXAlignment = LEFT, TextColor3 = WHITE }, 5)
	local popupStrokes = { popupText:FindFirstChildOfClass("UIStroke") :: UIStroke, popupNote:FindFirstChildOfClass("UIStroke") :: UIStroke }
	local popupSpring = spring(popup)
	local popupAt = 0
	local function posePopup(age: number)
		local s = math.clamp(age / POPUP_TIME, 0, 1)
		local rise = if calm() then POPUP_RISE / 2 else POPUP_RISE * (1 - (1 - s) ^ 2)
		popup.Position = UDim2.new(0.5, SIDE, 0, 94 - rise)
		local fade = math.clamp((s - 0.72) / 0.28, 0, 1)
		popupText.TextTransparency, popupNote.TextTransparency = fade, fade
		for _, stroke in popupStrokes do
			stroke.Transparency = fade
		end
	end
	-- The egg bounced: `added` metres further. `index` is 1 to 4.
	function ui.showBounce(index: number, added: number, mega: boolean)
		local style = POPUPS[math.clamp(index, 1, #POPUPS)]
		popupText.Text = `+{GameConfig.commas(added)}m`
		popupText.TextSize = if mega then MEGA else style[1]
		popupText.TextColor3 = if mega then GOLD else style[2]
		popupNote.Visible = mega
		popupAt = os.clock()
		posePopup(0)
		popup.Visible = true
		springFrom(popupSpring, 0.3)
	end

	-- METEOR BONUS -----------------------------------------------------------------
	-- To the left of the distance counter, under the luck the dice made.
	local bonus = make("Frame", { Name = "MeteorBonus", Visible = false, BackgroundTransparency = 1, Active = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -SIDE, 0, 64), Size = UDim2.fromOffset(196, 82), ZIndex = 11 }, screen)
	local bonusSpring = spring(bonus)
	local bonusStrokes: { UIStroke } = {}
	for index, caption in { `LUCK x{GameConfig.Meteor.Boost}`, `DISTANCE x{GameConfig.Meteor.Distance}` } do
		local badge = make("Frame", { Name = "Badge" .. index, Position = UDim2.fromOffset(0, (index - 1) * 44), Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bonus)
		round(badge, 10)
		outline(badge, 4)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 214, 80)), ColorSequenceKeypoint.new(0.45, rgb(255, 130, 30)), ColorSequenceKeypoint.new(1, rgb(214, 40, 30)),
		}) }, badge)
		Kit.stripes(badge, WHITE, 0.14, 10, 45)
		plain(badge, 22, { Text = caption, ZIndex = 3 }, 4)
		table.insert(bonusStrokes, badge:FindFirstChildOfClass("UIStroke") :: UIStroke)
	end
	local bonusOn = false
	-- On from the moment a meteor shower launch flies until it lands.
	function ui.showMeteorBonus(visible: boolean)
		bonusOn = visible
	end

	table.insert(steps, function(_, now)
		-- Both live beside the distance counter, and leave with it.
		local flying = ui.Distance.Visible
		if popup.Visible then
			local age = now - popupAt
			if flying and age < POPUP_TIME then
				posePopup(age)
			else
				popup.Visible = false
			end
		end
		local show = bonusOn and flying
		if show ~= bonus.Visible then
			bonus.Visible = show
			if show then
				springFrom(bonusSpring, 0.4)
			end
		end
		if show then
			local heat = if calm() then 0.5 else 0.5 + 0.5 * math.sin(now * 6) -- embers: about once a second
			for _, stroke in bonusStrokes do
				stroke.Color = INK:Lerp(rgb(190, 30, 10), heat)
			end
		end
	end)
end

--!strict
-- UIGoal: the next goal bar, and the popups for bounces and the meteor bonus.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local INK, WHITE, BASE = Kit.INK, Kit.WHITE, Kit.BASE
local make, calm, steps, spring, punch, springFrom = Kit.make, Kit.calm, Kit.steps, Kit.spring, Kit.punch, Kit.springFrom
local round, outline, text, plain = Kit.round, Kit.outline, Kit.text, Kit.plain
local rgb = Color3.fromRGB
local LEFT = Enum.TextXAlignment.Left
local YELLOW, GOLD = rgb(255, 232, 70), rgb(255, 190, 30)
local player = Players.LocalPlayer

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
	function ui.refreshGoal(data: any)
		-- Not the defaults: a save arriving isn't progress.
		if player:GetAttribute("Loaded") and data.BestDistance ~= best then
			best, settled = data.BestDistance, false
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

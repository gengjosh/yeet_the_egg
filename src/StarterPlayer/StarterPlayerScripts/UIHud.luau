--!strict
-- UIHud: menu tiles, stats, the next-upgrade card and the XP bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local INK, WHITE, BASE = Kit.INK, Kit.WHITE, Kit.BASE
local make, calm, steps, spring, punch, springFrom = Kit.make, Kit.calm, Kit.steps, Kit.spring, Kit.punch, Kit.springFrom
local round, outline, shade, text, plain, button = Kit.round, Kit.outline, Kit.shade, Kit.text, Kit.plain, Kit.button
local rgb = Color3.fromRGB
type Spring = Kit.Spring

local LUCK_ROOM = 151 -- height of the Lucky Meter (UILuck), which sits under the next-upgrade card

return function(ui: any, screen: ScreenGui)
	-- PLACES. Every HUD part says where it lives on this kind of screen, and how far it
	-- slides away for a flight. `kind` is "Desktop", "Tablet" or "Phone"; `bottom` is how
	-- far things on the right stay above the bottom edge (a tablet's jump button is there).
	type Place = (kind: string, bottom: number) -> (UDim2, UDim2)
	local parts: { { Item: GuiObject, Place: Place, Home: UDim2, Away: UDim2 } } = {}
	ui.HudKind, ui.HudAway, ui.BannerUp = "Desktop", false, false
	function ui.addHudPart(item: GuiObject, place: Place)
		table.insert(parts, { Item = item, Place = place, Home = UDim2.new(), Away = UDim2.new() })
	end

	-- MENU TILES (left edge)
	local menu = make("Frame", { Name = "Menu", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(96, 420) }, screen)
	make("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, menu)
	local function menuTile(name: string, order: number, color: Color3): TextButton
		local item, label = button(menu, { Name = name, LayoutOrder = order, Size = UDim2.fromOffset(96, 96) }, name, color)
		local face = item:FindFirstChild("Face") :: Frame
		Kit.stripes(face, WHITE, 0.1, 12, 45)
		UIIcons.make(name, 74, { Position = UDim2.new(0.5, 0, 0, 34), ZIndex = 2 }, face)
		label.AnchorPoint, label.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -3)
		label.Size, label.TextScaled, label.TextSize = UDim2.new(1, 0, 0, 26), false, if #name > 7 then 16 elseif #name > 5 then 19 else 24
		item.Activated:Connect(function()
			ui.togglePanel(name)
		end)
		return item
	end
	local shopTile = menuTile("Shop", 1, rgb(226, 74, 190))
	local rebirthTile = menuTile("Rebirth", 2, rgb(44, 148, 255))
	menuTile("Odds", 3, rgb(255, 146, 24))
	ui.BackpackTile = menuTile("Backpack", 4, rgb(120, 200, 60))

	-- SETTINGS: a small gear, top right under the leaderboard's corner.
	local gear = button(screen, { Name = "Settings", AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(84, 56), ZIndex = 5 }, "", rgb(70, 130, 240))
	UIIcons.make("Settings", 44, { ZIndex = 4 }, gear:FindFirstChild("Face"))
	gear.Activated:Connect(function()
		ui.togglePanel("Settings")
	end)

	-- STATS (bottom left): an icon and a big coloured number, no box.
	local stats = make("Frame", { Name = "Stats", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(300, 150) }, screen)
	make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, stats)
	local function stat(order: number, icon: string, color: Color3): (TextLabel, Spring, TextLabel)
		-- The holder keeps its size, so a bouncing row doesn't shove its neighbours.
		local holder = make("Frame", { Size = UDim2.fromOffset(300, 48), LayoutOrder = order, BackgroundTransparency = 1 }, stats)
		local row = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 1) }, holder)
		UIIcons.make(icon, if icon == "Strength" then 58 else 48, { Position = UDim2.new(0, 24, 0.5, 0) }, row)
		local line = make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -56, 1, 0) }, row)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, line)
		local value = plain(line, 33, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = color }, 4)
		local note = plain(line, 19, { LayoutOrder = 2, Text = "", Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = color:Lerp(WHITE, 0.45) }, 3)
		return value, spring(row), note
	end
	local CASH = rgb(92, 240, 92)
	local cashSpring, strengthSpring, diceSpring
	local cashNote, diceNote
	ui.Strength, strengthSpring = stat(1, "Strength", rgb(255, 160, 56))
	ui.Cash, cashSpring, cashNote = stat(2, "Cash", CASH)
	ui.Dice, diceSpring, diceNote = stat(3, "Odds", rgb(255, 225, 110))
	diceNote.Text = "Dice"

	-- Cash counts up to its real value instead of jumping.
	local cashShown: number?, cashGoal, cashIncome, cashGlow = nil, 0, 0, 0
	table.insert(steps, function(dt)
		if not cashShown then
			return
		end
		local gap = cashGoal - cashShown
		if calm() or math.abs(gap) < math.max(0.5, math.abs(cashGoal) * 0.0005) then
			cashShown = cashGoal
		else
			cashShown += gap * (1 - math.exp(-dt * 9))
		end
		local shown = if cashShown == cashGoal then cashGoal else math.floor(cashShown :: number)
		local message = "$" .. GameConfig.format(shown)
		local income = `+{GameConfig.format(cashIncome)}/s`
		if cashNote.Text ~= income then
			cashNote.Text = income
		end
		if ui.Cash.Text ~= message then
			ui.Cash.Text = message
		end
		if cashGlow > 0 then
			cashGlow = math.max(cashGlow - dt * 2.5, 0)
			ui.Cash.TextColor3 = CASH:Lerp(rgb(255, 250, 150), cashGlow)
		end
	end)

	-- A red "!" on a tile means something in it is affordable right now.
	local badges: { any } = {}
	local function badge(host: GuiObject): (boolean) -> ()
		local dot = make("Frame", { Name = "Badge", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 8), Size = UDim2.fromOffset(34, 34), ZIndex = 5 }, host)
		round(dot, 8)
		outline(dot, 4)
		shade(dot, rgb(245, 40, 50))
		plain(dot, 24, { Text = "!" }, 2)
		local entry = { Dot = dot, Spring = spring(dot), On = false }
		table.insert(badges, entry)
		return function(on: boolean)
			if on == entry.On then
				return
			end
			entry.On = on
			dot.Visible = on
			if on then
				springFrom(entry.Spring, 0.1)
			end
		end
	end
	local setShopBadge, setRebirthBadge = badge(shopTile), badge(rebirthTile)
	table.insert(steps, function(_, now)
		for _, entry in badges do
			if entry.On then
				entry.Dot.Rotation = if calm() then 0 else math.sin(now * 5) * 9
			end
		end
	end)

	local xpHolder = make("Frame", { Name = "Bottom", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, screen)

	-- NEXT UPGRADE (right side): the cheapest trail you don't own yet.
	local offer = make("Frame", { Name = "Offer", Visible = false, Size = UDim2.fromOffset(290, 72) }, screen)
	round(offer, 12)
	outline(offer, 5)
	shade(offer, rgb(30, 140, 255))
	Kit.stripes(offer, WHITE, 0.12, 12, 45)
	Kit.rim(offer, 12)
	local offerSpring = spring(offer)
	local offerTile = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 32, 0.5, 2), Size = UDim2.fromOffset(62, 62), ZIndex = 2 }, offer)
	round(offerTile, 12)
	outline(offerTile, 4)
	shade(offerTile, rgb(124, 70, 235))
	Kit.rim(offerTile, 12)
	local tag = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -7), Size = UDim2.fromOffset(60, 22), Rotation = -4, ZIndex = 5 }, offerTile)
	round(tag, 7)
	outline(tag, 3)
	shade(tag, rgb(240, 40, 50))
	plain(tag, 15, { Text = "TRAIL" }, 2)
	local offerName = plain(offer, 20, { Position = UDim2.fromOffset(72, 9), Size = UDim2.new(1, -184, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, 3)
	local offerXP = plain(offer, 22, { Position = UDim2.fromOffset(72, 35), Size = UDim2.new(1, -184, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 232, 80), ZIndex = 3 }, 4)
	-- 70 high: still 44 pixels on the smallest phone.
	local offerBuy, offerPrice = button(offer, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(100, 70), ZIndex = 3 }, "", rgb(70, 215, 50))
	local offerTrail: any, offerIcon: Frame?, offerAffordable = nil, nil, nil :: boolean?
	offerBuy.Activated:Connect(function()
		if offerTrail then
			ui.onPurchase("Trail", offerTrail.Id)
		end
	end)
	-- The server banner covers the top of the screen. What it would cover steps aside.
	function ui.setOfferHidden(hidden: boolean)
		ui.BannerUp = hidden
	end
	table.insert(steps, function()
		-- Nothing half-hidden behind an open panel.
		cashNote.Visible = ui.OpenPanel == nil
		xpHolder.Visible = ui.OpenPanel == nil
		local show = offerTrail ~= nil and not (ui.BannerUp and ui.HudKind == "Phone") and not ui.HudAway and ui.OpenPanel == nil and not ui.isCharging()
		if show ~= offer.Visible then
			offer.Visible = show
			if show then
				springFrom(offerSpring, 0.6)
			end
		end
	end)
	local function setOffer(trail: any, cash: number)
		if trail and trail ~= offerTrail then
			offerName.Text = string.upper((string.gsub(trail.Name, " Trail$", ""))) -- the tag says what it is
			offerXP.Text = `x{trail.XP} XP`
			offerPrice.Text = "$" .. GameConfig.format(trail.Cost)
			if offerIcon then
				offerIcon:Destroy()
			end
			offerIcon = UIIcons.make("Trail", 52, { ZIndex = 2 }, offerTile, { Colors = trail.Colors })
		end
		offerTrail = trail
		local affordable = trail ~= nil and cash >= trail.Cost
		if affordable ~= offerAffordable then
			offerAffordable = affordable
			Kit.tint(offerBuy, if affordable then rgb(70, 215, 50) else rgb(128, 122, 156))
			if affordable then
				punch(offerSpring, 0.15)
			end
		end
	end

	-- XP BAR (bottom centre)
	local xp = make("Frame", { Name = "XP", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(440, 30), BackgroundColor3 = BASE }, xpHolder)
	round(xp, 9)
	outline(xp, 5)
	local xpFill = make("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, xp)
	round(xpFill, 9)
	shade(xpFill, rgb(50, 170, 255))
	Kit.stripes(xpFill, WHITE, 0.2, 9, 30)
	Kit.addShine(xpFill, 9, 2.8)
	local xpSpring, lastLevel, lastXP = spring(xp), nil :: number?, 0
	local xpText = plain(xp, 18, { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -16, 1, 0), ZIndex = 2 }, 3)
	local levelBadge = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, -4, 0.5, 0), Size = UDim2.fromOffset(56, 56), ZIndex = 3 }, xp)
	round(levelBadge, 12)
	outline(levelBadge, 5)
	shade(levelBadge, rgb(255, 160, 20))
	Kit.rim(levelBadge, 12)
	plain(levelBadge, 12, { Text = "LEVEL", Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 14) }, 2)
	local levelText = text(levelBadge, { Position = UDim2.fromOffset(6, 21), Size = UDim2.new(1, -12, 0, 28) }, 3)
	function ui.setXP(level: number, amount: number, needed: number)
		local part = math.clamp(amount / needed, 0, 1)
		TweenService:Create(xpFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(part, 1) }):Play()
		if lastLevel and level > lastLevel then
			punch(xpSpring, 0.22)
		elseif lastLevel and amount > lastXP then
			punch(xpSpring, 0.04)
		end
		lastLevel, lastXP = level, amount
		levelText.Text = tostring(level)
		xpText.Text = `{GameConfig.format(amount)} / {GameConfig.format(needed)} XP`
	end

	-- WHERE IT ALL GOES
	local menuScale = make("UIScale", {}, menu)
	local LEFT_OUT, RIGHT_OUT = UDim2.fromOffset(-460, 0), UDim2.fromOffset(460, 0)
	-- Touch screens: the thumbstick owns the bottom left, so the stats sit up beside the tiles.
	ui.addHudPart(menu, function(kind)
		local touch = kind ~= "Desktop"
		menuScale.Scale = if touch then 0.84 else 1 -- the last tile stays above the thumbstick
		menu.AnchorPoint = Vector2.new(0, if touch then 0 else 0.5)
		return if touch then UDim2.fromOffset(12, 10) else UDim2.new(0, 14, 0.5, -76), LEFT_OUT
	end)
	ui.addHudPart(stats, function(kind)
		local touch = kind ~= "Desktop"
		stats.AnchorPoint = Vector2.new(0, if touch then 0 else 1)
		return if touch then UDim2.fromOffset(124, 4) else UDim2.new(0, 14, 1, -14), LEFT_OUT
	end)
	ui.addHudPart(gear, function()
		return UDim2.new(1, -12, 0, 156), RIGHT_OUT
	end)
	ui.addHudPart(xp, function()
		return UDim2.new(0.5, 24, 1, -18), UDim2.fromOffset(0, 120)
	end)
	-- Phones have no leaderboard, so the card gets that corner. It hides for a flight by itself.
	ui.addHudPart(offer, function(kind, bottom)
		local phone = kind == "Phone"
		-- Desktop: higher up, so the long hint over a creature you hold fits beneath it.
		local gap = if kind == "Desktop" then 50 else 14
		offer.AnchorPoint = Vector2.new(1, if phone then 0 else 1)
		return if phone then UDim2.new(1, -12, 0, -8) else UDim2.new(1, -14, 1, -(bottom + LUCK_ROOM + gap)), UDim2.new()
	end)

	-- The HUD slides away for a flight and comes back after it.
	function ui.slideHud(away: boolean)
		ui.HudAway = away
		local info = TweenInfo.new(if calm() then 0 else 0.35, if away then Enum.EasingStyle.Quad else Enum.EasingStyle.Back)
		for _, part in parts do
			TweenService:Create(part.Item, info, { Position = if away then part.Home + part.Away else part.Home }):Play()
		end
	end
	function ui.placeHud(touch: boolean)
		local height = (workspace.CurrentCamera :: Camera).ViewportSize.Y
		local scale = screen:FindFirstChildOfClass("UIScale")
		ui.HudKind = if height < 500 then "Phone" elseif touch then "Tablet" else "Desktop"
		-- Roblox's jump button reaches 210 pixels up on a tablet.
		local bottom = if ui.HudKind == "Tablet" then 210 / (if scale then scale.Scale else 1) + 14 else 14
		for _, part in parts do
			part.Home, part.Away = part.Place(ui.HudKind, bottom)
		end
		ui.slideHud(ui.HudAway)
	end

	local lastStrength: number?, lastDice: number? = nil, nil
	function ui.refresh(data: any)
		local cash = data.Cash
		if cashShown and cash > cashGoal then
			-- A small tick for passive income, a real punch for sales and offline cash.
			local big = cash - cashGoal > data.Income * 3
			punch(cashSpring, if big then 0.25 else 0.05)
			cashGlow = if big then 1 else 0.5
		end
		cashShown = cashShown or cash
		cashGoal, cashIncome = cash, data.Income
		if lastStrength and data.Strength > lastStrength then
			punch(strengthSpring, 0.22)
		end
		lastStrength = data.Strength
		ui.Strength.Text = GameConfig.format(data.Strength)
		local dice = GameConfig.getSlingshot(data.Slingshot).Dice
		if lastDice and dice > lastDice then
			punch(diceSpring, 0.35)
		end
		lastDice = dice
		ui.Dice.Text = tostring(dice)
		ui.setXP(data.Level, data.XP, GameConfig.getXPNeeded(data.Level))

		local canShop, canRebirth = ui.refreshPanels(data)
		setShopBadge(canShop)
		setRebirthBadge(canRebirth)
		setOffer(ui.nextOffer(data), if data.Infinite then math.huge else cash)
	end
end

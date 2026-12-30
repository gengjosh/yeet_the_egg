--!strict
-- UIPanels: the Shop, Rebirth, Odds and Settings panels, and the tabs beside them.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))
local UIIcons = require(script.Parent:WaitForChild("UIIcons"))

local INK, WHITE, BASE, SOFT = Kit.INK, Kit.WHITE, Kit.BASE, Kit.SOFT
local make, calm, spring, punch, springFrom = Kit.make, Kit.calm, Kit.spring, Kit.punch, Kit.springFrom
local addShine, round, outline, shade = Kit.addShine, Kit.round, Kit.outline, Kit.shade
local plain, button, tint, stripes, rim = Kit.plain, Kit.button, Kit.tint, Kit.stripes, Kit.rim
local rgb = Color3.fromRGB
local LEFT = Enum.TextXAlignment.Left
local YELLOW = rgb(255, 232, 70)
type Spring = any

-- Design pixels. The header is wider than the body and overlaps its top edge.
local WIDTH, HEIGHT, OVERHANG, HEADER = 808, 604, 14, 84
local SHIFT = -50 -- panels sit left of centre, leaving room for the tabs
local STRENGTH_HEIGHT, GAP = 180, 14
local BLUR = 14

return function(ui: any, screen: ScreenGui, flashGui: ScreenGui)
	-- PANELS
	local panels: { [string]: { Frame: Frame, Spring: Spring, Token: number } } = {}
	ui.OpenPanel = nil :: string?
	-- Dims the world (not the HUD) behind an open panel, and softens it.
	local dim = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(18, 10, 40), BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, ZIndex = 0 }, flashGui)
	local blur = make("BlurEffect", { Name = "PanelBlur", Size = 0, Enabled = false }, Lighting)
	local function setBackdrop(open: boolean)
		TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = if open then 0.5 else 1 }):Play()
		if open and calm() then
			return
		end
		if open then
			blur.Enabled = true
		end
		TweenService:Create(blur, TweenInfo.new(0.2), { Size = if open then BLUR else 0 }):Play()
		if not open then
			task.delay(0.25, function()
				if not ui.OpenPanel then
					blur.Enabled = false
				end
			end)
		end
	end

	local panelHeight = HEIGHT
	local function panel(name: string, title: string, color: Color3, icon: string?): ScrollingFrame
		local frame = make("Frame", { Name = name, Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, SHIFT, 0.5, 4), Size = UDim2.fromOffset(WIDTH, panelHeight), ZIndex = 40, Active = true }, screen)
		local body = make("Frame", { Name = "Body", Position = UDim2.fromOffset(OVERHANG, HEADER - 10), Size = UDim2.new(1, -OVERHANG * 2, 1, 10 - HEADER), BackgroundColor3 = BASE, BorderSizePixel = 0, Active = true }, frame)
		round(body, 10)
		outline(body, 6)
		rim(body, 10, rgb(130, 122, 190), 0.35)

		local list = make("ScrollingFrame", { Name = "List", Position = UDim2.fromOffset(OVERHANG + 8, HEADER + 4), Size = UDim2.new(1, -OVERHANG * 2 - 16, 1, -HEADER - 14), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 10, ScrollBarImageColor3 = SOFT, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 2 }, frame)
		make("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 24) }, list)
		make("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }, list)

		local header = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, HEADER), BorderSizePixel = 0, Active = true, ZIndex = 3 }, frame)
		round(header, 8)
		outline(header, 6)
		shade(header, color)
		stripes(header, WHITE, 0.16, 8, 45)
		stripes(header, WHITE, 0.16, 8, -45)
		rim(header, 8)
		addShine(header, 8, 5)
		UIIcons.make(icon or name, 112, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(68, 36), ZIndex = 3 }, header)
		plain(header, 52, { Text = title, Position = UDim2.fromOffset(136, 0), Size = UDim2.new(1, -230, 1, 0), TextXAlignment = LEFT, ZIndex = 3 }, 6)
		-- On touch screens the panel covers the money, so it is up here too.
		local money = plain(header, 38, { Name = "Money", Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -100, 0, 0), Size = UDim2.new(0, 260, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = rgb(120, 255, 120), ZIndex = 3 }, 5)
		frame:GetPropertyChangedSignal("Visible"):Connect(function()
			money.Visible = ui.HudKind ~= "Desktop"
			money.Text = ui.Cash.Text
		end)
		task.defer(function()
			ui.Cash:GetPropertyChangedSignal("Text"):Connect(function()
				if frame.Visible then
					money.Text = ui.Cash.Text
				end
			end)
		end)
		local close = button(header, { Name = "Close", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(72, 72), ZIndex = 4 }, "X", rgb(255, 60, 70))
		close.Activated:Connect(function()
			if ui.OpenPanel == name then
				ui.togglePanel(nil)
			end
		end)
		panels[name] = { Frame = frame, Spring = spring(frame), Token = 0 }
		return list
	end

	ui.makePanel = panel

	-- Short screens (phones) get a shorter panel; its list scrolls anyway.
	local tabScale: UIScale
	function ui.fitPanels(room: number)
		tabScale.Scale = math.min((room - 16) / 590, 1)
		panelHeight = math.min(HEIGHT, room - 28)
		for _, item in panels do
			item.Frame.Size = UDim2.fromOffset(WIDTH, panelHeight)
		end
	end

	-- TABS: icons beside the open panel. They switch panels but never close one.
	local shop: ScrollingFrame
	local shopSection = "Strength"
	local tabs: { any } = {}
	local tabColumn = make("Frame", { Name = "PanelTabs", Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, SHIFT + WIDTH / 2 + 74, 0.5, 20), Size = UDim2.fromOffset(132, 590), ZIndex = 41 }, screen)
	make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, tabColumn)
	tabScale = make("UIScale", {}, tabColumn)
	local function refreshTabs()
		tabColumn.Visible = ui.OpenPanel == "Shop" or ui.OpenPanel == "Rebirth" or ui.OpenPanel == "Odds" or ui.OpenPanel == "Slingshots"
		for _, tab in tabs do
			local active = tab.Panel == ui.OpenPanel and (tab.Section == nil or tab.Section == shopSection)
			if active ~= tab.Active then
				tab.Active = active
				tab.Label.TextColor3 = if active then YELLOW else WHITE
				if active then
					punch(tab.Spring, 0.16)
				end
			end
		end
	end
	local function trailsAt(): number
		-- CanvasPosition is in screen pixels, so the layout scale applies.
		local scale = screen:FindFirstChildOfClass("UIScale")
		return (STRENGTH_HEIGHT + GAP) * (if scale then scale.Scale else 1)
	end
	local function addTab(order: number, caption: string, icon: string, panelName: string, section: string?)
		local item = make("TextButton", { Name = caption, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 108), LayoutOrder = order }, tabColumn)
		-- The holder keeps its size, so a bouncing tab doesn't shove its neighbours.
		local content = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, item)
		UIIcons.make(icon, 74, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2) }, content)
		local label = plain(content, 21, { Text = caption, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 28), ZIndex = 3 }, 4)
		local tab = { Panel = panelName, Section = section, Label = label, Spring = spring(content), Active = false }
		table.insert(tabs, tab)
		item.MouseEnter:Connect(function()
			punch(tab.Spring, 0.08)
		end)
		item.Activated:Connect(function()
			if ui.OpenPanel ~= panelName then
				ui.togglePanel(panelName)
			end
			if section then
				-- Next frame, once a panel that was hidden has been laid out.
				task.defer(function()
					shop.CanvasPosition = Vector2.new(0, if section == "Trails" then trailsAt() else 0)
					shopSection = section
					refreshTabs()
				end)
			end
		end)
	end
	addTab(1, "Strength", "Strength", "Shop", "Strength")
	addTab(2, "Trails", "Trail", "Shop", "Trails")
	addTab(5, "Slings", "Slingshot", "Slingshots")
	addTab(3, "Rebirth", "Rebirth", "Rebirth")
	addTab(4, "Odds", "Odds", "Odds")

	function ui.togglePanel(name: string?)
		local before = ui.OpenPanel
		ui.OpenPanel = if name and ui.OpenPanel ~= name then name else nil
		if before ~= ui.OpenPanel then
			setBackdrop(ui.OpenPanel ~= nil)
			-- The thumbstick and jump button would cover the panel.
			GuiService.TouchControlsEnabled = ui.OpenPanel == nil
		end
		for key, item in panels do
			local open = key == ui.OpenPanel
			if open and (item.Spring.Goal ~= 1 or not item.Frame.Visible) then
				item.Token += 1
				item.Spring.Goal = 1
				springFrom(item.Spring, 0.6)
				item.Frame.Rotation = if calm() then 0 else -3
				item.Frame.Visible = true
				TweenService:Create(item.Frame, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
			elseif not open and item.Frame.Visible and item.Spring.Goal == 1 then
				item.Token += 1
				local token = item.Token
				-- Spring towards small, then hide before it can bounce.
				item.Spring.Goal, item.Spring.Awake = 0.55, true
				task.delay(if calm() then 0 else 0.1, function()
					if item.Token == token then
						item.Frame.Visible = false
					end
				end)
			end
		end
		refreshTabs()
	end

	-- CARDS: outlined banners, each with its own gradient.
	local function cardFrame(parent: Instance, order: number, size: UDim2, from: Color3, to: Color3): Frame
		local item = make("Frame", { Size = size, LayoutOrder = order, BackgroundColor3 = WHITE, BorderSizePixel = 0 }, parent)
		round(item, 14)
		outline(item, 4)
		make("UIGradient", { Rotation = 12, Color = ColorSequence.new(from, to) }, item)
		stripes(item, INK, 0.09, 14)
		rim(item, 14, WHITE, 0.5)
		return item
	end
	local function cardIcon(card: GuiObject, kind: string, size: number, x: number, y: UDim, colors: { Color3 }?)
		UIIcons.make(kind, size, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(UDim.new(0, x), y), ZIndex = 2 }, card, if colors then { Colors = colors } else nil)
	end
	-- "before -> after" in big figures.
	local function change(card: GuiObject, size: number, position: UDim2, width: UDim, align: Enum.HorizontalAlignment, color: Color3): (TextLabel, TextLabel)
		local row = make("Frame", { BackgroundTransparency = 1, Position = position, Size = UDim2.new(width, UDim.new(0, size + 12)), ZIndex = 2 }, card)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 18), HorizontalAlignment = align, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, row)
		local before = plain(row, size, { LayoutOrder = 1, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X }, 5)
		local arrow = make("Frame", { LayoutOrder = 2, BackgroundTransparency = 1, Size = UDim2.fromOffset(42, 36) }, row)
		-- Drawn twice: a fat black arrow, then a coloured one on top.
		for pass, grow in { 7, 0 } do
			local function bar(x: number, y: number, length: number, turn: number)
				local item = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(length + grow, 8 + grow), Rotation = turn, BackgroundColor3 = if pass == 1 then INK else color, BorderSizePixel = 0, ZIndex = pass }, arrow)
				round(item, 4)
			end
			bar(19, 18, 34, 0)
			bar(30, 12, 22, 45)
			bar(30, 24, 22, -45)
		end
		local after = plain(row, size + 6, { LayoutOrder = 3, Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = color }, 5)
		return before, after
	end

	-- Green = affordable, grey = not yet, blue = already yours.
	local buyColors: { [string]: Color3 } = { Buy = rgb(80, 220, 40), Poor = rgb(128, 122, 158), Owned = rgb(40, 150, 255) }
	local buyStates: { [Instance]: string } = {}
	local function setBuyState(item: TextButton, state: string)
		if buyStates[item] ~= state then
			buyStates[item] = state
			tint(item, buyColors[state])
		end
	end
	local function buyButton(card: GuiObject, width: number, height: number): (TextButton, TextLabel)
		return button(card, { Name = "Buy", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(width, height), ZIndex = 3 }, "", buyColors.Buy)
	end

	-- onPurchase(kind, id) is assigned by ClientController.
	ui.onPurchase = function(_kind: string, _id: string?) end

	-- SHOP
	shop = panel("Shop", "Shop", rgb(255, 166, 20))
	local strengthCard = cardFrame(shop, 0, UDim2.new(1, 0, 0, STRENGTH_HEIGHT), rgb(255, 200, 50), rgb(255, 120, 30))
	cardIcon(strengthCard, "Strength", 146, 86, UDim.new(0.5, 0))
	local strengthTitle = plain(strengthCard, 38, { Text = "STRENGTH", Position = UDim2.fromOffset(172, 14), Size = UDim2.new(1, -372, 0, 44), TextXAlignment = LEFT, ZIndex = 2 }, 5)
	local strengthBefore, strengthAfter = change(strengthCard, 42, UDim2.fromOffset(172, 66), UDim.new(1, -372), Enum.HorizontalAlignment.Left, YELLOW)
	local strengthDetail = plain(strengthCard, 21, { Position = UDim2.fromOffset(172, 132), Size = UDim2.new(1, -372, 0, 30), TextXAlignment = LEFT, ZIndex = 2 }, 3)
	local strengthBuy, strengthCaption = buyButton(strengthCard, 176, 84)
	strengthBuy.Activated:Connect(function() ui.onPurchase("Strength") end)

	-- Near-white trails would swallow the white rim and lettering, so tone them down.
	local function cardColor(color: Color3): Color3
		local _, saturation = color:ToHSV()
		return if saturation < 0.3 then color:Lerp(rgb(84, 112, 190), 0.5) else color
	end
	local trailRows: { [string]: { Caption: TextLabel, Buy: TextButton, Trail: any } } = {}
	for index, trail in GameConfig.Trails do
		local card = cardFrame(shop, index, UDim2.new(1, 0, 0, 118), cardColor(trail.Colors[1]), cardColor(trail.Colors[2]))
		cardIcon(card, "Trail", 104, 70, UDim.new(0.5, 0), trail.Colors)
		plain(card, 28, { Text = trail.Name, Position = UDim2.fromOffset(142, 14), Size = UDim2.new(1, -350, 0, 34), TextXAlignment = LEFT, ZIndex = 2 }, 4)
		plain(card, 40, { Text = `x{trail.XP} XP`, Position = UDim2.fromOffset(142, 52), Size = UDim2.new(1, -350, 0, 48), TextXAlignment = LEFT, TextColor3 = YELLOW, ZIndex = 2 }, 5)
		local buy, caption = buyButton(card, 176, 70)
		buy.Activated:Connect(function() ui.onPurchase("Trail", trail.Id) end)
		trailRows[trail.Id] = { Caption = caption, Buy = buy, Trail = trail }
	end
	shop:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		local section = if shop.CanvasPosition.Y > trailsAt() * 0.5 then "Trails" else "Strength"
		if section ~= shopSection then
			shopSection = section
			refreshTabs()
		end
	end)

	-- REBIRTH
	local rebirth = panel("Rebirth", "Rebirth", rgb(20, 200, 150))
	local compare = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 172), LayoutOrder = 1 }, rebirth)
	local function compareCard(side: number, title: string, icon: string, from: Color3, to: Color3): (TextLabel, TextLabel)
		local item = cardFrame(compare, side, UDim2.new(0.5, -7, 1, 0), from, to)
		item.Position = UDim2.new(side * 0.5, side * 7, 0, 0)
		cardIcon(item, icon, 84, 56, UDim.new(0, 48))
		plain(item, 30, { Text = title, Position = UDim2.fromOffset(110, 24), Size = UDim2.new(1, -120, 0, 44), TextXAlignment = LEFT, ZIndex = 2 }, 4)
		return change(item, 44, UDim2.new(0, 0, 0, 98), UDim.new(1, 0), Enum.HorizontalAlignment.Center, YELLOW)
	end
	local moneyBefore, moneyAfter = compareCard(0, "MONEY", "Cash", rgb(90, 220, 90), rgb(20, 150, 90))
	local farBefore, farAfter = compareCard(1, "DISTANCE", "Distance", rgb(80, 190, 255), rgb(50, 100, 240))
	local function needRow(order: number, icon: string, color: Color3): (number, number, string) -> ()
		local row = cardFrame(rebirth, order, UDim2.new(1, 0, 0, 62), Kit.CARD, Kit.CARD)
		cardIcon(row, icon, 58, 40, UDim.new(0.5, 0))
		local rail = make("Frame", { Position = UDim2.fromOffset(78, 14), Size = UDim2.new(1, -94, 1, -28), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 2 }, row)
		round(rail, 8)
		outline(rail, 3)
		local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, rail)
		round(fill, 8)
		local gradient = shade(fill, color)
		local label = plain(rail, 22, { ZIndex = 2 }, 3)
		return function(have: number, need: number, message: string)
			local shown = if have >= need then buyColors.Buy else color
			gradient.Color = ColorSequence.new(shown:Lerp(WHITE, 0.3), shown:Lerp(INK, 0.08))
			local part = if need > 0 then math.clamp(have / need, 0, 1) else 1
			fill.Visible = part > 0
			fill.Size = UDim2.fromScale(math.max(part, 0.03), 1)
			label.Text = message
		end
	end
	local setNeedCash = needRow(2, "Cash", rgb(255, 170, 30))
	local setNeedStrength = needRow(3, "Strength", rgb(255, 120, 50))
	plain(rebirth, 20, { Name = "Note", Text = "Resets Cash and Strength. You keep your creatures, trails and slingshots.", Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 4, TextColor3 = rgb(255, 190, 200) }, 3)
	local rebirthBuy = button(rebirth, { Name = "Buy", Size = UDim2.new(1, 0, 0, 82), LayoutOrder = 5 }, "REBIRTH!", buyColors.Buy)
	rebirthBuy.Activated:Connect(function() ui.onPurchase("Rebirth") end)

	-- SETTINGS: each is a saved switch. The server answers through the attribute.
	local settings = panel("Settings", "Settings", rgb(70, 130, 240))
	local function switch(order: number, attribute: string, title: string, note: string)
		local item = cardFrame(settings, order, UDim2.new(1, 0, 0, 118), rgb(64, 70, 150), rgb(44, 42, 96))
		plain(item, 30, { Text = title, Position = UDim2.fromOffset(22, 16), Size = UDim2.new(1, -230, 0, 38), TextXAlignment = LEFT, ZIndex = 2 }, 4)
		plain(item, 20, { Text = note, TextWrapped = true, TextColor3 = SOFT, Position = UDim2.fromOffset(22, 56), Size = UDim2.new(1, -230, 0, 50), TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 2 })
		local flip, caption = button(item, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(160, 78), ZIndex = 3 }, "", WHITE)
		local me = Players.LocalPlayer
		local function show()
			local on = me:GetAttribute(attribute) == true
			caption.Text = if on then "ON" else "OFF"
			tint(flip, if on then rgb(70, 215, 50) else rgb(128, 122, 156))
		end
		show()
		me:GetAttributeChangedSignal(attribute):Connect(show)
		flip.Activated:Connect(function()
			ReplicatedStorage.Remotes.SetSetting:FireServer(attribute, me:GetAttribute(attribute) ~= true)
		end)
	end
	switch(1, "ReduceEffects", "Reduce shake and flashes", "Calmer camera, no bright flashes, fewer particles.")
	switch(2, "FastReveal", "Fast hatching", "Plays the egg hatch at more than double speed.")
	-- Three choices, one after the other. CreatureEffects reads the attribute.
	do
		local item = cardFrame(settings, 3, UDim2.new(1, 0, 0, 118), rgb(64, 70, 150), rgb(44, 42, 96))
		plain(item, 30, { Text = "Other players' effects", Position = UDim2.fromOffset(22, 16), Size = UDim2.new(1, -230, 0, 38), TextXAlignment = LEFT, ZIndex = 2 }, 4)
		plain(item, 20, { Text = "Ribbons and lights around creatures that aren't yours.", TextWrapped = true, TextColor3 = SOFT, Position = UDim2.fromOffset(22, 56), Size = UDim2.new(1, -230, 0, 50), TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 2 })
		local flip, caption = button(item, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(160, 78), ZIndex = 3 }, "", WHITE)
		local me = Players.LocalPlayer
		local NEXT, COLORS = { Full = "Low", Low = "Off", Off = "Full" }, { Full = rgb(70, 215, 50), Low = rgb(255, 170, 40), Off = rgb(128, 122, 156) }
		local function now(): string
			return me:GetAttribute("OthersEffects") or "Full"
		end
		local function show()
			caption.Text = string.upper(now())
			tint(flip, COLORS[now()])
		end
		show()
		me:GetAttributeChangedSignal("OthersEffects"):Connect(show)
		flip.Activated:Connect(function()
			ReplicatedStorage.Remotes.SetSetting:FireServer("OthersEffects", NEXT[now()])
		end)
	end
	-- A volume, in steps of a fifth. A missing attribute means full.
	local function volume(order: number, attribute: string, title: string, note: string)
		local item = cardFrame(settings, order, UDim2.new(1, 0, 0, 118), rgb(64, 70, 150), rgb(44, 42, 96))
		plain(item, 30, { Text = title, Position = UDim2.fromOffset(22, 16), Size = UDim2.new(1, -350, 0, 38), TextXAlignment = LEFT, ZIndex = 2 }, 4)
		plain(item, 20, { Text = note, TextWrapped = true, TextColor3 = SOFT, Position = UDim2.fromOffset(22, 56), Size = UDim2.new(1, -350, 0, 50), TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 2 })
		local me = Players.LocalPlayer
		local shown = plain(item, 30, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -100, 0.5, 0), Size = UDim2.fromOffset(110, 60), ZIndex = 3 }, 4)
		local function show()
			shown.Text = `{math.round((me:GetAttribute(attribute) or 1) * 100)}%`
		end
		show()
		me:GetAttributeChangedSignal(attribute):Connect(show)
		for side, caption in { [-1] = "-", [1] = "+" } do
			local item2 = button(item, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, if side > 0 then -18 else -216, 0.5, 0), Size = UDim2.fromOffset(78, 78), ZIndex = 3 }, caption, rgb(90, 130, 255))
			item2.Activated:Connect(function()
				local now = math.round((me:GetAttribute(attribute) or 1) * 5)
				ReplicatedStorage.Remotes.SetSetting:FireServer(attribute, math.clamp(now + side, 0, 5) / 5)
			end)
		end
	end
	do
		local item = cardFrame(settings, 6, UDim2.new(1, 0, 0, 118), rgb(64, 70, 150), rgb(44, 42, 96))
		plain(item, 30, { Text = "Replay intro", Position = UDim2.fromOffset(22, 16), Size = UDim2.new(1, -230, 0, 38), TextXAlignment = LEFT, ZIndex = 2 }, 4)
		plain(item, 20, { Text = "Watch the big opening again. Nothing you own changes.", TextWrapped = true, TextColor3 = SOFT, Position = UDim2.fromOffset(22, 56), Size = UDim2.new(1, -230, 0, 50), TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 2 })
		local start = button(item, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(160, 78), ZIndex = 3 }, "PLAY", rgb(70, 215, 50))
		start.Activated:Connect(function()
			ui.playIntro()
		end)
	end
	volume(4, "EffectsVolume", "Effects volume", "Dice, eggs, creatures and buttons.")
	volume(5, "MusicVolume", "Music volume", "The tune in the hub and the meteor shower.")


	-- The cheapest trail the player doesn't own yet, or nil when they have them all.
	function ui.nextOffer(stats: any): any
		local owned = string.split(stats.OwnedTrails, ",")
		local best: any = nil
		for _, trail in GameConfig.Trails do
			if trail.Cost > 0 and not table.find(owned, trail.Id) and (best == nil or trail.Cost < best.Cost) then
				best = trail
			end
		end
		return best
	end

	-- Returns whether anything in the shop, and a rebirth, is affordable right now.
	function ui.refreshPanels(stats: any): (boolean, boolean)
		-- A dev with infinite money can afford everything.
		local cash = if stats.Infinite then math.huge else stats.Cash
		strengthCaption.Text = "$" .. GameConfig.format(GameConfig.getStrengthCost(stats.StrengthBought))
		local canShop = cash >= GameConfig.getStrengthCost(stats.StrengthBought)
		setBuyState(strengthBuy, if canShop then "Buy" else "Poor")
		strengthTitle.Text = `+{GameConfig.getStrengthGain(stats.StrengthBought)} STRENGTH`
		strengthBefore.Text = GameConfig.commas(stats.Strength)
		strengthAfter.Text = GameConfig.commas(stats.Strength + GameConfig.getStrengthGain(stats.StrengthBought))
		strengthDetail.Text = `Clean throw: {GameConfig.commas(math.min(GameConfig.getMaxDistance(stats.Strength, stats.Rebirths) * GameConfig.getSlingshot(stats.Slingshot).Power, GameConfig.MaxDistance))}m`
		local owned = string.split(stats.OwnedTrails, ",")
		for id, row in trailRows do
			local mine = table.find(owned, id) ~= nil
			local affordable = not mine and cash >= row.Trail.Cost
			canShop = canShop or affordable
			setBuyState(row.Buy, if mine then "Owned" elseif affordable then "Buy" else "Poor")
			row.Caption.Text = if stats.Trail == id then "EQUIPPED"
				elseif mine then "EQUIP"
				else "$" .. GameConfig.format(row.Trail.Cost)
		end

		local nextCount = stats.Rebirths + 1
		local cost, needed = GameConfig.getRebirthCost(stats.Rebirths), GameConfig.getRebirthStrength(stats.Rebirths)
		moneyBefore.Text, moneyAfter.Text = `x{GameConfig.getRebirthMoney(stats.Rebirths)}`, `x{GameConfig.getRebirthMoney(nextCount)}`
		farBefore.Text, farAfter.Text = `x{GameConfig.getRebirthDistance(stats.Rebirths)}`, `x{GameConfig.getRebirthDistance(nextCount)}`
		setNeedCash(cash, cost, `${GameConfig.format(stats.Cash)} / ${GameConfig.format(cost)}`)
		setNeedStrength(stats.Strength, needed, `{GameConfig.format(stats.Strength)} / {GameConfig.format(needed)} Strength`)
		local canRebirth = cash >= cost and stats.Strength >= needed
		setBuyState(rebirthBuy, if canRebirth then "Buy" else "Poor")
		return canShop, canRebirth
	end
end

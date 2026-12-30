--!strict
-- DevPanel: the window for dev tools. It only asks; DevService on the server
-- checks who is asking and does the work.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local OPEN_KEY = Enum.KeyCode.P
local rgb = Color3.fromRGB
local OFF, ON, GO, DANGER = rgb(92, 84, 160), rgb(255, 150, 30), rgb(70, 205, 50), rgb(235, 50, 64)

local DevPanel = {}

function DevPanel.start(ui: any)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Dev") :: RemoteFunction
	local built = false
	local state: any = nil
	local refreshers: { () -> () } = {}

	local function ask(action: string, a: any?, b: any?): boolean
		local ok, message, newState = remote:InvokeServer(action, a, b)
		if newState then
			state = newState
			for _, refresh in refreshers do
				refresh()
			end
		end
		if built and message and message ~= "" then
			ui.toast(message, ok)
		end
		return ok
	end

	local function build()
		local list = ui.makePanel("Dev", "Dev Panel", rgb(110, 90, 240))
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end
		local function heading(message: string): TextLabel
			return Kit.plain(list, 24, { Text = message, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = nextOrder(), TextXAlignment = Enum.TextXAlignment.Left }, 3)
		end
		local function grid(columns: number, height: number): Frame
			local frame = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder() }, list)
			Kit.make("UIGridLayout", { CellPadding = UDim2.fromOffset(12, 12), CellSize = UDim2.new(1 / columns, -12, 0, height), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
			return frame
		end
		-- `isOn` lights the button up while it is the current choice.
		local function add(parent: Frame, caption: string, color: Color3, run: () -> (), isOn: (() -> boolean)?): (TextButton, TextLabel)
			local item, label = Kit.button(parent, { Name = caption, LayoutOrder = #parent:GetChildren() }, caption, color)
			item.Activated:Connect(run)
			if isOn then
				local function refresh()
					Kit.tint(item, if isOn() then ON else color)
				end
				table.insert(refreshers, refresh)
				refresh()
			end
			return item, label
		end

		Kit.plain(list, 21, { Text = "Only you can see this panel.", Size = UDim2.new(1, 0, 0, 28), LayoutOrder = nextOrder(), TextColor3 = Kit.SOFT, TextXAlignment = Enum.TextXAlignment.Left }, 3)

		heading("MONEY")
		local money = grid(4, 60)
		for _, amount in state.Money do
			add(money, "+$" .. GameConfig.format(amount), GO, function()
				ask("Money", amount)
			end)
		end
		local _, infinite = add(money, "INFINITE: OFF", OFF, function()
			ask("Infinite")
		end, function()
			return state.Infinite
		end)
		table.insert(refreshers, function()
			infinite.Text = if state.Infinite then "INFINITE: ON" else "INFINITE: OFF"
		end)

		heading("SLINGSHOT TIER")
		local slingshots = grid(4, 60)
		for tier, slingshot in GameConfig.Slingshots do
			add(slingshots, `{tier} {slingshot.Name}`, OFF, function()
				ask("Slingshot", tier)
			end, function()
				return state.Slingshot == tier
			end)
		end

		heading("SPAWN A CREATURE")
		local chosen, size = GameConfig.Pets.Common[1], "Normal"
		local function repaint()
			for _, refresh in refreshers do
				refresh()
			end
		end
		local creatures = grid(4, 56)
		for _, tier in GameConfig.TierOrder do
			for _, name in GameConfig.Pets[tier] do
				add(creatures, name, GameConfig.Tiers[tier].Color:Lerp(Kit.INK, 0.35), function()
					chosen = name
					repaint()
				end, function()
					return chosen == name
				end)
			end
		end
		local sizes = grid(4, 60)
		for _, item in GameConfig.Sizes do
			add(sizes, item.Name, OFF, function()
				size = item.Name
				repaint()
			end, function()
				return size == item.Name
			end)
		end
		local spawnRow = grid(1, 68)
		local _, spawnLabel = add(spawnRow, "SPAWN", GO, function()
			ask("Spawn", chosen, size)
		end)
		local function nameSpawn()
			spawnLabel.Text = `SPAWN {string.upper(size)} {string.upper(chosen)}`
		end
		table.insert(refreshers, nameSpawn)

		-- One row of choices for the next launch.
		local function force(title: string, action: string, field: string, options: { { Caption: string, Value: any, Color: Color3 } })
			heading(`NEXT LAUNCH: {title} (tap again to clear)`)
			local row = grid(4, 60)
			for _, option in options do
				add(row, option.Caption, option.Color:Lerp(Kit.INK, 0.35), function()
					ask(action, option.Value)
				end, function()
					return state[field] == option.Value
				end)
			end
		end
		local function fromLayer(layer: { any }): { any }
			local options = {}
			for _, item in layer do
				if item.Weight > 0 then
					table.insert(options, { Caption = item.Name, Value = item.Name, Color = item.Color })
				end
			end
			return options
		end
		heading("NEXT LAUNCH: DICE (tap a die to change it)")
		local diceRow = grid(GameConfig.MaxDice, 60)
		for index = 1, GameConfig.MaxDice do
			local _, label = add(diceRow, `Die {index}`, OFF, function()
				ask("Dice", index, (state.Dice[index] + 1) % 7)
			end, function()
				return state.Dice[index] > 0
			end)
			table.insert(refreshers, function()
				label.Text = if state.Dice[index] > 0 then tostring(state.Dice[index]) else "?"
			end)
		end
		local allDice = grid(3, 60)
		for _, option in { { "ALL 1s", 1 }, { "ALL 6s", 6 }, { "ROLL THEM ALL", 0 } } :: { any } do
			add(allDice, option[1], OFF, function()
				ask("Dice", 0, option[2])
			end)
		end

		local rarities = {}
		for _, tier in GameConfig.TierOrder do
			table.insert(rarities, { Caption = tier, Value = tier, Color = GameConfig.Tiers[tier].Color })
		end
		force("RARITY", "Rarity", "Tier", rarities)
		force("SIZE", "Size", "Size", fromLayer(GameConfig.Sizes))
		force("SKIN", "Skin", "Skin", fromLayer(GameConfig.Mutations))

		-- Everything here is written by the server.
		local counterTitle = heading("")
		local counters = grid(3, 60)
		for index, item in state.Counters.Items do
			local _, label = add(counters, item.Text, OFF, function()
				ask("Counter", item.Id)
			end)
			table.insert(refreshers, function()
				counterTitle.Text, label.Text = state.Counters.Title, state.Counters.Items[index].Text
			end)
		end

		heading("METEOR SHOWER (whole server)")
		local meteor = grid(1, 68)
		local _, meteorLabel = add(meteor, "START", rgb(235, 90, 40), function()
			ask("Meteor")
		end)
		table.insert(refreshers, function()
			meteorLabel.Text = if state.Meteor then "STOP THE METEOR SHOWER" else "START A METEOR SHOWER"
		end)

		heading("INTRO (only you see it)")
		local intro = grid(4, 60)
		add(intro, "PLAY INTRO", rgb(70, 190, 90), function()
			ui.playIntro()
		end)
		for _, shot in require(ReplicatedStorage.Modules.IntroConfig).Shots do
			add(intro, "TO " .. string.upper(shot.Name), OFF, function()
				ui.playIntro(shot.At)
			end)
		end

		heading("DANGER")
		local danger = grid(1, 68)
		local armedAt = -math.huge
		local resetLabel: TextLabel
		_, resetLabel = add(danger, "RESET MY DATA", DANGER, function()
			if os.clock() - armedAt < 3 then
				armedAt = -math.huge
				resetLabel.Text = "RESET MY DATA"
				ask("Reset")
				return
			end
			local now = os.clock()
			armedAt = now
			resetLabel.Text = "TAP AGAIN TO DELETE EVERYTHING"
			task.delay(3, function()
				if armedAt == now then
					resetLabel.Text = "RESET MY DATA"
				end
			end)
		end)
		repaint()
	end

	local opening = false
	local function toggle()
		if opening or ui.isCharging() then
			return
		end
		if ui.OpenPanel ~= "Dev" then
			opening = true
			local reached, allowed = pcall(ask, "Open")
			opening = false
			if not reached or not allowed then
				ui.toast("The dev panel isn't ready yet - try again", false)
				return
			end
			if not built then
				build()
				built = true
			end
		end
		ui.togglePanel("Dev")
	end

	local opener = Kit.button(ui.Screen, { Name = "DevButton", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0, 96), Size = UDim2.fromOffset(84, 52), ZIndex = 5 }, "DEV", rgb(110, 90, 240))
	opener.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, handled)
		if input.KeyCode == OPEN_KEY and not handled and not UserInputService:GetFocusedTextBox() then
			toggle()
		end
	end)
end

return DevPanel

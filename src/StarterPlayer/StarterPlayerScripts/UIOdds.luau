--!strict
-- UIOdds: the "Your Odds" panel. Every number comes from the same functions in
-- GameConfig that the server rolls with, so what it shows is what you get.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local make, plain, button, tint = Kit.make, Kit.plain, Kit.button, Kit.tint
local INK, WHITE, SOFT = Kit.INK, Kit.WHITE, Kit.SOFT
local rgb = Color3.fromRGB
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local YELLOW, OFF, ON, HOT = rgb(255, 232, 70), rgb(92, 84, 160), rgb(255, 150, 30), rgb(255, 96, 40)
local ROW, TALL = 62, 82 -- creatures get a second line for their names

return function(ui: any)
	local list = ui.makePanel("Odds", "Your Odds", rgb(165, 85, 255))
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local face = 0 -- the starting multiplier picked, or 0 for a whole launch
	local biome = 1
	local pickedBiome = false
	local stats: any = nil
	local shownKey = ""
	local refresh: () -> ()

	local function heading(message: string): TextLabel
		return plain(list, 24, { Text = message, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = nextOrder(), TextXAlignment = LEFT }, 3)
	end
	local function card(height: number): Frame
		local item = make("Frame", { Size = UDim2.new(1, 0, 0, height), LayoutOrder = nextOrder(), BackgroundColor3 = Kit.CARD, BorderSizePixel = 0 }, list)
		Kit.round(item, 14)
		Kit.outline(item, 4)
		Kit.rim(item, 14, WHITE, 0.6)
		return item
	end
	-- A name with a note under it on the left, the odds on the right.
	type Row = { Frame: Frame, Name: TextLabel, Note: TextLabel, Odds: TextLabel, Share: TextLabel }
	local function row(parent: Frame, index: number, height: number): Row
		local frame = make("Frame", { BackgroundColor3 = INK, BackgroundTransparency = if index % 2 == 0 then 0.8 else 1, BorderSizePixel = 0, Position = UDim2.fromOffset(6, 6 + (index - 1) * height), Size = UDim2.new(1, -12, 0, height) }, parent)
		Kit.round(frame, 8)
		return {
			Frame = frame,
			Name = plain(frame, 26, { Position = UDim2.fromOffset(14, 4), Size = UDim2.new(0.62, -14, 0, 32), TextXAlignment = LEFT }, 3),
			Note = plain(frame, 17, { Position = UDim2.fromOffset(14, 34), Size = UDim2.new(0.78, -14, 0, height - 38), TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = SOFT, TextWrapped = true }, 2),
			Odds = plain(frame, 26, { Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.new(0.5, -14, 0, 32), TextXAlignment = RIGHT, TextColor3 = YELLOW }, 3),
			Share = plain(frame, 17, { Position = UDim2.new(0.78, 0, 0, 34), Size = UDim2.new(0.22, -14, 0, 24), TextXAlignment = RIGHT, TextColor3 = SOFT }, 2),
		}
	end
	local function percent(chance: number): string
		local value = chance * 100
		if value >= 10 then
			return string.format("%.1f%%", value)
		elseif value >= 0.01 then
			return string.format("%.2f%%", value)
		end
		return "under 0.01%"
	end
	local function choices(columns: number, count: number, make1: (number) -> (string, Color3), pick: (number) -> (), isOn: (number) -> boolean): () -> ()
		local frame = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder() }, list)
		make("UIGridLayout", { CellPadding = UDim2.fromOffset(10, 10), CellSize = UDim2.new(1 / columns, -10, 0, 58), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
		local items = {}
		for index = 1, count do
			local caption, color = make1(index)
			local item = button(frame, { Name = caption, LayoutOrder = index }, caption, color)
			item.Activated:Connect(function()
				pick(index)
				refresh()
			end)
			items[index] = { Item = item, Color = color, On = false }
		end
		return function()
			for index, item in items do
				local on = isOn(index)
				if on ~= item.On then
					item.On = on
					tint(item.Item, if on then ON else item.Color)
				end
			end
		end
	end

	local summary = plain(list, 20, { Size = UDim2.new(1, 0, 0, 54), LayoutOrder = nextOrder(), TextWrapped = true, TextXAlignment = LEFT, TextColor3 = SOFT }, 3)

	heading("STARTING MULTIPLIER")
	local paintFaces = choices(5, #GameConfig.LuckDie + 1, function(index)
		return if index == 1 then "ANY ROLL" else "x" .. GameConfig.LuckDie[index - 1].Multiplier, OFF
	end, function(index)
		face = index - 1
	end, function(index)
		return face == index - 1
	end)
	heading("WHERE IT LANDS")
	local paintBiomes = choices(3, #GameConfig.Biomes, function(index)
		local item = GameConfig.Biomes[index]
		return if item.Start >= 1000 then `{item.Name} {item.Start / 1000}km+` else `{item.Name} {item.Start}m+`, item.Side
	end, function(index)
		biome, pickedBiome = index, true
	end, function(index)
		return biome == index
	end)

	local creatureTitle = heading("CREATURES")
	local tiers = card(#GameConfig.TierOrder * TALL + 12)
	local tierRows: { Row } = {}
	for index in GameConfig.TierOrder do
		tierRows[index] = row(tiers, index, TALL)
	end

	-- These never change: luck doesn't touch them.
	local function fixed(title: string, note: string, entries: { any }, describe: (any) -> (string, string, Color3)): { Row }
		heading(title)
		local frame = card(#entries * ROW + 12)
		local rows: { Row } = {}
		for index, entry in entries do
			local item = row(frame, index, ROW)
			local name, extra, color = describe(entry)
			item.Name.Text, item.Note.Text, item.Name.TextColor3 = name, extra, color
			item.Odds.Text, item.Share.Text = GameConfig.oneIn(1 / entry.Chance), percent(entry.Chance)
			rows[index] = item
		end
		plain(list, 17, { Text = note, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = nextOrder(), TextXAlignment = LEFT, TextColor3 = SOFT }, 2)
		return rows
	end
	fixed("SIZES", "The same for every egg. Luck doesn't change them.", GameConfig.getLayerOdds(GameConfig.Sizes), function(entry)
		local item = GameConfig.findByName(GameConfig.Sizes, entry.Name)
		return entry.Name, `earns x{item.Multiplier}`, item.Color
	end)
	fixed("SKINS", "The same for every egg. Luck doesn't change them.", GameConfig.getLayerOdds(GameConfig.Mutations), function(entry)
		local item = GameConfig.findByName(GameConfig.Mutations, entry.Name)
		return entry.Name, `earns x{item.Multiplier}`, item.Color:Lerp(WHITE, 0.25)
	end)
	local dieRows = fixed("THE GOLDEN DIE", "Rolled at every launch. It multiplies your luck for that egg.", GameConfig.getDieOdds(), function(entry)
		for _, item in GameConfig.LuckDie do
			if item.Multiplier == entry.Multiplier then
				return entry.Name, "", item.Color
			end
		end
		return entry.Name, "", WHITE
	end)

	function refresh()
		if not stats then
			return
		end
		local active = GameConfig.getMeteor()
		local boost = if active then GameConfig.Meteor.DieBoost else 1
		local slingshot = GameConfig.getSlingshot(stats.Slingshot)
		local base = GameConfig.getRebirthLuck(stats.Rebirths) * slingshot.Luck
		if not pickedBiome then
			local reach = GameConfig.getMaxDistance(stats.Strength, stats.Rebirths) * slingshot.Power
			biome = GameConfig.getBiomeIndex(math.min(reach, GameConfig.MaxDistance))
		end
		local key = `{active} {base} {face} {biome}`
		if key == shownKey then
			return
		end
		shownKey = key
		paintFaces()
		paintBiomes()

		local entries: { any }
		if face == 0 then
			entries = GameConfig.getLaunchOdds(biome, base, boost)
		else
			entries = GameConfig.getTierOdds(biome, base * GameConfig.LuckDie[face].Multiplier * boost)
		end
		local place = string.upper(GameConfig.Biomes[biome].Name)
		creatureTitle.Text = if face == 0 then `CREATURES IN {place}, ANY ROLL` else `CREATURES IN {place} AFTER AN x{GameConfig.LuckDie[face].Multiplier * boost}`
		for index, name in GameConfig.TierOrder do
			local item, chance = tierRows[index], 0
			for _, entry in entries do
				if entry.Name == name then
					chance = entry.Chance
				end
			end
			local names = GameConfig.Pets[name]
			item.Name.Text, item.Name.TextColor3 = name, GameConfig.Tiers[name].Color
			item.Odds.Text = if chance > 0 then GameConfig.oneIn(1 / chance) else "not here"
			item.Share.Text = if chance > 0 then percent(chance) else ""
			item.Note.Text = (if chance > 0 and #names > 1 then `Each {GameConfig.oneIn(#names / chance)}: ` else "") .. table.concat(names, ", ")
		end
		for index, item in dieRows do
			local multiplier = GameConfig.LuckDie[index].Multiplier
			item.Note.Text = if active then `METEOR SHOWER: counts as x{multiplier * boost}` else ""
			item.Note.TextColor3 = HOT
		end
		local luck = GameConfig.format(math.round(base * 100) / 100)
		summary.Text = (if active then `METEOR SHOWER: the multiplier counts {GameConfig.Meteor.DieBoost} times until it ends. ` else "")
			.. `Your own luck is x{luck} (rebirths and slingshot). A PERFECT! throw adds x{GameConfig.Launch.PerfectLuck}, FRAME PERFECT! x{GameConfig.Launch.FramePerfectLuck}.`
		summary.TextColor3 = if active then rgb(255, 170, 90) else SOFT
	end

	function ui.refreshOdds(newStats: any)
		stats = newStats
		refresh()
	end
	task.spawn(function()
		while true do -- a shower begins or ends
			task.wait(1)
			if ui.OpenPanel == "Odds" then
				refresh()
			end
		end
	end)
end

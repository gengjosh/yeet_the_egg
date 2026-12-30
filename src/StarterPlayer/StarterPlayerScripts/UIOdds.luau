--!strict
-- UIOdds: the "Odds" panel. Every number is a base chance from GameConfig, of getting this
-- rarity or better, or this size or bigger. The server never rolls with less than these, so
-- they are rounded against the player: what is written here is always the least.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Kit = require(script.Parent:WaitForChild("UIKit"))

local make, plain, button, tint = Kit.make, Kit.plain, Kit.button, Kit.tint
local INK, WHITE, SOFT = Kit.INK, Kit.WHITE, Kit.SOFT
local rgb = Color3.fromRGB
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local YELLOW, OFF, ON, HOT = rgb(255, 232, 70), rgb(92, 84, 160), rgb(255, 150, 30), rgb(255, 96, 40)
local ROW, TALL = 62, 82 -- creatures get a second line for their names
local MILESTONES = { 10, 100, 1000, 10000, 100000, 0 } -- dice totals; the last row is the best roll

return function(ui: any)
	local list = ui.makePanel("Odds", "Odds", rgb(165, 85, 255))
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local dice, pickedDice = 2, false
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
			Note = plain(frame, 17, { Position = UDim2.fromOffset(14, 34), Size = UDim2.new(0.68, -14, 0, height - 38), TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = SOFT, TextWrapped = true }, 2),
			Odds = plain(frame, 26, { Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.new(0.5, -14, 0, 32), TextXAlignment = RIGHT, TextColor3 = YELLOW }, 3),
			Share = plain(frame, 17, { Position = UDim2.new(0.68, 0, 0, 34), Size = UDim2.new(0.32, -14, 0, 24), TextXAlignment = RIGHT, TextColor3 = SOFT }, 2),
		}
	end
	-- Empty for what is nearly certain; its percent says enough.
	local function odds(chance: number): string
		local value = 1 / chance
		local step = if value < 10 then 0.1 elseif value < 1e6 then 1 else 10 ^ (3 * math.floor(math.log10(value) / 3) - 1)
		value = math.ceil(value / step - 1e-6) * step
		return if GameConfig.isChance(value) then GameConfig.oneIn(value) else ""
	end

	local function percent(chance: number): string
		local value = chance * 100
		if value >= 99.9999 then
			return "100%"
		elseif value >= 10 then
			return string.format("%.1f%%", math.floor(value * 10 + 1e-6) / 10)
		elseif value >= 0.01 then
			return string.format("%.2f%%", math.floor(value * 100 + 1e-6) / 100)
		end
		return "under 0.01%"
	end
	local function choices(columns: number, height: number, count: number, make1: (number) -> (string, Color3), pick: (number) -> (), isOn: (number) -> boolean): () -> ()
		local frame = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder() }, list)
		make("UIGridLayout", { CellPadding = UDim2.fromOffset(10, 10), CellSize = UDim2.new(1 / columns, -10, 0, height), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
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

	heading("HOW MANY DICE")
	local paintDice = choices(6, 58, GameConfig.MaxDice - 1, function(index)
		return `{index + 1} DICE`, OFF
	end, function(index)
		dice, pickedDice = index + 1, true
	end, function(index)
		return dice == index + 1
	end)
	heading("WHERE IT LANDS")
	local paintBiomes = choices(3, 74, #GameConfig.Biomes, -- two lines: "Sunken Kingdom" needs the width
		 function(index)
		local item = GameConfig.Biomes[index]
		return if item.Start >= 1000 then `{item.Name}\n{item.Start / 1000}km+` else `{item.Name}\n{item.Start}m+`, item.Side
	end, function(index)
		biome, pickedBiome = index, true
	end, function(index)
		return biome == index
	end)

	local creatureTitle = heading("CREATURES")
	plain(list, 17, { Text = "Base odds. Your real chances can be higher, never lower.", Size = UDim2.new(1, 0, 0, 24), LayoutOrder = nextOrder(), TextXAlignment = LEFT, TextColor3 = SOFT }, 2)
	local tiers = card(#GameConfig.TierOrder * TALL + 12)
	local tierRows: { Row } = {}
	for index in GameConfig.TierOrder do
		tierRows[index] = row(tiers, index, TALL)
	end

	-- The dice don't touch these. better: what stands after the percent.
	local function fixed(title: string, note: string, better: string, entries: { any }, describe: (any) -> (string, string, Color3)): { Row }
		heading(title)
		local frame = card(#entries * ROW + 12)
		local rows: { Row } = {}
		for index, entry in entries do
			local item = row(frame, index, ROW)
			local name, extra, color = describe(entry)
			item.Name.Text, item.Note.Text, item.Name.TextColor3 = name, extra, color
			item.Odds.Text, item.Share.Text = odds(if better ~= "" then entry.AtLeast else entry.Chance), percent(if better ~= "" then entry.AtLeast else entry.Chance) .. better
			rows[index] = item
		end
		plain(list, 17, { Text = note, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = nextOrder(), TextXAlignment = LEFT, TextColor3 = SOFT }, 2)
		return rows
	end
	fixed("SIZES", "The dice don't change these. Base odds of this size or bigger.", " or bigger", GameConfig.getLayerOdds(GameConfig.Sizes), function(entry)
		local item = GameConfig.findByName(GameConfig.Sizes, entry.Name)
		return entry.Name, `earns x{item.Multiplier}`, item.Color
	end)
	fixed("SKINS", "The dice don't change these.", "", GameConfig.getLayerOdds(GameConfig.Mutations), function(entry)
		local item = GameConfig.findByName(GameConfig.Mutations, entry.Name)
		return entry.Name, `earns x{item.Multiplier}`, item.Color:Lerp(WHITE, 0.25)
	end)
	-- What the picked number of dice can multiply up to.
	local diceTitle = heading("THE DICE")
	local diceCard = card(#MILESTONES * ROW + 12)
	local diceRows: { Row } = {}
	for index in MILESTONES do
		diceRows[index] = row(diceCard, index, ROW)
	end
	plain(list, 17, { Text = "Every die is a fair 1 to 6. Your luck is all of them multiplied together.", Size = UDim2.new(1, 0, 0, 24), LayoutOrder = nextOrder(), TextXAlignment = LEFT, TextColor3 = SOFT }, 2)

	function refresh()
		if not stats then
			return
		end
		local active = GameConfig.getMeteor()
		local boost = if active then GameConfig.Meteor.Boost else 1
		local slingshot = GameConfig.getSlingshot(stats.Slingshot)
		if not pickedDice then
			dice = slingshot.Dice
		end
		if not pickedBiome then
			local reach = GameConfig.getMaxDistance(stats.Strength, stats.Rebirths) * slingshot.Power
			biome = GameConfig.getBiomeIndex(math.min(reach, GameConfig.MaxDistance))
		end
		local key = `{active} {slingshot.Id} {dice} {biome}`
		if key == shownKey then
			return
		end
		shownKey = key
		paintDice()
		paintBiomes()

		local entries: { [string]: any } = {}
		for _, entry in GameConfig.getLaunchOdds(biome, dice, boost) do
			entries[entry.Name] = entry
		end
		creatureTitle.Text = `CREATURES IN {string.upper(GameConfig.Biomes[biome].Name)} WITH {dice} DICE`
		for index, name in GameConfig.TierOrder do
			local item, entry = tierRows[index], entries[name]
			local names = GameConfig.getCreatures(biome, name)
			item.Name.Text, item.Name.TextColor3 = name, GameConfig.Tiers[name].Color
			item.Odds.Text = if entry then odds(entry.AtLeast) else "not here"
			item.Share.Text = if entry then percent(entry.AtLeast) .. " or better" else ""
			-- All creatures of a rarity are equally likely.
			item.Note.Text = if not entry then "" else (if #names > 1 then `1 in {#names} each: ` else "") .. table.concat(names, ", ")
		end
		diceTitle.Text = `WHAT {dice} DICE CAN ROLL`
		local rolls, best = GameConfig.getDiceOdds(dice), 6 ^ dice
		for index, item in diceRows do
			-- The last row is every die on 6. Totals these dice can't reach say so.
			local goal = if index == #MILESTONES then best else MILESTONES[index]
			local chance = 0
			for _, roll in rolls do
				if roll.Total >= goal then
					chance = roll.AtLeast
					break
				end
			end
			item.Name.Text = if index == #MILESTONES then `All 6s: x{GameConfig.commas(best)}` else `x{GameConfig.commas(goal)} or more`
			item.Name.TextColor3 = if index == #MILESTONES then ON else WHITE
			item.Odds.Text = if chance > 0 then odds(chance) else "needs more dice"
			item.Share.Text = if chance > 0 then percent(chance) else ""
			item.Note.Text = if active and chance > 0 then `METEOR SHOWER: counts as x{GameConfig.commas(goal * boost)}` else ""
			item.Note.TextColor3 = HOT
		end
		summary.Text = (if active then `METEOR SHOWER: your dice total counts {boost} times until it ends. ` else "")
			.. `Your {slingshot.Name} slingshot rolls {slingshot.Dice} dice. These odds count every total they can make.`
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

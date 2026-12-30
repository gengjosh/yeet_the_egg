-- Plays whole careers with the game's own GameConfig. Started by run.py.
-- arguments: kind of player, how many, "biomes" or "gaps", what to double ("none", "distance", "money", "luck")
local kind, count, report, double = ...
count = tonumber(count)
local C: any = require("./GameConfig")
local H: any = require("./HiddenLuck")
local L = C.Launch
math.randomseed(11)
local rng = math.random

-- Luck multiplies the chance of a better rarity and of a bounce. Everything else is the same.
local KINDS = {
	unlucky = { Luck = 0.5, Bounce = 0.7, Rest = 0 },
	average = { Luck = 1, Bounce = 1, Rest = 0 },
	lucky = { Luck = 2, Bounce = 1.3, Rest = 0 },
	casual = { Luck = 1, Bounce = 1, Rest = 1 }, -- as much time between throws as in them
}
local me = KINDS[kind]
local MAX_SECONDS = 12 * 3600 * (1 + me.Rest)
local METEOR = C.Meteor.Length / C.Meteor.Every

-- SECONDS, measured in a playtest of the real game (6 throws, 128 to 455 m):
-- pen to pad 4.3, aim and charge, dice and flight and hatch, back to the pen 0.9, placing.
local WALK, AIM, CHARGE, BACK, PLACE, CLICK = 4.3, 1, 1.1, 0.9, 1, 1
-- From the landing to "continue", in the Meadow (HatchConfig, checked against the playtest).
local HATCH = { 6.3, 8.7, 10.3, 13, 16.6, 21.1, 23.6, 25.4, 28 }
local function showTime(rank: number, firstRank: number, dice: number, meters: number, bounces: number, meteor: boolean): number
	local time = HATCH[rank] + 3.4 + (dice - 2) * 0.22 + C.getFlightTime(meters) + bounces * L.BounceTime
	for step = 1, firstRank - 1 do
		time -= 0.85 + 0.05 * step -- rarities this biome doesn't climb through
	end
	return time + (if meteor then 0.7 else 0) + CLICK
end

local function roll(entries: any): any
	local pick = rng()
	for _, entry in entries do
		pick -= entry.Chance
		if pick <= 0 then
			return entry
		end
	end
	return entries[1]
end

-- How well people time the slingshot.
local function charge(): number
	local pick = rng()
	if pick < 0.15 then
		return 0.55 + rng() * 0.35 -- weak
	elseif pick < 0.62 then
		return 1
	elseif pick < 0.77 then
		return L.GreatMiddleBoost
	elseif pick < 0.96 then
		return L.PerfectBoost
	end
	return L.FramePerfectBoost
end

local function oldBounce(first: number): (number, number)
	if rng() < L.BounceChance * me.Bounce then
		return first * (1 + L.BounceMin + rng() * (L.BounceMax - L.BounceMin)), 1
	end
	return first, 0
end

local sizes, skins = C.getLayerOdds(C.Sizes), C.getLayerOdds(C.Mutations)
local biomes = #C.Biomes
local left, throwsAt, strengthAt, incomeAt, boughtAt = {}, {}, {}, {}, {}
for index = 1, biomes do
	left[index], throwsAt[index], strengthAt[index], incomeAt[index], boughtAt[index] = {}, {}, {}, {}, {}
end
local gapsEarly, gapsLate, late5, events = {}, {}, 0, 0
local throwSeconds, throws = 0, 0
local tiersBy: { any } = {}
for index = 1, biomes do
	tiersBy[index] = {}
end
local buys: { [string]: any } = {}
local lucky = {}
local slow: { any } = {} -- by biome: how many new things, and how many came more than 5 minutes after the last
for index = 1, biomes do
	slow[index] = { 0, 0 }
end

for _ = 1, count do
	local cash, level, xp, bought, sling, trail, now, n = 0, 1, 0, 0, 1, 1, 0, 0
	local pen: { number } = {}
	local income = 0
	local at = 1 -- the biome this player is leaving next
	local seen: { [string]: boolean } = {}
	local last = 0
	local save: any = if H.newLuck then H.newLuck(rng) else nil
	local function new(what: string, major: boolean?)
		if seen[what] then
			return
		end
		seen[what] = true
		local gap = now - last
		last = now
		if now <= 600 then
			table.insert(gapsEarly, gap)
		else
			table.insert(gapsLate, gap)
			events += 1
			slow[at][1] += 1
			if gap > 300 then
				slow[at][2] += 1
				late5 += 1
			end
		end
		if major then
			buys[what] = buys[what] or {}
			table.insert(buys[what], now)
		end
	end
	local function reach(): number
		return C.getMaxDistance(C.getStrength(level, bought), 0) * C.Slingshots[sling].Power * (if double == "distance" then 2 else 1)
	end
	while now < MAX_SECONDS and at <= biomes do
		n += 1
		local slingshot = C.Slingshots[sling]
		local meteor = rng() < METEOR
		local first = math.max(reach() * charge() * (0.97 + rng() * 0.06), L.MinThrow)
		if n == 1 then
			first = math.max(first, (L.FirstThrowMin + L.FirstThrowMax) / 2)
		end
		if meteor and C.Meteor.Distance then
			first *= C.Meteor.Distance
		end
		first = math.min(first, C.MaxDistance)
		local total, bounces
		if C.rollBounces then
			local firstRoll = true
			local stops = C.rollBounces(first, function()
				local scale = if firstRoll then me.Bounce else 1 -- only the roll for how many
				firstRoll = false
				return rng() / scale
			end)
			bounces = #stops
			total = if bounces > 0 then stops[bounces].To else first
		else
			total, bounces = oldBounce(first)
		end
		total = math.min(total, C.MaxDistance)
		local biome = C.getBiomeIndex(total)
		local luck = (if meteor then C.Meteor.Boost else 1) * me.Luck * (if double == "luck" then 2 else 1)
		for _ = 1, slingshot.Dice do
			luck *= rng(6)
		end
		local pet: any
		if save then
			local least
			least = H.isLuckyThrow(save)
			pet = H.rollHatch(save, biome, luck, income, rng)
			H.countHatch(save, biome, pet.Tier, rng)
			if least then
				table.insert(lucky, { n, now, C.Tiers[pet.Tier].Rank, C.getPetIncome(pet) / math.max(income, 1) })
			end
		else
			local names = C.getTierOdds(biome, luck)
			local rolled = roll(names).Name
			pet = { Name = C.Pets[rolled][rng(#C.Pets[rolled])], Tier = rolled, Size = roll(sizes).Name, Mutation = roll(skins).Name }
		end
		local tier = pet.Tier
		tiersBy[biome][tier] = (tiersBy[biome][tier] or 0) + 1
		tiersBy[biome].All = (tiersBy[biome].All or 0) + 1
		local rank, lowest = C.Tiers[tier].Rank, C.Tiers[C.Biomes[biome].Loot.First].Rank
		local seconds = WALK + AIM + CHARGE + showTime(rank, lowest, slingshot.Dice, first, bounces, meteor) + BACK + PLACE
		throwSeconds += seconds
		throws += 1
		-- About a sixth of the time goes to the training pad and the shop.
		local extra = seconds * 0.2
		xp += math.floor(extra * 0.7 / C.Training.Interval) * C.Training.BaseXP * C.Trails[trail].XP
		while xp >= C.getXPNeeded(level) do
			xp -= C.getXPNeeded(level)
			level += 1
		end
		local spent = (seconds + extra) * (1 + me.Rest)
		now += spent
		cash += income * spent
		-- The new one goes in the pen if there is room or if it beats the worst one, which is sold.
		local value = C.getPetIncome(pet) * (if double == "money" then 2 else 1)
		local worst = 1
		for index = 2, #pen do
			if pen[index] < pen[worst] then
				worst = index
			end
		end
		if #pen < C.Hub.SlotsPerPen then
			table.insert(pen, value)
		elseif pen[worst] < value then
			cash += pen[worst] * 30
			pen[worst] = value
		else
			cash += value * 30
		end
		income = 0
		for _, each in pen do
			income += each
		end
		new("pet " .. pet.Name .. (if save then biome else ""))
		new("land " .. biome)
		-- Shopping: a slingshot first, then a trail; strength as long as it is quickly earned back.
		while true do
			local nextSling, nextTrail, strength = C.Slingshots[sling + 1], C.Trails[trail + 1], C.getStrengthCost(bought)
			if nextSling and cash >= nextSling.Cost then
				cash -= nextSling.Cost
				sling += 1
				new("slingshot " .. nextSling.Name, true)
			elseif nextTrail and cash >= nextTrail.Cost then
				cash -= nextTrail.Cost
				trail += 1
				new("trail " .. nextTrail.Name, true)
			elseif cash >= strength and (strength < income * 150 + 60 or not nextSling) then
				cash -= strength
				bought += 1
				new("strength " .. bought)
				new("strength " .. bought)
				new("strength " .. bought)
			else
				break
			end
		end
		-- Left: a clean throw without a bounce lands past the end.
		while at <= biomes and reach() >= C.Biomes[at].End do
			table.insert(left[at], now)
			table.insert(throwsAt[at], n)
			table.insert(strengthAt[at], C.getStrength(level, bought))
			table.insert(incomeAt[at], income)
			table.insert(boughtAt[at], bought)
			at += 1
		end
	end
	while at <= biomes do
		table.insert(left[at], math.huge)
		table.insert(throwsAt[at], n)
		at += 1
	end
end

local function middle(list: { number }, share: number?): number
	table.sort(list)
	return list[math.max(math.ceil(#list * (share or 0.5)), 1)] or 0
end
local function minutes(value: number): string
	return if value == math.huge then ">12 h" else string.format("%.1f", value / 60)
end

if report ~= "biomes" then
	print(("first 10 min: median gap %.0f s, 9 in 10 under %.0f s | after: median %.0f s, 95%% under %.0f s, %.2f%% over 5 min"):format(
		middle(gapsEarly), middle(gapsEarly, 0.9), middle(gapsLate), middle(gapsLate, 0.95), late5 / math.max(events, 1) * 100))
	local list = {}
	for name, times in buys do
		table.insert(list, { name, middle(times), #times })
	end
	table.sort(list, function(a, b)
		return a[2] < b[2]
	end)
	for _, item in list do
		print(("  %-26s %7s min  (%d of %d)"):format(item[1], minutes(item[2]), item[3], count))
	end
	local line = "gaps over 5 min per player:"
	for index = 1, biomes do
		line ..= (" %s %.1f of %.0f |"):format(C.Biomes[index].Name, slow[index][2] / count, slow[index][1] / count)
	end
	print(line)
	if #lucky > 0 then
		local ns, share = {}, {}
		for _, item in lucky do
			table.insert(ns, item[1])
			table.insert(share, item[4])
		end
		print(("lucky throw: throw %d to %d, adds a median %.0f%% to the income, 1 in 10 under %.0f%%"):format(middle(ns, 0.001), middle(ns, 1), middle(share) * 100, middle(share, 0.1) * 100))
	end
end
if report ~= "gaps" then
	print(("seconds per throw: %.1f"):format(throwSeconds / throws))
	for index = 1, biomes do
		print(("%-15s %8s min %6d throws | 1 in 10 slower than %7s | strength %3d (%d bought), $%s a second"):format(C.Biomes[index].Name, minutes(middle(left[index])), middle(throwsAt[index]), minutes(middle(left[index], 0.9)), middle(strengthAt[index]), middle(boughtAt[index]), C.format(middle(incomeAt[index]))))
	end
	if double == "none" then
		for index = 1, biomes do
			local line = ("  %-15s"):format(C.Biomes[index].Name)
			for _, name in C.TierOrder do
				local hits = tiersBy[index][name]
				if hits then
					line ..= (" %s %.3g%%"):format(name, hits / tiersBy[index].All * 100)
				end
			end
			print(line)
		end
	end
end

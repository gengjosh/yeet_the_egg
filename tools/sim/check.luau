-- Checks the promises to the player against the real config. Run with: run.py --what check
local C: any = require("./GameConfig")
local rng: any = math.random
math.randomseed(7)
local rank = function(tier) return C.Tiers[tier].Rank end
local fails = 0
local function check(ok: boolean, what: string)
	print((if ok then "ok    " else "FAIL  ") .. what)
	fails += if ok then 0 else 1
end

-- Meters: with the worst luck (total 1), nobody waits longer than promised.
local longest, firstBad, luckyBad, luckyEarly, luckyAt = {}, 0, 0, 0, {}
for _ = 1, 400 do
	local save, since = C.newLuck(rng), {}
	local seen = {}
	for n = 1, 450 do
		local biome = math.min(1 + n // 50, #C.Biomes)
		local sure = C.isLuckyThrow(save)
		local pet = C.rollHatch(save, biome, 1, 100, rng)
		if sure then
			luckyAt[n] = true
			if rank(pet.Tier) < rank("Epic") then luckyBad += 1 end
		end
		if biome > 1 and not seen[biome] and rank(pet.Tier) < rank("Rare") then firstBad += 1 end
		seen[biome] = true
		C.countHatch(save, biome, pet.Tier)
		if sure and not save.LuckyDone then luckyEarly += 1 end
		for _, meter in C.Meters do
			since[meter.Tier] = (since[meter.Tier] or 0) + 1
			longest[meter.Tier] = math.max(longest[meter.Tier] or 0, since[meter.Tier])
			if rank(pet.Tier) >= rank(meter.Tier) then since[meter.Tier] = 0 end
		end
	end
end
for _, meter in C.Meters do
	check(longest[meter.Tier] <= meter.Throws, `{meter.Tier} or better within {meter.Throws} throws (longest wait {longest[meter.Tier]})`)
end
check(firstBad == 0, "first hatch in each biome after Meadow is Rare or better")
check(luckyBad == 0 and luckyEarly == 0, "the lucky throw is Epic or better, once")
local low, high = math.huge, 0
for n in luckyAt do low, high = math.min(low, n), math.max(high, n) end
check(low == 8 and high == 15, `the lucky throw comes on throw {low} to {high}`)

-- Odds: always add up to 1, and improve from biome to biome.
for _, luck in { 1, 12, 500, 280000, 840000 } do
	local before = {}
	for biome = 1, #C.Biomes do
		local sum, reach = 0, {}
		for _, entry in C.getTierOdds(biome, luck) do
			local chance = entry.Chance or entry.Weight
			sum += chance
			for r = 1, rank(entry.Name) do reach[r] = (reach[r] or 0) + chance end
		end
		local worse = false
		for r, chance in before do worse = worse or (reach[r] or 0) < chance - 1e-9 end
		if math.abs(sum - 1) > 1e-6 or worse then check(false, `odds in biome {biome} with luck {luck}: sum {sum}, worse {worse}`) end
		before = reach
	end
end
check(true, "odds checked for 5 lucks in every biome")

-- Income: a new biome's first rarity against the last one's Rare; old creatures unchanged.
local function income(tier, biome) return C.getPetIncome({ Tier = tier, Biome = biome, Mutation = "Normal", Size = "Normal" }) end
for biome = 2, #C.Biomes do
	local first = C.Biomes[biome].Loot.First
	check(income(first, biome) >= income("Rare", biome - 1) * 0.99, `{first} from {C.Biomes[biome].Name} earns {income(first, biome) / income("Rare", biome - 1)}x a Rare from {C.Biomes[biome - 1].Name}`)
end
for _, tier in C.TierOrder do
	check(income(tier, nil) == C.Tiers[tier].Income, `old {tier} earns {C.Tiers[tier].Income}`)
end

-- Slingshots: at least 30% farther each. Old strength is never lost.
for index = 2, #C.Slingshots do
	check(C.Slingshots[index].Power / C.Slingshots[index - 1].Power >= 1.299, `{C.Slingshots[index].Name} throws {C.Slingshots[index].Power / C.Slingshots[index - 1].Power}x as far`)
end
for bought = 0, 300 do
	if C.getStrength(1, C.convertStrength(bought)) < C.StartStrength + 5 * bought then check(false, `old strength {bought}`) end
end
check(true, "strength from old saves kept")

-- Bounces: shares of all throws.
local hits, mega, count = { 0, 0, 0, 0 }, 0, 200000
for _ = 1, count do
	local list = C.rollBounces(1000, rng)
	for index, bounce in list do
		hits[index] += 1
		if bounce.Mega then mega += 1 end
	end
end
check(math.abs(hits[1] / count - 0.65) < 0.01 and math.abs(hits[2] / count - 0.4) < 0.01 and math.abs(hits[3] / count - 0.2) < 0.01 and math.abs(mega / count - 0.05) < 0.005,
	("bounces %.1f%% %.1f%% %.1f%% mega %.1f%%"):format(hits[1] / count * 100, hits[2] / count * 100, hits[3] / count * 100, mega / count * 100))
print(if fails == 0 then "ALL OK" else `{fails} FAILED`)

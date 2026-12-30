--!strict
-- DevService: the server half of the dev panel. Every request checks the
-- allowlist first, whatever the client claims, and every value is checked too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local DataManager = require(ServerScriptService.DataManager)
local DevConfig = require(ServerScriptService.DevConfig)
local HiddenLuck = require(ServerScriptService.HiddenLuck)
local MeteorService = require(ServerScriptService.MeteorService)

local DevService = {}

export type Hooks = {
	getSession: (Player) -> any,
	publish: (Player) -> (),
	spawnPet: (Player, string, string, string) -> (boolean, string), -- name, tier, size
	reset: (Player) -> (boolean, string),
}

-- Everybody in Studio, the owner of the published game, and the list in DevConfig.
local function isAllowed(player: Player): boolean
	if RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId) then
		return true
	end
	return table.find(DevConfig.AllowedUserIds, player.UserId) ~= nil
end

local function findTier(name: string): string?
	for tier, names in GameConfig.Pets do
		if table.find(names, name) then
			return tier
		end
	end
	return nil
end

function DevService.start(hooks: Hooks)
	local actions: { [string]: (Player, any, any, any, any) -> (boolean, string) } = {}

	function actions.Open()
		return true, ""
	end

	function actions.Money(player, data, _, amount)
		if not table.find(DevConfig.MoneyAmounts, amount) then
			return false, "Unknown amount"
		end
		data.Cash += amount
		hooks.publish(player)
		return true, `Added ${GameConfig.format(amount)}`
	end

	-- Only a switch on this visit. Nothing about it is saved.
	function actions.Infinite(player, _, session)
		session.InfiniteMoney = not session.InfiniteMoney
		player:SetAttribute("InfiniteMoney", session.InfiniteMoney)
		return true, if session.InfiniteMoney then "Infinite money ON: everything is free" else "Infinite money OFF"
	end

	-- Lent for this visit: it isn't added to the ones the player owns.
	function actions.Slingshot(player, _, session, tier)
		if type(tier) ~= "number" or not GameConfig.Slingshots[tier] then
			return false, "Unknown slingshot"
		end
		session.DevSlingshot = GameConfig.Slingshots[tier].Id
		hooks.publish(player)
		return true, `{GameConfig.Slingshots[tier].Name} slingshot set for this visit`
	end

	function actions.Spawn(player, _, _, name, size)
		if type(name) ~= "string" or type(size) ~= "string" then
			return false, "Pick a creature and a size"
		end
		local tier = findTier(name)
		if not tier or GameConfig.findByName(GameConfig.Sizes, size).Name ~= size then
			return false, "Unknown creature or size"
		end
		return hooks.spawnPet(player, name, tier, size)
	end

	-- NEXT LAUNCH. Each is checked against the config; the same one twice clears it.
	local function force(field: string, label: string, isKnown: (any) -> boolean)
		return function(_: Player, _: any, session: any, value: any): (boolean, string)
			if not isKnown(value) then
				return false, "Unknown " .. label
			end
			session[field] = if session[field] == value then nil else value
			return true, `Next launch, {label}: {session[field] or "normal"}`
		end
	end
	local function isListed(layer: { any }): (any) -> boolean
		return function(name)
			for _, item in layer do
				if item.Name == name and item.Weight > 0 then
					return true
				end
			end
			return false
		end
	end
	-- One die (1 to MaxDice), or 0 for all of them. 0 pips: roll it normally.
	-- A slingshot with fewer dice only uses the first ones.
	function actions.Dice(_, _, session, index, pips)
		local function isWhole(value: any, most: number): boolean
			return type(value) == "number" and value % 1 == 0 and value >= 0 and value <= most
		end
		if not isWhole(index, GameConfig.MaxDice) or not isWhole(pips, 6) then
			return false, "Unknown die"
		end
		for die = 1, GameConfig.MaxDice do
			if index == 0 or index == die then
				session.ForceDice[die] = pips
			end
		end
		return true, `Next launch, {if index == 0 then "every die" else "die " .. index}: {if pips == 0 then "rolled" else pips}`
	end
	actions.Rarity = force("ForceTier", "rarity", function(tier)
		return type(tier) == "string" and GameConfig.Tiers[tier] ~= nil
	end)
	actions.Size = force("ForceSize", "size", isListed(GameConfig.Sizes))
	actions.Skin = force("ForceSkin", "skin", isListed(GameConfig.Mutations))

	-- HIDDEN LUCK. Only an answer to a dev holds any of it; the panel's own script, which
	-- every player downloads, doesn't say what this is.
	local LUCKY = "Lucky throw"
	local function listCounters(luck: HiddenLuck.Luck): any
		local list = { { Id = LUCKY, Text = if luck.LuckyDone then "LUCKY: DONE" else `LUCKY {luck.Throws} / {luck.LuckyAt}` } }
		for _, meter in HiddenLuck.Meters do
			table.insert(list, { Id = meter.Tier, Text = `{string.upper(meter.Tier)} {luck.Meters[meter.Tier]} / {luck.Targets[meter.Tier]}` })
		end
		return { Title = `GUARANTEES: THROWS SO FAR / HIDDEN TARGET (tap: next throw)`, Items = list }
	end
	function actions.Counter(_, data, _, id)
		local luck = data.Luck
		if id == LUCKY then
			luck.LuckyDone, luck.LuckyAt = false, math.min(luck.Throws + 1, HiddenLuck.LuckyThrow.To)
		elseif type(id) == "string" and luck.Targets[id] then
			luck.Meters[id] = luck.Targets[id] - 1
		else
			return false, "Unknown counter"
		end
		return true, `The next throw is a guaranteed {if id == LUCKY then "lucky one" else id .. " or better"}`
	end

	-- For the whole server.
	function actions.Meteor()
		if MeteorService.isActive() then
			MeteorService.stop()
			return true, "Meteor shower stopped"
		end
		MeteorService.begin()
		return true, "Meteor shower started"
	end

	function actions.Reset(player)
		return hooks.reset(player)
	end

	ReplicatedStorage.Remotes.Dev.OnServerInvoke = function(player: Player, action: unknown, a: unknown, b: unknown): (boolean, string?, any?)
		if not isAllowed(player) then
			return false
		end
		local data, session = DataManager.get(player), hooks.getSession(player)
		if not data or not session then
			return false, "Still loading..."
		end
		local run = if type(action) == "string" then actions[action] else nil
		if not run then
			return false, "Unknown action"
		end
		local ok, message = run(player, data, session, a, b)
		return ok, message, {
			Money = DevConfig.MoneyAmounts, Meteor = MeteorService.isActive(),
			Infinite = session.InfiniteMoney, Slingshot = select(2, GameConfig.getSlingshot(session.DevSlingshot or data.Slingshot)),
			Dice = session.ForceDice, Tier = session.ForceTier, Size = session.ForceSize, Skin = session.ForceSkin,
			Counters = listCounters(data.Luck),
		}
	end

	-- Only decides who is shown the button. It grants nothing by itself.
	local function mark(player: Player)
		if isAllowed(player) then
			player:SetAttribute("DevPanel", true)
		end
	end
	Players.PlayerAdded:Connect(mark)
	for _, player in Players:GetPlayers() do
		mark(player)
	end
end

return DevService

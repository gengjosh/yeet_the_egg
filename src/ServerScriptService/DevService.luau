--!strict
-- DevService: the server half of the dev panel. Every request checks the
-- allowlist first, whatever the client claims, and every value is checked too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local DataManager = require(ServerScriptService.DataManager)
local DevConfig = require(ServerScriptService.DevConfig)

local DevService = {}

export type Hooks = {
	getSession: (Player) -> any,
	publish: (Player) -> (),
	spawnPet: (Player, string, string, string) -> (boolean, string), -- name, tier, size
	reset: (Player) -> (boolean, string),
}

local function isAllowed(player: Player): boolean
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

	-- Picking the same one twice clears it.
	function actions.Luck(_, _, session, amount)
		if not table.find(DevConfig.LuckAmounts, amount) then
			return false, "Unknown luck"
		end
		session.ForceLuck = if session.ForceLuck == amount then nil else amount
		return true, if session.ForceLuck then `Next launch: luck x{amount}` else "Next launch: normal luck"
	end

	function actions.Rarity(_, _, session, tier)
		if type(tier) ~= "string" or not GameConfig.Tiers[tier] then
			return false, "Unknown rarity"
		end
		session.ForceTier = if session.ForceTier == tier then nil else tier
		return true, if session.ForceTier then `Next launch: {tier}` else "Next launch: normal rarity"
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
			Money = DevConfig.MoneyAmounts, Lucks = DevConfig.LuckAmounts,
			Infinite = session.InfiniteMoney, Slingshot = select(2, GameConfig.getSlingshot(session.DevSlingshot or data.Slingshot)),
			Luck = session.ForceLuck, Tier = session.ForceTier,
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

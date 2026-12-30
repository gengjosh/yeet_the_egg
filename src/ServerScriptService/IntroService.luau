--!strict
-- IntroService: the server half of the intro. The show itself runs on the player's own device
-- (Intro.luau). Here the player only stands still, safe, in their own lane until it is over, and
-- the save remembers that they have seen it. It gives nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Config = require(ReplicatedStorage.Modules.IntroConfig)
local DataManager = require(ServerScriptService.DataManager)

local IntroService = {}

local MOST_SECONDS = Config.Length + Config.LoadLimit + 15 -- then it ends here, whatever the client says

export type Hooks = { getSession: (Player) -> any, getRoot: (Player) -> BasePart?, stow: (Player) -> () }
local hooks: Hooks = nil :: any
local watching: { [Player]: BasePart } = {}
local turns: { [Player]: number } = {} -- counts the times, so an old time limit never ends a new intro

-- seen: it was finished or skipped, so it never plays by itself again.
function IntroService.finish(player: Player, seen: boolean)
	local root = watching[player]
	if root then
		watching[player] = nil
		root.Anchored = false
		local session = hooks.getSession(player)
		if session then
			session.Busy = false
		end
	end
	local data = DataManager.get(player)
	if data and seen then
		data.IntroSeen = true
		player:SetAttribute("NewHere", false)
	end
end

local function begin(player: Player)
	local data, session, root = DataManager.get(player), hooks.getSession(player), hooks.getRoot(player)
	if not data or not session or not root or session.Busy or watching[player] then
		return
	end
	session.ChargeStart = nil
	if data.Held then
		hooks.stow(player)
	end
	session.Busy = true
	watching[player] = root
	local turn = (turns[player] or 0) + 1
	turns[player] = turn
	-- As high above the ground as it stands now, or a little more: it settles afterwards.
	local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	local tall = if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 then humanoid.HipHeight + root.Size.Y / 2 else 3
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(Config.HomeX, 1.05 + tall, GameConfig.getLaneZ(session.Pen or 3)) * CFrame.Angles(0, math.rad(-90), 0)
	root.Anchored = true
	task.delay(MOST_SECONDS, function()
		if watching[player] == root and turns[player] == turn then
			IntroService.finish(player, true)
		end
	end)
end

function IntroService.start(given: Hooks)
	hooks = given
	ReplicatedStorage.Remotes.Intro.OnServerEvent:Connect(function(player: Player, what: unknown)
		if what == "Start" then
			begin(player)
		elseif what == "Done" then
			IntroService.finish(player, true)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		watching[player], turns[player] = nil, nil
	end)
end

return IntroService

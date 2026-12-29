--!strict
-- UISlingshots: the slingshot shop panel. See docs/AGENTS.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

return function(ui: any, _screen: ScreenGui)
	ui.makePanel("Slingshots", "Slingshots", Color3.fromRGB(150, 90, 255), "Slingshot")

	-- The cheapest slingshot the player doesn't own yet that beats the best one
	-- they do own, or nil when they have them all.
	function ui.nextSlingshot(stats: any): any
		local owned = string.split(stats.OwnedSlingshots, ",")
		local best = 1
		for index, slingshot in GameConfig.Slingshots do
			if table.find(owned, slingshot.Id) then
				best = index
			end
		end
		return GameConfig.Slingshots[best + 1]
	end

	-- stats is what ClientController.readStats returns.
	function ui.refreshSlingshots(_stats: any)
	end
end

--!strict
-- UIBackpack: the Backpack panel. See docs/AGENTS.md.
return function(ui: any, _screen: ScreenGui)
	ui.makePanel("Backpack", "Backpack", Color3.fromRGB(255, 120, 60))

	-- pets is HoldController.pets.
	function ui.refreshBackpack(_pets: any)
	end
end

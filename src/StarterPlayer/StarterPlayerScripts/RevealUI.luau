--!strict
-- RevealUI: every word, number and sound of the luck roll and the egg reveal.
-- Flight owns the clock and the 3D scene and calls these in order. Everything
-- here moves on reveal.step, so it always keeps up with the camera.
-- See docs/AGENTS.md.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

return function(ui: any, _screen: ScreenGui)
	local reveal = {}
	ui.reveal = reveal
	local info: any = nil

	-- A new launch of our own. info is what the server sent; see docs/AGENTS.md.
	function reveal.begin(given: any)
		info = given
	end
	function reveal.rollDie()
	end
	function reveal.showStage(index: number)
		local stage = info.Stages[index]
		ui.callout(`{stage.Label} 1 in {GameConfig.commas(stage.OneIn)}`, Color3.new(1, 1, 1), 0.6)
	end
	function reveal.crack()
	end
	function reveal.showCreature()
		ui.showHatch(info.Pet)
	end
	-- Yields until the player clicks, taps or presses a button.
	function reveal.waitForContinue()
		ui.callout("Click to continue", Color3.new(1, 1, 1), 60)
		local pressed = false
		local link = UserInputService.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			pressed = pressed or kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA
		end)
		local waited = 0
		while not pressed and waited < 20 do
			waited += RunService.RenderStepped:Wait()
		end
		link:Disconnect()
		ui.callout("", Color3.new(1, 1, 1), 0)
	end
	-- The show is over, or it broke halfway. Hides everything.
	function reveal.finish()
		ui.hideHatch()
		info = nil
	end
	-- How fast the show runs right now: 1, faster in fast mode or while clicking.
	function reveal.speed(): number
		return if Players.LocalPlayer:GetAttribute("FastReveal") then GameConfig.Reveal.FastSpeed else 1
	end
	-- Called every frame of our own launch with the already sped up time.
	function reveal.step(_dt: number)
	end
end

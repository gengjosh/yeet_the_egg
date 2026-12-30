--!strict
-- UIBuilder: generates the whole chunky simulator UI in code.
-- ClientController calls UIBuilder.build() once and drives the returned table.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Kit = require(script.Parent:WaitForChild("UIKit"))
local buildLaunch = require(script.Parent:WaitForChild("UILaunch"))
local buildReveal = require(script.Parent:WaitForChild("UIReveal"))
local buildPanels = require(script.Parent:WaitForChild("UIPanels"))
local buildReveals = require(script.Parent:WaitForChild("RevealUI"))
local buildBackpack = require(script.Parent:WaitForChild("UIBackpack"))
local buildSlingshots = require(script.Parent:WaitForChild("UISlingshots"))
local buildOdds = require(script.Parent:WaitForChild("UIOdds"))
local buildHud = require(script.Parent:WaitForChild("UIHud"))
local buildGoal = require(script.Parent:WaitForChild("UIGoal"))

local make, calm = Kit.make, Kit.calm

local UIBuilder = {}

function UIBuilder.build(): any
	local ui: any = {}
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local screen = make("ScreenGui", { Name = "YeetUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	ui.Screen = screen

	-- Everything is laid out for a 1280x720 screen, then scaled to fit.
	local uiScale = make("UIScale", {}, screen)

	-- FLASH (hitstop / freeze frame)
	local flashGui = make("ScreenGui", { Name = "YeetFlash", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = -1 }, playerGui)
	local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, Active = false }, flashGui)
	function ui.flash(color: Color3, strength: number, duration: number)
		if calm() then
			strength *= 0.3
		end
		flash.BackgroundColor3 = color
		flash.BackgroundTransparency = 1 - strength
		TweenService:Create(flash, TweenInfo.new(duration), { BackgroundTransparency = 1 }):Play()
	end

	buildHud(ui, screen)
	buildGoal(ui, screen)
	buildLaunch(ui, screen)
	buildReveal(ui, screen, flashGui)
	buildPanels(ui, screen, flashGui)
	buildOdds(ui)
	buildBackpack(ui, screen)
	buildSlingshots(ui, screen)
	buildReveals(ui, screen)

	local function fit()
		local size = (workspace.CurrentCamera :: Camera).ViewportSize
		local scale = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.5, 1.6)
		local plain = scale
		local phone = size.Y < 500
		if phone then
			scale = math.max(scale, math.min(scale * 1.2, size.X / 1060)) -- fingers need bigger buttons
		end
		ui.fitReveal(scale / plain)
		ui.placeCallout(phone)
		ui.placeLaunch(phone)
		uiScale.Scale = scale
		Kit.setStrokeScale(scale)
		-- Any touch screen has a thumbstick, tablets too.
		ui.placeHud(phone or UserInputService.PreferredInput == Enum.PreferredInput.Touch)
		ui.fitPanels((size.Y - GuiService:GetGuiInset().Y) / scale)
		ui.YeetButton.Size = if phone then UDim2.fromOffset(430, 116) else UDim2.fromOffset(372, 96)
	end
	fit();
	(workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)

	Kit.start()
	return ui
end

return UIBuilder

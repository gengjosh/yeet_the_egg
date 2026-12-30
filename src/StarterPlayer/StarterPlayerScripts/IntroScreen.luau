--!strict
-- IntroScreen: what the intro draws on the screen: loading screen, black bars, names, logo and
-- the Skip button. IntroSound hears the same events.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Kit = require(script.Parent:WaitForChild("UIKit"))

local IntroScreen = {}
IntroScreen.onSkip = function() end

local gui: ScreenGui? = nil
local cover: Frame, fill: Frame, top: Frame, bottom: Frame, word: TextLabel, logo: TextLabel, skip: TextButton

local function build(): ScreenGui
	local made = Kit.make("ScreenGui", { Name = "YeetIntro", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	local function bar(at: number): Frame
		return Kit.make("Frame", { BackgroundColor3 = Color3.new(), BorderSizePixel = 0, AnchorPoint = Vector2.new(0, at), Position = UDim2.fromScale(0, at), Size = UDim2.fromScale(1, 0), ZIndex = 2 }, made)
	end
	top, bottom = bar(0), bar(1)
	word = Kit.plain(made, 90, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromScale(1, 0.18), Text = "", ZIndex = 4 }, 6)
	logo = Kit.plain(made, 110, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.8, 0.3), Text = "YEET AN EGG\nFOR MYTHICS", Visible = false, ZIndex = 12 }, 8)
	cover = Kit.make("Frame", { BackgroundColor3 = Color3.fromRGB(60, 160, 245), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 10 }, made)
	local rail = Kit.make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.84), Size = UDim2.fromScale(0.36, 0.014), BackgroundColor3 = Color3.fromRGB(20, 60, 130), BorderSizePixel = 0, ZIndex = 11 }, cover)
	fill = Kit.make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 11 }, rail)
	skip = Kit.make("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -16), Size = UDim2.fromOffset(120, 48), Text = "SKIP", TextSize = 24, Visible = false, ZIndex = 20 }, made)
	skip.Activated:Connect(function()
		IntroScreen.onSkip()
	end)
	return made
end

-- The loading screen. share: 0 to 1. withLogo: the Meadow shows behind the logo.
function IntroScreen.loading(share: number, withLogo: boolean)
	gui = gui or build()
	cover.Visible = true
	cover.BackgroundTransparency = if withLogo then 1 else 0
	logo.Visible = withLogo
	fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
end
function IntroScreen.loaded()
	if gui then
		cover.Visible, logo.Visible = false, false
	end
end

function IntroScreen.showSkip()
	if gui then
		skip.Visible = true
	end
end

function IntroScreen.hideSkip()
	if gui then
		skip.Visible = false
	end
end

function IntroScreen.event(name: string, index: number, _late: boolean)
	if not gui then
		return
	end
	if name == "Comet" then
		top.Size, bottom.Size = UDim2.fromScale(1, 0.1), UDim2.fromScale(1, 0.1)
	elseif name == "PortalIn" then
		word.Text = require(game:GetService("ReplicatedStorage").Modules.IntroConfig).Portals[index].Name
	elseif name == "Rise" then
		word.Text = string.upper(require(game:GetService("ReplicatedStorage").Modules.IntroConfig).Creatures[index].Name)
	elseif name == "Freeze" or name == "Wide" then
		word.Text = ""
	elseif name == "Logo" then
		logo.Visible = true
	elseif name == "LogoOut" then
		logo.Visible = false
	elseif name == "Curtain" then
		for _, item in { top, bottom } do
			TweenService:Create(item, TweenInfo.new(0.5), { Size = UDim2.fromScale(1, 0) }):Play()
		end
	end
end

function IntroScreen.step(_dt: number, _time: number) end

function IntroScreen.stop()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

return IntroScreen

--!strict
-- MeteorService: decides when the meteor shower runs. It only writes the server
-- times of the current or next one on the workspace (MeteorStart, MeteorEnd);
-- everybody, GameConfig.getMeteor included, reads those. See docs/AGENTS.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Modules.GameConfig)
local Meteor = GameConfig.Meteor

local MeteorService = {}

local startsAt, endsAt = 0, 0
local running = false

-- The time that lies in the future is written first, so nobody can ever read a
-- half-written pair as "it is on".
local function schedule(from: number)
	local later = from > startsAt
	startsAt, endsAt = from, from + Meteor.Length
	if later then
		workspace:SetAttribute("MeteorStart", startsAt)
		workspace:SetAttribute("MeteorEnd", endsAt)
	else
		workspace:SetAttribute("MeteorEnd", endsAt)
		workspace:SetAttribute("MeteorStart", startsAt)
	end
end

function MeteorService.isActive(): boolean
	local now = workspace:GetServerTimeNow()
	return now >= startsAt and now < endsAt
end

-- Starts one now. The next is a full Meteor.Every after it. Does nothing while
-- one is running.
function MeteorService.begin()
	if not MeteorService.isActive() then
		schedule(workspace:GetServerTimeNow())
	end
end

-- Ends the one that is running. The next is a full Meteor.Every from now.
function MeteorService.stop()
	if MeteorService.isActive() then
		schedule(workspace:GetServerTimeNow() + Meteor.Every)
	end
end

function MeteorService.start()
	if running then
		return
	end
	running = true
	if not MeteorService.isActive() then
		schedule(workspace:GetServerTimeNow() + Meteor.Every)
	end
	task.spawn(function()
		while true do
			task.wait(0.2)
			local now = workspace:GetServerTimeNow()
			if now >= endsAt then
				-- Counted from the last start, not from now, so it never drifts.
				local from = startsAt + Meteor.Every
				while from + Meteor.Length <= now do
					from += Meteor.Every
				end
				schedule(from)
			end
		end
	end)
end

return MeteorService

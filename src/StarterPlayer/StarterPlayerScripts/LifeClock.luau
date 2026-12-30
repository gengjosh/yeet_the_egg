--!strict
-- LifeClock: the time that moving scenery goes by, on this client only. It is the server's, so
-- everybody sees the same train. The intro may hold the scenery of one tag at a time of its own.
local LifeClock = {}

local held: { [string]: number } = {}

function LifeClock.now(tag: string): number
	return held[tag] or workspace:GetServerTimeNow()
end

-- Without a time, or without a tag, it is the server's again.
function LifeClock.hold(tag: string?, time: number?)
	if tag then
		held[tag] = time :: any
	else
		table.clear(held)
	end
end

return LifeClock

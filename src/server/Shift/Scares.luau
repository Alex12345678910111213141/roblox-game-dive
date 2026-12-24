--!strict
-- Decides when each player gets a random jumpscare, and which one. The client
-- draws it. These never change anything in the game itself.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Network = require(ReplicatedStorage.Shared.Network)
local Settings = require(ReplicatedStorage.Shared.Settings)
local Types = require(ReplicatedStorage.Shared.Types)

local Scares = {}

type Timer = { untilNext: number, last: Types.ScareId? }

local timers: { [Player]: Timer } = {}
local quietSeconds = 0

local function randomGap(): number
	local rules = Settings.Scares
	return rules.shortestGap + math.random() * (rules.longestGap - rules.shortestGap)
end

local function choose(last: Types.ScareId?): Types.ScareId?
	local total = 0
	for id, weight in Settings.Scares.weights do
		if id ~= last then
			total += weight
		end
	end
	local roll = math.random() * total
	for id, weight in Settings.Scares.weights do
		if id ~= last then
			roll -= weight
			if roll <= 0 then
				return id
			end
		end
	end
	return nil
end

function Scares.reset()
	table.clear(timers)
	quietSeconds = Settings.Scares.quietStart
end

-- Something really scary happened. Give everyone a rest.
function Scares.rest()
	quietSeconds = math.max(quietSeconds, Settings.Scares.restAfterFright)
end

function Scares.forget(player: Player)
	timers[player] = nil
end

function Scares.step(dt: number, working: { Player })
	if quietSeconds > 0 then
		quietSeconds -= dt
		return
	end
	for _, player in working do
		local timer: Timer = timers[player] or { untilNext = randomGap(), last = nil }
		timers[player] = timer
		timer.untilNext -= dt
		if timer.untilNext <= 0 then
			timer.untilNext = randomGap()
			timer.last = choose(timer.last)
			if timer.last then
				Network.sendToPlayer(player, "JumpScare", timer.last)
			end
		end
	end
end

return Scares

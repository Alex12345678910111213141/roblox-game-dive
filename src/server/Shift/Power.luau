--!strict
-- The store's power: it drains, sometimes surges to nothing, and is repaired
-- at the power box. The monster comes when it runs out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Settings = require(ReplicatedStorage.Shared.Settings)

-- Surges happen between these points of the night, spread out evenly.
local FIRST_SURGE = 0.15
local LAST_SURGE = 0.9

local Power = {}

local level = Settings.Power.max
local elapsed = 0
local untilShown = 0
local surges: { number } = {}

local function show()
	untilShown = 1
	Attributes.Game.Power.set(Workspace, math.ceil(level))
	Attributes.Game.LightsOn.set(Workspace, level > 0)
end

function Power.lightsOn(): boolean
	return level > 0
end

-- Full power, and new surge times for the coming night.
function Power.reset()
	level = Settings.Power.max
	elapsed = 0
	surges = {}
	local count = Settings.Power.surgesPerNight
	local slot = (LAST_SURGE - FIRST_SURGE) / count
	for index = 1, count do
		local point = FIRST_SURGE + slot * (index - 1 + math.random())
		table.insert(surges, point * Settings.Night.length)
	end
	show()
end

function Power.step(dt: number)
	elapsed += dt
	if level > 0 then
		level = math.max(level - Settings.Power.drainPerSecond * dt, 0)
	end
	if surges[1] and elapsed >= surges[1] then
		table.remove(surges, 1)
		level = 0
	end
	untilShown -= dt
	if untilShown <= 0 or (level == 0 and Attributes.Game.LightsOn.get(Workspace)) then
		show()
	end
end

-- Returns false if the power is still too good to need it.
function Power.repair(): boolean
	if level > Settings.Power.repairBelow then
		return false
	end
	level = Settings.Power.max
	show()
	return true
end

return Power

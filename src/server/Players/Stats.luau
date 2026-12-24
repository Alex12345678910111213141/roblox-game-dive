--!strict
-- What a player can do, from Settings plus the upgrades they own.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Settings = require(ReplicatedStorage.Shared.Settings)
local Types = require(ReplicatedStorage.Shared.Types)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)

local Stats = {}

local function bonus(player: Player, id: Types.UpgradeId): number
	return Upgrades.bonus(id, Attributes.UpgradeLevel[id].get(player))
end

function Stats.walkSpeed(player: Player): number
	return Settings.Player.walkSpeed + bonus(player, "RunningShoes")
end

function Stats.carryLimit(player: Player): number
	return Settings.Stock.carryLimit + bonus(player, "StockBelt")
end

function Stats.batterySeconds(player: Player): number
	return Settings.Player.batterySeconds + bonus(player, "Flashlight")
end

-- Call when upgrades change or a new character appears.
function Stats.apply(player: Player)
	Attributes.Player.CarryLimit.set(player, Stats.carryLimit(player))
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = Stats.walkSpeed(player)
	end
end

return Stats

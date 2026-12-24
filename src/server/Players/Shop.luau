--!strict
-- Sells upgrades. The player only says which one; the price comes from here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Network = require(ReplicatedStorage.Shared.Network)
local Types = require(ReplicatedStorage.Shared.Types)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)

local Stats = require(script.Parent.Stats)

local Shop = {}

local function buy(player: Player, id: Types.UpgradeId): Types.PurchaseResult
	if Attributes.Game.Phase.get(Workspace) == "Night" then
		return "NightRunning"
	end
	if Attributes.Player.SaveStatus.get(player) ~= "Ready" then
		return "SaveUnavailable"
	end
	local level = Attributes.UpgradeLevel[id].get(player)
	local price = Upgrades.nextPrice(id, level)
	if not price then
		return "MaxLevel"
	end
	local money = Attributes.Player.Money.get(player)
	if money < price then
		return "NotEnoughMoney"
	end
	Attributes.Player.Money.set(player, money - price)
	Attributes.UpgradeLevel[id].set(player, level + 1)
	Stats.apply(player)
	return "Bought"
end

function Shop.start()
	Network.onPlayerMessage("BuyUpgrade", function(player: Player, id: Types.UpgradeId)
		Network.sendToPlayer(player, "PurchaseResult", id, buy(player, id))
	end)
end

return Shop

--!strict
-- The three upgrades: names, prices and effects.
-- Ids are written into players' saved data, so never rename one after release.

local Types = require(script.Parent.Types)

export type Upgrade = {
	id: Types.UpgradeId,
	title: string,
	description: string,
	-- prices[1] buys level 1, prices[2] buys level 2, and so on.
	prices: { number },
	-- Added to the matching number in Settings for each level owned.
	bonusPerLevel: number,
}

local Upgrades = {}

-- In shop order.
Upgrades.list = {
	{
		id = "RunningShoes",
		title = "Running Shoes",
		description = "Move faster.",
		prices = { 100, 250, 500 },
		bonusPerLevel = 1, -- Settings.Player.walkSpeed
	},
	{
		id = "Flashlight",
		title = "Better Flashlight",
		description = "Your flashlight battery lasts longer.",
		prices = { 75, 200, 400 },
		bonusPerLevel = 20, -- Settings.Player.batterySeconds
	},
	{
		id = "StockBelt",
		title = "Stock Belt",
		description = "Carry more stock at once.",
		prices = { 75, 200, 400 },
		bonusPerLevel = 1, -- Settings.Stock.carryLimit
	},
} :: { Upgrade }

local byId: { [string]: Upgrade } = {}
for _, upgrade in Upgrades.list do
	byId[upgrade.id] = upgrade
end

-- True if value is one of the upgrade ids. Safe to call with anything.
function Upgrades.isId(value: unknown): boolean
	return type(value) == "string" and byId[value] ~= nil
end

function Upgrades.get(id: Types.UpgradeId): Upgrade
	return byId[id]
end

-- The price of the next level, or nil if level is already the highest.
function Upgrades.nextPrice(id: Types.UpgradeId, level: number): number?
	return byId[id].prices[level + 1]
end

-- How much to add to the matching number in Settings at this level.
function Upgrades.bonus(id: Types.UpgradeId, level: number): number
	return byId[id].bonusPerLevel * level
end

return Upgrades

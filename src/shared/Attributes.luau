--!strict
-- Everything the client can look up about the game right now: the phase, the
-- power, each player's money, how full a shelf is.
--
-- The server writes these as attributes and Roblox copies them to every
-- player, including anyone who joins late. The client only reads them.
--
--   local money = Attributes.Player.Money.get(player)
--   Attributes.Player.Money.observe(player, function(money) ... end)
--   Attributes.Player.Money.set(player, 50) -- server only

local RunService = game:GetService("RunService")

local Settings = require(script.Parent.Settings)
local Types = require(script.Parent.Types)

export type Attribute<T> = {
	-- The current value, or the default if the server hasn't set one yet.
	get: (instance: Instance) -> T,
	-- Server only.
	set: (instance: Instance, value: T) -> (),
	-- Runs the handler now with the current value, and again each time it
	-- changes. Disconnect the result to stop.
	observe: (instance: Instance, handler: (value: T) -> ()) -> RBXScriptConnection,
}

local function attribute<T>(name: string, default: T): Attribute<T>
	local function get(instance: Instance): T
		local value: any = instance:GetAttribute(name)
		if value == nil then
			return default
		end
		return value
	end

	return {
		get = get,
		set = function(instance: Instance, value: T)
			assert(RunService:IsServer(), `Only the server can set "{name}"`)
			instance:SetAttribute(name, value)
		end,
		observe = function(instance: Instance, handler: (value: T) -> ()): RBXScriptConnection
			local connection = instance:GetAttributeChangedSignal(name):Connect(function()
				handler(get(instance))
			end)
			handler(get(instance))
			return connection
		end,
	}
end

local Attributes = {}

-- Times ending in "EndsAt" are compared with workspace:GetServerTimeNow().
-- 0 means no timer is running.

-- On Workspace.
Attributes.Game = {
	Phase = attribute("Phase", "Lobby" :: Types.Phase),
	-- When the phase ends. In the lobby, when the night starts.
	PhaseEndsAt = attribute("PhaseEndsAt", 0),
	-- 0 to Settings.Power.max. Updated about once a second.
	Power = attribute("Power", Settings.Power.max),
	LightsOn = attribute("LightsOn", true),
}

-- On each Player.
Attributes.Player = {
	SaveStatus = attribute("SaveStatus", "Loading" :: Types.SaveStatus),
	Money = attribute("Money", 0),
	Status = attribute("Status", "Waiting" :: Types.PlayerStatus),
	Ready = attribute("Ready", false),
	-- Items in hand, and the most this player can hold.
	Carrying = attribute("Carrying", 0),
	CarryLimit = attribute("CarryLimit", Settings.Stock.carryLimit),
	-- Earned this shift, but only paid if they survive.
	ShiftPay = attribute("ShiftPay", 0),
	FlashlightOn = attribute("FlashlightOn", false),
	-- 0 (empty) to 1 (full). Updated about once a second.
	FlashlightBattery = attribute("FlashlightBattery", 1),
}

-- On each Player: the level owned of each upgrade. 0 is not bought.
Attributes.UpgradeLevel = {
	RunningShoes = attribute("UpgradeRunningShoes", 0),
	Flashlight = attribute("UpgradeFlashlight", 0),
	StockBelt = attribute("UpgradeStockBelt", 0),
} :: { [Types.UpgradeId]: Attribute<number> }

-- On objects tagged Shelf.
Attributes.Shelf = {
	-- 0 to Settings.Stock.shelfMax.
	Stock = attribute("Stock", 0),
}

-- On objects tagged Customer.
Attributes.Customer = {
	State = attribute("State", "Shopping" :: Types.CustomerState),
	PatienceEndsAt = attribute("PatienceEndsAt", 0),
}

-- On the object tagged Monster.
Attributes.Monster = {
	State = attribute("State", "Hunting" :: Types.MonsterState),
	-- UserId of the player being chased, or 0.
	TargetUserId = attribute("TargetUserId", 0),
}

return Attributes

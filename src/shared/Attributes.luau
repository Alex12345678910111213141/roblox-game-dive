--!strict
-- Everything the client can look up about the game right now: the phase, the
-- power, each player's money, what a visitor ordered.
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
	-- People shot by the whole team tonight. At Settings.Mistakes.strikesAllowed
	-- the night is over.
	Strikes = attribute("Strikes", 0),
}

-- On each Player.
Attributes.Player = {
	SaveStatus = attribute("SaveStatus", "Loading" :: Types.SaveStatus),
	Money = attribute("Money", 0),
	Status = attribute("Status", "Waiting" :: Types.PlayerStatus),
	Ready = attribute("Ready", false),
	-- What is in the bowl they carry, such as "Broth,Noodles". "" is empty.
	-- Read and change it with the functions in Dishes.luau.
	Bowl = attribute("Bowl", ""),
	-- Shells left, and the most this player can hold.
	Shells = attribute("Shells", 0),
	ShellLimit = attribute("ShellLimit", Settings.Gun.shellLimit),
	-- Earned this shift, minus fines. Only paid if they survive.
	ShiftPay = attribute("ShiftPay", 0),
	FlashlightOn = attribute("FlashlightOn", false),
	-- 0 (empty) to 1 (full). Updated about once a second.
	FlashlightBattery = attribute("FlashlightBattery", 1),
}

-- On each Player: the level owned of each upgrade. 0 is not bought.
Attributes.UpgradeLevel = {
	RunningShoes = attribute("UpgradeRunningShoes", 0),
	Flashlight = attribute("UpgradeFlashlight", 0),
	ShellBelt = attribute("UpgradeShellBelt", 0),
} :: { [Types.UpgradeId]: Attribute<number> }

-- On objects tagged IngredientPot. Set by hand in Studio.
Attributes.IngredientPot = {
	Ingredient = attribute("Ingredient", "Broth" :: Types.IngredientId),
}

-- On parts tagged VisitorPlace. Set by hand in Studio.
Attributes.VisitorPlace = {
	-- 1 is at the door, 2 is next in line, and so on.
	Place = attribute("Place", 1),
}

-- On parts tagged ScareSpot. Set by hand in Studio.
Attributes.ScareSpot = {
	Spot = attribute("Spot", "Hatch" :: Types.ScareSpotId),
}

-- On the object tagged BackDoor.
Attributes.BackDoor = {
	-- True while an anomaly comes in or goes out.
	Open = attribute("Open", false),
}

-- On objects tagged Visitor. Never add anything here that tells people and
-- anomalies apart: cheaters can read it.
Attributes.Visitor = {
	State = attribute("State", "Arriving" :: Types.VisitorState),
	-- Set when they reach the door. "" before that.
	Order = attribute("Order", "" :: Types.DishId | ""),
	PatienceEndsAt = attribute("PatienceEndsAt", 0),
}

-- On the object tagged Monster.
Attributes.Monster = {
	State = attribute("State", "Hunting" :: Types.MonsterState),
	-- UserId of the player being chased, or 0.
	TargetUserId = attribute("TargetUserId", 0),
}

return Attributes

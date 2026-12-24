--!strict
-- The full list of messages between the client and the server.
-- Agree on an entry here BEFORE front end and back end build against it.
--
--   from:        who sends it, "client" or "server"
--   description: what it means, and what each argument is
--   check:       required when from = "client". Returns true only if the
--                arguments have the right types. Players can send anything, so
--                messages that fail are dropped before any server code runs.

-- Messages are for requests and for things that just happened. Anything that has
-- a current value, such as money or power, is in Attributes.luau instead.

local Upgrades = require(script.Parent.Parent.Upgrades)

export type Message = {
	from: "client" | "server",
	description: string,
	check: ((...unknown) -> boolean)?,
}

local function isOneBoolean(...: unknown): boolean
	return select("#", ...) == 1 and type((...)) == "boolean"
end

-- In studs from the middle of the world. Also rules out infinity.
local FARTHEST_AIM = 100_000

local Messages: { [string]: Message } = {
	ClientReady = {
		from = "client",
		description = "The player's scripts have loaded. No arguments.",
		check = function(...: unknown): boolean
			return select("#", ...) == 0
		end,
	},
	Welcome = {
		from = "server",
		description = "Reply to ClientReady. text: string",
	},

	-- From the player
	SetReady = {
		from = "client",
		description = "Ready up, or cancel, in the lobby. ready: boolean",
		check = isOneBoolean,
	},
	SetFlashlight = {
		from = "client",
		description = "Switch the flashlight on or off. on: boolean",
		check = isOneBoolean,
	},
	BuyUpgrade = {
		from = "client",
		description = "Buy the next level of an upgrade. Answered by PurchaseResult. upgradeId: UpgradeId",
		check = function(...: unknown): boolean
			return select("#", ...) == 1 and Upgrades.isId((...))
		end,
	},

	Shoot = {
		from = "client",
		description = "Fire the shotgun. aimPoint: Vector3, the spot in the world the player is aiming at",
		check = function(...: unknown): boolean
			local aimPoint = ...
			if select("#", ...) ~= 1 or typeof(aimPoint) ~= "Vector3" then
				return false
			end
			-- NaN fails this comparison too.
			return aimPoint.Magnitude < FARTHEST_AIM
		end,
	},

	-- From the server
	PurchaseResult = {
		from = "server",
		description = "To the buyer: the answer to BuyUpgrade. upgradeId: UpgradeId, result: PurchaseResult",
	},
	JobDone = {
		from = "server",
		description = "To the player who did it: a job paid out. jobId: JobId, count: number, pay: number (total, not each)",
	},
	ActionRefused = {
		from = "server",
		description = "To the player who tried: using an object did nothing. reason: RefusedReason",
	},
	PlayerCaught = {
		from = "server",
		description = "To everyone: the monster caught somebody. The caught player gets the big scare. userId: number",
	},
	ShotFired = {
		from = "server",
		description = "To everyone, the shooter too: a shot went off. userId: number, hitPoint: Vector3, result: ShotResult",
	},
	MistakeMade = {
		from = "server",
		description = "To everyone: somebody got it wrong. mistake: MistakeId, userId: number (0 for AnomalyIgnored), tell: TellId? (what gave the anomaly away; nil for PersonShot)",
	},
	JumpScare = {
		from = "server",
		description = "To one player: play this scare now, for them only. scare: ScareId",
	},
	NightEnded = {
		from = "server",
		description = "To each player who was in the shift: how it went. summary: NightSummary",
	},
}

return Messages

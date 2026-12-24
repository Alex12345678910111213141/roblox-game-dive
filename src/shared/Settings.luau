--!strict
-- The numbers that shape a shift. Change them here and both sides follow.
-- These are first guesses, to be tuned once the game can be played.
-- Times are in seconds, distances in studs. Upgrades are in Upgrades.luau.

local Types = require(script.Parent.Types)

export type Job = {
	title: string,
	hint: string,
	pay: number,
}

local jobs: { [Types.JobId]: Job } = {
	Restock = {
		title = "Restock shelves",
		hint = "Grab stock from the storeroom and fill the shelves.",
		pay = 2, -- per item shelved
	},
	Serve = {
		title = "Serve customers",
		hint = "Ring customers up before they lose patience.",
		pay = 10, -- per customer
	},
	Power = {
		title = "Keep the power on",
		hint = "Reset the power box before the lights go out.",
		pay = 8, -- per repair
	},
}

return {
	Night = {
		maxPlayers = 4,
		-- The countdown starts when the first player readies up, and drops to
		-- the short one once everybody has.
		lobbyCountdown = 30,
		allReadyCountdown = 5,
		length = 360,
		-- What the in-game clock shows: midnight to 6 AM, spread evenly over length.
		startHour = 0,
		endHour = 6,
		resultsLength = 15,
		survivalBonus = 50,
	},

	Jobs = jobs,

	Stock = {
		carryLimit = 3, -- before the StockBelt upgrade
		shelfMax = 6,
		shelfStart = 3,
	},

	Customers = {
		arriveEvery = 20, -- with one player; back end shortens it for bigger teams
		patience = 35,
	},

	Power = {
		max = 100,
		drainPerSecond = 1.25, -- full to empty in 80 seconds
		-- Repairs are refused above this, so the box can't be farmed for pay.
		repairBelow = 75,
		-- Times per night the power drops straight to 0, so every night has a hunt.
		surgesPerNight = 2,
	},

	Monster = {
		appearDelay = 4, -- after the lights go out
		walkSpeed = 17,
		catchDistance = 5,
	},

	Player = {
		walkSpeed = 16, -- before the RunningShoes upgrade
		batterySeconds = 45, -- flashlight time from full, before the Flashlight upgrade
		batteryRechargeSeconds = 60, -- empty to full, while switched off
	},
}

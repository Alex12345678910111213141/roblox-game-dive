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
	Serve = {
		title = "Serve people",
		hint = "Fill a bowl from the pots to match the order, then hand it over.",
		pay = 10, -- per person
	},
	Shoot = {
		title = "Shoot anomalies",
		hint = "Look closely. If it isn't human, don't feed it. Shoot it.",
		pay = 15, -- per anomaly shot at the door; none for the monster
	},
	Power = {
		title = "Keep the power on",
		hint = "Reset the power box, or you'll be judging faces in the dark.",
		pay = 8, -- per repair
	},
}

-- How likely each scare is, compared with the others.
local scareWeights: { [Types.ScareId]: number } = {
	Bang = 3,
	Face = 3,
	Figure = 3,
	Rush = 1,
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

	Visitors = {
		arriveEvery = 18, -- with one player; back end shortens it for bigger teams
		lineLength = 3, -- the one at the door and those behind
		patience = 40, -- counted from reaching the door
		anomalyChance = 0.35,
		-- Keeps luck from making a night dull or unfair.
		peopleFirst = 2, -- the night always opens with this many people
		mostPeopleInRow = 4,
		mostAnomaliesInRow = 2,
	},

	Mistakes = {
		personShotFine = 25, -- taken from ShiftPay, which never goes below 0
		strikesAllowed = 3, -- people the whole team can shoot; the last ends the night
	},

	Gun = {
		shellLimit = 4, -- before the ShellBelt upgrade; also what a night starts with
		secondsBetweenShots = 1.2,
		range = 80,
	},

	-- Each player is scared separately, at a random time between the two gaps.
	Scares = {
		quietStart = 25, -- none this early in the night
		shortestGap = 30,
		longestGap = 70,
		-- None this soon after a break-in or a catch, or while the monster is in.
		restAfterFright = 12,
		weights = scareWeights,
	},

	Power = {
		max = 100,
		drainPerSecond = 1.25, -- full to empty in 80 seconds
		-- Repairs are refused above this, so the box can't be farmed for pay.
		repairBelow = 75,
		-- Times per night the power drops straight to 0.
		surgesPerNight = 2,
	},

	Monster = {
		breakInSeconds = 3, -- from the mistake to coming through the door
		walkSpeed = 14,
		catchDistance = 4,
		hitsToBeat = 3,
	},

	Player = {
		walkSpeed = 16, -- before the RunningShoes upgrade
		batterySeconds = 45, -- flashlight time from full, before the Flashlight upgrade
		batteryRechargeSeconds = 60, -- empty to full, while switched off
	},
}

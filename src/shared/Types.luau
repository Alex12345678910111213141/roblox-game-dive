--!strict
-- Words both sides use for the same thing. A misspelled one fails
-- scripts/check.sh wherever the value has one of these types.

-- Lobby:   nobody is working. Players shop and ready up.
-- Night:   the shift is running.
-- Results: the shift is over and the pay screen is up.
export type Phase = "Lobby" | "Night" | "Results"

-- Waiting: not in this shift (in the lobby, or joined after it started).
-- Working: in this shift and not caught. Stays Working through Results.
-- Caught:  out until the next shift.
export type PlayerStatus = "Waiting" | "Working" | "Caught"

-- Loading: saved money and upgrades aren't here yet.
-- Ready:   loaded.
-- Failed:  couldn't load. The player can play, but can't buy, and nothing is saved.
export type SaveStatus = "Loading" | "Ready" | "Failed"

-- Serve: people fed. Shoot: anomalies shot at the door. Power: repairs.
export type JobId = "Serve" | "Shoot" | "Power"

export type UpgradeId = "RunningShoes" | "Flashlight" | "ShellBelt"

-- One pot of each stands in the kitchen.
export type IngredientId = "Broth" | "Noodles" | "Meat" | "Greens"

-- What visitors order. Recipes are in Dishes.luau.
export type DishId = "NoodleSoup" | "BeefStew" | "BeefNoodles" | "GardenSoup" | "FullBowl"

-- Visitors are people or anomalies. Nothing the client can read says which,
-- until the visitor is BreakingIn or has been shot.
--
-- Arriving:   walking up, or moving along the line.
-- Queueing:   standing in line behind somebody.
-- Waiting:    at the door. Order and PatienceEndsAt are set.
-- Served:     got their food and leaving happy.
-- Angry:      a person who ran out of patience, leaving.
-- Fleeing:    running away because an anomaly is breaking in.
-- Shot:       falling down, about to be removed.
-- BreakingIn: an anomaly that was served or ignored. The Monster is next.
export type VisitorState = "Arriving" | "Queueing" | "Waiting" | "Served" | "Angry" | "Fleeing" | "Shot" | "BreakingIn"

-- What gives an anomaly away. Described in Tells.luau.
export type TellId = "BlackEyes" | "WideSmile" | "LongArms" | "BentNeck" | "TooStill"

-- The monster is an anomaly that got in. It only exists while it is inside.
-- Hunting: after a player. Leaving: it caught somebody, or was shot enough.
export type MonsterState = "Hunting" | "Leaving"

-- PersonShot:     costs a fine and a strike.
-- AnomalyServed:  it breaks in.
-- AnomalyIgnored: it ran out of patience, and breaks in.
export type MistakeId = "PersonShot" | "AnomalyServed" | "AnomalyIgnored"

export type ShotResult = "Missed" | "PersonShot" | "AnomalyShot" | "MonsterHit" | "MonsterBeaten"

-- Where a scare can appear. Each is a ScareSpot in the kitchen.
export type ScareSpotId = "Window" | "Vent" | "Freezer" | "Hatch" | "Alley"

-- Bang:   pans crash or something hits the wall. Nothing to see.
-- Face:   a face slams against the window or the hatch, or drops from the vent.
-- Figure: the lights dip, and someone is standing in the freezer or the alley. Then nobody.
-- Rush:   something runs straight at the player's screen.
export type ScareId = "Bang" | "Face" | "Figure" | "Rush"

export type PurchaseResult = "Bought" | "NotEnoughMoney" | "MaxLevel" | "NightRunning" | "SaveUnavailable"

export type RefusedReason =
	"AlreadyAdded"
	| "BowlEmpty"
	| "WrongDish"
	| "NobodyWaiting"
	| "ShellsFull"
	| "PowerStillGood"

-- Sent with NightEnded. Each player gets their own.
export type NightSummary = {
	-- Fired: the team ran out of strikes.
	outcome: "Sunrise" | "AllCaught" | "Fired",
	survived: boolean,
	-- What this player did: people served, anomalies shot, repairs.
	jobCounts: { [JobId]: number },
	-- What this player got wrong. AnomalyIgnored is nobody's, so it is always 0.
	mistakeCounts: { [MistakeId]: number },
	-- What the jobs were worth, before fines.
	jobPay: number,
	fines: number,
	survivalBonus: number,
	-- What was really added to Money. 0 unless they survived.
	totalPaid: number,
}

return {}

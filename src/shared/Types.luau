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

export type JobId = "Restock" | "Serve" | "Power"

export type UpgradeId = "RunningShoes" | "Flashlight" | "StockBelt"

-- Shopping: walking in or picking an item off a shelf.
-- Queueing: at the register. PatienceEndsAt is set.
-- Served:   paid and leaving happy.
-- Angry:    ran out of patience and leaving.
export type CustomerState = "Shopping" | "Queueing" | "Served" | "Angry"

-- The monster only exists while it is out.
-- Hunting: after a player. Leaving: the lights are back and it is going away.
export type MonsterState = "Hunting" | "Leaving"

export type PurchaseResult = "Bought" | "NotEnoughMoney" | "MaxLevel" | "NightRunning" | "SaveUnavailable"

export type RefusedReason = "HandsFull" | "HandsEmpty" | "ShelfFull" | "NoCustomer" | "PowerStillGood"

-- Sent with NightEnded. Each player gets their own.
export type NightSummary = {
	outcome: "Sunrise" | "AllCaught",
	survived: boolean,
	-- How much of each job this player did: items shelved, customers served, repairs.
	jobCounts: { [JobId]: number },
	-- What the jobs were worth. Shown even if the player was caught and lost it.
	jobPay: number,
	survivalBonus: number,
	-- What was really added to Money. 0 if the player was caught.
	totalPaid: number,
}

return {}

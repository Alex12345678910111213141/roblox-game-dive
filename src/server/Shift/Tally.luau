--!strict
-- Who did what tonight: pay, fines and mistakes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Network = require(ReplicatedStorage.Shared.Network)
local Settings = require(ReplicatedStorage.Shared.Settings)
local Types = require(ReplicatedStorage.Shared.Types)

export type Tally = {
	jobs: { [Types.JobId]: number },
	mistakes: { [Types.MistakeId]: number },
	jobPay: number,
	fines: number,
}

local Tally = {}

local tallies: { [Player]: Tally } = {}

function Tally.get(player: Player): Tally
	local known = tallies[player]
	if known then
		return known
	end
	local tally: Tally = {
		jobs = { Serve = 0, Shoot = 0, Power = 0 },
		mistakes = { PersonShot = 0, AnomalyServed = 0, AnomalyIgnored = 0 },
		jobPay = 0,
		fines = 0,
	}
	tallies[player] = tally
	return tally
end

function Tally.reset()
	table.clear(tallies)
	Attributes.Game.Strikes.set(Workspace, 0)
end

function Tally.forget(player: Player)
	tallies[player] = nil
end

function Tally.pay(player: Player, job: Types.JobId)
	local amount = Settings.Jobs[job].pay
	local tally = Tally.get(player)
	tally.jobs[job] += 1
	tally.jobPay += amount
	Attributes.Player.ShiftPay.set(player, tally.jobPay - tally.fines)
	Network.sendToPlayer(player, "JobDone", job, 1, amount)
end

-- `player` is nil when nobody in particular is to blame.
function Tally.mistake(id: Types.MistakeId, player: Player?, tell: Types.TellId?)
	if player then
		local tally = Tally.get(player)
		tally.mistakes[id] += 1
		if id == "PersonShot" then
			-- Pay never goes below 0, so a fine takes at most what is there.
			tally.fines += math.min(Settings.Mistakes.personShotFine, tally.jobPay - tally.fines)
			Attributes.Player.ShiftPay.set(player, tally.jobPay - tally.fines)
			Attributes.Game.Strikes.set(Workspace, Attributes.Game.Strikes.get(Workspace) + 1)
		end
	end
	Network.sendToAllPlayers("MistakeMade", id, if player then player.UserId else 0, tell)
end

return Tally

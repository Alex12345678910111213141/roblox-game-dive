--!strict
-- What happens when a player uses something in the store, and what it pays.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Network = require(ReplicatedStorage.Shared.Network)
local Settings = require(ReplicatedStorage.Shared.Settings)
local Types = require(ReplicatedStorage.Shared.Types)
local World = require(ReplicatedStorage.Shared.World)

local Characters = require(script.Parent.Parent.Players.Characters)
local Customers = require(script.Parent.Customers)
local Power = require(script.Parent.Power)
local Store = require(script.Parent.Parent.Store)

-- Allowed for a slow connection, on top of the prompt's own limits.
local EXTRA_STUDS = 4
local EXTRA_SECONDS = 0.25

export type Tally = {
	counts: { [Types.JobId]: number },
	pay: number,
}

type Hold = { prompt: ProximityPrompt, startedAt: number }

local Jobs = {}

local tallies: { [Player]: Tally } = {}
local holds: { [Player]: Hold } = {}

local function newTally(): Tally
	return { counts = { Restock = 0, Serve = 0, Power = 0 }, pay = 0 }
end

local function pay(player: Player, job: Types.JobId, count: number)
	local amount = Settings.Jobs[job].pay * count
	local tally = tallies[player] or newTally()
	tallies[player] = tally
	tally.counts[job] += count
	tally.pay += amount
	Attributes.Player.ShiftPay.set(player, tally.pay)
	Network.sendToPlayer(player, "JobDone", job, count, amount)
end

-- Each returns why it did nothing, or nil if it worked.
local actions: { [World.Usable]: (player: Player, model: Model) -> Types.RefusedReason? } = {
	StockBox = function(player: Player): Types.RefusedReason?
		local limit = Attributes.Player.CarryLimit.get(player)
		if Attributes.Player.Carrying.get(player) >= limit then
			return "HandsFull"
		end
		Attributes.Player.Carrying.set(player, limit)
		return nil
	end,

	Shelf = function(player: Player, shelf: Model): Types.RefusedReason?
		local carrying = Attributes.Player.Carrying.get(player)
		local stock = Attributes.Shelf.Stock.get(shelf)
		if carrying <= 0 then
			return "HandsEmpty"
		end
		local moved = math.min(carrying, Settings.Stock.shelfMax - stock)
		if moved <= 0 then
			return "ShelfFull"
		end
		Attributes.Player.Carrying.set(player, carrying - moved)
		Attributes.Shelf.Stock.set(shelf, stock + moved)
		pay(player, "Restock", moved)
		return nil
	end,

	Register = function(player: Player): Types.RefusedReason?
		if not Customers.serve() then
			return "NoCustomer"
		end
		pay(player, "Serve", 1)
		return nil
	end,

	PowerBox = function(player: Player): Types.RefusedReason?
		if not Power.repair() then
			return "PowerStillGood"
		end
		pay(player, "Power", 1)
		return nil
	end,
}

-- A cheater can send "used" without holding the button or being nearby.
local function isAllowed(player: Player, prompt: ProximityPrompt, hold: Hold?): boolean
	if Attributes.Game.Phase.get(Workspace) ~= "Night" or Attributes.Player.Status.get(player) ~= "Working" then
		return false
	end
	if not hold or hold.prompt ~= prompt or os.clock() - hold.startedAt < prompt.HoldDuration - EXTRA_SECONDS then
		return false
	end
	local root = Characters.root(player)
	local part = prompt.Parent
	if not root or not part or not part:IsA("BasePart") then
		return false
	end
	return (root.Position - part.Position).Magnitude <= prompt.MaxActivationDistance + EXTRA_STUDS
end

function Jobs.reset()
	table.clear(tallies)
	table.clear(holds)
end

function Jobs.tally(player: Player): Tally
	return tallies[player] or newTally()
end

function Jobs.forget(player: Player)
	tallies[player] = nil
	holds[player] = nil
end

-- Call after the store is built.
function Jobs.start()
	for _, usable in Store.usables do
		local prompt = usable.prompt
		prompt.PromptButtonHoldBegan:Connect(function(player: Player)
			holds[player] = { prompt = prompt, startedAt = os.clock() }
		end)
		prompt.Triggered:Connect(function(player: Player)
			local hold = holds[player]
			holds[player] = nil
			if not isAllowed(player, prompt, hold) then
				return
			end
			local refused = actions[usable.kind](player, usable.model)
			if refused then
				Network.sendToPlayer(player, "ActionRefused", refused)
			end
		end)
	end
end

return Jobs

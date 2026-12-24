--!strict
-- Runs the game: lobby, night, results, and round again.

local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Network = require(ReplicatedStorage.Shared.Network)
local Settings = require(ReplicatedStorage.Shared.Settings)
local Types = require(ReplicatedStorage.Shared.Types)

local Characters = require(script.Parent.Players.Characters)
local Customers = require(script.Customers)
local Flashlight = require(script.Parent.Players.Flashlight)
local Jobs = require(script.Jobs)
local Monster = require(script.Monster)
local Power = require(script.Power)
local Profiles = require(script.Parent.Players.Profiles)
local Store = require(script.Parent.Store)

local LOBBY_RESPAWN_SECONDS = 3

type Outcome = "Sunrise" | "AllCaught"

local Shift = {}

-- How long each player in the lobby has been without a character.
local missingSeconds: { [Player]: number } = {}

local function getPhase(): Types.Phase
	return Attributes.Game.Phase.get(Workspace)
end

local function setPhase(phase: Types.Phase, endsAt: number)
	Attributes.Game.PhaseEndsAt.set(Workspace, endsAt)
	Attributes.Game.Phase.set(Workspace, phase)
end

local function getWorking(): { Player }
	local working = {}
	for _, player in PlayersService:GetPlayers() do
		if Attributes.Player.Status.get(player) == "Working" then
			table.insert(working, player)
		end
	end
	return working
end

local function clearStore()
	Monster.clear()
	Customers.clear()
	Power.reset()
end

local function enterLobby(player: Player)
	Attributes.Player.Status.set(player, "Waiting")
	Attributes.Player.Ready.set(player, false)
	Attributes.Player.Carrying.set(player, 0)
	Attributes.Player.ShiftPay.set(player, 0)
	Characters.spawn(player)
end

local function respawnInLobby(player: Player, dt: number)
	if Characters.root(player) or Characters.isSpawning(player) then
		missingSeconds[player] = nil
		return
	end
	local missing = (missingSeconds[player] or 0) + dt
	missingSeconds[player] = missing
	if missing >= LOBBY_RESPAWN_SECONDS then
		missingSeconds[player] = nil
		Characters.spawn(player)
	end
end

local function runLobby()
	clearStore()
	Store.resetShelves()
	setPhase("Lobby", 0)
	for _, player in PlayersService:GetPlayers() do
		enterLobby(player)
	end

	-- When the night starts, if someone is ready and if everyone is.
	local someReadyEnd: number? = nil
	local allReadyEnd: number? = nil
	while true do
		local dt = task.wait()
		Flashlight.step(dt)

		local players = PlayersService:GetPlayers()
		local ready = 0
		for _, player in players do
			respawnInLobby(player, dt)
			if Attributes.Player.Ready.get(player) then
				ready += 1
			end
		end

		local now = Workspace:GetServerTimeNow()
		someReadyEnd = if ready > 0 then someReadyEnd or now + Settings.Night.lobbyCountdown else nil
		allReadyEnd = if ready > 0 and ready == #players
			then allReadyEnd or now + Settings.Night.allReadyCountdown
			else nil

		local endsAt = 0
		if someReadyEnd then
			endsAt = math.min(someReadyEnd, allReadyEnd or math.huge)
			if now >= endsAt then
				return
			end
		end
		if Attributes.Game.PhaseEndsAt.get(Workspace) ~= endsAt then
			Attributes.Game.PhaseEndsAt.set(Workspace, endsAt)
		end
	end
end

local function catch(player: Player)
	Attributes.Player.Status.set(player, "Caught")
	Attributes.Player.Carrying.set(player, 0)
	Flashlight.turnOff(player)
	Network.sendToAllPlayers("PlayerCaught", player.UserId)
	Characters.remove(player)
end

local function runNight(): Outcome
	clearStore()
	Store.resetShelves()
	Jobs.reset()
	table.clear(missingSeconds)
	for _, player in PlayersService:GetPlayers() do
		Attributes.Player.Status.set(player, "Working")
		Attributes.Player.Carrying.set(player, 0)
		Attributes.Player.ShiftPay.set(player, 0)
		Flashlight.refill(player)
		Characters.spawn(player)
		Characters.moveToStart(player)
	end
	local endsAt = Workspace:GetServerTimeNow() + Settings.Night.length
	setPhase("Night", endsAt)

	while true do
		local dt = task.wait()
		for _, player in getWorking() do
			if Characters.root(player) then
				Characters.checkMovement(player, dt)
			elseif not Characters.isSpawning(player) then
				-- They reset, fell, or removed their own character.
				catch(player)
			end
		end

		Power.step(dt)
		Flashlight.step(dt)
		local working = getWorking()
		Customers.step(dt, #working, Power.lightsOn())
		Monster.step(dt, Power.lightsOn(), working, catch)

		if #getWorking() == 0 then
			return "AllCaught"
		end
		if Workspace:GetServerTimeNow() >= endsAt then
			return "Sunrise"
		end
	end
end

local function payOut(player: Player, outcome: Outcome)
	local status = Attributes.Player.Status.get(player)
	if status == "Waiting" then
		return
	end
	local survived = status == "Working"
	local tally = Jobs.tally(player)
	local bonus = if survived then Settings.Night.survivalBonus else 0
	local total = if survived then tally.pay + bonus else 0
	if total > 0 then
		Profiles.addMoney(player, total)
	end

	local summary: Types.NightSummary = {
		outcome = outcome,
		survived = survived,
		jobCounts = tally.counts,
		jobPay = tally.pay,
		survivalBonus = bonus,
		totalPaid = total,
	}
	Network.sendToPlayer(player, "NightEnded", summary)
	if total > 0 then
		task.spawn(Profiles.save, player)
	end
end

local function runResults(outcome: Outcome)
	clearStore()
	local endsAt = Workspace:GetServerTimeNow() + Settings.Night.resultsLength
	setPhase("Results", endsAt)
	for _, player in PlayersService:GetPlayers() do
		payOut(player, outcome)
	end
	while Workspace:GetServerTimeNow() < endsAt do
		Flashlight.step(task.wait())
	end
end

function Shift.playerJoined(player: Player)
	if getPhase() == "Lobby" then
		enterLobby(player)
	else
		Attributes.Player.Status.set(player, "Waiting")
		-- They watch until the next lobby.
		Characters.remove(player)
	end
end

function Shift.playerLeft(player: Player)
	missingSeconds[player] = nil
	Jobs.forget(player)
	Flashlight.forget(player)
	Characters.forget(player)
end

-- Never returns.
function Shift.run()
	Network.onPlayerMessage("SetReady", function(player: Player, ready: boolean)
		if getPhase() == "Lobby" then
			Attributes.Player.Ready.set(player, ready)
		end
	end)

	while true do
		-- If something breaks, start again from the lobby instead of leaving
		-- everyone stuck.
		local ok, problem = xpcall(function(): string?
			runLobby()
			runResults(runNight())
			return nil
		end, debug.traceback)
		if not ok then
			warn(`[Shift] The shift stopped early: {problem}`)
			task.wait(1)
		end
	end
end

return Shift

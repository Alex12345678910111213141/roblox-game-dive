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
local Flashlight = require(script.Parent.Players.Flashlight)
local Gun = require(script.Gun)
local Jobs = require(script.Jobs)
local Kitchen = require(script.Parent.Kitchen)
local Monster = require(script.Monster)
local Power = require(script.Power)
local Profiles = require(script.Parent.Players.Profiles)
local Scares = require(script.Scares)
local Tally = require(script.Tally)
local Visitors = require(script.Visitors)

local LOBBY_RESPAWN_SECONDS = 3
local KITCHEN_CHECK_SECONDS = 2

type Outcome = "Sunrise" | "AllCaught" | "Fired"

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

local function clearKitchen()
	Monster.clear()
	Visitors.clear()
	Power.reset()
end

local function enterLobby(player: Player)
	Attributes.Player.Status.set(player, "Waiting")
	Attributes.Player.Ready.set(player, false)
	Attributes.Player.Bowl.set(player, "")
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
	clearKitchen()
	local isKitchenReady = Kitchen.load()
	setPhase("Lobby", 0)
	for _, player in PlayersService:GetPlayers() do
		enterLobby(player)
	end

	-- Nobody can work in half a kitchen.
	if not isKitchenReady then
		repeat
			task.wait(KITCHEN_CHECK_SECONDS)
		until Kitchen.load()
		for _, player in PlayersService:GetPlayers() do
			Characters.moveToStart(player)
		end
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
	Attributes.Player.Bowl.set(player, "")
	Flashlight.turnOff(player)
	Network.sendToAllPlayers("PlayerCaught", player.UserId)
	Characters.remove(player)
	Scares.rest()
end

local function runNight(): Outcome
	clearKitchen()
	Tally.reset()
	Scares.reset()
	table.clear(missingSeconds)
	for _, player in PlayersService:GetPlayers() do
		Attributes.Player.Status.set(player, "Working")
		Attributes.Player.Bowl.set(player, "")
		Attributes.Player.ShiftPay.set(player, 0)
		Flashlight.refill(player)
		Gun.refill(player)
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
		Visitors.step(dt, #working)
		Monster.step(dt, working, catch)
		if Visitors.isBreakIn() then
			Scares.rest()
		end
		Scares.step(dt, getWorking())

		if Attributes.Game.Strikes.get(Workspace) >= Settings.Mistakes.strikesAllowed then
			return "Fired"
		end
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
	local survived = outcome == "Sunrise" and status == "Working"
	local tally = Tally.get(player)
	local bonus = if survived then Settings.Night.survivalBonus else 0
	local total = if survived then tally.jobPay - tally.fines + bonus else 0
	if total > 0 then
		Profiles.addMoney(player, total)
	end

	local summary: Types.NightSummary = {
		outcome = outcome,
		survived = survived,
		jobCounts = tally.jobs,
		mistakeCounts = tally.mistakes,
		jobPay = tally.jobPay,
		fines = tally.fines,
		survivalBonus = bonus,
		totalPaid = total,
	}
	Network.sendToPlayer(player, "NightEnded", summary)
	if total > 0 then
		task.spawn(Profiles.save, player)
	end
end

local function runResults(outcome: Outcome)
	clearKitchen()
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
	Gun.forget(player)
	Jobs.forget(player)
	Scares.forget(player)
	Tally.forget(player)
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

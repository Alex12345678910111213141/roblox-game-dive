--!strict
-- Flashlights and their batteries. The client draws the beam.

local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Network = require(ReplicatedStorage.Shared.Network)
local Settings = require(ReplicatedStorage.Shared.Settings)

local Characters = require(script.Parent.Characters)
local Stats = require(script.Parent.Stats)

-- An empty battery has to recharge this far before it can be used again.
local LOWEST_START = 0.05

local Flashlight = {}

-- The exact charge. The attribute is only updated once a second.
local batteries: { [Player]: number } = {}
local untilShown = 0

local function show(player: Player)
	Attributes.Player.FlashlightBattery.set(player, batteries[player] or 1)
end

function Flashlight.turnOff(player: Player)
	if Attributes.Player.FlashlightOn.get(player) then
		Attributes.Player.FlashlightOn.set(player, false)
		show(player)
	end
end

function Flashlight.refill(player: Player)
	batteries[player] = 1
	Attributes.Player.FlashlightOn.set(player, false)
	show(player)
end

function Flashlight.forget(player: Player)
	batteries[player] = nil
end

function Flashlight.step(dt: number)
	untilShown -= dt
	local showAll = untilShown <= 0
	if showAll then
		untilShown = 1
	end
	for _, player in PlayersService:GetPlayers() do
		local battery = batteries[player] or 1
		if Attributes.Player.FlashlightOn.get(player) then
			battery = math.max(battery - dt / Stats.batterySeconds(player), 0)
			batteries[player] = battery
			if battery == 0 or not Characters.root(player) then
				Flashlight.turnOff(player)
			end
		else
			batteries[player] = math.min(battery + dt / Settings.Player.batteryRechargeSeconds, 1)
		end
		if showAll then
			show(player)
		end
	end
end

function Flashlight.start()
	Network.onPlayerMessage("SetFlashlight", function(player: Player, on: boolean)
		if not on then
			Flashlight.turnOff(player)
		elseif Characters.root(player) and (batteries[player] or 1) >= LOWEST_START then
			Attributes.Player.FlashlightOn.set(player, true)
		end
	end)
end

return Flashlight

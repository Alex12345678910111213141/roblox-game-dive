--!strict
-- The server starts here. It loads each server system.

local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Network = require(ReplicatedStorage.Shared.Network)

local Characters = require(script.Parent.Players.Characters)
local Flashlight = require(script.Parent.Players.Flashlight)
local Jobs = require(script.Parent.Shift.Jobs)
local Profiles = require(script.Parent.Players.Profiles)
local Shift = require(script.Parent.Shift)
local Shop = require(script.Parent.Players.Shop)
local Store = require(script.Parent.Store)

-- First, so nobody gets a character before the store exists.
Characters.start()
Store.build()
Jobs.start()
Flashlight.start()
Profiles.start()
Shop.start()

-- Setup check: answers each player whose scripts have loaded.
Network.onPlayerMessage("ClientReady", function(player: Player)
	Network.sendToPlayer(player, "Welcome", `Hello {player.Name}, the server can hear you!`)
end)

PlayersService.PlayerAdded:Connect(function(player: Player)
	Shift.playerJoined(player)
	Profiles.load(player)
end)
PlayersService.PlayerRemoving:Connect(function(player: Player)
	Shift.playerLeft(player)
	Profiles.unload(player)
end)
-- Anyone who joined before this script ran. Shift.run puts them in the lobby.
for _, player in PlayersService:GetPlayers() do
	task.spawn(Profiles.load, player)
end

print("[Server] Started")
Shift.run()

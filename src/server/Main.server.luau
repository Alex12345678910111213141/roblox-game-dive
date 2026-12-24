--!strict
-- The server starts here. It loads each server system.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Network = require(ReplicatedStorage.Shared.Network)

-- Setup check: answers each player whose scripts have loaded.
Network.onPlayerMessage("ClientReady", function(player: Player)
	Network.sendToPlayer(player, "Welcome", `Hello {player.Name}, the server can hear you!`)
end)

print("[Server] Started")

--!strict
-- Each player's game starts here. It loads each client system.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Network = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Network"))

-- Setup check: tells the server this player is ready, and prints its answer.
Network.onServerMessage("Welcome", function(text: string)
	print(`[Client] {text}`)
end)

Network.sendToServer("ClientReady")

print("[Client] Started")

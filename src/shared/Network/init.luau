--!strict
-- Sends and receives the messages listed in Messages.luau.
-- Use this instead of creating RemoteEvents by hand.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Messages = require(script.Messages)

local FOLDER_NAME = "Remotes"

local Network = {}

local remotes: { [string]: RemoteEvent } = {}

if RunService:IsServer() then
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME

	for name, message in Messages do
		assert(
			message.from == "server" or message.check,
			`Message "{name}" comes from the client, so it needs a check function`
		)
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end

	-- Parent the folder last so clients never see it half filled.
	folder.Parent = ReplicatedStorage
else
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	for name in Messages do
		remotes[name] = folder:WaitForChild(name) :: RemoteEvent
	end
end

local function getRemote(name: string, sender: "client" | "server"): RemoteEvent
	local message = Messages[name]
	assert(message, `Unknown message "{name}". Add it to Messages.luau first`)
	assert(message.from == sender, `Message "{name}" is sent by the {message.from}, not the {sender}`)
	return remotes[name]
end

-- Client only: send a message to the server.
function Network.sendToServer(name: string, ...: any)
	getRemote(name, "client"):FireServer(...)
end

-- Client only: run a function when the server sends a message.
function Network.onServerMessage(name: string, handler: (...any) -> ()): RBXScriptConnection
	return getRemote(name, "server").OnClientEvent:Connect(handler)
end

-- Server only: send a message to one player.
function Network.sendToPlayer(player: Player, name: string, ...: any)
	getRemote(name, "server"):FireClient(player, ...)
end

-- Server only: send a message to every player.
function Network.sendToAllPlayers(name: string, ...: any)
	getRemote(name, "server"):FireAllClients(...)
end

-- Server only: run a function when a player sends a message that passes its
-- check. The check covers argument types only. The handler must still decide
-- whether the player is allowed to do what they ask.
function Network.onPlayerMessage(name: string, handler: (player: Player, ...any) -> ()): RBXScriptConnection
	local remote = getRemote(name, "client")
	local check = Messages[name].check :: (...unknown) -> boolean

	return remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if check(...) then
			handler(player, ...)
		end
	end)
end

return Network

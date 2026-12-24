--!strict
-- Quick answers about the shift and this player, read from Attributes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Settings = require(Shared:WaitForChild("Settings"))
local Types = require(Shared:WaitForChild("Types"))

local State = {}

State.player = Players.LocalPlayer

function State.phase(): Types.Phase
	return Attributes.Game.Phase.get(Workspace)
end

function State.status(): Types.PlayerStatus
	return Attributes.Player.Status.get(State.player)
end

-- True while this player is in the shift and can do jobs.
function State.isPlaying(): boolean
	return State.phase() == "Night" and State.status() == "Working"
end

-- The visitor at the door who has ordered, if there is one.
function State.visitorAtDoor(): Instance?
	for _, visitor in CollectionService:GetTagged("Visitor") do
		if Attributes.Visitor.State.get(visitor) == "Waiting" then
			return visitor
		end
	end
	return nil
end

function State.secondsUntil(serverTime: number): number
	return math.max(0, serverTime - Workspace:GetServerTimeNow())
end

-- 0 when the night starts, 1 at sunrise.
function State.nightProgress(): number
	local left = State.secondsUntil(Attributes.Game.PhaseEndsAt.get(Workspace))
	return math.clamp(1 - left / Settings.Night.length, 0, 1)
end

-- The living character of a player, if it is loaded on this device.
function State.livingHumanoid(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and humanoid:IsDescendantOf(Workspace) then
		return humanoid
	end
	return nil
end

return State

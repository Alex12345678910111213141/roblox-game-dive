--!strict
-- Each player's game starts here. It loads each client system.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Network = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Network"))

local Client = script.Parent
local Screens = Client:WaitForChild("Screens")
local Effects = Client:WaitForChild("Effects")
local Gear = Client:WaitForChild("Gear")
local Scares = Client:WaitForChild("Scares")
local View = Client:WaitForChild("View")

-- Every screen is laid out for a wide view, so phones stay sideways.
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local systems: { { start: () -> () } } = {
	require(Screens.Toasts),
	require(Screens.Hud),
	require(Screens.Crew),
	require(Screens.Guide),
	require(Screens.Shop),
	require(Screens.Lobby),
	require(Screens.Results),
	require(Screens.Spectate),
	require(Effects.KitchenLights),
	require(Effects.Guides),
	require(Effects.Doors),
	require(Effects.Flashlight),
	require(Effects.Visitors),
	require(Effects.Monster),
	require(Gear.Held),
	require(Gear.Gun),
	require(View.FirstPerson),
	require(View.Shake),
	require(Scares.Scares),
}
for _, system in systems do
	-- In its own thread, so one that breaks doesn't stop the rest.
	task.spawn(system.start)
end

-- Setup check: tells the server this player is ready, and prints its answer.
Network.onServerMessage("Welcome", function(text: string)
	print(`[Client] {text}`)
end)

Network.sendToServer("ClientReady")

print("[Client] Started")

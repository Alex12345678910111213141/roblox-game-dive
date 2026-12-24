--!strict
-- The bar at the bottom of the screen between shifts: ready up, or open the shop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Network = require(Shared:WaitForChild("Network"))

local Client = script.Parent.Parent
local Controls = require(Client.Controls)
local Shop = require(Client.Screens.Shop)
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

local Lobby = {}

local function toggleReady()
	Sounds.play("Click")
	Network.sendToServer("SetReady", not Attributes.Player.Ready.get(State.player))
end

local function subtitle(): string
	local saveStatus = Attributes.Player.SaveStatus.get(State.player)
	if saveStatus == "Failed" then
		return "Your save didn't load, so nothing you earn will be kept. Rejoin to try again."
	elseif saveStatus == "Loading" then
		return "Loading your save..."
	end
	local players = Players:GetPlayers()
	local ready = 0
	for _, player in players do
		if Attributes.Player.Ready.get(player) then
			ready += 1
		end
	end
	return `{ready} of {#players} ready. Feed the people. Shoot the anomalies.`
end

function Lobby.start()
	local _, root = screen({ name = "Lobby", order = 20, design = Vector2.new(1280, 720), minScale = 0.6 })
	local panel = make.panel({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(540, 156),
		Visible = false,
		Parent = root,
	})
	local title = make.label({
		Position = UDim2.fromOffset(20, 12),
		Size = UDim2.new(1, -40, 0, 32),
		Font = Theme.BoldFont,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = panel,
	})
	local detail = make.label({
		Position = UDim2.fromOffset(20, 44),
		Size = UDim2.new(1, -40, 0, 36),
		TextSize = 16,
		TextColor3 = Theme.SoftText,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = panel,
	})
	local readyButton = make.button({
		Name = "Ready",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -16),
		Size = UDim2.new(0.5, -26, 0, 52),
		Parent = panel,
	}, toggleReady)
	local shopButton = make.button({
		Name = "Shop",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = Theme.Raised,
		Position = UDim2.new(1, -20, 1, -16),
		Size = UDim2.new(0.5, -26, 0, 52),
		TextColor3 = Theme.Text,
		Parent = panel,
	}, Shop.open)

	Controls.bind("ToggleReady", Controls.Ready, function()
		if State.phase() ~= "Lobby" or Shop.isOpen() then
			return false
		end
		toggleReady()
		return true
	end)

	every(0.1, function()
		panel.Visible = State.phase() == "Lobby" and not Shop.isOpen()
		if not panel.Visible then
			return
		end
		local startsAt = Attributes.Game.PhaseEndsAt.get(Workspace)
		title.Text = if startsAt > 0
			then `Shift starts in {math.ceil(State.secondsUntil(startsAt))}`
			else "Ready up to start the shift"
		detail.Text = subtitle()

		local ready = Attributes.Player.Ready.get(State.player)
		readyButton.Text = Controls.withHint(if ready then "Cancel" else "Ready up", Controls.Ready)
		readyButton.BackgroundColor3 = if ready then Theme.Good else Theme.Main
		shopButton.Text = Controls.withHint("Upgrades", Controls.Shop)
	end)
end

return Lobby

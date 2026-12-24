--!strict
-- The list of ways to spot an anomaly, shown in the lobby so players can learn
-- it before the shift starts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tells = require(Shared:WaitForChild("Tells"))

local Client = script.Parent.Parent
local Shop = require(Client.Screens.Shop)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

local ROW_HEIGHT = 46

local Guide = {}

function Guide.start()
	local _, root = screen({ name = "Guide", order = 10, design = Vector2.new(1280, 720), minScale = 0.6 })
	local panel = make.panel({
		Position = UDim2.fromOffset(12, 96),
		Size = UDim2.fromOffset(360, 58 + #Tells * ROW_HEIGHT),
		Visible = false,
		Parent = root,
	})
	make.label({
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -32, 0, 30),
		Font = Theme.BoldFont,
		TextSize = 20,
		TextColor3 = Theme.Danger,
		Text = "It isn't human if it has:",
		Parent = panel,
	})
	for index, tell in Tells do
		local y = 46 + (index - 1) * ROW_HEIGHT
		make.label({
			Position = UDim2.fromOffset(16, y),
			Size = UDim2.new(1, -32, 0, 22),
			Font = Theme.BoldFont,
			Text = tell.title,
			Parent = panel,
		})
		make.label({
			Position = UDim2.fromOffset(16, y + 20),
			Size = UDim2.new(1, -32, 0, 20),
			TextSize = 15,
			TextColor3 = Theme.SoftText,
			Text = tell.hint,
			Parent = panel,
		})
	end
	every(0.1, function()
		panel.Visible = State.phase() == "Lobby" and not Shop.isOpen()
	end)
end

return Guide

--!strict
-- The list of players in the top right, and how each one is doing.
-- It replaces Roblox's own player list, which can't show who was caught.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))

local Client = script.Parent.Parent
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

type Row = { frame: Frame, name: TextLabel, status: TextLabel }

local Crew = {}

local function describe(player: Player): (string, Color3)
	if State.phase() == "Lobby" then
		if Attributes.Player.Ready.get(player) then
			return "Ready", Theme.Good
		end
		return "Not ready", Theme.SoftText
	end
	local status = Attributes.Player.Status.get(player)
	if status == "Working" then
		return if State.phase() == "Night" then "Working" else "Survived", Theme.Good
	elseif status == "Caught" then
		return "Caught", Theme.Danger
	end
	return "Next shift", Theme.SoftText
end

local function createRow(parent: Instance): Row
	local frame = make.panel({ Size = UDim2.new(1, 0, 0, 38), Parent = parent })
	return {
		frame = frame,
		name = make.label({
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(1, -112, 1, 0),
			TextSize = 17,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = frame,
		}),
		status = make.label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 0),
			Size = UDim2.new(0, 84, 1, 0),
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = frame,
		}),
	}
end

function Crew.start()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

	local _, root = screen({ name = "Crew", order = 10, design = Vector2.new(1280, 720), minScale = 0.6 })
	local list = make.frame({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(250, 180),
		Parent = root,
	})
	make.list(list, 6)

	local rows: { [Player]: Row } = {}
	every(0.2, function()
		for player, row in rows do
			if player.Parent ~= Players then
				row.frame:Destroy()
				rows[player] = nil
			end
		end
		for index, player in Players:GetPlayers() do
			local row = rows[player]
			if not row then
				row = createRow(list)
				rows[player] = row
			end
			row.frame.LayoutOrder = index
			row.name.Text = player.DisplayName
			row.status.Text, row.status.TextColor3 = describe(player)
		end
	end)
end

return Crew

--!strict
-- The teammate's view, for anyone who isn't in the shift: caught, or joined
-- after it started.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))

local Client = script.Parent.Parent
local Controls = require(Client.Controls)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

local Spectate = {}

local target: Player? = nil
-- True once the camera has been moved off this player's own character.
local cameraMoved = false

local function isWatching(): boolean
	if State.phase() == "Lobby" or State.isPlaying() then
		return false
	end
	-- Survivors keep their own character while they read the results.
	return State.livingHumanoid(State.player) == nil
end

local function canWatch(player: Player): boolean
	return player ~= State.player
		and Attributes.Player.Status.get(player) == "Working"
		and State.livingHumanoid(player) ~= nil
end

-- Moves to the next teammate (1) or the previous one (-1).
local function step(direction: number)
	local players = Players:GetPlayers()
	table.sort(players, function(a: Player, b: Player)
		return a.UserId < b.UserId
	end)
	local start = if target then table.find(players, target) else nil
	local from = start or (if direction > 0 then 0 else 1)
	for offset = 1, #players do
		local candidate = players[(from + offset * direction - 1) % #players + 1]
		if canWatch(candidate) then
			target = candidate
			return
		end
	end
	target = nil
end

local function moveCamera(humanoid: Humanoid)
	local camera = Workspace.CurrentCamera
	if camera and camera.CameraSubject ~= humanoid then
		camera.CameraSubject = humanoid
	end
end

function Spectate.start()
	local _, root = screen({ name = "Spectate", order = 15, design = Vector2.new(1280, 720), minScale = 0.6 })
	local panel = make.panel({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(560, 84),
		Visible = false,
		Parent = root,
	})
	local title = make.label({
		Position = UDim2.fromOffset(110, 12),
		Size = UDim2.new(1, -220, 0, 32),
		Font = Theme.BoldFont,
		TextSize = 22,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = panel,
	})
	local detail = make.label({
		Position = UDim2.fromOffset(110, 46),
		Size = UDim2.new(1, -220, 0, 22),
		TextSize = 16,
		TextColor3 = Theme.SoftText,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = panel,
	})

	local function arrow(xScale: number, xOffset: number, direction: number): TextButton
		return make.button({
			AnchorPoint = Vector2.new(xScale, 0.5),
			BackgroundColor3 = Theme.Raised,
			Position = UDim2.new(xScale, xOffset, 0.5, 0),
			Size = UDim2.fromOffset(84, 56),
			TextColor3 = Theme.Text,
			Parent = panel,
		}, function()
			step(direction)
		end)
	end
	local previous = arrow(0, 14, -1)
	local next = arrow(1, -14, 1)

	local function bindStep(name: string, control: Controls.Control, direction: number)
		Controls.bind(name, control, function()
			if not panel.Visible then
				return false
			end
			step(direction)
			return true
		end)
	end
	bindStep("WatchPrevious", Controls.Previous, -1)
	bindStep("WatchNext", Controls.Next, 1)

	every(0.1, function()
		if not isWatching() then
			panel.Visible = false
			target = nil
			local own = State.livingHumanoid(State.player)
			if cameraMoved and own then
				moveCamera(own)
				cameraMoved = false
			end
			return
		end

		if not target or not canWatch(target) then
			step(1)
		end
		local humanoid = if target then State.livingHumanoid(target) else nil
		if humanoid then
			moveCamera(humanoid)
			cameraMoved = true
		end

		-- The results screen takes over once the night is done.
		panel.Visible = State.phase() == "Night"
		title.Text = if target then `Watching {target.DisplayName}` else "Nobody left to watch"
		detail.Text = if State.status() == "Caught"
			then "You're back in for the next shift."
			else "You'll join the next shift."
		previous.Text = Controls.withHint("<", Controls.Previous)
		next.Text = Controls.withHint(">", Controls.Next)
	end)
end

return Spectate

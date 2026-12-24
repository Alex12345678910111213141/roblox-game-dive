--!strict
-- What stays on screen during a shift: the clock, the power, money, jobs,
-- what you are carrying and your flashlight battery.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Settings = require(Shared:WaitForChild("Settings"))
local Types = require(Shared:WaitForChild("Types"))

local Client = script.Parent.Parent
local Controls = require(Client.Controls)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

local LOW_POWER = 30
local LOW_BATTERY = 0.2

local jobOrder: { Types.JobId } = { "Restock", "Serve", "Power" }

local Hud = {}

-- "2:40 AM", moving ten minutes at a time like a wall clock you glance at.
local function clockText(progress: number): string
	local night = Settings.Night
	local hours = night.startHour + (night.endHour - night.startHour) * progress
	local minutes = math.floor(hours * 6 + 0.001) * 10
	local hour = math.floor(minutes / 60) % 24
	local shownHour = if hour % 12 == 0 then 12 else hour % 12
	return string.format("%d:%02d %s", shownHour, minutes % 60, if hour < 12 then "AM" else "PM")
end

local function buildTop(root: Frame): () -> ()
	local panel = make.panel({
		Name = "ClockAndPower",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(340, 88),
		Parent = root,
	})
	local clock = make.label({
		Position = UDim2.fromOffset(18, 8),
		Size = UDim2.new(1, -36, 0, 38),
		Font = Theme.BoldFont,
		TextSize = 30,
		Parent = panel,
	})
	make.label({
		Position = UDim2.fromOffset(18, 8),
		Size = UDim2.new(1, -36, 0, 38),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.SoftText,
		Text = `Sunrise at {Settings.Night.endHour} AM`,
		Parent = panel,
	})
	make.label({
		Position = UDim2.fromOffset(18, 52),
		Size = UDim2.fromOffset(60, 22),
		TextColor3 = Theme.SoftText,
		Text = "Power",
		Parent = panel,
	})
	local fill = make.bar({
		Position = UDim2.fromOffset(84, 57),
		Size = UDim2.new(1, -102, 0, 12),
		Parent = panel,
	})

	local warning = make.label({
		Name = "PowerWarning",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 112),
		Size = UDim2.fromOffset(600, 34),
		Font = Theme.BoldFont,
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		Parent = root,
	})

	return function()
		clock.Text = clockText(State.nightProgress())
		local power = Attributes.Game.Power.get(Workspace)
		fill.Size = UDim2.fromScale(math.clamp(power / Settings.Power.max, 0, 1), 1)
		if power <= LOW_POWER then
			fill.BackgroundColor3 = Theme.Danger
		elseif power <= Settings.Power.repairBelow then
			fill.BackgroundColor3 = Theme.Main
		else
			fill.BackgroundColor3 = Theme.Good
		end

		if not State.isPlaying() then
			warning.Visible = false
		elseif not Attributes.Game.LightsOn.get(Workspace) then
			warning.Visible = true
			warning.TextColor3 = Theme.Danger
			warning.Text = "LIGHTS OUT! Reset the power box."
		else
			warning.Visible = power <= LOW_POWER
			warning.TextColor3 = Theme.Main
			warning.Text = "Power is low. Reset the power box."
		end
	end
end

local function buildLeft(root: Frame): () -> ()
	local left = make.frame({
		Name = "MoneyAndJobs",
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(300, 400),
		Parent = root,
	})
	make.list(left, 10)

	local moneyPanel = make.panel({ Size = UDim2.fromOffset(210, 74), LayoutOrder = 1, Parent = left })
	local money = make.label({
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(1, -32, 0, 32),
		Font = Theme.BoldFont,
		TextSize = 28,
		TextColor3 = Theme.Main,
		Parent = moneyPanel,
	})
	local shiftPay = make.label({
		Position = UDim2.fromOffset(16, 42),
		Size = UDim2.new(1, -32, 0, 22),
		TextColor3 = Theme.SoftText,
		Parent = moneyPanel,
	})

	local jobsPanel = make.panel({ Size = UDim2.fromOffset(300, 214), LayoutOrder = 2, Parent = left })
	for index, jobId in jobOrder do
		local job = Settings.Jobs[jobId]
		local row = make.frame({
			Position = UDim2.fromOffset(16, 10 + (index - 1) * 66),
			Size = UDim2.new(1, -32, 0, 62),
			Parent = jobsPanel,
		})
		make.label({ Size = UDim2.new(1, 0, 0, 22), Font = Theme.BoldFont, Text = job.title, Parent = row })
		make.label({
			Size = UDim2.new(1, 0, 0, 22),
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Theme.Good,
			Text = `${job.pay} each`,
			Parent = row,
		})
		make.label({
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, 0, 0, 38),
			TextSize = 15,
			TextColor3 = Theme.SoftText,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = job.hint,
			Parent = row,
		})
	end

	return function()
		local playing = State.isPlaying()
		money.Text = `${Attributes.Player.Money.get(State.player)}`
		shiftPay.Text = if playing then `This shift: ${Attributes.Player.ShiftPay.get(State.player)}` else "Saved money"
		jobsPanel.Visible = playing
	end
end

local function buildBottom(root: Frame): () -> ()
	local panel = make.panel({
		Name = "HandsAndFlashlight",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(400, 64),
		Parent = root,
	})
	local hands = make.label({
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(0.5, -18, 1, 0),
		Font = Theme.BoldFont,
		TextSize = 20,
		Parent = panel,
	})
	local flashlight = make.label({
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.new(0.5, -18, 0, 22),
		TextSize = 16,
		Parent = panel,
	})
	local battery = make.bar({
		Position = UDim2.new(0.5, 0, 0, 40),
		Size = UDim2.new(0.5, -18, 0, 10),
		Parent = panel,
	})

	return function()
		panel.Visible = State.isPlaying()
		local carrying = Attributes.Player.Carrying.get(State.player)
		hands.Text = `Carrying {carrying} / {Attributes.Player.CarryLimit.get(State.player)}`
		hands.TextColor3 = if carrying > 0 then Theme.Main else Theme.SoftText

		local charge = math.clamp(Attributes.Player.FlashlightBattery.get(State.player), 0, 1)
		flashlight.Text = Controls.withHint("Flashlight", Controls.Flashlight)
		battery.Size = UDim2.fromScale(charge, 1)
		battery.BackgroundColor3 = if charge <= LOW_BATTERY then Theme.Danger else Theme.Good
	end
end

-- Roblox's chat starts in the top left, where the money and jobs are.
local function moveChat()
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat then
		chat.VerticalAlignment = Enum.VerticalAlignment.Bottom
		chat.HeightScale = 0.7
	end
end

function Hud.start()
	moveChat()
	local _, root = screen({ name = "Hud", order = 10, design = Vector2.new(1280, 720), minScale = 0.6 })
	local top = make.frame({ Name = "Shift", Size = UDim2.fromScale(1, 1), Parent = root })
	local refreshTop = buildTop(top)
	local refreshLeft = buildLeft(root)
	local refreshBottom = buildBottom(root)

	every(0.1, function()
		top.Visible = State.phase() == "Night"
		refreshTop()
		refreshLeft()
		refreshBottom()
	end)
end

return Hud

--!strict
-- What stays on screen during a shift: the clock, the power, money, the order
-- at the door, your bowl, your shells and your flashlight battery.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Dishes = require(Shared:WaitForChild("Dishes"))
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
local LOW_PATIENCE = 0.3
local JOBS_SHOWN_SECONDS = 25

local jobOrder: { Types.JobId } = { "Serve", "Shoot", "Power" }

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
		Size = UDim2.fromOffset(340, 112),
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
		Text = `until {Settings.Night.endHour} AM`,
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

	make.label({
		Position = UDim2.fromOffset(18, 80),
		Size = UDim2.new(1, -36, 0, 22),
		TextColor3 = Theme.SoftText,
		Text = "People shot",
		Parent = panel,
	})
	local strikes = make.label({
		Position = UDim2.fromOffset(18, 80),
		Size = UDim2.new(1, -36, 0, 22),
		Font = Theme.BoldFont,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = panel,
	})

	local warning = make.label({
		Name = "PowerWarning",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 134),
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

		local count = Attributes.Game.Strikes.get(Workspace)
		local allowed = Settings.Mistakes.strikesAllowed
		strikes.Text = if count == allowed - 1 then `{count} of {allowed}!` else `{count} of {allowed}`
		strikes.TextColor3 = if count > 0 then Theme.Danger else Theme.SoftText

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

-- The order at the door, with a tick for everything already in the bowl.
local function buildTicket(ticket: Frame): (visitor: Instance) -> ()
	local title = make.label({
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(1, -32, 0, 30),
		Font = Theme.BoldFont,
		TextSize = 22,
		Parent = ticket,
	})
	local lines: { TextLabel } = {}
	for index in Dishes.ingredients do
		table.insert(
			lines,
			make.label({
				Position = UDim2.fromOffset(16, 42 + (index - 1) * 26),
				Size = UDim2.new(1, -32, 0, 24),
				Parent = ticket,
			})
		)
	end
	local patience = make.bar({
		Position = UDim2.new(0, 16, 1, -22),
		Size = UDim2.new(1, -32, 0, 8),
		Parent = ticket,
	})

	return function(visitor: Instance)
		local order = Attributes.Visitor.Order.get(visitor)
		if order == "" then
			return
		end
		local dish = Dishes.get(order :: Types.DishId)
		local bowl = Attributes.Player.Bowl.get(State.player)
		title.Text = dish.title

		local used = 0
		local function addLine(text: string, color: Color3)
			used += 1
			lines[used].Text = text
			lines[used].TextColor3 = color
		end
		for _, ingredient in Dishes.ingredients do
			local needed = table.find(dish.ingredients, ingredient.id) ~= nil
			local added = Dishes.contains(bowl, ingredient.id)
			if needed then
				addLine(
					`{if added then "✓" else "○"}  {ingredient.title}`,
					if added then Theme.Good else Theme.Text
				)
			elseif added then
				addLine(`✕  No {ingredient.title}! Use the bin.`, Theme.Danger)
			end
		end
		for index = used + 1, #lines do
			lines[index].Text = ""
		end

		local left = State.secondsUntil(Attributes.Visitor.PatienceEndsAt.get(visitor))
		local share = math.clamp(left / Settings.Visitors.patience, 0, 1)
		patience.Size = UDim2.fromScale(share, 1)
		patience.BackgroundColor3 = if share <= LOW_PATIENCE then Theme.Danger else Theme.Main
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

	local ticket = make.panel({ Name = "Ticket", Size = UDim2.fromOffset(300, 178), LayoutOrder = 2, Parent = left })
	local refreshTicket = buildTicket(ticket)

	-- Shown until the player has had time to read it.
	local jobsPanel = make.panel({ Size = UDim2.fromOffset(300, 214), LayoutOrder = 3, Parent = left })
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
		local visitor = State.visitorAtDoor()
		ticket.Visible = playing and visitor ~= nil
		if playing and visitor then
			refreshTicket(visitor)
		end
		jobsPanel.Visible = playing and State.nightProgress() * Settings.Night.length < JOBS_SHOWN_SECONDS
	end
end

local function buildBottom(root: Frame): () -> ()
	local panel = make.panel({
		Name = "BowlShellsAndFlashlight",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(620, 72),
		Parent = root,
	})
	local function addSection(x: number, width: number, title: string): (TextLabel, TextLabel)
		local heading = make.label({
			Position = UDim2.fromOffset(x, 8),
			Size = UDim2.fromOffset(width, 22),
			TextSize = 15,
			TextColor3 = Theme.SoftText,
			Text = title,
			Parent = panel,
		})
		local value = make.label({
			Position = UDim2.fromOffset(x, 32),
			Size = UDim2.fromOffset(width, 28),
			Font = Theme.BoldFont,
			TextSize = 18,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = panel,
		})
		return heading, value
	end
	local _, bowlText = addSection(18, 286, "Your bowl")
	local shellHeading, shellText = addSection(320, 130, "Shells")
	local lightHeading = addSection(466, 140, "Flashlight")
	local battery = make.bar({
		Position = UDim2.fromOffset(466, 42),
		Size = UDim2.fromOffset(136, 10),
		Parent = panel,
	})

	return function()
		panel.Visible = State.isPlaying()
		local bowl = Attributes.Player.Bowl.get(State.player)
		local inBowl: { string } = {}
		for _, ingredient in Dishes.ingredients do
			if Dishes.contains(bowl, ingredient.id) then
				table.insert(inBowl, ingredient.title)
			end
		end
		bowlText.Text = if #inBowl > 0 then table.concat(inBowl, ", ") else "Empty"
		bowlText.TextColor3 = if #inBowl > 0 then Theme.Main else Theme.SoftText

		local shells = Attributes.Player.Shells.get(State.player)
		shellHeading.Text = Controls.withHint("Shells", Controls.Shoot)
		shellText.Text = if shells > 0
			then `{shells} / {Attributes.Player.ShellLimit.get(State.player)}`
			else "Empty. Reload!"
		shellText.TextColor3 = if shells > 0 then Theme.Text else Theme.Danger

		local charge = math.clamp(Attributes.Player.FlashlightBattery.get(State.player), 0, 1)
		lightHeading.Text = Controls.withHint("Flashlight", Controls.Flashlight)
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

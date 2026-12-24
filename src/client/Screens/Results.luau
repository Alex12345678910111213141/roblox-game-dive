--!strict
-- The pay slip at the end of a shift.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Network = require(Shared:WaitForChild("Network"))
local Types = require(Shared:WaitForChild("Types"))

local Client = script.Parent.Parent
local Controls = require(Client.Controls)
local Shop = require(Client.Screens.Shop)
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

local Results = {}

-- Mistakes one player can make. An ignored anomaly is nobody's in particular.
local function countMistakes(summary: Types.NightSummary): number
	return (summary.mistakeCounts.PersonShot or 0) + (summary.mistakeCounts.AnomalyServed or 0)
end

local function headline(summary: Types.NightSummary): (string, string, Color3)
	if summary.survived then
		return "Sunrise!", "You made it through the night.", Theme.Main
	elseif summary.outcome == "Sunrise" then
		return "You were caught", "Your team reached sunrise without you, so you weren't paid.", Theme.Danger
	elseif summary.outcome == "Fired" then
		return "You're all fired", "Too many people were shot, so nobody was paid.", Theme.Danger
	end
	return "Everyone was caught", "Nobody made it to sunrise, so nobody was paid.", Theme.Danger
end

function Results.start()
	local _, root = screen({ name = "Results", order = 20, design = Vector2.new(620, 600), maxScale = 1.25 })
	local panel = make.panel({
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 0.04,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(540, 560),
		Visible = false,
		Parent = root,
	})
	local title = make.label({
		Position = UDim2.fromOffset(24, 20),
		Size = UDim2.new(1, -48, 0, 44),
		Font = Theme.BoldFont,
		TextSize = 36,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = panel,
	})
	local detail = make.label({
		Position = UDim2.fromOffset(24, 66),
		Size = UDim2.new(1, -48, 0, 44),
		TextColor3 = Theme.SoftText,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = panel,
	})

	local function addRow(index: number, name: string, big: boolean?): TextLabel
		local y = 118 + (index - 1) * 37
		local font = if big then Theme.BoldFont else Theme.Font
		local size = if big then 28 else 20
		make.label({
			Position = UDim2.fromOffset(40, y),
			Size = UDim2.new(1, -80, 0, 36),
			Font = font,
			TextSize = size,
			Text = name,
			Parent = panel,
		})
		return make.label({
			Position = UDim2.fromOffset(40, y),
			Size = UDim2.new(1, -80, 0, 36),
			Font = font,
			TextSize = size,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = panel,
		})
	end
	local jobRows: { [Types.JobId]: TextLabel } = {
		Serve = addRow(1, "People served"),
		Shoot = addRow(2, "Anomalies shot"),
		Power = addRow(3, "Power repairs"),
	}
	local mistakes = addRow(4, "Your mistakes")
	local jobPay = addRow(5, "Job pay")
	local fines = addRow(6, "Fines")
	local bonus = addRow(7, "Survival bonus")
	local total = addRow(8, "You were paid", true)

	local shopButton = make.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -52),
		Size = UDim2.fromOffset(380, 52),
		Parent = panel,
	}, Shop.open)
	local countdown = make.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -14),
		Size = UDim2.new(1, -48, 0, 24),
		TextSize = 16,
		TextColor3 = Theme.SoftText,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = panel,
	})

	local hasSummary = false
	Network.onServerMessage("NightEnded", function(summary: Types.NightSummary)
		title.Text, detail.Text, title.TextColor3 = headline(summary)
		for jobId, label in jobRows do
			label.Text = tostring(summary.jobCounts[jobId] or 0)
		end
		mistakes.Text = tostring(countMistakes(summary))
		fines.Text = if summary.fines > 0 then `-${summary.fines}` else "$0"
		fines.TextColor3 = if summary.fines > 0 then Theme.Danger else Theme.Text
		jobPay.Text = if summary.survived then `${summary.jobPay}` else `${summary.jobPay} (lost)`
		bonus.Text = `${if summary.survived then summary.survivalBonus else 0}`
		total.Text = `${summary.totalPaid}`
		total.TextColor3 = if summary.totalPaid > 0 then Theme.Good else Theme.SoftText
		hasSummary = true
		if summary.survived then
			Sounds.play("Sunrise")
		end
	end)

	-- The summary and the phase change can arrive in either order, so the slip
	-- waits for both and is thrown away when the next lobby starts.
	every(0.1, function()
		if State.phase() == "Lobby" then
			hasSummary = false
		end
		panel.Visible = hasSummary and State.phase() == "Results" and not Shop.isOpen()
		if panel.Visible then
			shopButton.Text = Controls.withHint("Spend it on upgrades", Controls.Shop)
			local left = State.secondsUntil(Attributes.Game.PhaseEndsAt.get(Workspace))
			countdown.Text = `Back to the lobby in {math.ceil(left)}`
		end
	end)
end

return Results

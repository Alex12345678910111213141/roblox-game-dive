--!strict
-- Short messages low on the screen, clear of the crosshair: pay, refusals, mistakes, and
-- teammates caught.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))
local Settings = require(Shared:WaitForChild("Settings"))
local Tells = require(Shared:WaitForChild("Tells"))
local Types = require(Shared:WaitForChild("Types"))

local Client = script.Parent.Parent
local Sounds = require(Client.Sounds)
local Theme = require(Client.Ui.Theme)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

local SHOWN_SECONDS = 2.5
local MAX_SHOWN = 4

-- Mistakes matter more, so they stay long enough to read.
local MISTAKE_SECONDS = 5

local refusals: { [Types.RefusedReason]: string } = {
	AlreadyAdded = "That's already in your bowl.",
	BowlEmpty = "Your bowl is empty.",
	WrongDish = "That's not what they ordered. Check the ticket.",
	NobodyWaiting = "Nobody is at the door.",
	ShellsFull = "You can't carry any more shells.",
	PowerStillGood = "The power is still good. Come back when it runs lower.",
}

local tells: { [string]: Tells.Tell } = {}
for _, tell in Tells do
	tells[tell.id] = tell
end

local Toasts = {}

local holder: Frame? = nil
local shown: { Frame } = {}
local count = 0

function Toasts.show(text: string, color: Color3?, seconds: number?)
	if not holder then
		return
	end
	if #shown >= MAX_SHOWN then
		local oldest = table.remove(shown, 1)
		if oldest then
			oldest:Destroy()
		end
	end

	count += 1
	local toast = make.panel({
		Name = "Toast",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 42),
		LayoutOrder = count,
		Parent = holder,
	})
	make.new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), Parent = toast })
	local label = make.label({
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Font = Theme.BoldFont,
		TextSize = 20,
		TextColor3 = color or Theme.Text,
		Text = text,
		Parent = toast,
	})
	table.insert(shown, toast)

	task.delay(seconds or SHOWN_SECONDS, function()
		local fade = TweenInfo.new(0.4)
		TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(toast, fade, { BackgroundTransparency = 1 }):Play()
		task.wait(0.4)
		local index = table.find(shown, toast)
		if index then
			table.remove(shown, index)
		end
		toast:Destroy()
	end)
end

local function describeJob(jobId: Types.JobId): string
	if jobId == "Serve" then
		return "Order served"
	elseif jobId == "Shoot" then
		return "Anomaly shot"
	end
	return "Power restored"
end

local function nameOf(userId: number): string
	if userId == Players.LocalPlayer.UserId then
		return "You"
	end
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "A teammate"
end

local function describeMistake(mistake: Types.MistakeId, userId: number, tellId: Types.TellId?): string
	if mistake == "PersonShot" then
		return `{nameOf(userId)} shot a person! Fined ${Settings.Mistakes.personShotFine}.`
	end
	local tell = if tellId then tells[tellId] else nil
	local clue = if tell then ` {tell.title}: {tell.hint}` else ""
	if mistake == "AnomalyServed" then
		return `{nameOf(userId)} fed an anomaly.{clue}`
	end
	return `An anomaly was left waiting.{clue}`
end

function Toasts.start()
	local _, root = screen({ name = "Toasts", order = 40, design = Vector2.new(1280, 720), minScale = 0.6 })
	local list = make.frame({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -96),
		Size = UDim2.fromOffset(600, 200),
		Parent = root,
	})
	make.list(list, 8, Enum.HorizontalAlignment.Center).VerticalAlignment = Enum.VerticalAlignment.Bottom
	holder = list

	Network.onServerMessage("JobDone", function(jobId: Types.JobId, _: number, pay: number)
		Toasts.show(`+${pay}  {describeJob(jobId)}`, Theme.Good)
		Sounds.play("Paid")
	end)

	Network.onServerMessage("ActionRefused", function(reason: Types.RefusedReason)
		Toasts.show(refusals[reason] or "You can't do that right now.", Theme.Main)
		Sounds.play("Refused")
	end)

	Network.onServerMessage("PlayerCaught", function(userId: number)
		if userId == Players.LocalPlayer.UserId then
			return -- the jump scare covers this
		end
		Toasts.show(`{nameOf(userId)} was caught!`, Theme.Danger)
	end)

	Network.onServerMessage("MistakeMade", function(mistake: Types.MistakeId, userId: number, tellId: Types.TellId?)
		Toasts.show(describeMistake(mistake, userId, tellId), Theme.Danger, MISTAKE_SECONDS)
		Sounds.play("Refused")
	end)
end

return Toasts

--!strict
-- Short messages near the top of the screen: pay, refusals, teammates caught.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))
local Types = require(Shared:WaitForChild("Types"))

local Client = script.Parent.Parent
local Sounds = require(Client.Sounds)
local Theme = require(Client.Ui.Theme)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

local SHOWN_SECONDS = 2.5
local MAX_SHOWN = 4

local refusals: { [Types.RefusedReason]: string } = {
	HandsFull = "Your hands are full. Put it on a shelf.",
	HandsEmpty = "Your hands are empty. Grab stock from the storeroom.",
	ShelfFull = "This shelf is full. Try another one.",
	NoCustomer = "Nobody is waiting at the register.",
	PowerStillGood = "The power is still good. Come back when it runs lower.",
}

local Toasts = {}

local holder: Frame? = nil
local shown: { Frame } = {}
local count = 0

function Toasts.show(text: string, color: Color3?)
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

	task.delay(SHOWN_SECONDS, function()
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

local function describeJob(jobId: Types.JobId, amount: number): string
	if jobId == "Restock" then
		return if amount == 1 then "1 item shelved" else `{amount} items shelved`
	elseif jobId == "Serve" then
		return if amount == 1 then "Customer served" else `{amount} customers served`
	end
	return "Power restored"
end

function Toasts.start()
	local _, root = screen({ name = "Toasts", order = 40, design = Vector2.new(1280, 720), minScale = 0.6 })
	local list = make.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 158),
		Size = UDim2.fromOffset(600, 200),
		Parent = root,
	})
	make.list(list, 8, Enum.HorizontalAlignment.Center)
	holder = list

	Network.onServerMessage("JobDone", function(jobId: Types.JobId, amount: number, pay: number)
		Toasts.show(`+${pay}  {describeJob(jobId, amount)}`, Theme.Good)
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
		local player = Players:GetPlayerByUserId(userId)
		Toasts.show(`{if player then player.DisplayName else "A teammate"} was caught!`, Theme.Danger)
	end)
end

return Toasts

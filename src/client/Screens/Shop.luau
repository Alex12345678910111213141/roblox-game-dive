--!strict
-- The upgrade shop. Opens in the lobby and on the results screen.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Network = require(Shared:WaitForChild("Network"))
local Settings = require(Shared:WaitForChild("Settings"))
local Types = require(Shared:WaitForChild("Types"))
local Upgrades = require(Shared:WaitForChild("Upgrades"))

local Client = script.Parent.Parent
local Controls = require(Client.Controls)
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

-- If the server never answers a purchase, let the player try again after this.
local ANSWER_SECONDS = 5

local answers: { [Types.PurchaseResult]: string } = {
	Bought = "Upgraded!",
	NotEnoughMoney = "You don't have enough money for that yet.",
	MaxLevel = "That one is already at its highest level.",
	NightRunning = "The shop is closed during a shift.",
	SaveUnavailable = "Your save didn't load, so you can't buy right now. Rejoin to try again.",
}

-- What each upgrade changes, and its number before any upgrades.
local effects: { [Types.UpgradeId]: { label: string, base: number, unit: string } } = {
	RunningShoes = { label = "Speed", base = Settings.Player.walkSpeed, unit = "" },
	Flashlight = { label = "Battery", base = Settings.Player.batterySeconds, unit = "s" },
	StockBelt = { label = "Carry", base = Settings.Stock.carryLimit, unit = "" },
}

local Shop = {}

local panel: Frame? = nil
local message: TextLabel? = nil
local buyButtons: { [Types.UpgradeId]: TextButton } = {}
local waitingUntil = 0

local function allowed(): boolean
	return State.phase() ~= "Night"
end

function Shop.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

function Shop.close()
	if not panel or not panel.Visible then
		return
	end
	panel.Visible = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(panel) then
		GuiService.SelectedObject = nil
	end
end

function Shop.open()
	if not panel or panel.Visible or not allowed() then
		return
	end
	panel.Visible = true
	if message then
		message.Text = ""
	end
	Sounds.play("Click")
	if Controls.usingGamepad() then
		GuiService.SelectedObject = buyButtons[Upgrades.list[1].id]
	end
end

local function buy(id: Types.UpgradeId)
	if os.clock() < waitingUntil or Attributes.Player.SaveStatus.get(State.player) == "Loading" then
		return
	end
	waitingUntil = os.clock() + ANSWER_SECONDS
	Sounds.play("Click")
	Network.sendToServer("BuyUpgrade", id)
end

local function effectText(id: Types.UpgradeId, level: number): string
	local effect = effects[id]
	local now = `{effect.label} {effect.base + Upgrades.bonus(id, level)}{effect.unit}`
	if not Upgrades.nextPrice(id, level) then
		return now
	end
	return `{now} → {effect.base + Upgrades.bonus(id, level + 1)}{effect.unit}`
end

local function buildRow(parent: Frame, index: number, upgrade: Upgrades.Upgrade): () -> ()
	local row = make.new("Frame", {
		BackgroundColor3 = Theme.Raised,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(24, 84 + (index - 1) * 112),
		Size = UDim2.new(1, -48, 0, 102),
		Parent = parent,
	})
	make.corner(row, 10)
	make.label({
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -220, 0, 28),
		Font = Theme.BoldFont,
		TextSize = 22,
		Text = upgrade.title,
		Parent = row,
	})
	make.label({
		Position = UDim2.fromOffset(18, 38),
		Size = UDim2.new(1, -220, 0, 24),
		TextColor3 = Theme.SoftText,
		Text = upgrade.description,
		Parent = row,
	})
	local effect = make.label({
		Position = UDim2.fromOffset(18, 66),
		Size = UDim2.new(1, -220, 0, 24),
		TextColor3 = Theme.Good,
		Parent = row,
	})
	local levelLabel = make.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 10),
		Size = UDim2.fromOffset(170, 24),
		TextColor3 = Theme.SoftText,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = row,
	})
	local button = make.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -12),
		Size = UDim2.fromOffset(170, 50),
		Parent = row,
	}, function()
		buy(upgrade.id)
	end)
	buyButtons[upgrade.id] = button

	return function()
		local level = Attributes.UpgradeLevel[upgrade.id].get(State.player)
		local price = Upgrades.nextPrice(upgrade.id, level)
		levelLabel.Text = `Level {level} of {#upgrade.prices}`
		effect.Text = effectText(upgrade.id, level)
		button.Text = if price then `Buy  ${price}` else "Maxed out"

		-- Too expensive still sends, so the player is told why it didn't work.
		local affordable = price ~= nil and Attributes.Player.Money.get(State.player) >= price
		button.BackgroundColor3 = if affordable then Theme.Main else Theme.Off
		button.TextColor3 = if affordable then Theme.DarkText else Theme.SoftText
	end
end

function Shop.start()
	local _, root = screen({ name = "Shop", order = 30, design = Vector2.new(700, 560), maxScale = 1.25 })
	local newPanel = make.panel({
		Name = "Shop",
		Active = true, -- so taps on it don't reach the game behind
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 0.04,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(660, 500),
		Visible = false,
		Parent = root,
	})
	panel = newPanel

	make.label({
		Position = UDim2.fromOffset(24, 18),
		Size = UDim2.fromOffset(200, 50),
		Font = Theme.BoldFont,
		TextSize = 30,
		Text = "Upgrades",
		Parent = newPanel,
	})
	local money = make.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -92, 0, 18),
		Size = UDim2.fromOffset(240, 50),
		Font = Theme.BoldFont,
		TextSize = 26,
		TextColor3 = Theme.Main,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = newPanel,
	})
	make.button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Theme.Raised,
		Position = UDim2.new(1, -24, 0, 18),
		Size = UDim2.fromOffset(50, 50),
		TextColor3 = Theme.Text,
		Text = "X",
		Parent = newPanel,
	}, Shop.close)

	local refreshRows = {}
	for index, upgrade in Upgrades.list do
		table.insert(refreshRows, buildRow(newPanel, index, upgrade))
	end

	local newMessage = make.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -14),
		Size = UDim2.new(1, -48, 0, 50),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = newPanel,
	})
	message = newMessage

	Network.onServerMessage("PurchaseResult", function(_: Types.UpgradeId, result: Types.PurchaseResult)
		waitingUntil = 0
		newMessage.Text = answers[result] or "That didn't work. Try again."
		newMessage.TextColor3 = if result == "Bought" then Theme.Good else Theme.Main
		Sounds.play(if result == "Bought" then "Paid" else "Refused")
	end)

	Controls.bind("ToggleShop", Controls.Shop, function()
		if Shop.isOpen() then
			-- On a gamepad this button moves between items while the shop is open.
			if Controls.usingGamepad() then
				return false
			end
			Shop.close()
			return true
		elseif allowed() then
			Shop.open()
			return true
		end
		return false
	end)
	Controls.bind("CloseShop", Controls.Close, function()
		if not Shop.isOpen() then
			return false
		end
		Shop.close()
		return true
	end)

	every(0.1, function()
		if not allowed() then
			Shop.close()
		end
		if not newPanel.Visible then
			return
		end
		money.Text = `${Attributes.Player.Money.get(State.player)}`
		for _, refresh in refreshRows do
			refresh()
		end
		local saveStatus = Attributes.Player.SaveStatus.get(State.player)
		if saveStatus == "Loading" then
			newMessage.Text = "Loading your save..."
			newMessage.TextColor3 = Theme.SoftText
		elseif newMessage.Text == "Loading your save..." then
			newMessage.Text = ""
		end
	end)
end

return Shop

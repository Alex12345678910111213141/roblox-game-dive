--!strict
-- The patience bar over each customer at the register, and how they feel after.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Settings = require(Shared:WaitForChild("Settings"))
local World = require(Shared:WaitForChild("World"))

local Client = script.Parent.Parent
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)

type Bubble = { gui: BillboardGui, barBack: GuiObject, fill: Frame, label: TextLabel }

local Customers = {}

local bubbles: { [Instance]: Bubble } = {}

local function createBubble(model: Model): Bubble
	local gui: BillboardGui = make.new("BillboardGui", {
		Name = "CustomerBubble",
		Adornee = model:FindFirstChild("Head") or model.PrimaryPart,
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 120,
		Size = UDim2.fromOffset(110, 40),
		StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0),
		Enabled = false,
		Parent = model,
	})
	local label = make.label({
		Size = UDim2.new(1, 0, 0, 24),
		Font = Theme.BoldFont,
		TextSize = 16,
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	})
	local fill = make.bar({
		Position = UDim2.fromOffset(10, 28),
		Size = UDim2.new(1, -20, 0, 8),
		Parent = gui,
	})
	return { gui = gui, barBack = fill.Parent :: GuiObject, fill = fill, label = label }
end

local function update(customer: Instance, bubble: Bubble)
	local state = Attributes.Customer.State.get(customer)
	bubble.gui.Enabled = state ~= "Shopping"
	bubble.barBack.Visible = state == "Queueing"
	if state == "Queueing" then
		local left = State.secondsUntil(Attributes.Customer.PatienceEndsAt.get(customer))
		local share = math.clamp(left / Settings.Customers.patience, 0, 1)
		bubble.fill.Size = UDim2.fromScale(share, 1)
		local color = if share > 0.5 then Theme.Good elseif share > 0.25 then Theme.Main else Theme.Danger
		bubble.fill.BackgroundColor3 = color
		bubble.label.Text = if share > 0.25 then "Waiting" else "Hurry up!"
		bubble.label.TextColor3 = Theme.Text
	elseif state == "Served" then
		bubble.label.Text = "Thanks!"
		bubble.label.TextColor3 = Theme.Good
	elseif state == "Angry" then
		bubble.label.Text = "I'm leaving!"
		bubble.label.TextColor3 = Theme.Danger
	end
end

function Customers.start()
	World.observe("Customer", function(object)
		if not object:IsA("Model") then
			return nil
		end
		local bubble = createBubble(object)
		bubbles[object] = bubble
		return function()
			bubbles[object] = nil
			bubble.gui:Destroy()
		end
	end)
	every(0.1, function()
		for customer, bubble in bubbles do
			update(customer, bubble)
		end
	end)
end

return Customers

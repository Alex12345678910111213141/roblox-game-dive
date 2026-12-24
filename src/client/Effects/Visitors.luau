--!strict
-- The order and patience bar over the visitor at the door, their knock, and the
-- pounding when one of them breaks in.
--
-- Nothing here may hint at which visitors are anomalies.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Dishes = require(Shared:WaitForChild("Dishes"))
local Settings = require(Shared:WaitForChild("Settings"))
local Types = require(Shared:WaitForChild("Types"))
local World = require(Shared:WaitForChild("World"))

local Client = script.Parent.Parent
local Shake = require(Client.View.Shake)
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local Toasts = require(Client.Screens.Toasts)
local every = require(Client.every)
local make = require(Client.Ui.make)

type Bubble = { gui: BillboardGui, barBack: GuiObject, fill: Frame, label: TextLabel }

local Visitors = {}

local bubbles: { [Instance]: Bubble } = {}

local function createBubble(model: Model): Bubble
	local gui: BillboardGui = make.new("BillboardGui", {
		Name = "VisitorBubble",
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

local function update(visitor: Instance, bubble: Bubble)
	local state = Attributes.Visitor.State.get(visitor)
	bubble.gui.Enabled = state == "Waiting" or state == "Served" or state == "Angry"
	bubble.barBack.Visible = state == "Waiting"
	if state == "Waiting" then
		local left = State.secondsUntil(Attributes.Visitor.PatienceEndsAt.get(visitor))
		local share = math.clamp(left / Settings.Visitors.patience, 0, 1)
		bubble.fill.Size = UDim2.fromScale(share, 1)
		local color = if share > 0.5 then Theme.Good elseif share > 0.25 then Theme.Main else Theme.Danger
		bubble.fill.BackgroundColor3 = color
		local order = Attributes.Visitor.Order.get(visitor)
		bubble.label.Text = if order == "" then "..." else Dishes.get(order :: Types.DishId).title
		bubble.label.TextColor3 = Theme.Text
	elseif state == "Served" then
		bubble.label.Text = "Thank you."
		bubble.label.TextColor3 = Theme.Good
	elseif state == "Angry" then
		bubble.label.Text = "Forget it."
		bubble.label.TextColor3 = Theme.Danger
	end
end

-- Something throws itself at the door until it gives way.
local function poundOnDoor(visitor: Model)
	local hits = 3
	local gap = Settings.Monster.breakInSeconds / hits
	for _ = 1, hits do
		if not visitor:IsDescendantOf(Workspace) then
			return
		end
		Sounds.playAt("DoorHit", visitor:GetPivot().Position)
		Shake.add(0.5)
		task.wait(gap)
	end
end

local function stateChanged(visitor: Model, state: Types.VisitorState)
	if state == "Waiting" then
		Sounds.playAt("Knock", visitor:GetPivot().Position)
	elseif state == "BreakingIn" then
		if State.isPlaying() then
			Toasts.show("IT'S BREAKING IN!", Theme.Danger, Settings.Monster.breakInSeconds)
		end
		task.spawn(poundOnDoor, visitor)
	end
end

function Visitors.start()
	World.observe("Visitor", function(object)
		if not object:IsA("Model") then
			return nil
		end
		local bubble = createBubble(object)
		bubbles[object] = bubble
		local connection = Attributes.Visitor.State.observe(object, function(state)
			stateChanged(object, state)
		end)
		return function()
			connection:Disconnect()
			bubbles[object] = nil
			bubble.gui:Destroy()
		end
	end)
	every(0.1, function()
		for visitor, bubble in bubbles do
			update(visitor, bubble)
		end
	end)
end

return Visitors

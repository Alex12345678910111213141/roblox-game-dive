--!strict
-- The flashlight button, and the beam of every player's flashlight.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Network = require(Shared:WaitForChild("Network"))

local Client = script.Parent.Parent
local Controls = require(Client.Controls)
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local Toasts = require(Client.Screens.Toasts)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

local BEAM = {
	Angle = 55,
	Brightness = 4,
	Color = Color3.fromRGB(255, 244, 214),
	Range = 55,
}
-- How long to trust the button before going back to what the server says.
local GUESS_SECONDS = 1

type Beam = { attachment: Attachment, light: SpotLight }

local Flashlight = {}

-- The light switches the moment the button is pressed. This is that guess, and
-- it is dropped when the server answers or doesn't answer in time.
local guess: boolean? = nil
local guessUntil = 0

local function isOn(player: Player): boolean
	if Attributes.Player.Status.get(player) ~= "Working" then
		return false
	end
	if player == State.player and guess ~= nil and os.clock() < guessUntil then
		return guess
	end
	return Attributes.Player.FlashlightOn.get(player)
end

local function toggle(): boolean
	if not State.isPlaying() then
		return false
	end
	local turnOn = not isOn(State.player)
	if turnOn and Attributes.Player.FlashlightBattery.get(State.player) <= 0 then
		Toasts.show("Your flashlight is empty. Leave it off to recharge.", Theme.Main)
		Sounds.play("Refused")
		return true
	end
	guess = turnOn
	guessUntil = os.clock() + GUESS_SECONDS
	Sounds.play("Flashlight")
	Network.sendToServer("SetFlashlight", turnOn)
	return true
end

local function createBeam(head: BasePart): Beam
	local attachment = Instance.new("Attachment")
	attachment.Name = "FlashlightBeam"
	attachment.Parent = head
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = BEAM.Angle
	light.Brightness = BEAM.Brightness
	light.Color = BEAM.Color
	light.Range = BEAM.Range
	light.Shadows = true
	light.Enabled = false
	light.Parent = attachment
	return { attachment = attachment, light = light }
end

local function direction(player: Player, head: BasePart): Vector3
	local camera = Workspace.CurrentCamera
	if player == State.player and camera then
		return camera.CFrame.LookVector
	end
	return head.CFrame.LookVector
end

-- Touch players get a button above the jump button.
local function buildTouchButton()
	-- A design size of 1 by 1 with both limits at 1 means real pixels, which is
	-- how Roblox places its own jump button.
	local _, root =
		screen({ name = "FlashlightButton", order = 11, design = Vector2.new(1, 1), minScale = 1, maxScale = 1 })
	local button = make.button({
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 0.25,
		TextSize = 14,
		Text = "Light",
		Visible = false,
		Parent = root,
	}, function()
		toggle()
	end)
	every(0.1, function()
		button.Visible = Controls.usingTouch() and State.isPlaying()
		-- Roblox's jump button is bigger on tablets.
		local size = root.AbsoluteSize
		local small = math.min(size.X, size.Y) <= 500
		button.Size = if small then UDim2.fromOffset(64, 64) else UDim2.fromOffset(90, 90)
		button.Position = if small then UDim2.new(1, -28, 1, -104) else UDim2.new(1, -65, 1, -226)
		button.BackgroundColor3 = if isOn(State.player) then Theme.Main else Theme.Raised
		button.TextColor3 = if isOn(State.player) then Theme.DarkText else Theme.Text
	end)
end

function Flashlight.start()
	Controls.bind("ToggleFlashlight", Controls.Flashlight, toggle)
	buildTouchButton()

	Attributes.Player.FlashlightOn.observe(State.player, function()
		guess = nil
	end)

	local beams: { [Player]: Beam } = {}
	Players.PlayerRemoving:Connect(function(player)
		beams[player] = nil
	end)

	RunService.RenderStepped:Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local head = character and character:FindFirstChild("Head")
			if not head or not head:IsA("BasePart") then
				beams[player] = nil
				continue
			end
			-- The old beam went away with the old character.
			local beam = beams[player]
			if not beam or beam.attachment.Parent ~= head then
				beam = createBeam(head)
				beams[player] = beam
			end
			local on = isOn(player)
			beam.light.Enabled = on
			if on then
				local position = head.Position
				beam.attachment.WorldCFrame = CFrame.lookAt(position, position + direction(player, head))
			end
		end
	end)
end

return Flashlight

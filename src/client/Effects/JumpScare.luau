--!strict
-- The face that fills the screen when the monster catches you. It is drawn from
-- plain shapes for now, so it can be swapped for real art later.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))

local Client = script.Parent.Parent
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local make = require(Client.Ui.make)

local FACE_SECONDS = 1.1
local FADE_SECONDS = 0.6
local TEETH = 7

local JumpScare = {}

-- Everything is a share of the face's size, so it fills any screen.
local function buildFace(parent: Instance): Frame
	local face = make.frame({
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	make.new("UIAspectRatioConstraint", { AspectRatio = 1.2, Parent = face })

	local function shape(x: number, y: number, width: number, height: number, color: Color3, on: Instance): Frame
		local piece = make.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(width, height),
			Parent = on,
		})
		return piece
	end
	local function round(piece: Frame)
		make.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = piece })
	end

	for _, x in { 0.28, 0.72 } do
		local eye = shape(x, 0.3, 0.24, 0.26, Color3.fromRGB(214, 38, 32), face)
		round(eye)
		round(shape(0.5, 0.5, 0.36, 0.42, Color3.fromRGB(255, 236, 170), eye))
		round(shape(0.5, 0.5, 0.1, 0.34, Color3.new(0, 0, 0), eye))
	end
	local mouth = shape(0.5, 0.74, 0.72, 0.3, Color3.fromRGB(92, 8, 12), face)
	make.new("UICorner", { CornerRadius = UDim.new(0.3, 0), Parent = mouth })
	for index = 1, TEETH do
		local x = index / (TEETH + 1)
		local tooth = Color3.fromRGB(232, 222, 196)
		shape(x, 0.17, 0.07, 0.34, tooth, mouth)
		shape(x, 0.86, 0.07, 0.28, tooth, mouth)
	end
	return face
end

local function play()
	local gui = make.new("ScreenGui", {
		Name = "JumpScare",
		DisplayOrder = 100,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
	})
	local group = make.new("CanvasGroup", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	local face = buildFace(group)
	local faceScale = make.new("UIScale", { Scale = 0.5, Parent = face })
	gui.Parent = State.player:WaitForChild("PlayerGui")
	Sounds.play("Caught")

	-- Players who asked their device for less motion get a still face.
	local shaking: RBXScriptConnection? = nil
	if GuiService.ReducedMotionEnabled then
		faceScale.Scale = 1
	else
		local lunge = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(faceScale, lunge, { Scale = 1.15 }):Play()
		shaking = RunService.RenderStepped:Connect(function()
			local x = (math.random() - 0.5) * 0.03
			local y = (math.random() - 0.5) * 0.03
			face.Position = UDim2.fromScale(0.5 + x, 0.5 + y)
		end)
	end

	task.wait(FACE_SECONDS)
	TweenService:Create(group, TweenInfo.new(FADE_SECONDS), { GroupTransparency = 1 }):Play()
	task.wait(FADE_SECONDS)
	if shaking then
		shaking:Disconnect()
	end
	gui:Destroy()
end

function JumpScare.start()
	Network.onServerMessage("PlayerCaught", function(userId: number)
		if userId == State.player.UserId then
			play()
		end
	end)
end

return JumpScare

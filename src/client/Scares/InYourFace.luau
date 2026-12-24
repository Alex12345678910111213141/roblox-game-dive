--!strict
-- The worst one: a black screen with the head lunging out of it. Used when the
-- player is caught, and for the last moment of a rush.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent
local Body = require(Client.Scares.Body)
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local make = require(Client.Ui.make)

local LUNGE_SECONDS = 0.16
local FAR = 7
local NEAR = 2.5

-- Shows it for this long, then returns.
local function inYourFace(seconds: number)
	local gui = make.new("ScreenGui", {
		Name = "InYourFace",
		DisplayOrder = 100,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
	})
	local view: ViewportFrame = make.new("ViewportFrame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		-- Lit from below, the way faces look wrong.
		Ambient = Color3.fromRGB(38, 32, 34),
		LightColor = Color3.fromRGB(255, 226, 204),
		LightDirection = Vector3.new(0.35, 1, -0.9),
		Parent = gui,
	})
	local camera: Camera = make.new("Camera", { FieldOfView = 62, CFrame = CFrame.identity, Parent = view })
	view.CurrentCamera = camera
	local head = Body.head()
	head.model.Parent = view

	local still = GuiService.ReducedMotionEnabled
	local started = os.clock()
	local function draw()
		local since = os.clock() - started
		local lunge = if still then 1 else math.min(1, since / LUNGE_SECONDS)
		-- Comes out of the dark fast, then keeps creeping closer.
		local distance = FAR + (NEAR - FAR) * lunge ^ 3 - 0.12 * since
		local shake = if still then 0 else 0.05
		local x = (math.random() - 0.5) * shake
		local y = (math.random() - 0.5) * shake
		-- The head faces -Z, so turn it round to look back at the camera.
		local at = CFrame.new(x, y + 0.25, -distance) * CFrame.Angles(0, math.pi, 0)
		head.place(at, { mouth = lunge, tilt = if still then 8 else 8 + math.random() * 5 })
	end
	draw()
	gui.Parent = State.player:WaitForChild("PlayerGui")
	Sounds.play("Scream")
	local drawing = RunService.RenderStepped:Connect(draw)
	task.wait(seconds)
	drawing:Disconnect()
	gui:Destroy()
end

return inYourFace

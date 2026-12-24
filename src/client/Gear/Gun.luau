--!strict
-- Firing the shotgun: the controls, the crosshair, and what everyone sees and
-- hears. The server decides what was hit.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Network = require(Shared:WaitForChild("Network"))
local Settings = require(Shared:WaitForChild("Settings"))
local Types = require(Shared:WaitForChild("Types"))

local Client = script.Parent.Parent
local Controls = require(Client.Controls)
local Held = require(Client.Gear.Held)
local Shake = require(Client.View.Shake)
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local Toasts = require(Client.Screens.Toasts)
local every = require(Client.every)
local make = require(Client.Ui.make)
local touchButton = require(Client.Ui.touchButton)

local HIT_MARK_SECONDS = 0.25

local Gun = {}

local lastShotAt = -math.huge
local hitMarkUntil = 0

-- The spot in the middle of the screen, as far as the gun reaches.
local function aimPoint(camera: Camera): Vector3
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore

	local from = camera.CFrame.Position
	local reach = camera.CFrame.LookVector * Settings.Gun.range
	local hit = Workspace:Raycast(from, reach, params)
	return if hit then hit.Position else from + reach
end

-- One short flash of light at the end of the barrel.
local function flash(position: Vector3)
	local part = Instance.new("Part")
	part.Name = "MuzzleFlash"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * 0.5
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 214, 140)
	part.Position = position
	local light = Instance.new("PointLight")
	light.Color = part.Color
	light.Brightness = 6
	light.Range = 22
	light.Parent = part
	part.Parent = Workspace
	Debris:AddItem(part, 0.07)
end

local function puff(position: Vector3)
	local part = Instance.new("Part")
	part.Name = "ShotPuff"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Position = position
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(150, 146, 138))
	dust.Size = NumberSequence.new(0.4, 1.6)
	dust.Transparency = NumberSequence.new(0.4, 1)
	dust.Lifetime = NumberRange.new(0.3, 0.7)
	dust.Speed = NumberRange.new(2, 7)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Enabled = false
	dust.Parent = part
	part.Parent = Workspace
	dust:Emit(14)
	Debris:AddItem(part, 1)
end

local function bang(player: Player, position: Vector3)
	Sounds.playAt("Shot", position)
	flash(position)
	Held.fire(player)
end

local function shoot(): boolean
	local camera = Workspace.CurrentCamera
	if not State.isPlaying() or not camera then
		return false
	end
	if os.clock() - lastShotAt < Settings.Gun.secondsBetweenShots then
		return true
	end
	if Attributes.Player.Shells.get(State.player) <= 0 then
		Sounds.play("NoShells")
		Toasts.show("No shells. Reload at the shell box.", Theme.Main)
		return true
	end
	lastShotAt = os.clock()
	-- Aim first, because the kick moves the camera.
	Network.sendToServer("Shoot", aimPoint(camera))
	bang(State.player, Held.muzzle(State.player) or camera.CFrame.Position)
	Shake.add(0.55)
	return true
end

local function shotFired(userId: number, hitPoint: Vector3, result: Types.ShotResult)
	puff(hitPoint)
	if userId == State.player.UserId then
		-- This player's own bang played when they pressed the button.
		if result ~= "Missed" then
			hitMarkUntil = os.clock() + HIT_MARK_SECONDS
		end
		return
	end
	local shooter = Players:GetPlayerByUserId(userId)
	local muzzle = if shooter then Held.muzzle(shooter) else nil
	if shooter and muzzle then
		bang(shooter, muzzle)
	else
		Sounds.playAt("Shot", hitPoint)
	end
end

local function buildCrosshair()
	-- Covers the whole screen, so its middle is where the camera points.
	local gui = make.new("ScreenGui", {
		Name = "Crosshair",
		DisplayOrder = 8,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		Parent = State.player:WaitForChild("PlayerGui"),
	})
	local ring = make.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(26, 26),
		Parent = gui,
	})
	make.corner(ring, 13)
	local stroke = make.new("UIStroke", { Thickness = 2, Transparency = 0.45, Parent = ring })
	every(1 / 30, function()
		ring.Visible = State.isPlaying()
		if os.clock() < hitMarkUntil then
			stroke.Color = Theme.Danger
		elseif Attributes.Player.Shells.get(State.player) <= 0 then
			stroke.Color = Theme.Off
		else
			stroke.Color = Theme.Text
		end
	end)
end

function Gun.start()
	buildCrosshair()
	Controls.bind("Shoot", Controls.Shoot, shoot)
	touchButton({
		text = "Shoot",
		place = "Left",
		isLit = function()
			return Attributes.Player.Shells.get(State.player) > 0
		end,
	}, function()
		shoot()
	end)
	Network.onServerMessage("ShotFired", shotFired)
end

return Gun

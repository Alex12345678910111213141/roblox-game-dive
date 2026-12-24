--!strict
-- The kitchen's lights and the sky: the flicker when the power dies, the dark
-- after it, and the sun coming up at the end of the night.
--
-- The look of the kitchen with the power on is set by hand in Studio. This
-- reads it once at the start, darkens it when the power goes, and puts it back.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Settings = require(Shared:WaitForChild("Settings"))
local World = require(Shared:WaitForChild("World"))

local Client = script.Parent.Parent
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local every = require(Client.every)

-- Light that reaches everywhere, even with every lamp off. In the dark there is
-- just enough to make out shapes, so the flashlight matters.
local LIT = {
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
	EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
}
local DARK = {
	Ambient = LIT.Ambient:Lerp(Color3.fromRGB(4, 5, 9), 0.85),
	OutdoorAmbient = LIT.OutdoorAmbient:Lerp(Color3.fromRGB(6, 8, 14), 0.7),
	EnvironmentDiffuseScale = LIT.EnvironmentDiffuseScale * 0.2,
	EnvironmentSpecularScale = LIT.EnvironmentSpecularScale * 0.2,
}

-- On and off times in seconds, starting with off. Kept to two slow blinks,
-- because fast flashing can trigger seizures.
local FLICKER = { 0.25, 0.3, 0.2, 0.35 }

local SUNRISE_HOUR = 6.6
local SUNRISE_SECONDS = 6

-- Every lamp that is lit, so a lamp Studio left off stays off.
type Lamp = { lights: { Light }, part: BasePart?, material: Enum.Material, color: Color3 }

local KitchenLights = {}

local lamps: { [Instance]: Lamp } = {}
local lampsOn = true
-- Goes up with every change, so an older flicker knows to stop.
local change = 0

local function switchLamp(lamp: Lamp, on: boolean)
	for _, light in lamp.lights do
		light.Enabled = on
	end
	if lamp.part then
		lamp.part.Material = if on then lamp.material else Enum.Material.SmoothPlastic
		lamp.part.Color = if on then lamp.color else Color3.fromRGB(50, 52, 60)
	end
end

local function switchAll(on: boolean)
	lampsOn = on
	for _, lamp in lamps do
		switchLamp(lamp, on)
	end
end

local function setAmbient(on: boolean, seconds: number)
	TweenService:Create(Lighting, TweenInfo.new(seconds), if on then LIT else DARK):Play()
end

local function powerChanged(on: boolean)
	change += 1
	local thisChange = change
	if on then
		switchAll(true)
		setAmbient(true, 0.5)
		if State.phase() == "Night" then
			Sounds.play("LightsBack")
		end
		return
	end

	Sounds.play("LightsOut")
	setAmbient(false, 1)
	task.spawn(function()
		for index, seconds in FLICKER do
			switchAll(index % 2 == 0)
			task.wait(seconds)
			if change ~= thisChange then
				return
			end
		end
		switchAll(false)
	end)
end

local function updateSky(startHour: number)
	local phase = State.phase()
	if phase == "Lobby" then
		Lighting.ClockTime = startHour
	elseif phase == "Night" then
		local hours = Settings.Night.endHour - startHour
		-- Stop just short of sunrise. The sun is for the results screen.
		Lighting.ClockTime = startHour + hours * State.nightProgress() * 0.97
	end
end

-- Turns everything off for a moment, for a scare. Does nothing if the power is
-- already out, or if the lights are busy flickering.
function KitchenLights.dip(seconds: number)
	if not lampsOn or not Attributes.Game.LightsOn.get(Workspace) then
		return
	end
	change += 1
	local thisChange = change
	switchAll(false)
	setAmbient(false, 0.05)
	task.delay(seconds, function()
		-- The power may have gone out for real in the meantime.
		if change == thisChange then
			switchAll(true)
			setAmbient(true, 0.05)
		end
	end)
end

function KitchenLights.start()
	-- Start with the right state, without a flicker, for anyone joining late.
	lampsOn = Attributes.Game.LightsOn.get(Workspace)
	setAmbient(lampsOn, 0)

	World.observe("KitchenLight", function(object)
		local lights: { Light } = {}
		local function addLight(descendant: Instance)
			if descendant:IsA("Light") and descendant.Enabled then
				table.insert(lights, descendant)
				descendant.Enabled = lampsOn
			end
		end
		for _, descendant in object:GetDescendants() do
			addLight(descendant)
		end
		-- On a phone the light can load after the part it sits in.
		local connection = object.DescendantAdded:Connect(addLight)

		local part = if object:IsA("BasePart") then object else nil
		local lamp: Lamp = {
			lights = lights,
			part = part,
			material = if part then part.Material else Enum.Material.Neon,
			color = if part then part.Color else Color3.new(1, 1, 1),
		}
		lamps[object] = lamp
		switchLamp(lamp, lampsOn)
		return function()
			connection:Disconnect()
			lamps[object] = nil
			-- Put the part back, in case the same one loads again later.
			switchLamp(lamp, true)
		end
	end)

	local known = lampsOn
	Attributes.Game.LightsOn.observe(Workspace, function(on)
		if on ~= known then
			known = on
			powerChanged(on)
		end
	end)

	Attributes.Game.Phase.observe(Workspace, function(phase)
		-- Everyone being caught also ends the night, but before the sun is due.
		if phase == "Results" and Lighting.ClockTime > Settings.Night.endHour - 0.5 then
			local info = TweenInfo.new(SUNRISE_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
			TweenService:Create(Lighting, info, { ClockTime = SUNRISE_HOUR }):Play()
		end
	end)
	every(0.1, function()
		updateSky(Settings.Night.startHour)
	end)
end

return KitchenLights

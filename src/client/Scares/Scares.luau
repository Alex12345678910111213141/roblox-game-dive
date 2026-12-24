--!strict
-- Plays the jumpscares. The server says when and which kind, and this picks the
-- spot and draws it, for this player only.
--
-- A scare nobody sees is wasted, so faces and figures wait to be looked at, and
-- vanish just after. To keep players with epilepsy safe, no scare ever blinks
-- the lights or the screen more than once.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local Network = require(Shared:WaitForChild("Network"))
local Types = require(Shared:WaitForChild("Types"))
local World = require(Shared:WaitForChild("World"))

local Client = script.Parent.Parent
local Body = require(Client.Scares.Body)
local Doors = require(Client.Effects.Doors)
local KitchenLights = require(Client.Effects.KitchenLights)
local Shake = require(Client.View.Shake)
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local inYourFace = require(Client.Scares.InYourFace)

local CAUGHT_SECONDS = 1.6
local LONGEST_WAIT = 5
local RUN_SECONDS = 0.55
local MOST_RUN = 18
local LEAST_RUN = 5
local HATCH_CLEARANCE = 7

local Scares = {}

local spots: { [Types.ScareSpotId]: BasePart } = {}
local busy = false
-- Everything a scare puts in the world. Emptied after each one.
local stage = Instance.new("Folder")

-- How directly the player is looking at a spot: 1 is dead ahead, -1 is behind.
local function facing(position: Vector3): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0
	end
	local toward = position - camera.CFrame.Position
	return if toward.Magnitude > 0 then camera.CFrame.LookVector:Dot(toward.Unit) else 0
end

-- True while a visitor is at the hatch, so nobody shoots at a scare by mistake or
-- has the shutter slam in the middle of an order.
local function hatchInUse(): boolean
	local hatch = spots.Hatch
	for _, visitor in CollectionService:GetTagged("Visitor") do
		if hatch and visitor:IsA("Model") then
			if (visitor:GetPivot().Position - hatch.Position).Magnitude < HATCH_CLEARANCE then
				return true
			end
		end
	end
	return false
end

-- Prefers spots the player is likely to see, but not always the same one.
local function pickSpot(ids: { Types.ScareSpotId }): (Types.ScareSpotId?, BasePart?)
	local best: Types.ScareSpotId? = nil
	local bestScore = -math.huge
	for _, id in ids do
		local spot = spots[id]
		local blocked = id == "Hatch" and hatchInUse()
		if spot and not blocked then
			local score = facing(spot.Position) + math.random()
			if score > bestScore then
				best, bestScore = id, score
			end
		end
	end
	return best, if best then spots[best] else nil
end

-- Calls draw every frame, with the seconds so far, until it returns true.
-- Stops early if the player is caught or the night ends.
local function animate(draw: (since: number) -> boolean)
	local started = os.clock()
	while State.isPlaying() and not draw(os.clock() - started) do
		RunService.RenderStepped:Wait()
	end
end

-- Waits until the player has looked at the spot for a moment, or gives up.
local function untilSeen(position: Vector3, lookSeconds: number): (since: number) -> boolean
	local seenAt: number? = nil
	return function(since: number): boolean
		if facing(position) > 0.8 then
			seenAt = seenAt or since
		end
		return since > LONGEST_WAIT or (seenAt ~= nil and since - seenAt > lookSeconds)
	end
end

local function bang()
	-- The shutter only slams when nobody is being served through the hatch.
	if not hatchInUse() and math.random() < 0.5 then
		Doors.slamShutter()
	else
		-- Behind the player, so there is nothing there when they turn round.
		local camera = Workspace.CurrentCamera
		if camera then
			Sounds.playAt("Crash", (camera.CFrame * CFrame.new(math.random(-4, 4), 0, 7)).Position)
		end
	end
	KitchenLights.dip(0.25)
	Shake.add(0.6)
end

local function face()
	local id, spot = pickSpot({ "Window", "Hatch", "Vent" })
	if not id or not spot then
		return bang()
	end
	local head = Body.head()
	-- From the vent it hangs upside down. Elsewhere it comes from behind.
	local fromVent = id == "Vent"
	local final = spot.CFrame * if fromVent then CFrame.Angles(0, 0, math.pi) else CFrame.identity
	local hidden = if fromVent
		then spot.CFrame.Position + Vector3.yAxis * 3
		else (spot.CFrame * CFrame.new(0, 0, 3)).Position
	local start = final.Rotation + hidden
	head.place(start, {})
	head.model.Parent = stage

	Sounds.playAt(if fromVent then "Crash" else "DoorHit", spot.Position)
	Shake.add(0.45)
	local done = untilSeen(spot.Position, 0.9)
	local screamed = false
	animate(function(since)
		local out = math.min(1, since / 0.1)
		local twitch = if GuiService.ReducedMotionEnabled then 0 else 3 * math.noise(since * 14)
		head.place(start:Lerp(final, out), { mouth = math.min(1, since / 0.3), tilt = 12 + twitch })
		if not screamed and facing(spot.Position) > 0.8 then
			screamed = true
			Sounds.playAt("Scream", spot.Position)
		end
		return done(since)
	end)
	animate(function(since)
		head.place(final:Lerp(start, math.min(1, since / 0.12)), { mouth = 1, tilt = 12 })
		return since > 0.12
	end)
end

local function figure()
	local id, spot = pickSpot({ "Freezer", "Alley" })
	if not id or not spot then
		return bang()
	end
	local body = Body.figure()
	body.place(spot.CFrame, { tilt = 24 })

	-- It is simply there when the lights come back. No bang, just a low hum.
	KitchenLights.dip(0.35)
	body.model.Parent = stage
	Sounds.playAt("Drone", spot.Position)
	if id == "Freezer" then
		Doors.creakFreezer(true)
	end
	local head = spot.Position + Vector3.yAxis * 6.4
	local done = untilSeen(head, 1.4)
	animate(function(since)
		-- The head slowly rights itself while it is watched.
		body.place(spot.CFrame, { tilt = math.max(0, 24 - since * 9), mouth = math.clamp(since / 4, 0, 0.6) })
		return done(since)
	end)
	KitchenLights.dip(0.3)
	body.model:Destroy()
	if id == "Freezer" then
		Doors.creakFreezer(false)
	end
end

-- The way with the most room to run at the player, near where they look.
local function runUp(camera: Camera, character: Model): (Vector3, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local look = camera.CFrame.LookVector
	local ahead = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z) + Vector3.zAxis * 1e-3)
	local best, bestRoom = ahead.LookVector, 0
	for _, degrees in { 0, 15, -15, 28, -28 } do
		local way = (ahead * CFrame.Angles(0, math.rad(degrees), 0)).LookVector
		local hit = Workspace:Raycast(camera.CFrame.Position, way * MOST_RUN, params)
		local room = if hit then hit.Distance - 1 else MOST_RUN
		if room > bestRoom then
			best, bestRoom = way, room
		end
	end
	return best, math.max(LEAST_RUN, bestRoom)
end

local function rush()
	local camera = Workspace.CurrentCamera
	local character = State.player.Character
	if not camera or not character then
		return
	end
	local way, room = runUp(camera, character)
	local floor = character:GetPivot().Position.Y - 3
	local body = Body.figure()

	KitchenLights.dip(0.45)
	task.wait(0.45)
	body.model.Parent = stage
	Sounds.play("Scream")
	animate(function(since)
		local eyes = camera.CFrame.Position
		local share = math.min(1, since / RUN_SECONDS)
		local position = eyes + way * (room + (1.2 - room) * share * share)
		local feet = Vector3.new(position.X, floor, position.Z)
		local at = CFrame.lookAt(feet, Vector3.new(eyes.X, floor, eyes.Z))
		body.place(at, { mouth = share, reach = 1, stride = since * 4 })
		return share >= 1
	end)
	body.model:Destroy()
	if State.isPlaying() then
		inYourFace(0.4)
		Shake.add(0.8)
	end
end

local plays: { [Types.ScareId]: () -> () } = {
	Bang = bang,
	Face = face,
	Figure = figure,
	Rush = rush,
}

function Scares.start()
	stage.Name = "Scares"
	stage.Parent = Workspace
	World.observe("ScareSpot", function(object)
		if object:IsA("BasePart") then
			spots[Attributes.ScareSpot.Spot.get(object)] = object
		end
		return nil
	end)

	Network.onServerMessage("JumpScare", function(scare: Types.ScareId)
		local play = plays[scare]
		if busy or not play or not State.isPlaying() then
			return
		end
		busy = true
		local worked, problem = pcall(play)
		stage:ClearAllChildren()
		busy = false
		if not worked then
			warn(`Scare "{scare}" failed: {problem}`)
		end
	end)

	Network.onServerMessage("PlayerCaught", function(userId: number)
		if userId == State.player.UserId then
			inYourFace(CAUGHT_SECONDS)
		end
	end)
end

return Scares

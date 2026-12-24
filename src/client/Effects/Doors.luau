--!strict
-- Moves the back door, the hatch shutter and the freezer door. They only move
-- on this device: the back door follows the server, the others are for scares.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local World = require(Shared:WaitForChild("World"))

local Client = script.Parent.Parent
local Sounds = require(Client.Sounds)

-- How far the shutter falls if Studio didn't say, in its DropStuds attribute.
local DEFAULT_DROP = 3.75
local DOOR_DEGREES = 100
local FREEZER_DEGREES = 80

-- 0 is how it was saved in Studio, 1 is fully moved.
type Mover = {
	model: Model,
	amount: number,
	target: number,
	perSecond: number,
	pose: (amount: number) -> CFrame,
}

local Doors = {}

local movers: { [string]: Mover } = {}

-- Which way round a door has to turn to swing into the kitchen.
local function inwardSide(door: Model): number
	local hinge = door:GetPivot()
	local middle = door:GetBoundingBox().Position - hinge.Position
	local inside = Vector3.zero
	World.observe("KitchenBounds", function(bounds)
		if bounds:IsA("BasePart") then
			inside = bounds.Position
		end
		return nil
	end)()
	local towardKitchen = inside - hinge.Position
	-- A quarter turn to the left moves the door's middle this way.
	local left = Vector3.yAxis:Cross(middle)
	return if left:Dot(towardKitchen) >= 0 then 1 else -1
end

local function swing(door: Model, degrees: number): (amount: number) -> CFrame
	local closed = door:GetPivot()
	local side = inwardSide(door)
	return function(amount: number): CFrame
		return closed * CFrame.Angles(0, math.rad(degrees) * amount * side, 0)
	end
end

local function add(name: string, model: Model, pose: (amount: number) -> CFrame)
	movers[name] = { model = model, amount = 0, target = 0, perSecond = 1, pose = pose }
end

local function move(name: string, target: number, seconds: number)
	local mover = movers[name]
	if mover then
		mover.target = target
		mover.perSecond = 1 / seconds
	end
end

local function positionOf(name: string): Vector3?
	local mover = movers[name]
	return if mover then mover.model:GetBoundingBox().Position else nil
end

-- Slams the shutter over the hatch, then lifts it again.
function Doors.slamShutter()
	local position = positionOf("Shutter")
	if not position then
		return
	end
	move("Shutter", 1, 0.09)
	Sounds.playAt("Crash", position)
	task.delay(1.6, move, "Shutter", 0, 0.8)
end

function Doors.creakFreezer(open: boolean)
	local position = positionOf("Freezer")
	if not position then
		return
	end
	move("Freezer", if open then 1 else 0, if open then 1.4 else 0.15)
	Sounds.playAt(if open then "Creak" else "DoorHit", position)
end

function Doors.start()
	World.observe("BackDoor", function(object)
		if not object:IsA("Model") then
			return nil
		end
		add("Back", object, swing(object, DOOR_DEGREES))
		local wasOpen = false
		local connection = Attributes.BackDoor.Open.observe(object, function(open)
			move("Back", if open then 1 else 0, if open then 0.18 else 0.6)
			if open ~= wasOpen then
				wasOpen = open
				Sounds.playAt("DoorHit", object:GetPivot().Position)
			end
		end)
		return function()
			connection:Disconnect()
			movers.Back = nil
		end
	end)
	World.observe("FreezerDoor", function(object)
		if object:IsA("Model") then
			add("Freezer", object, swing(object, FREEZER_DEGREES))
		end
		return nil
	end)
	World.observe("HatchShutter", function(object)
		if object:IsA("Model") then
			local raised = object:GetPivot()
			local drop: any = object:GetAttribute("DropStuds")
			local distance: number = if type(drop) == "number" then drop else DEFAULT_DROP
			add("Shutter", object, function(amount)
				return raised - Vector3.yAxis * distance * amount
			end)
		end
		return nil
	end)

	RunService.Heartbeat:Connect(function(delta: number)
		for _, mover in movers do
			if mover.amount ~= mover.target then
				local step = mover.perSecond * delta
				mover.amount += math.clamp(mover.target - mover.amount, -step, step)
				mover.model:PivotTo(mover.pose(mover.amount))
			end
		end
	end)
end

return Doors

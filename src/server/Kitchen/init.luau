--!strict
-- Finds the parts of the kitchen, which is built by hand in Studio.

local CollectionService = game:GetService("CollectionService")
local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Dishes = require(ReplicatedStorage.Shared.Dishes)
local Settings = require(ReplicatedStorage.Shared.Settings)
local World = require(ReplicatedStorage.Shared.World)

local Navigation = require(script.Navigation)

-- Players may stick out of KitchenBounds by this much.
local BOUNDS_SLACK = 2
local EYE_HEIGHT = Vector3.new(0, 3, 0)

local Kitchen = {}

-- All set by Kitchen.load(). Positions are at floor height.
Kitchen.places = {} :: { CFrame }
Kitchen.workerSpawns = {} :: { CFrame }
Kitchen.visitorSpawn = CFrame.identity
Kitchen.visitorTurn = CFrame.identity
Kitchen.visitorExit = CFrame.identity
-- In the back doorway, and just inside it.
Kitchen.doorway = Vector3.zero
Kitchen.entry = Vector3.zero

local loaded = false
local lastProblems = ""
local bounds: BasePart? = nil
local door: Instance? = nil

-- What stops the game from running, or an empty list.
local function findProblems(): { string }
	local problems = World.missing()

	local pots: { [string]: boolean } = {}
	for _, pot in CollectionService:GetTagged("IngredientPot") do
		pots[pot:GetAttribute("Ingredient") :: any or ""] = true
	end
	for _, ingredient in Dishes.ingredients do
		if not pots[ingredient.id] then
			table.insert(problems, `IngredientPot: none has the Ingredient attribute "{ingredient.id}"`)
		end
	end

	local places: { [number]: boolean } = {}
	for _, place in CollectionService:GetTagged("VisitorPlace") do
		places[Attributes.VisitorPlace.Place.get(place)] = true
	end
	for number = 1, Settings.Visitors.lineLength do
		if not places[number] then
			table.insert(problems, `VisitorPlace: none has the Place attribute {number}`)
		end
	end

	for _, tag in { "KitchenBounds", "VisitorSpawn", "VisitorTurn", "VisitorExit", "VisitorPlace", "WorkerSpawn" } do
		for _, object in CollectionService:GetTagged(tag) do
			if not object:IsA("BasePart") then
				table.insert(problems, `{tag}: {object:GetFullName()} must be a part`)
			end
		end
	end
	return problems
end

local function markers(tag: World.Tag): { CFrame }
	local list = {}
	for _, object in CollectionService:GetTagged(tag) do
		if object:IsA("BasePart") then
			table.insert(list, object.CFrame)
		end
	end
	return list
end

local function middle(object: Instance): Vector3
	if object:IsA("Model") then
		return (object:GetBoundingBox()).Position
	end
	return (object :: BasePart).Position
end

-- Returns true once the kitchen is complete. Says what is missing, but only
-- when that changes.
function Kitchen.load(): boolean
	if loaded then
		return true
	end
	local problems = findProblems()
	if #problems > 0 then
		local text = table.concat(problems, "\n  ")
		if text ~= lastProblems then
			lastProblems = text
			warn(`[Kitchen] The night can't start until these are fixed:\n  {text}`)
		end
		return false
	end

	Kitchen.workerSpawns = markers("WorkerSpawn")
	Kitchen.visitorSpawn = markers("VisitorSpawn")[1]
	Kitchen.visitorTurn = markers("VisitorTurn")[1]
	Kitchen.visitorExit = markers("VisitorExit")[1]
	for _, place in CollectionService:GetTagged("VisitorPlace") do
		Kitchen.places[Attributes.VisitorPlace.Place.get(place)] = (place :: BasePart).CFrame
	end

	local box = CollectionService:GetTagged("KitchenBounds")[1] :: BasePart
	local backDoor = CollectionService:GetTagged("BackDoor")[1]
	bounds = box
	door = backDoor

	-- The door opens, and players move, so neither counts as solid.
	local ignore: { Instance } = { box, backDoor }
	for _, player in PlayersService:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local start = Kitchen.workerSpawns[1].Position
	local studs = Navigation.build(box, start, ignore)
	if studs < 20 then
		warn(`[Kitchen] Only {studs} square studs of floor are free, so the monster will walk through things`)
	end

	local doorMiddle = middle(backDoor)
	Kitchen.doorway = Vector3.new(doorMiddle.X, start.Y, doorMiddle.Z)
	Kitchen.entry = Navigation.nearest(Kitchen.doorway)
	loaded = true
	print("[Kitchen] Ready")
	return true
end

function Kitchen.setDoorOpen(open: boolean)
	if door then
		Attributes.BackDoor.Open.set(door, open)
	end
end

-- Is a position in the space players may be in?
function Kitchen.isInside(position: Vector3): boolean
	if not bounds then
		return true
	end
	local offset = bounds.CFrame:PointToObjectSpace(position)
	local half = bounds.Size / 2
	return math.abs(offset.X) <= half.X + BOUNDS_SLACK
		and math.abs(offset.Y) <= half.Y + BOUNDS_SLACK
		and math.abs(offset.Z) <= half.Z + BOUNDS_SLACK
end

-- How a visitor walks between two spots outside: straight there, or around the
-- corner if a wall is in the way.
function Kitchen.outsideRoute(from: Vector3, to: Vector3): { Vector3 }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CollectionService:GetTagged("Visitor")
	if Workspace:Raycast(from + EYE_HEIGHT, to - from, params) then
		return { Kitchen.visitorTurn.Position, to }
	end
	return { to }
end

return Kitchen

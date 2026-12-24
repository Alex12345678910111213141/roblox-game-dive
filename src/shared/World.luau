--!strict
-- How both sides find things in the kitchen. Each object is tagged; nobody
-- looks things up by name or by where they sit in the Workspace.
--
-- The kitchen is built by hand in Studio, so its tags are set there. The server
-- creates and tags visitors and the monster.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Settings = require(script.Parent.Settings)

-- Models, with their PrimaryPart set.
export type Tag =
	"IngredientPot" -- says what is in it in its Ingredient attribute
	| "Bin" -- empties the bowl
	| "ServeSpot" -- the ledge at the back door, where food is handed over
	| "ShellBox"
	| "PowerBox"
	| "BackDoor" -- the part that swings, with its pivot on the hinges
	| "HatchShutter" -- slides down over the hatch in the back door
	| "FreezerDoor"
	| "Visitor"
	| "Monster"
	-- Parts.
	| "KitchenLight" -- has one or more lights inside it
	-- Invisible parts at floor height, facing the way a character should face.
	| "VisitorSpawn"
	| "VisitorTurn" -- the corner they walk around on the way
	| "VisitorExit"
	| "VisitorPlace" -- a place in line; says which in its Place attribute
	| "WorkerSpawn"
	| "ScareSpot" -- says where it is in its Spot attribute
	-- An invisible part filling the space players may be in.
	| "KitchenBounds"

-- Things players can use.
export type Usable = "IngredientPot" | "Bin" | "ServeSpot" | "ShellBox" | "PowerBox"

export type PromptText = {
	objectText: string,
	actionText: string,
	holdSeconds: number,
}

local PROMPT_DISTANCE = 8

local World = {}

World.Prompts = {
	-- The server changes objectText to the ingredient for each pot.
	IngredientPot = { objectText = "Pot", actionText = "Scoop", holdSeconds = 0.8 },
	Bin = { objectText = "Bin", actionText = "Empty bowl", holdSeconds = 0.5 },
	ServeSpot = { objectText = "Serve spot", actionText = "Serve", holdSeconds = 0.75 },
	ShellBox = { objectText = "Shells", actionText = "Reload", holdSeconds = 1.5 },
	PowerBox = { objectText = "Power box", actionText = "Reset power", holdSeconds = 4 },
} :: { [Usable]: PromptText }

-- How many of each the kitchen must have for the game to run.
local REQUIRED: { [Tag]: number } = {
	IngredientPot = 4,
	Bin = 1,
	ServeSpot = 1,
	ShellBox = 1,
	PowerBox = 1,
	BackDoor = 1,
	KitchenLight = 1,
	HatchShutter = 1,
	FreezerDoor = 1,
	VisitorSpawn = 1,
	VisitorTurn = 1,
	VisitorExit = 1,
	VisitorPlace = Settings.Visitors.lineLength,
	WorkerSpawn = Settings.Night.maxPlayers,
	ScareSpot = 5,
	KitchenBounds = 1,
}

-- Lists what the kitchen is short of, such as "ShellBox: found 0, need 1".
-- Empty means it is ready. The server checks this before it starts a night.
function World.missing(): { string }
	local problems = {}
	for tag, needed in REQUIRED do
		local found = #CollectionService:GetTagged(tag)
		if found < needed then
			table.insert(problems, `{tag}: found {found}, need {needed}`)
		end
	end
	table.sort(problems)
	return problems
end

-- Runs the handler for every object with this tag, now and as more appear.
-- If the handler returns a function, it runs when that object goes away.
-- Call the result to stop.
function World.observe(tag: Tag, handler: (object: Instance) -> (() -> ())?): () -> ()
	-- false means the object was handled and has nothing to clean up.
	local cleanups: { [Instance]: (() -> ()) | false } = {}
	local stopped = false

	local function added(object: Instance)
		if stopped or cleanups[object] ~= nil then
			return
		end
		cleanups[object] = false
		local cleanup = handler(object)
		if not cleanup then
			return
		end
		if cleanups[object] == nil then
			-- It went away while the handler was running.
			cleanup()
		else
			cleanups[object] = cleanup
		end
	end

	local function removed(object: Instance)
		local cleanup = cleanups[object]
		cleanups[object] = nil
		if cleanup then
			cleanup()
		end
	end

	local addedConnection = CollectionService:GetInstanceAddedSignal(tag):Connect(added)
	local removedConnection = CollectionService:GetInstanceRemovedSignal(tag):Connect(removed)
	for _, object in CollectionService:GetTagged(tag) do
		task.spawn(added, object)
	end

	return function()
		stopped = true
		addedConnection:Disconnect()
		removedConnection:Disconnect()
		local objects = {}
		for object in cleanups do
			table.insert(objects, object)
		end
		for _, object in objects do
			removed(object)
		end
	end
end

-- Server only: adds the prompt players press to use an object. The prompt's
-- Name is the kind of object, so the client can tell prompts apart.
-- Listen to its Triggered event, and check the player is allowed.
function World.addPrompt(kind: Usable, part: BasePart): ProximityPrompt
	assert(RunService:IsServer(), "Only the server can add prompts")
	local text = World.Prompts[kind]
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = kind
	prompt.ObjectText = text.objectText
	prompt.ActionText = text.actionText
	prompt.HoldDuration = text.holdSeconds
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

return World

--!strict
-- How both sides find things in the store. The server tags each object; nobody
-- looks things up by name or by where they sit in the Workspace.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

-- StoreLight is a part with one or more lights inside it. The rest are models
-- with their PrimaryPart set and ModelStreamingMode set to Atomic, so a client
-- never gets half of one.
export type Tag = "StockBox" | "Shelf" | "Register" | "PowerBox" | "StoreLight" | "Customer" | "Monster"

-- Things players can use.
export type Usable = "StockBox" | "Shelf" | "Register" | "PowerBox"

export type PromptText = {
	objectText: string,
	actionText: string,
	holdSeconds: number,
}

local PROMPT_DISTANCE = 8

local World = {}

World.Prompts = {
	StockBox = { objectText = "Stock", actionText = "Pick up", holdSeconds = 0.5 },
	Shelf = { objectText = "Shelf", actionText = "Restock", holdSeconds = 1 },
	Register = { objectText = "Register", actionText = "Serve customer", holdSeconds = 1.5 },
	PowerBox = { objectText = "Power box", actionText = "Reset power", holdSeconds = 4 },
} :: { [Usable]: PromptText }

-- Runs the handler for every object with this tag, now and as more appear.
-- If the handler returns a function, it runs when that object goes away. On the
-- client, that also happens when the object is too far away to be loaded.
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

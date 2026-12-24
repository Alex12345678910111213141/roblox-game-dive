--!strict
-- What happens when a player uses something in the kitchen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Dishes = require(ReplicatedStorage.Shared.Dishes)
local Network = require(ReplicatedStorage.Shared.Network)
local Types = require(ReplicatedStorage.Shared.Types)
local World = require(ReplicatedStorage.Shared.World)

local Characters = require(script.Parent.Parent.Players.Characters)
local Gun = require(script.Parent.Gun)
local Power = require(script.Parent.Power)
local Tally = require(script.Parent.Tally)
local Visitors = require(script.Parent.Visitors)

-- Allowed for a slow connection, on top of the prompt's own limits.
local EXTRA_STUDS = 4
local EXTRA_SECONDS = 0.25

type Hold = { prompt: ProximityPrompt, startedAt: number }

local Jobs = {}

local holds: { [Player]: Hold } = {}

-- Each returns why it did nothing, or nil if it worked.
local actions: { [World.Usable]: (player: Player, object: Instance) -> Types.RefusedReason? } = {
	IngredientPot = function(player: Player, pot: Instance): Types.RefusedReason?
		local bowl = Attributes.Player.Bowl.get(player)
		local ingredient = Attributes.IngredientPot.Ingredient.get(pot)
		if Dishes.contains(bowl, ingredient) then
			return "AlreadyAdded"
		end
		Attributes.Player.Bowl.set(player, Dishes.add(bowl, ingredient))
		return nil
	end,

	Bin = function(player: Player): Types.RefusedReason?
		if Attributes.Player.Bowl.get(player) == "" then
			return "BowlEmpty"
		end
		Attributes.Player.Bowl.set(player, "")
		return nil
	end,

	ServeSpot = function(player: Player): Types.RefusedReason?
		local order = Visitors.order()
		local bowl = Attributes.Player.Bowl.get(player)
		if not order then
			return "NobodyWaiting"
		elseif bowl == "" then
			return "BowlEmpty"
		elseif not Dishes.matches(bowl, order) then
			return "WrongDish"
		end
		Attributes.Player.Bowl.set(player, "")
		Visitors.serve(player)
		return nil
	end,

	ShellBox = function(player: Player): Types.RefusedReason?
		if Attributes.Player.Shells.get(player) >= Attributes.Player.ShellLimit.get(player) then
			return "ShellsFull"
		end
		Attributes.Player.Shells.set(player, Attributes.Player.ShellLimit.get(player))
		return nil
	end,

	PowerBox = function(player: Player): Types.RefusedReason?
		if not Power.repair() then
			return "PowerStillGood"
		end
		Tally.pay(player, "Power")
		return nil
	end,
}

-- A cheater can send "used" without holding the button or being nearby.
local function isAllowed(player: Player, prompt: ProximityPrompt, hold: Hold?): boolean
	if Attributes.Game.Phase.get(Workspace) ~= "Night" or Attributes.Player.Status.get(player) ~= "Working" then
		return false
	end
	if not hold or hold.prompt ~= prompt or os.clock() - hold.startedAt < prompt.HoldDuration - EXTRA_SECONDS then
		return false
	end
	local root = Characters.root(player)
	local part = prompt.Parent
	if not root or not part or not part:IsA("BasePart") then
		return false
	end
	return (root.Position - part.Position).Magnitude <= prompt.MaxActivationDistance + EXTRA_STUDS
end

local function setUp(kind: World.Usable, object: Instance): (() -> ())?
	local part = if object:IsA("Model")
		then object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart", true)
		else object
	if not part or not part:IsA("BasePart") then
		warn(`[Jobs] {object:GetFullName()} has no part to put its button on`)
		return nil
	end

	local prompt = World.addPrompt(kind, part)
	if kind == "IngredientPot" then
		local ingredient = Attributes.IngredientPot.Ingredient.get(object)
		for _, known in Dishes.ingredients do
			if known.id == ingredient then
				prompt.ObjectText = known.title
			end
		end
	end
	prompt.PromptButtonHoldBegan:Connect(function(player: Player)
		holds[player] = { prompt = prompt, startedAt = os.clock() }
	end)
	prompt.Triggered:Connect(function(player: Player)
		local hold = holds[player]
		holds[player] = nil
		if not isAllowed(player, prompt, hold) then
			return
		end
		local refused = actions[kind](player, object)
		if refused then
			Network.sendToPlayer(player, "ActionRefused", refused)
		end
	end)
	return function()
		prompt:Destroy()
	end
end

function Jobs.forget(player: Player)
	holds[player] = nil
end

function Jobs.start()
	Gun.start()
	for kind in actions do
		World.observe(kind, function(object: Instance): (() -> ())?
			return setUp(kind, object)
		end)
	end
end

return Jobs

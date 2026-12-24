--!strict
-- Gives players a character, takes it away, and keeps it inside the rules.
-- Shift decides who should have one. Roblox's automatic spawning is off.

local PlayersService = game:GetService("Players")

local Kitchen = require(script.Parent.Parent.Kitchen)
local Navigation = require(script.Parent.Parent.Kitchen.Navigation)
local Stats = require(script.Parent.Stats)

local SPAWN_ATTEMPTS = 3
local ROOT_HEIGHT = Vector3.new(0, 3, 0) -- the middle of a body above its feet
-- A player may cover this much more than their speed allows, and may save up
-- this many studs, so that a slow connection isn't mistaken for cheating.
local SPEED_LEEWAY = 1.25
local SAVED_STUDS = 40

type Movement = { position: Vector3, studs: number }

local Characters = {}

local wanted: { [Player]: boolean } = {}
local spawning: { [Player]: boolean } = {}
local movements: { [Player]: Movement } = {}

-- The middle of a living player's body, or nil if they don't have one.
function Characters.root(player: Player): BasePart?
	local character = player.Character
	if not character or not character.Parent then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

function Characters.isSpawning(player: Player): boolean
	return spawning[player] == true
end

function Characters.remove(player: Player)
	wanted[player] = nil
	movements[player] = nil
	local character = player.Character
	if character then
		player.Character = nil
		character:Destroy()
	end
end

-- Gives the player a character, unless they have a living one already.
function Characters.spawn(player: Player)
	wanted[player] = true
	local root = Characters.root(player)
	if root and not Kitchen.isInside(root.Position) then
		-- Roblox spawned them somewhere else before this script ran.
		Characters.moveToStart(player)
	end
	if root or spawning[player] then
		return
	end
	spawning[player] = true
	task.spawn(function()
		for attempt = 1, SPAWN_ATTEMPTS do
			if player.Parent ~= PlayersService or not wanted[player] then
				break
			end
			local ok, problem = pcall(function()
				player:LoadCharacterAsync()
			end)
			if ok then
				break
			end
			warn(`[Characters] Could not spawn {player.Name}: {problem}`)
			task.wait(1)
		end
		spawning[player] = nil
		if player.Parent ~= PlayersService then
			wanted[player] = nil
		elseif not wanted[player] then
			-- They were caught, or the phase changed, while it loaded.
			Characters.remove(player)
		else
			movements[player] = nil
			Characters.moveToStart(player)
			Stats.apply(player)
		end
	end)
end

function Characters.moveToStart(player: Player)
	local character = player.Character
	-- Everybody gets their own spot. There are none until the kitchen loads.
	local spots = Kitchen.workerSpawns
	local number = table.find(PlayersService:GetPlayers(), player)
	if character and Characters.root(player) and number and #spots > 0 then
		character:PivotTo(spots[(number - 1) % #spots + 1] + ROOT_HEIGHT)
		movements[player] = nil
	end
end

-- Players control their own movement, so a cheater can fly, teleport or leave
-- the kitchen. This puts them back where they last were allowed to be.
function Characters.checkMovement(player: Player, dt: number)
	local character = player.Character
	local root = Characters.root(player)
	if not character or not root then
		return
	end
	local position = root.Position
	local movement = movements[player]
	if not movement then
		if Kitchen.isInside(position) then
			movements[player] = { position = position, studs = SAVED_STUDS }
		else
			Characters.moveToStart(player)
		end
		return
	end
	movement.studs = math.min(movement.studs + Stats.walkSpeed(player) * SPEED_LEEWAY * dt, SAVED_STUDS)
	local moved = Navigation.distance(position, movement.position)
	if moved > movement.studs or not Kitchen.isInside(position) then
		character:PivotTo(root.CFrame.Rotation + movement.position)
		return
	end
	movement.studs -= moved
	movement.position = position
end

function Characters.forget(player: Player)
	wanted[player] = nil
	movements[player] = nil
end

function Characters.start()
	PlayersService.CharacterAutoLoads = false
end

return Characters

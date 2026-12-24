--!strict
-- Gives players a character, takes it away, and keeps it inside the rules.
-- Shift decides who should have one. Roblox's automatic spawning is off.

local PlayersService = game:GetService("Players")

local Layout = require(script.Parent.Parent.Store.Layout)
local Navigation = require(script.Parent.Parent.Store.Navigation)
local Stats = require(script.Parent.Stats)
local Store = require(script.Parent.Parent.Store)

local SPAWN_ATTEMPTS = 3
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
	player.ReplicationFocus = Store.middle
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
	if root and not Navigation.isInside(root.Position) then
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
			local spawnPad = Store.spawn
			if spawnPad then
				player.RespawnLocation = spawnPad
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
			player.ReplicationFocus = nil
			Stats.apply(player)
		end
	end)
end

function Characters.moveToStart(player: Player)
	local character = player.Character
	if character and Characters.root(player) then
		local offset = Vector3.new(math.random(-5, 5), 3, math.random(-2, 2))
		character:PivotTo(CFrame.new(Layout.ORIGIN + Layout.staffSpawn + offset))
		movements[player] = nil
	end
end

-- Players control their own movement, so a cheater can fly, teleport or leave
-- the store. This puts them back where they last were allowed to be.
function Characters.checkMovement(player: Player, dt: number)
	local character = player.Character
	local root = Characters.root(player)
	if not character or not root then
		return
	end
	local position = root.Position
	local movement = movements[player]
	if not movement then
		if Navigation.isInside(position) then
			movements[player] = { position = position, studs = SAVED_STUDS }
		else
			Characters.moveToStart(player)
		end
		return
	end
	movement.studs = math.min(movement.studs + Stats.walkSpeed(player) * SPEED_LEEWAY * dt, SAVED_STUDS)
	local moved = Navigation.distance(position, movement.position)
	if moved > movement.studs or not Navigation.isInside(position) then
		character:PivotTo(CFrame.new(movement.position))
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

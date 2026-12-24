--!strict
-- The shotgun. Players say where they aim; what that hits is decided here.

local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Network = require(ReplicatedStorage.Shared.Network)
local Settings = require(ReplicatedStorage.Shared.Settings)
local Types = require(ReplicatedStorage.Shared.Types)

local Characters = require(script.Parent.Parent.Players.Characters)
local Monster = require(script.Parent.Monster)
local Visitors = require(script.Parent.Visitors)

-- A shot may arrive this much early because of a slow connection.
local EARLY_SECONDS = 0.2
-- The monster has moved on by the time a shot at it arrives, so passing this
-- close to its middle counts.
local MONSTER_LEEWAY = 2.5

local Gun = {}

local nextShotAt: { [Player]: number } = {}

local function shotParams(): RaycastParams
	local ignore: { Instance } = {}
	for _, player in PlayersService:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	return params
end

-- Did the shot pass close to the monster, with nothing in between?
local function nearlyHitMonster(origin: Vector3, direction: Vector3, params: RaycastParams): boolean
	local model = Monster.model()
	local root = model and model.PrimaryPart
	if not model or not root then
		return false
	end
	local offset = root.Position - origin
	local along = offset:Dot(direction)
	if along < 0 or along > Settings.Gun.range or (offset - direction * along).Magnitude > MONSTER_LEEWAY then
		return false
	end
	local hit = Workspace:Raycast(origin, offset, params)
	return hit ~= nil and hit.Instance:IsDescendantOf(model)
end

local function resolve(player: Player, origin: Vector3, direction: Vector3): (Vector3, Types.ShotResult)
	local params = shotParams()
	local hit = Workspace:Raycast(origin, direction * Settings.Gun.range, params)
	local point = if hit then hit.Position else origin + direction * Settings.Gun.range

	local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	local visitor = model and Visitors.find(model)
	if visitor then
		return point, Visitors.shoot(visitor, player)
	end
	if (model and model == Monster.model()) or nearlyHitMonster(origin, direction, params) then
		return point, if Monster.hit() then "MonsterBeaten" else "MonsterHit"
	end
	return point, "Missed"
end

local function shoot(player: Player, aimPoint: Vector3)
	if Attributes.Game.Phase.get(Workspace) ~= "Night" or Attributes.Player.Status.get(player) ~= "Working" then
		return
	end
	local shells = Attributes.Player.Shells.get(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if shells <= 0 or not Characters.root(player) or not head or not head:IsA("BasePart") then
		return
	end
	local now = os.clock()
	local readyAt = nextShotAt[player] or 0
	local aim = aimPoint - head.Position
	if now < readyAt - EARLY_SECONDS or aim.Magnitude < 0.01 then
		return
	end
	-- Counted from when it was due, so shooting early every time gains nothing.
	nextShotAt[player] = math.max(now, readyAt) + Settings.Gun.secondsBetweenShots
	Attributes.Player.Shells.set(player, shells - 1)

	local point, result = resolve(player, head.Position, aim.Unit)
	Network.sendToAllPlayers("ShotFired", player.UserId, point, result)
end

function Gun.refill(player: Player)
	nextShotAt[player] = nil
	Attributes.Player.Shells.set(player, Attributes.Player.ShellLimit.get(player))
end

function Gun.forget(player: Player)
	nextShotAt[player] = nil
end

function Gun.start()
	Network.onPlayerMessage("Shoot", shoot)
end

return Gun

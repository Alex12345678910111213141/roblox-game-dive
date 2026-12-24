--!strict
-- The monster. It appears when the lights have been out for a moment, hunts
-- the nearest working player, and goes away when the lights come back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Settings = require(ReplicatedStorage.Shared.Settings)

local Characters = require(script.Parent.Parent.Players.Characters)
local Layout = require(script.Parent.Parent.Store.Layout)
local Navigation = require(script.Parent.Parent.Store.Navigation)
local Walker = require(script.Parent.Parent.Store.Walker)

local LOOK: Walker.Look = {
	name = "Monster",
	height = 8,
	skin = Color3.fromRGB(28, 26, 32),
	clothes = Color3.fromRGB(16, 15, 20),
	eyes = Color3.fromRGB(255, 40, 30),
}
local THINK_SECONDS = 0.2
-- It only changes its mind for someone this many studs closer.
local SWITCH_STUDS = 10
local PAUSE_AFTER_CATCH = 2
-- Shorter than the delay before it appears, so there is never a second one.
local LEAVE_SECONDS = math.min(3, Settings.Monster.appearDelay * 0.75)

type Target = { player: Player, position: Vector3 }

local Monster = {}

local walker: Walker.Walker? = nil
local leaving = false
local leaveSeconds = 0
local darkSeconds = 0
local untilThink = 0
local pauseSeconds = 0
local prey: Player? = nil

local function setPrey(monster: Walker.Walker, player: Player?)
	if player ~= prey then
		prey = player
		Attributes.Monster.TargetUserId.set(monster.model, if player then player.UserId else 0)
	end
end

local function findTargets(players: { Player }): { Target }
	local targets = {}
	for _, player in players do
		local root = Characters.root(player)
		if root then
			table.insert(targets, { player = player, position = root.Position })
		end
	end
	return targets
end

local function farthestSpawn(targets: { Target }): Vector3
	local best, bestDistance = Layout.ORIGIN + Layout.monsterSpawns[1], -1
	for _, spawnPoint in Layout.monsterSpawns do
		local position = Layout.ORIGIN + spawnPoint
		local nearest = math.huge
		for _, target in targets do
			nearest = math.min(nearest, Navigation.distance(position, target.position))
		end
		if nearest > bestDistance then
			best, bestDistance = position, nearest
		end
	end
	return best
end

local function appear(targets: { Target })
	leaving = false
	untilThink = 0
	pauseSeconds = 0
	prey = nil
	walker = Walker.new("Monster", LOOK, farthestSpawn(targets), function(model: Model)
		Attributes.Monster.State.set(model, "Hunting")
		Attributes.Monster.TargetUserId.set(model, 0)
	end)
end

local function startLeaving(monster: Walker.Walker, targets: { Target })
	leaving = true
	leaveSeconds = 0
	setPrey(monster, nil)
	Attributes.Monster.State.set(monster.model, "Leaving")
	monster.path = Navigation.findPath(monster.position, farthestSpawn(targets))
end

-- Picks who to chase and how to get there.
local function think(monster: Walker.Walker, targets: { Target })
	local flood = Navigation.flood(monster.position)
	local best: Target? = nil
	local bestDistance = math.huge
	for _, target in targets do
		local distance = Navigation.walkDistance(flood, target.position)
		if target.player == prey then
			distance -= SWITCH_STUDS
		end
		if distance < bestDistance then
			best, bestDistance = target, distance
		end
	end
	setPrey(monster, if best then best.player else nil)
	monster.path = if best then Navigation.path(flood, monster.position, best.position) else {}
end

local function hunt(monster: Walker.Walker, dt: number, targets: { Target }, onCaught: (Player) -> ())
	if pauseSeconds > 0 then
		pauseSeconds -= dt
		return
	end
	untilThink -= dt
	if untilThink <= 0 then
		untilThink = THINK_SECONDS
		think(monster, targets)
	end
	monster:step(Settings.Monster.walkSpeed * dt)

	for _, target in targets do
		if Navigation.distance(monster.position, target.position) <= Settings.Monster.catchDistance then
			pauseSeconds = PAUSE_AFTER_CATCH
			untilThink = 0
			monster.path = {}
			setPrey(monster, nil)
			onCaught(target.player)
			return
		end
	end
end

-- `working` is everyone who can be caught.
function Monster.step(dt: number, lightsOn: boolean, working: { Player }, onCaught: (Player) -> ())
	darkSeconds = if lightsOn then 0 else darkSeconds + dt
	local targets = findTargets(working)
	local monster = walker

	if not monster then
		if darkSeconds >= Settings.Monster.appearDelay then
			appear(targets)
		end
	elseif leaving then
		leaveSeconds += dt
		monster:step(Settings.Monster.walkSpeed * dt)
		if leaveSeconds >= LEAVE_SECONDS then
			monster:destroy()
			walker = nil
		end
	elseif lightsOn then
		startLeaving(monster, targets)
	else
		hunt(monster, dt, targets, onCaught)
	end
end

function Monster.clear()
	if walker then
		walker:destroy()
		walker = nil
	end
	darkSeconds = 0
end

return Monster

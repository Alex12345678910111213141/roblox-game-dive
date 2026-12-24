--!strict
-- An anomaly that got in. It comes through the back door, hunts the nearest
-- working player, and leaves when it catches one or is shot enough.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Settings = require(ReplicatedStorage.Shared.Settings)

local Body = require(script.Parent.Parent.Kitchen.Body)
local Characters = require(script.Parent.Parent.Players.Characters)
local Kitchen = require(script.Parent.Parent.Kitchen)
local Navigation = require(script.Parent.Parent.Kitchen.Navigation)

local HEIGHT = 6.8
local THINK_SECONDS = 0.2
-- It only changes its mind for someone this many studs closer.
local SWITCH_STUDS = 6
-- If a player stands where it can't walk, it climbs over after this long.
local CLIMB_AFTER = 1.5

type Stage = "Entering" | "Hunting" | "GoingToDoor" | "Outside"
type Target = { player: Player, position: Vector3 }

local Monster = {}

local body: Body.Body? = nil
local stage: Stage = "Entering"
local hits = 0
local untilThink = 0
local stuckSeconds = 0
local prey: Player? = nil

local function setPrey(monster: Body.Body, player: Player?)
	if player ~= prey then
		prey = player
		Attributes.Monster.TargetUserId.set(monster.model, if player then player.UserId else 0)
	end
end

-- True from coming through the door until it is out of sight outside.
function Monster.isHere(): boolean
	return body ~= nil
end

function Monster.model(): Model?
	return if body then body.model else nil
end

-- `start` is where the visitor stood, and `hitsTaken` any shots it took there.
function Monster.enter(look: Body.Look, start: CFrame, hitsTaken: number)
	Monster.clear()
	local monster = Body.new(
		"Monster",
		{
			height = HEIGHT,
			skin = look.skin:Lerp(Color3.fromRGB(60, 62, 66), 0.75),
			shirt = look.shirt:Lerp(Color3.new(), 0.5),
			trousers = look.trousers:Lerp(Color3.new(), 0.5),
			hair = look.hair,
			mouthWidth = look.mouthWidth,
			headTilt = 0,
		},
		nil,
		start,
		function(model: Model)
			Attributes.Monster.State.set(model, "Hunting")
			Attributes.Monster.TargetUserId.set(model, 0)
		end
	)
	monster.path = { Kitchen.doorway, Kitchen.entry }
	body = monster
	stage = "Entering"
	hits = hitsTaken
	untilThink = 0
	stuckSeconds = 0
	prey = nil
	Kitchen.setDoorOpen(true)
end

local function startLeaving(monster: Body.Body)
	stage = "GoingToDoor"
	setPrey(monster, nil)
	Attributes.Monster.State.set(monster.model, "Leaving")
	local flood = Navigation.flood(monster.position)
	monster.path = Navigation.path(flood, monster.position, Kitchen.entry)
	table.insert(monster.path, Kitchen.doorway)
	table.insert(monster.path, Kitchen.places[1].Position)
end

-- Counts a shot. Returns true if that was the last one it could take.
function Monster.hit(): boolean
	local monster = body
	if not monster or stage == "GoingToDoor" or stage == "Outside" then
		return false
	end
	hits += 1
	if hits < Settings.Monster.hitsToBeat then
		return false
	end
	startLeaving(monster)
	return true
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

-- Picks who to chase and how to get there.
local function think(monster: Body.Body, targets: { Target })
	local flood = Navigation.flood(monster.position)
	local best: Target? = nil
	local bestDistance = math.huge
	for _, target in targets do
		local distance = Navigation.distance(monster.position, target.position)
		local walk = Navigation.walkDistance(flood, target.position)
		if walk < math.huge then
			distance = math.max(distance, walk)
		end
		if target.player == prey then
			distance -= SWITCH_STUDS
		end
		if distance < bestDistance then
			best, bestDistance = target, distance
		end
	end
	setPrey(monster, if best then best.player else nil)
	if not best then
		monster.path = {}
	elseif stuckSeconds >= CLIMB_AFTER then
		monster.path = { Vector3.new(best.position.X, monster.position.Y, best.position.Z) }
	else
		monster.path = Navigation.path(flood, monster.position, best.position)
	end
end

local function hunt(monster: Body.Body, dt: number, targets: { Target }, onCaught: (Player) -> ())
	untilThink -= dt
	if untilThink <= 0 then
		untilThink = THINK_SECONDS
		think(monster, targets)
	end
	local arrived = monster:step(Settings.Monster.walkSpeed * dt)

	for _, target in targets do
		if Navigation.distance(monster.position, target.position) <= Settings.Monster.catchDistance then
			startLeaving(monster)
			onCaught(target.player)
			return
		end
	end
	-- Once it starts to climb, it keeps going until it has caught somebody.
	if arrived or stuckSeconds >= CLIMB_AFTER then
		stuckSeconds += dt
	else
		stuckSeconds = 0
	end
end

-- `working` is everyone who can be caught.
function Monster.step(dt: number, working: { Player }, onCaught: (Player) -> ())
	local monster = body
	if not monster then
		return
	end
	monster:animate(dt)
	local distance = Settings.Monster.walkSpeed * dt
	if stage == "Entering" then
		if monster:step(distance) then
			stage = "Hunting"
		end
	elseif stage == "Hunting" then
		hunt(monster, dt, findTargets(working), onCaught)
	elseif stage == "GoingToDoor" then
		if monster:step(distance) then
			stage = "Outside"
			Kitchen.setDoorOpen(false)
			monster.path = Kitchen.outsideRoute(monster.position, Kitchen.visitorExit.Position)
		end
	elseif monster:step(distance) then
		Monster.clear()
	end
end

function Monster.clear()
	if body then
		body:destroy()
		body = nil
	end
	Kitchen.setDoorOpen(false)
end

return Monster

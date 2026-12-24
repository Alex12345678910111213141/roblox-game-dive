--!strict
-- Whoever comes to the back door: people, and anomalies that look like them.
--
-- What a visitor really is stays in this file. Nothing players can read may
-- give it away, and both kinds must behave the same until they are found out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Dishes = require(ReplicatedStorage.Shared.Dishes)
local Settings = require(ReplicatedStorage.Shared.Settings)
local Tells = require(ReplicatedStorage.Shared.Tells)
local Types = require(ReplicatedStorage.Shared.Types)

local Body = require(script.Parent.Parent.Kitchen.Body)
local Kitchen = require(script.Parent.Parent.Kitchen)
local Monster = require(script.Parent.Monster)
local Tally = require(script.Parent.Tally)

local WALK_SPEED = 7
local FLEE_SPEED = 18
local FIRST_ARRIVAL = 4

export type Visitor = {
	body: Body.Body,
	look: Body.Look,
	-- What gives it away, or nil for a person.
	tell: Types.TellId?,
	state: Types.VisitorState,
	-- Its place in line when it last set off, to notice when that changes.
	place: number,
	order: Types.DishId,
	patienceEndsAt: number,
	-- Shots taken while breaking in.
	hits: number,
}

local Visitors = {}

local visitors: { Visitor } = {}
local line: { Visitor } = {}
local intruder: Visitor? = nil
local untilMonster = 0
local untilNext = FIRST_ARRIVAL
-- The current run of the same kind, and how many have come tonight.
local arrived = 0
local inRow = 0
local lastWasAnomaly = false

local function setState(visitor: Visitor, state: Types.VisitorState)
	if visitor.state ~= state then
		visitor.state = state
		Attributes.Visitor.State.set(visitor.body.model, state)
	end
end

local function chooseKind(): boolean
	local rules = Settings.Visitors
	local isAnomaly = math.random() < rules.anomalyChance
	if arrived < rules.peopleFirst then
		isAnomaly = false
	elseif lastWasAnomaly and inRow >= rules.mostAnomaliesInRow then
		isAnomaly = false
	elseif not lastWasAnomaly and inRow >= rules.mostPeopleInRow then
		isAnomaly = true
	end
	inRow = if isAnomaly == lastWasAnomaly then inRow + 1 else 1
	lastWasAnomaly = isAnomaly
	arrived += 1
	return isAnomaly
end

local function arrive()
	local tell = if chooseKind() then Tells[math.random(#Tells)].id else nil
	local look = Body.randomLook()
	local visitor: Visitor = {
		body = Body.new("Visitor", look, tell, Kitchen.visitorSpawn, function(model: Model)
			Attributes.Visitor.State.set(model, "Arriving")
			Attributes.Visitor.Order.set(model, "")
			Attributes.Visitor.PatienceEndsAt.set(model, 0)
		end),
		look = look,
		tell = tell,
		state = "Arriving",
		place = #line + 1,
		order = Dishes.list[math.random(#Dishes.list)].id,
		patienceEndsAt = 0,
		hits = 0,
	}
	visitor.body.path = { Kitchen.visitorTurn.Position, Kitchen.places[visitor.place].Position }
	table.insert(visitors, visitor)
	table.insert(line, visitor)
end

local function leaveLine(visitor: Visitor)
	local index = table.find(line, visitor)
	if index then
		table.remove(line, index)
	end
end

local function walkAway(visitor: Visitor, state: "Served" | "Angry" | "Fleeing")
	leaveLine(visitor)
	setState(visitor, state)
	visitor.body.path = Kitchen.outsideRoute(visitor.body.position, Kitchen.visitorExit.Position)
end

local function breakIn(visitor: Visitor)
	leaveLine(visitor)
	setState(visitor, "BreakingIn")
	intruder = visitor
	untilMonster = Settings.Monster.breakInSeconds
	for _, other in table.clone(line) do
		walkAway(other, "Fleeing")
	end
end

local function stepLine(visitor: Visitor, dt: number, now: number)
	local body = visitor.body
	local place = table.find(line, visitor) :: number
	if place ~= visitor.place then
		visitor.place = place
		setState(visitor, "Arriving")
		-- Someone still on the way there keeps to the corner.
		local spot = Kitchen.places[place].Position
		if #body.path > 1 then
			body.path[#body.path] = spot
		else
			body.path = { spot }
		end
	end

	if visitor.state == "Arriving" then
		if not body:step(WALK_SPEED * dt) then
			return
		end
		body:turn(Kitchen.places[place].LookVector)
		if place == 1 then
			visitor.patienceEndsAt = now + Settings.Visitors.patience
			Attributes.Visitor.Order.set(body.model, visitor.order)
			Attributes.Visitor.PatienceEndsAt.set(body.model, visitor.patienceEndsAt)
			setState(visitor, "Waiting")
		else
			setState(visitor, "Queueing")
		end
	elseif visitor.state == "Waiting" and now >= visitor.patienceEndsAt then
		if visitor.tell then
			Tally.mistake("AnomalyIgnored", nil, visitor.tell)
			breakIn(visitor)
		else
			walkAway(visitor, "Angry")
		end
	end
end

local function stepArrivals(dt: number, teamSize: number)
	if intruder or Monster.isHere() then
		return
	end
	untilNext -= dt
	if untilNext <= 0 and #line < Settings.Visitors.lineLength then
		arrive()
		-- Two players get 1.5 times as many visitors as one, and so on.
		local average = Settings.Visitors.arriveEvery * 2 / (1 + math.max(teamSize, 1))
		untilNext = average * (0.75 + math.random() * 0.5)
	end
end

function Visitors.step(dt: number, teamSize: number)
	stepArrivals(dt, teamSize)

	local now = Workspace:GetServerTimeNow()
	for _, visitor in table.clone(visitors) do
		local body = visitor.body
		local isGone = false
		if visitor.state == "Shot" then
			isGone = body:fall(dt)
		else
			body:animate(dt)
			if table.find(line, visitor) then
				stepLine(visitor, dt, now)
			elseif visitor.state ~= "BreakingIn" then
				isGone = body:step((if visitor.state == "Fleeing" then FLEE_SPEED else WALK_SPEED) * dt)
			end
		end
		if isGone then
			body:destroy()
			table.remove(visitors, table.find(visitors, visitor))
		end
	end

	if intruder then
		untilMonster -= dt
		if untilMonster <= 0 then
			local visitor = intruder
			intruder = nil
			table.remove(visitors, table.find(visitors, visitor))
			Monster.enter(visitor.look, Kitchen.places[1], visitor.hits)
			visitor.body:destroy()
		end
	end
end

-- An anomaly is breaking in, or already inside.
function Visitors.isBreakIn(): boolean
	return intruder ~= nil or Monster.isHere()
end

-- What the visitor at the door wants, or nil if nobody is waiting there.
function Visitors.order(): Types.DishId?
	local visitor = line[1]
	return if visitor and visitor.state == "Waiting" then visitor.order else nil
end

-- Hands over the right food. Call only if there is an order.
function Visitors.serve(player: Player)
	local visitor = line[1]
	if visitor.tell then
		Tally.mistake("AnomalyServed", player, visitor.tell)
		breakIn(visitor)
	else
		walkAway(visitor, "Served")
		Tally.pay(player, "Serve")
	end
end

-- Models a shot can still hit.
function Visitors.find(model: Instance): Visitor?
	for _, visitor in visitors do
		if visitor.body.model == model and visitor.state ~= "Shot" then
			return visitor
		end
	end
	return nil
end

function Visitors.shoot(visitor: Visitor, player: Player): Types.ShotResult
	if visitor.state == "BreakingIn" then
		-- Too late to be paid for it, but the shots count.
		visitor.hits += 1
		if visitor.hits < Settings.Monster.hitsToBeat then
			return "MonsterHit"
		end
		intruder = nil
		setState(visitor, "Shot")
		return "MonsterBeaten"
	end

	leaveLine(visitor)
	setState(visitor, "Shot")
	if visitor.tell then
		Tally.pay(player, "Shoot")
		return "AnomalyShot"
	end
	Tally.mistake("PersonShot", player, nil)
	return "PersonShot"
end

function Visitors.clear()
	for _, visitor in visitors do
		visitor.body:destroy()
	end
	table.clear(visitors)
	table.clear(line)
	intruder = nil
	untilNext = FIRST_ARRIVAL
	arrived = 0
	inRow = 0
	lastWasAnomaly = false
end

return Visitors

--!strict
-- Customers walk in, take something off a shelf, wait in line to pay, and
-- leave. If they wait too long, or the shelves stay empty, they leave angry.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Settings = require(ReplicatedStorage.Shared.Settings)

local Layout = require(script.Parent.Parent.Store.Layout)
local Navigation = require(script.Parent.Parent.Store.Navigation)
local Store = require(script.Parent.Parent.Store)
local Walker = require(script.Parent.Parent.Store.Walker)

local WALK_SPEED = 9
local FIRST_ARRIVAL = 5
local PICK_SECONDS = 2
local MOST_ITEMS = 3
local MOST_IN_STORE = #Layout.queue

local SKINS = {
	Color3.fromRGB(241, 200, 164),
	Color3.fromRGB(198, 142, 104),
	Color3.fromRGB(141, 94, 66),
	Color3.fromRGB(92, 61, 46),
}
local CLOTHES = {
	Color3.fromRGB(70, 98, 140),
	Color3.fromRGB(150, 70, 74),
	Color3.fromRGB(88, 120, 84),
	Color3.fromRGB(190, 160, 90),
	Color3.fromRGB(110, 86, 130),
}

type Stage = "ToShelf" | "Picking" | "ToLine" | "InLine" | "Leaving"

type Customer = {
	walker: Walker.Walker,
	stage: Stage,
	shelf: Model?,
	pickSeconds: number,
	-- How long they have looked for something to buy.
	searchSeconds: number,
	patienceEndsAt: number,
}

local Customers = {}

local customers: { Customer } = {}
local line: { Customer } = {}
local untilNext = FIRST_ARRIVAL

local function place(position: Vector3): Vector3
	return Layout.ORIGIN + position
end

local function leave(customer: Customer, state: "Served" | "Angry")
	customer.stage = "Leaving"
	local index = table.find(line, customer)
	if index then
		table.remove(line, index)
	end
	Attributes.Customer.State.set(customer.walker.model, state)
	local path = Navigation.findPath(customer.walker.position, place(Layout.doorInside))
	table.insert(path, place(Layout.doorOutside))
	customer.walker.path = path
end

-- Sends the customer to a shelf that has something on it. Returns false if
-- they are all empty.
local function chooseShelf(customer: Customer): boolean
	local stocked: { Model } = {}
	for _, shelf in Store.shelves do
		if Attributes.Shelf.Stock.get(shelf) > 0 then
			table.insert(stocked, shelf)
		end
	end
	if #stocked == 0 then
		return false
	end
	local shelf = stocked[math.random(#stocked)]
	customer.shelf = shelf
	customer.stage = "ToShelf"

	local box = Layout.shelves[table.find(Store.shelves, shelf) :: number]
	-- The side of the shelf that faces the front of the store.
	local spot = place(Vector3.new(box.x + math.random(-4, 4), 0, box.z + box.depth / 2 + 2.2))
	local walker = customer.walker
	local inside = place(Layout.doorInside)
	if Navigation.isInside(walker.position) then
		walker.path = Navigation.findPath(walker.position, spot)
	else
		walker.path = Navigation.findPath(inside, spot)
		table.insert(walker.path, 1, inside)
	end
	return true
end

local function arrive()
	local walker = Walker.new(
		"Customer",
		{
			name = "Customer",
			height = 5 + math.random() * 0.6,
			skin = SKINS[math.random(#SKINS)],
			clothes = CLOTHES[math.random(#CLOTHES)],
		},
		place(Layout.doorOutside),
		function(model: Model)
			Attributes.Customer.State.set(model, "Shopping")
			Attributes.Customer.PatienceEndsAt.set(model, 0)
		end
	)
	local customer: Customer = {
		walker = walker,
		stage = "Picking",
		shelf = nil,
		pickSeconds = 0,
		searchSeconds = 0,
		patienceEndsAt = 0,
	}
	table.insert(customers, customer)
	if not chooseShelf(customer) then
		-- Wait just inside, in case somebody restocks.
		walker.path = { place(Layout.doorInside) }
	end
end

local function pick(customer: Customer, dt: number)
	customer.pickSeconds += dt
	if customer.pickSeconds < PICK_SECONDS then
		return
	end
	local shelf = customer.shelf
	local stock = if shelf then Attributes.Shelf.Stock.get(shelf) else 0
	if shelf and stock > 0 then
		Attributes.Shelf.Stock.set(shelf, stock - math.min(math.random(MOST_ITEMS), stock))
		customer.stage = "ToLine"
		return
	end
	customer.shelf = nil
	customer.searchSeconds += dt
	if chooseShelf(customer) then
		customer.pickSeconds = 0
	elseif customer.searchSeconds >= Settings.Customers.patience then
		leave(customer, "Angry")
	end
end

local function stepCustomer(customer: Customer, dt: number, now: number)
	local walker = customer.walker
	local arrived = walker:step(WALK_SPEED * dt)

	if customer.stage == "ToShelf" then
		if arrived then
			customer.stage = "Picking"
			customer.pickSeconds = 0
			walker:face(walker.position - Vector3.zAxis)
		end
	elseif customer.stage == "Picking" then
		if arrived then
			pick(customer, dt)
		end
		if customer.stage == "ToLine" then
			walker.path = Navigation.findPath(walker.position, place(Layout.queue[#line + 1]))
		end
	elseif customer.stage == "ToLine" then
		if arrived then
			customer.stage = "InLine"
			customer.patienceEndsAt = now + Settings.Customers.patience
			table.insert(line, customer)
			Attributes.Customer.PatienceEndsAt.set(walker.model, customer.patienceEndsAt)
			Attributes.Customer.State.set(walker.model, "Queueing")
		end
	elseif customer.stage == "InLine" then
		local spot = place(Layout.queue[table.find(line, customer) :: number])
		if walker.position ~= spot then
			walker.path = { spot }
		elseif line[1] == customer then
			walker:face(place(Vector3.new(Layout.counter.x, 0, Layout.counter.z)))
		else
			walker:face(place(Layout.queue[1]))
		end
		if now >= customer.patienceEndsAt then
			leave(customer, "Angry")
		end
	end
end

function Customers.step(dt: number, teamSize: number, lightsOn: boolean)
	-- Nobody walks into a dark store.
	if lightsOn then
		untilNext -= dt
	end
	if untilNext <= 0 then
		-- Two players get 1.5 times as many customers as one, and so on.
		local average = Settings.Customers.arriveEvery * 2 / (1 + math.max(teamSize, 1))
		untilNext = average * (0.75 + math.random() * 0.5)
		local inStore = 0
		for _, customer in customers do
			if customer.stage ~= "Leaving" then
				inStore += 1
			end
		end
		if inStore < MOST_IN_STORE then
			arrive()
		end
	end

	local now = Workspace:GetServerTimeNow()
	for index = #customers, 1, -1 do
		local customer = customers[index]
		stepCustomer(customer, dt, now)
		if customer.stage == "Leaving" and #customer.walker.path == 0 then
			customer.walker:destroy()
			table.remove(customers, index)
		end
	end
end

-- Serves whoever is first in line. Returns false if there is nobody.
function Customers.serve(): boolean
	local customer = line[1]
	if not customer then
		return false
	end
	leave(customer, "Served")
	return true
end

function Customers.clear()
	for _, customer in customers do
		customer.walker:destroy()
	end
	table.clear(customers)
	table.clear(line)
	untilNext = FIRST_ARRIVAL
end

return Customers

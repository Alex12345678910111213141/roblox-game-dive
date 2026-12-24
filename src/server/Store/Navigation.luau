--!strict
-- Finds the way around the store for customers and the monster.
--
-- The floor is a grid of cells. Cells too close to something solid are left
-- out. All positions here are world positions at floor height.

local Layout = require(script.Parent.Layout)

local CELL = 2
-- How far a walker's middle stays from anything solid.
local CLEARANCE = 2
-- Straight lines may cut corners by this much, so that a walker standing right
-- at the edge of an obstacle's clearance isn't stuck.
local CORNER_SLACK = 0.25

local COLUMNS = Layout.WIDTH / CELL
local ROWS = Layout.DEPTH / CELL

-- The walking distance from one place to every cell that can be reached.
export type Flood = {
	steps: { [number]: number },
	cameFrom: { [number]: number },
}

local Navigation = {}

local function cellCentre(index: number): Vector3
	local column = (index - 1) % COLUMNS
	local row = (index - 1) // COLUMNS
	return Layout.ORIGIN
		+ Vector3.new((column + 0.5) * CELL - Layout.WIDTH / 2, 0, (row + 0.5) * CELL - Layout.DEPTH / 2)
end

local function isOpen(position: Vector3): boolean
	local x = position.X - Layout.ORIGIN.X
	local z = position.Z - Layout.ORIGIN.Z
	if math.abs(x) > Layout.WIDTH / 2 - CLEARANCE or math.abs(z) > Layout.DEPTH / 2 - CLEARANCE then
		return false
	end
	for _, box in Layout.obstacles do
		if math.abs(x - box.x) < box.width / 2 + CLEARANCE and math.abs(z - box.z) < box.depth / 2 + CLEARANCE then
			return false
		end
	end
	return true
end

local open: { [number]: Vector3 } = {}
for index = 1, COLUMNS * ROWS do
	local centre = cellCentre(index)
	if isOpen(centre) then
		open[index] = centre
	end
end

local function flat(position: Vector3): Vector3
	return Vector3.new(position.X, Layout.ORIGIN.Y, position.Z)
end

-- Distance along the floor, ignoring height.
function Navigation.distance(a: Vector3, b: Vector3): number
	return (flat(a) - flat(b)).Magnitude
end

-- The open cell nearest to a position, which can be anywhere.
local function nearestCell(position: Vector3): number
	local best, bestDistance = 0, math.huge
	for index, centre in open do
		local distance = Navigation.distance(position, centre)
		if distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
end

-- Could something walk straight from a to b?
function Navigation.isClear(a: Vector3, b: Vector3): boolean
	local reach = CLEARANCE - CORNER_SLACK
	for _, box in Layout.obstacles do
		-- The part of the line, from 0 to 1, that is inside the box.
		local enter, leave = 0, 1
		for _, axis in
			{
				{ a.X - Layout.ORIGIN.X - box.x, b.X - a.X, box.width / 2 + reach },
				{ a.Z - Layout.ORIGIN.Z - box.z, b.Z - a.Z, box.depth / 2 + reach },
			}
		do
			local start, change, half = axis[1], axis[2], axis[3]
			if math.abs(change) < 1e-6 then
				if math.abs(start) >= half then
					enter, leave = 1, 0
				end
			else
				local first, second = (-half - start) / change, (half - start) / change
				enter = math.max(enter, math.min(first, second))
				leave = math.min(leave, math.max(first, second))
			end
		end
		if enter < leave then
			return false
		end
	end
	return true
end

function Navigation.flood(from: Vector3): Flood
	local start = nearestCell(from)
	local steps, cameFrom = { [start] = 0 }, {}
	local queue, head = { start }, 1
	while queue[head] do
		local index = queue[head]
		head += 1
		local column = (index - 1) % COLUMNS
		local neighbours = { index - COLUMNS, index + COLUMNS }
		if column > 0 then
			table.insert(neighbours, index - 1)
		end
		if column < COLUMNS - 1 then
			table.insert(neighbours, index + 1)
		end
		for _, neighbour in neighbours do
			if open[neighbour] and not steps[neighbour] then
				steps[neighbour] = steps[index] + 1
				cameFrom[neighbour] = index
				table.insert(queue, neighbour)
			end
		end
	end
	return { steps = steps, cameFrom = cameFrom }
end

-- Roughly how far it is to walk to a position from where the flood began.
function Navigation.walkDistance(flood: Flood, to: Vector3): number
	return (flood.steps[nearestCell(to)] or math.huge) * CELL
end

-- The corners to walk through to reach a position. `from` is where the flood
-- began. If the position is inside something solid, it stops beside it.
function Navigation.path(flood: Flood, from: Vector3, to: Vector3): { Vector3 }
	local points: { Vector3 } = {}
	local cell: number? = nearestCell(to)
	while cell do
		table.insert(points, 1, open[cell])
		cell = flood.cameFrom[cell]
	end
	if isOpen(to) then
		table.insert(points, flat(to))
	end

	-- Skip every point that can be bypassed by walking straight ahead.
	local path = {}
	local position, index = from, 1
	while index <= #points do
		local nextIndex = math.min(index + 1, #points)
		for candidate = #points, index + 1, -1 do
			if Navigation.isClear(position, points[candidate]) then
				nextIndex = candidate
				break
			end
		end
		position = points[nextIndex]
		table.insert(path, position)
		index = nextIndex
		if index == #points then
			break
		end
	end
	return path
end

-- For one trip. To compare several places, flood once and reuse it.
function Navigation.findPath(from: Vector3, to: Vector3): { Vector3 }
	return Navigation.path(Navigation.flood(from), from, to)
end

-- Is a position inside the store's walls?
function Navigation.isInside(position: Vector3): boolean
	local offset = position - Layout.ORIGIN
	return math.abs(offset.X) < Layout.WIDTH / 2
		and math.abs(offset.Z) < Layout.DEPTH / 2
		and offset.Y > -5
		and offset.Y < Layout.HEIGHT + 2
end

return Navigation

--!strict
-- Finds the way around the kitchen for the monster.
--
-- The kitchen is built by hand, so this looks at what is really there: it
-- checks every square stud of floor for something solid, and remembers the
-- ones a body fits in. Positions are world positions at floor height.

local Workspace = game:GetService("Workspace")

local CELL = 1
-- The space a body needs. The bottom is above low clutter it can step over.
local BODY_WIDTH = 2
local BODY_BOTTOM = 1
local BODY_TOP = 5

-- The walking distance from one place to every cell that can be reached.
export type Flood = {
	steps: { [number]: number },
	cameFrom: { [number]: number },
}

local Navigation = {}

local frame = CFrame.identity
local floorY = 0
local columns = 0
local rows = 0
local open: { [number]: Vector3 } = {}

local function flat(position: Vector3): Vector3
	return Vector3.new(position.X, floorY, position.Z)
end

-- Distance along the floor, ignoring height.
function Navigation.distance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function indexAt(position: Vector3): number?
	local offset = frame:PointToObjectSpace(flat(position))
	local column = math.floor(offset.X / CELL + columns / 2)
	local row = math.floor(offset.Z / CELL + rows / 2)
	if column < 0 or column >= columns or row < 0 or row >= rows then
		return nil
	end
	return row * columns + column + 1
end

-- The open cell nearest to a position, or nil if the whole floor is blocked.
local function nearestCell(position: Vector3): number?
	local best: number? = nil
	local bestDistance = math.huge
	for index, centre in open do
		local distance = Navigation.distance(position, centre)
		if distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
end

function Navigation.flood(from: Vector3): Flood
	local steps: { [number]: number } = {}
	local cameFrom: { [number]: number } = {}
	local start = nearestCell(from)
	if not start then
		return { steps = steps, cameFrom = cameFrom }
	end
	steps[start] = 0
	local queue, head = { start }, 1
	while queue[head] do
		local index = queue[head]
		head += 1
		local column = (index - 1) % columns
		local neighbours = { index - columns, index + columns }
		if column > 0 then
			table.insert(neighbours, index - 1)
		end
		if column < columns - 1 then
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

-- Looks over the floor inside `bounds`. Keeps only what can be walked to from
-- `start`. Returns how many square studs that is.
function Navigation.build(bounds: BasePart, start: Vector3, ignore: { Instance }): number
	local look = bounds.CFrame.LookVector
	floorY = start.Y
	frame = CFrame.lookAlong(flat(bounds.Position), Vector3.new(look.X, 0, look.Z))
	columns = math.floor(bounds.Size.X / CELL)
	rows = math.floor(bounds.Size.Z / CELL)

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	params.MaxParts = 1

	local size = Vector3.new(BODY_WIDTH, BODY_TOP - BODY_BOTTOM, BODY_WIDTH)
	local up = Vector3.new(0, (BODY_TOP + BODY_BOTTOM) / 2, 0)
	table.clear(open)
	for row = 0, rows - 1 do
		for column = 0, columns - 1 do
			local cell = frame * CFrame.new((column + 0.5 - columns / 2) * CELL, 0, (row + 0.5 - rows / 2) * CELL)
			if #Workspace:GetPartBoundsInBox(cell + up, size, params) == 0 then
				open[row * columns + column + 1] = cell.Position
			end
		end
	end

	local reachable = Navigation.flood(start).steps
	local count = 0
	for index in table.clone(open) do
		if reachable[index] then
			count += 1
		else
			open[index] = nil
		end
	end
	return count
end

-- Could a body walk straight from a to b?
local function isClear(a: Vector3, b: Vector3): boolean
	local length = Navigation.distance(a, b)
	local checks = math.ceil(length / (CELL / 2))
	for check = 1, checks do
		local index = indexAt(a:Lerp(b, check / checks))
		if not index or not open[index] then
			return false
		end
	end
	return true
end

-- Roughly how far it is to walk to a position from where the flood began.
function Navigation.walkDistance(flood: Flood, to: Vector3): number
	local cell = nearestCell(to)
	return if cell and flood.steps[cell] then flood.steps[cell] * CELL else math.huge
end

-- The nearest place to a position that a body can stand.
function Navigation.nearest(position: Vector3): Vector3
	local cell = nearestCell(position)
	return if cell then open[cell] else flat(position)
end

-- The corners to walk through to get beside a position. `from` is where the
-- flood began.
function Navigation.path(flood: Flood, from: Vector3, to: Vector3): { Vector3 }
	local points: { Vector3 } = {}
	local cell = nearestCell(to)
	while cell do
		table.insert(points, 1, open[cell])
		cell = flood.cameFrom[cell]
	end

	-- Skip every point that can be bypassed by walking straight ahead. The
	-- first is where it already stands.
	local path: { Vector3 } = {}
	local position, index = from, 1
	while index < #points do
		local nextIndex = index + 1
		for candidate = #points, index + 2, -1 do
			if isClear(position, points[candidate]) then
				nextIndex = candidate
				break
			end
		end
		position = points[nextIndex]
		table.insert(path, position)
		index = nextIndex
	end
	return path
end

return Navigation

--!strict
-- Where everything in the store is. Store/init.luau builds it from these
-- numbers, and Navigation uses them to walk around it.
--
-- Positions are relative to ORIGIN, the middle of the shop floor. The entrance
-- is at +Z, the storeroom at -Z. Boxes give x, z (their middle) and their size.

export type Box = { x: number, z: number, width: number, depth: number }

local Layout = {}

-- Away from the middle of the map, where a new Studio place has its own spawn.
Layout.ORIGIN = Vector3.new(0, 1, -120)

Layout.WIDTH = 80
Layout.DEPTH = 60
Layout.HEIGHT = 14

-- The wall between the shop and the storeroom, with a gap at each side so
-- nobody can be cornered in there. It is thick so the monster can't catch
-- someone through it.
Layout.innerWalls = {
	{ x = -35, z = -14, width = 10, depth = 3 },
	{ x = 0, z = -14, width = 44, depth = 3 },
	{ x = 35, z = -14, width = 10, depth = 3 },
} :: { Box }

Layout.SHELF_HEIGHT = 8
Layout.shelves = {
	{ x = -22, z = -3, width = 14, depth = 3 },
	{ x = 0, z = -3, width = 14, depth = 3 },
	{ x = 22, z = -3, width = 14, depth = 3 },
	{ x = -22, z = 7, width = 14, depth = 3 },
	{ x = 0, z = 7, width = 14, depth = 3 },
	{ x = 22, z = 7, width = 14, depth = 3 },
} :: { Box }

Layout.stockBoxes = {
	{ x = -32, z = -27, width = 4, depth = 4 },
	{ x = 0, z = -27, width = 4, depth = 4 },
} :: { Box }

Layout.counter = { x = 22, z = 21, width = 12, depth = 3 } :: Box

-- On the back wall of the storeroom, so it doesn't block the way.
Layout.powerBox = Vector3.new(34, 4, -29.5)

Layout.DOOR_WIDTH = 10
Layout.doorInside = Vector3.new(-20, 0, 26)
Layout.doorOutside = Vector3.new(-20, 0, 44)

Layout.staffSpawn = Vector3.new(0, 0, 24)

-- Where customers stand in line. The first is at the register.
Layout.queue = {
	Vector3.new(22, 0, 16),
	Vector3.new(18, 0, 16),
	Vector3.new(14, 0, 16),
	Vector3.new(10, 0, 16),
	Vector3.new(6, 0, 16),
	Vector3.new(2, 0, 16),
} :: { Vector3 }

-- The monster appears at whichever of these is farthest from the players.
Layout.monsterSpawns = {
	Vector3.new(-36, 0, -20),
	Vector3.new(18, 0, -22),
	Vector3.new(-36, 0, 24),
	Vector3.new(36, 0, 26),
	Vector3.new(0, 0, 2),
} :: { Vector3 }

-- Everything solid that has to be walked around. Keep these thin enough that
-- the monster, beside one, can still reach a player standing on top of it.
Layout.obstacles = {} :: { Box }
for _, group in { Layout.innerWalls, Layout.shelves, Layout.stockBoxes, { Layout.counter } } do
	for _, box in group do
		table.insert(Layout.obstacles, box)
	end
end

return Layout

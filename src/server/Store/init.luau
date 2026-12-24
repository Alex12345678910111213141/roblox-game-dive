--!strict
-- Builds the store: walls, lights and everything players use. It is made in
-- code, so it is the same in every server and needs nothing from the map.

local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Settings = require(ReplicatedStorage.Shared.Settings)
local World = require(ReplicatedStorage.Shared.World)

local Layout = require(script.Layout)

export type Usable = { kind: World.Usable, model: Model, prompt: ProximityPrompt }

local Store = {}

-- Filled in by Store.build().
Store.usables = {} :: { Usable }
Store.shelves = {} :: { Model }
Store.spawn = nil :: SpawnLocation?
-- What the game keeps loaded for players who have no character.
Store.middle = nil :: BasePart?

local ORIGIN = Layout.ORIGIN
local ITEM_COLORS = {
	Color3.fromRGB(214, 84, 66),
	Color3.fromRGB(236, 183, 74),
	Color3.fromRGB(88, 150, 200),
	Color3.fromRGB(116, 170, 98),
}

-- x, y, z are relative to ORIGIN, and y is the middle of the part.
local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = ORIGIN + position
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.Parent = parent
	return part
end

local function makeModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return model
end

-- Tags the model last, so nobody sees it half made.
local function finishUsable(kind: World.Usable, model: Model, main: BasePart, parent: Instance)
	model.PrimaryPart = main
	local prompt = World.addPrompt(kind, main)
	CollectionService:AddTag(model, kind)
	model.Parent = parent
	table.insert(Store.usables, { kind = kind, model = model, prompt = prompt })
end

local function buildShell(parent: Instance)
	local width, depth, height = Layout.WIDTH, Layout.DEPTH, Layout.HEIGHT
	local wallColor = Color3.fromRGB(176, 168, 150)
	local middleY = height / 2

	Store.middle = makePart(
		parent,
		"Floor",
		Vector3.new(width + 2, 1, depth + 2),
		Vector3.new(0, -0.5, 0),
		Color3.fromRGB(120, 124, 126),
		Enum.Material.Marble
	)
	makePart(
		parent,
		"Pavement",
		Vector3.new(width + 2, 1, 20),
		Vector3.new(0, -0.5, depth / 2 + 11),
		Color3.fromRGB(70, 70, 74),
		Enum.Material.Concrete
	)
	makePart(
		parent,
		"Ceiling",
		Vector3.new(width + 2, 1, depth + 2),
		Vector3.new(0, height + 0.5, 0),
		Color3.fromRGB(90, 90, 94)
	)

	local function wall(size: Vector3, position: Vector3)
		makePart(parent, "Wall", size, position, wallColor, Enum.Material.Concrete)
	end
	wall(Vector3.new(1, height, depth + 2), Vector3.new(-width / 2 - 0.5, middleY, 0))
	wall(Vector3.new(1, height, depth + 2), Vector3.new(width / 2 + 0.5, middleY, 0))
	wall(Vector3.new(width, height, 1), Vector3.new(0, middleY, -depth / 2 - 0.5))
	for _, box in Layout.innerWalls do
		wall(Vector3.new(box.width, height, box.depth), Vector3.new(box.x, middleY, box.z))
	end

	-- The front wall, on both sides of the door.
	local frontZ = depth / 2 + 0.5
	local doorLeft = Layout.doorInside.X - Layout.DOOR_WIDTH / 2
	local doorRight = Layout.doorInside.X + Layout.DOOR_WIDTH / 2
	local leftWidth, rightWidth = doorLeft + width / 2, width / 2 - doorRight
	wall(Vector3.new(leftWidth, height, 1), Vector3.new(doorLeft - leftWidth / 2, middleY, frontZ))
	wall(Vector3.new(rightWidth, height, 1), Vector3.new(doorRight + rightWidth / 2, middleY, frontZ))

	-- Solid to players, who have to stay in. Customers don't collide with
	-- anything, so they walk straight through.
	local door = makePart(
		parent,
		"Door",
		Vector3.new(Layout.DOOR_WIDTH, height, 0.5),
		Vector3.new(Layout.doorInside.X, middleY, frontZ),
		Color3.fromRGB(130, 170, 190),
		Enum.Material.Glass
	)
	door.Transparency = 0.6
end

local function buildLights(parent: Instance)
	for _, z in { -22, 2, 20 } do
		for _, x in { -27, 0, 27 } do
			local panel = makePart(
				parent,
				"StoreLight",
				Vector3.new(8, 0.4, 3),
				Vector3.new(x, Layout.HEIGHT - 0.2, z),
				Color3.fromRGB(255, 244, 214),
				Enum.Material.Neon
			)
			panel.CanCollide = false
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 240, 205)
			light.Range = 32
			light.Brightness = 1.2
			light.Parent = panel
			CollectionService:AddTag(panel, "StoreLight")
		end
	end
end

local function buildShelf(box: Layout.Box, parent: Instance)
	local model = makeModel("Shelf")
	local height = Layout.SHELF_HEIGHT
	local color = Color3.fromRGB(94, 72, 56)

	-- One invisible block does the colliding, so nobody can climb the boards.
	local body =
		makePart(model, "Body", Vector3.new(box.width, height, box.depth), Vector3.new(box.x, height / 2, box.z), color)
	body.Transparency = 1

	local back = makePart(
		model,
		"Back",
		Vector3.new(box.width, height, 0.4),
		Vector3.new(box.x, height / 2, box.z),
		color,
		Enum.Material.Wood
	)
	back.CanCollide = false
	for _, y in { 0.3, 2.8, 5.3, 7.8 } do
		local board = makePart(
			model,
			"Board",
			Vector3.new(box.width, 0.4, box.depth),
			Vector3.new(box.x, y, box.z),
			color,
			Enum.Material.Wood
		)
		board.CanCollide = false
	end

	-- One item for each unit of stock, seen from both sides.
	local items: { Part } = {}
	local columns = math.ceil(Settings.Stock.shelfMax / 2)
	for index = 1, Settings.Stock.shelfMax do
		local column = (index - 1) % columns
		local y = if index > columns then 6.2 else 3.7
		local item = makePart(
			model,
			"Item",
			Vector3.new(box.width / columns - 1, 1.4, box.depth - 0.4),
			Vector3.new(box.x - box.width / 2 + (column + 0.5) * box.width / columns, y, box.z),
			ITEM_COLORS[(index - 1) % #ITEM_COLORS + 1]
		)
		item.CanCollide = false
		table.insert(items, item)
	end

	Attributes.Shelf.Stock.set(model, Settings.Stock.shelfStart)
	Attributes.Shelf.Stock.observe(model, function(stock: number)
		for index, item in items do
			item.Transparency = if index <= stock then 0 else 1
		end
	end)

	table.insert(Store.shelves, model)
	finishUsable("Shelf", model, body, parent)
end

local function buildStockBox(box: Layout.Box, parent: Instance)
	local model = makeModel("StockBox")
	local crate = makePart(
		model,
		"Crate",
		Vector3.new(box.width, 4, box.depth),
		Vector3.new(box.x, 2, box.z),
		Color3.fromRGB(168, 124, 76),
		Enum.Material.WoodPlanks
	)
	finishUsable("StockBox", model, crate, parent)
end

local function buildRegister(parent: Instance)
	local box = Layout.counter
	local model = makeModel("Register")
	makePart(
		model,
		"Counter",
		Vector3.new(box.width, 3.5, box.depth),
		Vector3.new(box.x, 1.75, box.z),
		Color3.fromRGB(84, 104, 112),
		Enum.Material.Wood
	)
	local till =
		makePart(model, "Till", Vector3.new(2, 1.2, 1.6), Vector3.new(box.x, 4.1, box.z), Color3.fromRGB(40, 42, 48))
	finishUsable("Register", model, till, parent)
end

local function buildPowerBox(parent: Instance)
	local model = makeModel("PowerBox")
	local case = makePart(
		model,
		"Case",
		Vector3.new(3, 4, 1),
		Layout.powerBox,
		Color3.fromRGB(110, 116, 112),
		Enum.Material.Metal
	)
	local stripe = makePart(
		model,
		"Stripe",
		Vector3.new(3.05, 0.5, 1.05),
		Layout.powerBox + Vector3.new(0, 1, 0),
		Color3.fromRGB(240, 200, 50)
	)
	stripe.CanCollide = false
	finishUsable("PowerBox", model, case, parent)
end

local function buildSpawn(parent: Instance)
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "StaffSpawn"
	spawnPad.Size = Vector3.new(12, 0.2, 6)
	spawnPad.Position = ORIGIN + Layout.staffSpawn + Vector3.new(0, 0.1, 0)
	spawnPad.Anchored = true
	spawnPad.CanCollide = false
	spawnPad.Transparency = 1
	spawnPad.Neutral = true
	spawnPad.Duration = 0 -- no force field
	spawnPad.Parent = parent
	Store.spawn = spawnPad
end

-- Call once, before players are let in.
function Store.build()
	local folder = Instance.new("Folder")
	folder.Name = "Store"

	buildShell(folder)
	buildLights(folder)
	for _, box in Layout.shelves do
		buildShelf(box, folder)
	end
	for _, box in Layout.stockBoxes do
		buildStockBox(box, folder)
	end
	buildRegister(folder)
	buildPowerBox(folder)
	buildSpawn(folder)

	folder.Parent = Workspace
end

function Store.resetShelves()
	for _, shelf in Store.shelves do
		Attributes.Shelf.Stock.set(shelf, Settings.Stock.shelfStart)
	end
end

return Store

--!strict
-- What the shotgun and the bowl look like.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dishes = require(Shared:WaitForChild("Dishes"))
local Types = require(Shared:WaitForChild("Types"))

local build = require(script.Parent.build)

export type Bowl = {
	model: Model,
	place: (at: CFrame) -> (),
	fill: (bowl: string) -> (),
}

export type Gun = {
	model: Model,
	-- The end of the barrel, from the middle of the gun.
	muzzle: CFrame,
	-- pump is 0 at rest and 1 pulled all the way back.
	place: (at: CFrame, pump: number) -> (),
}

local STEEL = Color3.fromRGB(44, 46, 50)
local WOOD = Color3.fromRGB(86, 54, 34)
local ENAMEL = Color3.fromRGB(206, 202, 190)

local Models = {}

local function newModel(name: string, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- Points along -Z, the way a camera looks.
function Models.gun(parent: Instance): Gun
	local model = newModel("Shotgun", parent)
	local along = CFrame.Angles(0, math.rad(90), 0)
	local metal = Enum.Material.Metal
	local pieces = {
		build.piece(model, {
			name = "Barrel",
			size = Vector3.new(2.3, 0.14, 0.14),
			at = CFrame.new(0, 0.1, -1.15) * along,
			color = STEEL,
			material = metal,
			shape = "Cylinder",
		}),
		build.piece(model, {
			name = "Tube",
			size = Vector3.new(1.9, 0.12, 0.12),
			at = CFrame.new(0, -0.04, -0.95) * along,
			color = STEEL,
			material = metal,
			shape = "Cylinder",
		}),
		build.piece(model, {
			name = "Receiver",
			size = Vector3.new(0.17, 0.3, 0.75),
			at = CFrame.new(0, 0, 0.2),
			color = STEEL,
			material = metal,
		}),
		build.piece(model, {
			name = "Stock",
			size = Vector3.new(0.15, 0.32, 0.95),
			at = CFrame.new(0, -0.15, 0.95) * CFrame.Angles(math.rad(-11), 0, 0),
			color = WOOD,
			material = Enum.Material.Wood,
		}),
	}
	local pump = build.piece(model, {
		name = "Pump",
		size = Vector3.new(0.22, 0.2, 0.6),
		at = CFrame.new(0, -0.05, -1.05),
		color = WOOD,
		material = Enum.Material.Wood,
	})
	return {
		model = model,
		muzzle = CFrame.new(0, 0.1, -2.35),
		place = function(at: CFrame, pumped: number)
			build.place(pieces, at)
			pump.part.CFrame = at * pump.at * CFrame.new(0, 0, 0.4 * pumped)
		end,
	}
end

function Models.bowl(parent: Instance): Bowl
	local model = newModel("Bowl", parent)
	local upright = CFrame.Angles(0, 0, math.rad(90))
	local pieces = {
		build.piece(model, {
			name = "Base",
			size = Vector3.new(0.12, 0.5, 0.5),
			at = CFrame.new(0, -0.2, 0) * upright,
			color = ENAMEL,
			shape = "Cylinder",
		}),
		build.piece(model, {
			name = "Side",
			size = Vector3.new(0.28, 0.95, 0.95),
			at = upright,
			color = ENAMEL,
			shape = "Cylinder",
		}),
	}

	local food: { [Types.IngredientId]: { build.Piece } } = {}
	local function addFood(id: Types.IngredientId, options: build.PieceOptions)
		local piece = build.piece(model, options)
		piece.part.Transparency = 1
		food[id] = food[id] or {}
		table.insert(food[id], piece)
		table.insert(pieces, piece)
	end
	addFood("Broth", {
		size = Vector3.new(0.04, 0.85, 0.85),
		at = CFrame.new(0, 0.14, 0) * upright,
		color = Color3.fromRGB(150, 88, 34),
		material = Enum.Material.Glass,
		shape = "Cylinder",
	})
	for index = 1, 5 do
		addFood("Noodles", {
			size = Vector3.new(0.6, 0.06, 0.06),
			at = CFrame.new(0, 0.17 + index * 0.006, 0)
				* CFrame.Angles(0, math.rad(index * 37), 0)
				* CFrame.new(0, 0, 0.12),
			color = Color3.fromRGB(236, 210, 138),
		})
	end
	for index = 1, 3 do
		addFood("Meat", {
			size = Vector3.new(0.24, 0.12, 0.2),
			at = CFrame.Angles(0, math.rad(index * 120), 0) * CFrame.new(0.2, 0.2, 0),
			color = Color3.fromRGB(112, 58, 40),
		})
		addFood("Greens", {
			size = Vector3.new(0.22, 0.05, 0.12),
			at = CFrame.Angles(0, math.rad(index * 120 + 60), 0) * CFrame.new(0.22, 0.22, 0),
			color = Color3.fromRGB(84, 150, 62),
		})
	end

	return {
		model = model,
		place = function(at: CFrame)
			build.place(pieces, at)
		end,
		fill = function(bowl: string)
			for id, foodPieces in food do
				local shown = Dishes.contains(bowl, id)
				for _, piece in foodPieces do
					piece.part.Transparency = if shown then 0 else 1
				end
			end
		end,
	}
end

return Models

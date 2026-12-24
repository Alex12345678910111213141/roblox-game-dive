--!strict
-- The thing players see in jumpscares: a stretched, hollow-eyed head, and a
-- body too tall and thin for it. Made of plain parts, so it needs no uploads.
--
-- It is only ever a scare. Real anomalies at the door are built by the server.

local Client = script.Parent.Parent
local build = require(Client.Gear.build)

export type Pose = {
	-- 0 is a shut mouth, 1 is open wider than it should go.
	mouth: number?,
	-- 0 is arms hanging down, 1 is arms reaching forward.
	reach: number?,
	-- Swings the legs when running. Goes from 0 to 1 and round again.
	stride: number?,
	-- Tips the head to one side, in degrees.
	tilt: number?,
}

export type Body = {
	model: Model,
	-- For a head, at is the middle of the head. For a figure, it is the feet.
	-- Either way it faces -Z.
	place: (at: CFrame, pose: Pose) -> (),
}

local SKIN = Color3.fromRGB(196, 190, 176)
local SHADOW = Color3.fromRGB(92, 78, 76)
local BLACK = Color3.fromRGB(4, 4, 5)
local TOOTH = Color3.fromRGB(206, 194, 158)
local GUMS = Color3.fromRGB(66, 28, 30)
local CLOTH = Color3.fromRGB(26, 25, 28)

local MOUTH_DROP = 0.62
local HEAD_HEIGHT = 6.45
local SHOULDER_HEIGHT = 5.35
local HIP_HEIGHT = 3

local Body = {}

local function newModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	return model
end

-- Adds a head to the model and returns the function that places it.
local function addHead(model: Model): (at: CFrame, mouth: number) -> ()
	local fixed: { build.Piece } = {}
	local jaw: { build.Piece } = {}
	local function add(list: { build.Piece }, options: build.PieceOptions): build.Piece
		local piece = build.piece(model, options)
		table.insert(list, piece)
		return piece
	end
	local function round(x: number, y: number, z: number, size: Vector3, color: Color3): build.PieceOptions
		return { at = CFrame.new(x, y, z), size = size, color = color, shape = "Round" }
	end

	add(fixed, round(0, 0.2, 0, Vector3.new(1.5, 1.75, 1.5), SKIN))
	add(fixed, round(0, -0.35, -0.1, Vector3.new(1.12, 1.3, 1.2), SKIN))
	for _, side in { -1, 1 } do
		-- Sunken sockets, with one pale point of light deep inside each.
		add(fixed, round(0.33 * side, 0.3, -0.56, Vector3.new(0.5, 0.56, 0.4), SHADOW))
		add(fixed, round(0.33 * side, 0.28, -0.6, Vector3.new(0.38, 0.43, 0.38), BLACK))
		add(fixed, {
			at = CFrame.new(0.3 * side, 0.26, -0.785),
			size = Vector3.new(0.045, 0.045, 0.03),
			color = Color3.fromRGB(255, 246, 220),
			shape = "Round",
			glow = true,
		})
		-- Hollow cheeks.
		add(fixed, round(0.43 * side, -0.22, -0.46, Vector3.new(0.2, 0.62, 0.32), SHADOW))
	end
	-- Two slits where a nose should be.
	for _, side in { -1, 1 } do
		add(fixed, round(0.06 * side, -0.05, -0.72, Vector3.new(0.06, 0.16, 0.1), BLACK))
	end

	-- Thin wet hair, longer at the sides, leaving the face open.
	for index = 0, 30 do
		local angle = math.rad(50 + index * 8.7)
		local length = 1.5 + 0.7 * math.abs(math.sin(index * 2.3))
		add(fixed, {
			at = CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0.62 - length / 2, -0.76)
				* CFrame.Angles(math.rad(3), 0, math.rad(5 * math.sin(index * 5))),
			size = Vector3.new(0.1, length, 0.04),
			color = BLACK,
		})
	end
	add(fixed, round(0, 0.62, 0.14, Vector3.new(1.56, 1.05, 1.42), BLACK))

	-- The mouth is a hole that stretches down as the jaw drops.
	local lips = build.piece(model, round(0, 0, 0, Vector3.one, GUMS))
	local hole = build.piece(model, round(0, 0, 0, Vector3.one, BLACK))
	local chin = build.piece(model, round(0, 0, 0, Vector3.new(0.86, 0.42, 0.8), SKIN))
	for index = -4, 4 do
		local x = index * 0.092
		local curve = 0.07 * (index / 4) ^ 2
		local long = 0.17 + 0.07 * math.abs(math.sin(index * 3.1))
		add(fixed, {
			at = CFrame.new(x, -0.42 - long / 2 + curve, -0.72 + curve) * CFrame.Angles(0, 0, math.rad(index * 2)),
			size = Vector3.new(0.055, long, 0.05),
			color = TOOTH,
		})
		add(jaw, {
			at = CFrame.new(x, -0.55 + long / 2 + curve, -0.7 + curve) * CFrame.Angles(0, 0, math.rad(-index * 3)),
			size = Vector3.new(0.05, long, 0.05),
			color = TOOTH,
		})
	end

	return function(at: CFrame, mouth: number)
		local drop = MOUTH_DROP * mouth
		build.place(fixed, at)
		build.place(jaw, at * CFrame.new(0, -drop, 0.05 * mouth))
		lips.part.Size = Vector3.new(0.98, 0.3 + drop, 0.44)
		lips.part.CFrame = at * CFrame.new(0, -0.48 - drop / 2, -0.5)
		hole.part.Size = Vector3.new(0.88, 0.2 + drop, 0.46)
		hole.part.CFrame = at * CFrame.new(0, -0.48 - drop / 2, -0.52)
		chin.part.CFrame = at * CFrame.new(0, -0.78 - drop, -0.2)
	end
end

function Body.head(): Body
	local model = newModel("ScareHead")
	local placeHead = addHead(model)
	return {
		model = model,
		place = function(at: CFrame, pose: Pose)
			placeHead(at * CFrame.Angles(0, 0, math.rad(pose.tilt or 0)), pose.mouth or 0)
		end,
	}
end

function Body.figure(): Body
	local model = newModel("ScareFigure")
	local placeHead = addHead(model)

	local trunk = {
		build.piece(model, {
			at = CFrame.new(0, 4.35, 0),
			size = Vector3.new(1.55, 2.9, 0.85),
			color = CLOTH,
			material = Enum.Material.Fabric,
			shape = "Round",
		}),
		build.piece(model, {
			at = CFrame.new(0, 3.1, 0),
			size = Vector3.new(1.05, 1.6, 0.7),
			color = CLOTH,
			material = Enum.Material.Fabric,
			shape = "Round",
		}),
		build.piece(model, {
			at = CFrame.new(0, 5.65, 0),
			size = Vector3.new(0.34, 1, 0.34),
			color = SKIN,
			shape = "Round",
		}),
	}

	-- Each limb hangs down from its own joint.
	local function limb(length: number, thickness: number, color: Color3, fingers: boolean): { build.Piece }
		local pieces = {
			build.piece(model, {
				at = CFrame.new(0, -length / 2, 0),
				size = Vector3.new(thickness, length, thickness),
				color = color,
				shape = "Round",
			}),
		}
		if fingers then
			for index = -1.5, 1.5 do
				table.insert(
					pieces,
					build.piece(model, {
						at = CFrame.new(index * 0.09, -length - 0.25, 0) * CFrame.Angles(0, 0, math.rad(index * 7)),
						size = Vector3.new(0.055, 0.75, 0.055),
						color = SKIN,
					})
				)
			end
		end
		return pieces
	end
	local arms = { [-1] = limb(3.5, 0.34, SKIN, true), [1] = limb(3.5, 0.34, SKIN, true) }
	local legs = { [-1] = limb(HIP_HEIGHT, 0.46, CLOTH, false), [1] = limb(HIP_HEIGHT, 0.46, CLOTH, false) }

	return {
		model = model,
		place = function(at: CFrame, pose: Pose)
			local reach = pose.reach or 0
			local swing = math.sin((pose.stride or 0) * 2 * math.pi)
			-- Reaching bodies lean into it.
			local lean = at * CFrame.Angles(math.rad(-10) * reach, 0, 0)
			build.place(trunk, lean)
			placeHead(
				lean * CFrame.new(0, HEAD_HEIGHT, -0.15) * CFrame.Angles(0, 0, math.rad(pose.tilt or 0)),
				pose.mouth or 0
			)
			for side, pieces in arms do
				local shoulder = CFrame.new(0.78 * side, SHOULDER_HEIGHT, 0)
				local raise = math.rad(95 * reach + 8 * swing * side)
				build.place(pieces, lean * shoulder * CFrame.Angles(raise, 0, math.rad(4 * side)))
			end
			for side, pieces in legs do
				local hip = CFrame.new(0.3 * side, HIP_HEIGHT, 0)
				build.place(pieces, at * hip * CFrame.Angles(math.rad(42) * swing * side, 0, 0))
			end
		end,
	}
end

return Body

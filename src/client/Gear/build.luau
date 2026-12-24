--!strict
-- Builds things out of plain parts that this device moves by itself.
-- They never collide, block shots or cast shadows.

export type PieceOptions = {
	name: string?,
	size: Vector3,
	at: CFrame, -- from the middle of the whole thing
	color: Color3,
	material: Enum.Material?,
	shape: ("Block" | "Round" | "Cylinder")?, -- a cylinder points along X
	glow: boolean?,
}

export type Piece = { part: Part, at: CFrame }

local build = {}

function build.piece(parent: Instance, options: PieceOptions): Piece
	local part = Instance.new("Part")
	part.Name = options.name or "Piece"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = options.size
	part.Color = options.color
	part.Material = if options.glow then Enum.Material.Neon else options.material or Enum.Material.SmoothPlastic
	if options.shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif options.shape == "Round" then
		-- A mesh can be an egg shape. A ball part is always a perfect ball.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Parent = parent
	return { part = part, at = options.at }
end

function build.place(pieces: { Piece }, at: CFrame)
	for _, piece in pieces do
		piece.part.CFrame = at * piece.at
	end
end

return build

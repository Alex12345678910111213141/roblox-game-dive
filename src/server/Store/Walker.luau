--!strict
-- A customer or monster body, and moving it along a path.
--
-- The script decides the position and physics pulls the body there. That way
-- Roblox smooths the movement on players' screens, which it doesn't do for
-- anchored parts. Nothing on the body collides.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

export type Look = {
	name: string,
	height: number,
	skin: Color3,
	clothes: Color3,
	eyes: Color3?, -- glowing, if set
}

export type Walker = {
	model: Model,
	-- On the floor, under the body.
	position: Vector3,
	path: { Vector3 },
	step: (self: Walker, distance: number) -> boolean,
	face: (self: Walker, target: Vector3) -> (),
	destroy: (self: Walker) -> (),
}

local Walker = {}

local function buildBody(look: Look, position: Vector3): (Model, AlignPosition, AlignOrientation)
	local model = Instance.new("Model")
	model.Name = look.name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	-- Body parts are placed as if the body were 5 studs tall, then scaled.
	local scale = look.height / 5
	local centre = position + Vector3.new(0, look.height / 2, 0)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(2, 2, 1) * scale
	root.Position = centre
	root.Transparency = 1
	root.CanCollide = false
	root.Parent = model

	local function limb(name: string, size: Vector3, offset: Vector3, color: Color3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size * scale
		part.Position = centre + offset * scale
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.Massless = true
		part.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
		return part
	end

	limb("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 0.3, 0), look.clothes)
	limb("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.9, 0), look.skin)
	limb("LeftArm", Vector3.new(0.7, 2, 0.9), Vector3.new(-1.4, 0.3, 0), look.skin)
	limb("RightArm", Vector3.new(0.7, 2, 0.9), Vector3.new(1.4, 0.3, 0), look.skin)
	limb("LeftLeg", Vector3.new(0.9, 1.8, 0.9), Vector3.new(-0.5, -1.6, 0), look.clothes)
	limb("RightLeg", Vector3.new(0.9, 1.8, 0.9), Vector3.new(0.5, -1.6, 0), look.clothes)
	if look.eyes then
		for _, x in { -0.3, 0.3 } do
			local eye = limb("Eye", Vector3.new(0.25, 0.25, 0.1), Vector3.new(x, 2, -0.62), look.eyes)
			eye.Material = Enum.Material.Neon
		end
	end

	local attachment = Instance.new("Attachment")
	attachment.Parent = root

	local mover = Instance.new("AlignPosition")
	mover.Mode = Enum.PositionAlignmentMode.OneAttachment
	mover.Attachment0 = attachment
	mover.MaxForce = math.huge
	mover.Responsiveness = 100
	mover.Position = centre
	mover.Parent = root

	local turner = Instance.new("AlignOrientation")
	turner.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turner.Attachment0 = attachment
	turner.MaxTorque = math.huge
	turner.Responsiveness = 25
	turner.Parent = root

	model.PrimaryPart = root
	return model, mover, turner
end

-- setAttributes runs before the tag is added, so nobody sees it without them.
function Walker.new(tag: "Customer" | "Monster", look: Look, position: Vector3, setAttributes: (Model) -> ()): Walker
	local model, mover, turner = buildBody(look, position)
	setAttributes(model)
	CollectionService:AddTag(model, tag)
	model.Parent = Workspace
	-- Otherwise Roblox may let a nearby player's device move it.
	assert(model.PrimaryPart):SetNetworkOwner(nil)

	local walker = { model = model, position = position, path = {} :: { Vector3 } } :: Walker

	function walker.face(self: Walker, target: Vector3)
		local direction = Vector3.new(target.X - self.position.X, 0, target.Z - self.position.Z)
		if direction.Magnitude > 0.05 then
			turner.CFrame = CFrame.lookAt(Vector3.zero, direction)
		end
	end

	-- Moves along the path. Returns true once there is nowhere left to go.
	function walker.step(self: Walker, distance: number): boolean
		local left = distance
		while left > 0 and self.path[1] do
			local target = self.path[1]
			local offset = target - self.position
			if offset.Magnitude <= left then
				left -= offset.Magnitude
				self:face(target)
				self.position = target
				table.remove(self.path, 1)
			else
				self:face(target)
				self.position += offset.Unit * left
				left = 0
			end
		end
		mover.Position = self.position + Vector3.new(0, look.height / 2, 0)
		return #self.path == 0
	end

	function walker.destroy(self: Walker)
		self.model:Destroy()
	end

	return walker
end

return Walker

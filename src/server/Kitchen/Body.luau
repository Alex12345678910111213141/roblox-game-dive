--!strict
-- The body of a visitor or the monster: building it, walking it along a path,
-- and the small movements that make it look alive.
--
-- The script decides the position and physics pulls the body there. That way
-- Roblox smooths the walking on players' screens, which it doesn't do for
-- anchored parts. Nothing on the body collides.
--
-- Anomalies are built from the same parts, with the same names, as people.
-- Only shapes and colors differ, because players can read everything else.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)

export type Look = {
	height: number,
	skin: Color3,
	shirt: Color3,
	trousers: Color3,
	hair: Color3,
	-- Small differences that anybody can have.
	mouthWidth: number,
	headTilt: number,
}

export type Body = {
	model: Model,
	-- On the floor, under the body.
	position: Vector3,
	path: { Vector3 },
	-- Moves along the path. Returns true once there is nowhere left to go.
	step: (self: Body, distance: number) -> boolean,
	turn: (self: Body, direction: Vector3) -> (),
	animate: (self: Body, dt: number) -> (),
	-- Drops to the floor and fades out. Returns true when it is gone.
	fall: (self: Body, dt: number) -> boolean,
	destroy: (self: Body) -> (),
}

local Body = {}

-- The parts below are laid out for a body this tall, then scaled.
local BUILT_HEIGHT = 5.8
local HEAD_SIZE = Vector3.new(1.08, 1.4, 1.14)
local POSE_SECONDS = 1 / 15
local FALL_SECONDS = 0.6
local FADE_SECONDS = 1.5
local BLACK = Color3.fromRGB(8, 7, 9)
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder on its end

local SKINS = {
	Color3.fromRGB(236, 196, 164),
	Color3.fromRGB(205, 158, 122),
	Color3.fromRGB(150, 104, 76),
	Color3.fromRGB(96, 66, 50),
}
local SHIRTS = {
	Color3.fromRGB(58, 74, 96),
	Color3.fromRGB(104, 52, 52),
	Color3.fromRGB(70, 84, 66),
	Color3.fromRGB(122, 110, 92),
	Color3.fromRGB(48, 48, 54),
}
local TROUSERS = {
	Color3.fromRGB(44, 50, 66),
	Color3.fromRGB(60, 52, 44),
	Color3.fromRGB(34, 34, 38),
}
local HAIR = {
	Color3.fromRGB(32, 26, 24),
	Color3.fromRGB(84, 58, 38),
	Color3.fromRGB(150, 120, 78),
	Color3.fromRGB(128, 126, 124),
}

-- A spot on the front of the head, facing straight out from its curve.
local function onFace(x: number, y: number): CFrame
	local half = HEAD_SIZE / 2
	local depth = half.Z * math.sqrt(1 - (x / half.X) ^ 2 - (y / half.Y) ^ 2)
	local spot = Vector3.new(x, y, -depth)
	local outward = spot / (half * half)
	return CFrame.lookAt(spot, spot + outward)
end

local function pick<T>(list: { T }): T
	return list[math.random(#list)]
end

local function between(low: number, high: number): number
	return low + math.random() * (high - low)
end

function Body.randomLook(): Look
	return {
		height = between(5.4, 6.1),
		skin = pick(SKINS),
		shirt = pick(SHIRTS),
		trousers = pick(TROUSERS),
		hair = pick(HAIR),
		mouthWidth = between(0.28, 0.38),
		headTilt = math.rad(between(-4, 4)),
	}
end

-- setAttributes runs before the tag is added, so nobody sees it half made.
-- The monster is the same body stretched, with every tell at once.
function Body.new(
	tag: "Visitor" | "Monster",
	look: Look,
	tell: Types.TellId?,
	start: CFrame,
	setAttributes: (Model) -> ()
): Body
	local isMonster = tag == "Monster"
	local function has(id: Types.TellId): boolean
		return isMonster or tell == id
	end

	local scale = look.height / BUILT_HEIGHT
	local model = Instance.new("Model")
	model.Name = tag
	local parts: { BasePart } = {}

	local function makePart(name: string, size: Vector3, color: Color3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size * scale
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanTouch = false
		part.Massless = true
		part.Parent = model
		return part
	end

	local halfHeight = look.height / 2
	local root = makePart("Root", Vector3.new(1.6, BUILT_HEIGHT, 1), look.shirt)
	root.Transparency = 1
	root.CanQuery = false
	root.Massless = false
	root.CFrame = start.Rotation + start.Position + Vector3.new(0, halfHeight, 0)
	model.PrimaryPart = root

	-- Joins a part to another. `at` is the joint, seen from the parent, and
	-- `hold` is the joint seen from the part.
	local function join(parent: BasePart, part: BasePart, at: CFrame, hold: CFrame?): Motor6D
		local grip = hold or CFrame.identity
		local joint = Instance.new("Motor6D")
		joint.Name = part.Name .. "Joint"
		joint.C0 = at.Rotation + at.Position * scale
		joint.C1 = grip.Rotation + grip.Position * scale
		joint.Part0 = parent
		joint.Part1 = part
		joint.Parent = part
		part.CFrame = parent.CFrame * joint.C0 * joint.C1:Inverse()
		table.insert(parts, part)
		return joint
	end

	-- Fills the part's box with a rounded shape, longer one way than another if
	-- the box is.
	local function makeRound(part: Part)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end

	-- Heights here are above the floor; joints on the root need them from its middle.
	local function fromFloor(x: number, y: number): CFrame
		return CFrame.new(x, y - BUILT_HEIGHT / 2, 0)
	end

	local torso = makePart("Torso", Vector3.new(1.6, 2, 0.9), look.shirt)
	torso.Material = Enum.Material.Fabric
	local waist = join(root, torso, fromFloor(0, 2.4), CFrame.new(0, -1, 0))

	-- Invisible, so that faces can be laid out on a head that isn't rotated.
	local head = makePart("Head", HEAD_SIZE, look.skin)
	head.Transparency = 1
	head.CanQuery = false
	local tilt = if has("BentNeck") then math.rad(if math.random() < 0.5 then 48 else -48) else look.headTilt
	local neck = join(torso, head, CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, tilt), CFrame.new(0, -0.75, 0))
	local throat = makePart("Throat", Vector3.new(0.7, 0.55, 0.55), look.skin)
	throat.Shape = Enum.PartType.Cylinder
	join(torso, throat, CFrame.new(0, 1.1, 0) * UPRIGHT)

	-- Limbs are cylinders, whose long side is X.
	local armLength = if has("LongArms") then 3.1 else 1.85
	local function arm(side: string, x: number): Motor6D
		local limb = makePart(side .. "Arm", Vector3.new(armLength, 0.48, 0.48), look.shirt)
		limb.Shape = Enum.PartType.Cylinder
		limb.Material = Enum.Material.Fabric
		local joint = join(torso, limb, CFrame.new(x, 0.75, 0), UPRIGHT:Inverse() * CFrame.new(0, armLength / 2, 0))
		local shoulder = makePart(side .. "Shoulder", Vector3.new(0.62, 0.62, 0.7), look.shirt)
		shoulder.Material = Enum.Material.Fabric
		makeRound(shoulder)
		join(limb, shoulder, UPRIGHT:Inverse() * CFrame.new(0, armLength / 2, 0))
		local hand = makePart(side .. "Hand", Vector3.new(0.32, 0.62, 0.42), look.skin)
		makeRound(hand)
		join(limb, hand, UPRIGHT:Inverse() * CFrame.new(0, -armLength / 2 - 0.2, 0))
		return joint
	end
	local leftShoulder, rightShoulder = arm("Left", -1), arm("Right", 1)

	local function leg(side: string, x: number): Motor6D
		local limb = makePart(side .. "Leg", Vector3.new(2.2, 0.68, 0.68), look.trousers)
		limb.Shape = Enum.PartType.Cylinder
		limb.Material = Enum.Material.Fabric
		local joint = join(root, limb, fromFloor(x, 2.4), UPRIGHT:Inverse() * CFrame.new(0, 1.1, 0))
		local shoe = makePart(side .. "Shoe", Vector3.new(0.6, 0.3, 1.1), BLACK)
		join(limb, shoe, UPRIGHT:Inverse() * CFrame.new(0, -1.15, -0.15))
		return joint
	end
	local leftHip, rightHip = leg("Left", -0.4), leg("Right", 0.4)

	local skull = makePart("Skull", HEAD_SIZE, look.skin)
	makeRound(skull)
	join(head, skull, CFrame.identity)
	local hair = makePart("Hair", Vector3.new(1.16, 1.15, 1.2), look.hair)
	makeRound(hair)
	join(head, hair, CFrame.new(0, 0.24, 0.14))
	local nose = makePart("Nose", Vector3.new(0.17, 0.36, 0.28), look.skin)
	makeRound(nose)
	join(head, nose, onFace(0, -0.08))

	local eyeColor = if has("BlackEyes") then BLACK else Color3.fromRGB(240, 238, 232)
	local lids: { Part } = {}
	for _, side in { "Left", "Right" } do
		local x = if side == "Left" then -0.22 else 0.22
		local face = onFace(x, 0.1)
		local eye = makePart(side .. "Eye", Vector3.new(0.26, 0.17, 0.12), eyeColor)
		makeRound(eye)
		join(head, eye, face)
		local pupil = makePart(side .. "Pupil", Vector3.new(0.11, 0.12, 0.06), BLACK)
		makeRound(pupil)
		if isMonster then
			pupil.Color = Color3.fromRGB(255, 40, 30)
			pupil.Material = Enum.Material.Neon
		end
		join(head, pupil, face * CFrame.new(0, 0, -0.045))
		local lid = makePart(side .. "Lid", Vector3.new(0.3, 0.22, 0.17), look.skin)
		makeRound(lid)
		lid.Transparency = 1
		lid.CanQuery = false
		join(head, lid, face)
		local brow = makePart(side .. "Brow", Vector3.new(0.3, 0.05, 0.08), look.hair)
		join(head, brow, onFace(x, 0.27))
		table.insert(lids, lid)
	end

	-- The mouth is made of three pieces, so that a smile can wrap around.
	local mouthWidth = if has("WideSmile") then 0.8 else look.mouthWidth
	local mouthHeight = if has("WideSmile") then 0.17 else 0.06
	local curl = if has("WideSmile") then math.rad(24) else 0
	local third = mouthWidth / 3
	for index, name in { "MouthLeft", "Mouth", "MouthRight" } do
		local x = (index - 2) * third
		local lift = if index == 2 then 0 else math.sin(curl) * third * 0.6
		local place = onFace(x, -0.34 + lift) * CFrame.Angles(0, 0, (index - 2) * curl)
		join(head, makePart(name, Vector3.new(third * 1.08, mouthHeight, 0.04), Color3.fromRGB(70, 28, 30)), place)
		local teeth =
			makePart(name .. "Teeth", Vector3.new(third, mouthHeight * 0.6, 0.03), Color3.fromRGB(226, 220, 200))
		join(head, teeth, place * CFrame.new(0, 0, if has("WideSmile") then -0.02 else 0.02))
	end

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local mover = Instance.new("AlignPosition")
	mover.Mode = Enum.PositionAlignmentMode.OneAttachment
	mover.Attachment0 = attachment
	mover.MaxForce = math.huge
	mover.Responsiveness = 100
	mover.Position = root.Position
	mover.Parent = root
	local turner = Instance.new("AlignOrientation")
	turner.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turner.Attachment0 = attachment
	turner.MaxTorque = math.huge
	turner.Responsiveness = 20
	turner.CFrame = start.Rotation
	turner.Parent = root

	setAttributes(model)
	CollectionService:AddTag(model, tag)
	model.Parent = Workspace
	-- Otherwise Roblox may let a nearby player's device move it.
	root:SetNetworkOwner(nil)

	local rest = {
		waist = waist.C0,
		neck = neck.C0,
		leftShoulder = leftShoulder.C0,
		rightShoulder = rightShoulder.C0,
		leftHip = leftHip.C0,
		rightHip = rightHip.C0,
	}
	local facing = start.Rotation
	local clock = between(0, 100) -- so that they don't all move together
	local stride = 0
	local moved = 0
	local untilPose = 0
	local untilBlink = between(1, 4)
	local isBlinking = false
	local fallen = 0

	local body = { model = model, position = start.Position, path = {} :: { Vector3 } } :: Body

	function body.turn(_self: Body, direction: Vector3)
		local level = Vector3.new(direction.X, 0, direction.Z)
		if level.Magnitude > 0.01 then
			facing = CFrame.lookAlong(Vector3.zero, level)
			turner.CFrame = facing
		end
	end

	function body.step(self: Body, distance: number): boolean
		local left = distance
		while left > 0 and self.path[1] do
			local offset = self.path[1] - self.position
			self:turn(offset)
			if offset.Magnitude <= left then
				left -= offset.Magnitude
				self.position = self.path[1]
				table.remove(self.path, 1)
			else
				self.position += offset.Unit * left
				left = 0
			end
		end
		moved += distance - left
		mover.Position = self.position + Vector3.new(0, halfHeight, 0)
		return #self.path == 0
	end

	function body.animate(_self: Body, dt: number)
		clock += dt
		untilPose -= dt
		untilBlink -= dt
		local isStill = has("TooStill") and not isMonster

		if untilBlink <= 0 and not isStill then
			isBlinking = not isBlinking
			untilBlink = if isBlinking then 0.13 else between(2, 5)
			for _, lid in lids do
				lid.Transparency = if isBlinking then 0 else 1
			end
		end
		if untilPose > 0 then
			return
		end
		untilPose = POSE_SECONDS

		local swing = 0
		if moved > 0 then
			stride += moved * 0.9
			swing = math.sin(stride) * 0.55
			moved = 0
		end
		local alive = if isStill then 0 else 1
		local breath = math.sin(clock * 1.9) * alive
		local shift = math.sin(clock * 0.6) * alive -- weight from foot to foot
		local glance = math.sin(clock * 0.43) * math.sin(clock * 0.9) * alive
		local reach = if isMonster then 1.2 else 0

		waist.C0 = rest.waist * CFrame.new(0, breath * 0.03, 0) * CFrame.Angles(breath * 0.012, 0, shift * 0.035)
		neck.C0 = rest.neck * CFrame.Angles(breath * 0.02, glance * 0.3, -shift * 0.03)
		leftShoulder.C0 = rest.leftShoulder * CFrame.Angles(reach - swing + breath * 0.03, 0, -0.04 - breath * 0.012)
		rightShoulder.C0 = rest.rightShoulder * CFrame.Angles(reach + swing + breath * 0.03, 0, 0.04 + breath * 0.012)
		leftHip.C0 = rest.leftHip * CFrame.Angles(swing, 0, 0)
		rightHip.C0 = rest.rightHip * CFrame.Angles(-swing, 0, 0)
	end

	function body.fall(self: Body, dt: number): boolean
		if fallen == 0 then
			-- Onto its back, just above the floor.
			turner.CFrame = facing * CFrame.Angles(math.pi / 2, 0, 0)
			mover.Responsiveness = 25
			mover.Position = self.position + Vector3.new(0, 0.6, 0)
		end
		fallen += dt
		local fade = math.clamp((fallen - FALL_SECONDS) / FADE_SECONDS, 0, 1)
		if fade > 0 then
			for _, part in parts do
				part.Transparency = math.max(part.Transparency, fade)
			end
		end
		return fade >= 1
	end

	function body.destroy(self: Body)
		self.model:Destroy()
	end

	return body
end

return Body

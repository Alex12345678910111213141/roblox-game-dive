--!strict
-- What the monster feels like up close: its growl, your heartbeat, and the red
-- edges of the screen. They get stronger as it gets nearer, and strongest when
-- it is after you.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local World = require(Shared:WaitForChild("World"))

local Client = script.Parent.Parent
local Sounds = require(Client.Sounds)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)

local FEEL_DISTANCE = 70
local SLOW_BEAT = 1.2
local FAST_BEAT = 0.45
local GROWL_EVERY = 5

local Monster = {}

local current: Model? = nil
local edges: { Frame } = {}
local warning: TextLabel? = nil

-- Red from one side of the screen, fading out toward the middle.
local function createEdge(parent: Instance, position: UDim2, size: UDim2, rotation: number)
	local edge = make.frame({
		BackgroundColor3 = Theme.Danger,
		BackgroundTransparency = 1,
		Position = position,
		Size = size,
		Parent = parent,
	})
	make.new("UIGradient", {
		Rotation = rotation,
		Transparency = NumberSequence.new(0, 1),
		Parent = edge,
	})
	table.insert(edges, edge)
end

local function buildScreen()
	-- Not made with screen(), because this one runs under the notch and top bar.
	local gui = make.new("ScreenGui", {
		Name = "MonsterEdges",
		DisplayOrder = 5,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		Parent = State.player:WaitForChild("PlayerGui"),
	})
	createEdge(gui, UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), 0)
	createEdge(gui, UDim2.fromScale(0.78, 0), UDim2.fromScale(0.22, 1), 180)
	createEdge(gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.25), 90)
	createEdge(gui, UDim2.fromScale(0, 0.75), UDim2.fromScale(1, 0.25), 270)
	warning = make.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.7),
		Size = UDim2.fromScale(0.6, 0.06),
		Font = Theme.BoldFont,
		TextColor3 = Theme.Danger,
		TextScaled = true,
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = "It's after you. Run!",
		Visible = false,
		Parent = gui,
	})
end

local function setEdges(strength: number)
	for _, edge in edges do
		edge.BackgroundTransparency = 1 - strength
	end
end

local function isHuntingMe(monster: Model): boolean
	return Attributes.Monster.State.get(monster) == "Hunting"
		and Attributes.Monster.TargetUserId.get(monster) == State.player.UserId
end

-- 0 when the monster is far away or gone, up to 1 when it is right here.
local function danger(): number
	local monster = current
	local camera = Workspace.CurrentCamera
	if not monster or not camera or State.phase() ~= "Night" then
		return 0
	end
	if Attributes.Monster.State.get(monster) ~= "Hunting" then
		return 0
	end
	-- From the character, or from the camera while watching a teammate.
	local character = State.player.Character
	local from = if character then character:GetPivot().Position else camera.CFrame.Position
	local distance = (monster:GetPivot().Position - from).Magnitude
	local near = math.clamp(1 - distance / FEEL_DISTANCE, 0, 1)
	-- Being chased is always felt a little, however far away it still is.
	return if isHuntingMe(monster) then 0.35 + near * 0.65 else near * 0.6
end

local function keepGrowling(monster: Model, growl: Sound)
	while true do
		if Attributes.Monster.State.get(monster) == "Hunting" then
			growl:Play()
		end
		task.wait(GROWL_EVERY)
	end
end

function Monster.start()
	buildScreen()

	World.observe("Monster", function(object)
		if not object:IsA("Model") then
			return nil
		end
		current = object
		-- The growl comes from the monster, so players can hear where it is.
		local part = object.PrimaryPart
		local growl = if part then Sounds.create("Growl", part) else nil
		local growling: thread? = nil
		if growl then
			growl.RollOffMaxDistance = 100
			growl.RollOffMinDistance = 8
			growling = task.spawn(keepGrowling, object, growl)
		end
		return function()
			if growling then
				task.cancel(growling)
			end
			if growl then
				growl:Destroy()
			end
			if current == object then
				current = nil
			end
		end
	end)

	local nextBeat = 0
	local beatAt = 0
	every(0.05, function()
		local amount = danger()
		if warning then
			local monster = current
			warning.Visible = monster ~= nil and State.isPlaying() and isHuntingMe(monster)
		end
		if amount <= 0 then
			setEdges(0)
			return
		end
		local now = os.clock()
		if now >= nextBeat then
			beatAt = now
			nextBeat = now + SLOW_BEAT + (FAST_BEAT - SLOW_BEAT) * amount
			Sounds.play("Heartbeat")
		end
		-- Each beat swells and fades, on top of a steady glow.
		local pulse = math.clamp(1 - (now - beatAt) / 0.4, 0, 1)
		setEdges(amount * (0.45 + 0.25 * pulse))
	end)
end

return Monster

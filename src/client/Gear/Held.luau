--!strict
-- Shows the shotgun and the bowl in every working player's hands: in front of
-- the camera for this player, and in front of the body for teammates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))

local Client = script.Parent.Parent
local Models = require(Client.Gear.Models)
local Sounds = require(Client.Sounds)
local State = require(Client.State)

local GUN_IN_VIEW = CFrame.new(0.75, -0.75, -1.3)
local BOWL_IN_VIEW = CFrame.new(-0.85, -0.85, -1.9)
local GUN_ON_BODY = CFrame.new(0.8, 0.2, -1)
local BOWL_ON_BODY = CFrame.new(-0.8, 0, -1.2)

local KICK_SECONDS = 0.35
local PUMP_STARTS = 0.4
local PUMP_SECONDS = 0.45

type Gear = {
	folder: Folder,
	gun: Models.Gun,
	bowl: Models.Bowl,
	shownBowl: string,
	firedAt: number,
	gunAt: CFrame,
}

local Held = {}

local everyone: { [Player]: Gear } = {}

local function create(player: Player): Gear
	local folder = Instance.new("Folder")
	folder.Name = `Held by {player.Name}`
	folder.Parent = Workspace
	return {
		folder = folder,
		gun = Models.gun(folder),
		bowl = Models.bowl(folder),
		shownBowl = "",
		firedAt = -math.huge,
		gunAt = CFrame.identity,
	}
end

local function remove(player: Player)
	local gear = everyone[player]
	if gear then
		gear.folder:Destroy()
		everyone[player] = nil
	end
end

-- Where a player's gear hangs from, or nil if they shouldn't have any.
local function anchorFor(player: Player): CFrame?
	if State.phase() ~= "Night" or Attributes.Player.Status.get(player) ~= "Working" then
		return nil
	end
	if not State.livingHumanoid(player) then
		return nil
	end
	if player == State.player then
		local camera = Workspace.CurrentCamera
		return if camera then camera.CFrame else nil
	end
	local character = player.Character
	return if character then character:GetPivot() else nil
end

-- 0 to 1 and back over the given time, for the kick and the pump.
local function bump(since: number, seconds: number): number
	if since < 0 or since > seconds then
		return 0
	end
	return math.sin(math.pi * since / seconds)
end

-- Where shots come out of this player's gun.
function Held.muzzle(player: Player): Vector3?
	local gear = everyone[player]
	return if gear then (gear.gunAt * gear.gun.muzzle).Position else nil
end

-- Kicks the gun back, then pumps it.
function Held.fire(player: Player)
	local gear = everyone[player]
	if not gear then
		return
	end
	gear.firedAt = os.clock()
	task.delay(PUMP_STARTS, function()
		if everyone[player] == gear then
			Sounds.playAt("Pump", gear.gunAt.Position)
		end
	end)
end

function Held.start()
	Players.PlayerRemoving:Connect(remove)

	RunService:BindToRenderStep("HeldGear", Enum.RenderPriority.Camera.Value + 2, function()
		for _, player in Players:GetPlayers() do
			local anchor = anchorFor(player)
			if not anchor then
				remove(player)
				continue
			end
			local gear = everyone[player]
			if not gear then
				gear = create(player)
				everyone[player] = gear
			end

			local inView = player == State.player
			local since = os.clock() - gear.firedAt
			local kick = bump(since, KICK_SECONDS)
			local gunAt = anchor
				* (if inView then GUN_IN_VIEW else GUN_ON_BODY)
				* CFrame.new(0, 0.05 * kick, 0.35 * kick)
				* CFrame.Angles(math.rad(12) * kick, 0, 0)
			gear.gunAt = gunAt
			gear.gun.place(gunAt, bump(since - PUMP_STARTS, PUMP_SECONDS))
			gear.bowl.place(anchor * (if inView then BOWL_IN_VIEW else BOWL_ON_BODY))

			local bowl = Attributes.Player.Bowl.get(player)
			if bowl ~= gear.shownBowl then
				gear.shownBowl = bowl
				gear.bowl.fill(bowl)
			end
		end
	end)
end

return Held

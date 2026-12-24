--!strict
-- Every sound the client plays. These are placeholders that come with Roblox,
-- so the game has sound before anyone picks real ones. To swap one, replace its
-- id with "rbxassetid://<number>" from the Creator Store.

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

export type SoundInfo = {
	id: string,
	volume: number,
	speed: number, -- 1 is normal; lower is deeper and slower
	distortion: number?, -- 0 to 1, makes it harsh
	reverb: boolean?, -- makes it echo, as in a cold tiled room
}

local PING = "rbxasset://sounds/electronicpingshort.wav"
local CLICK = "rbxasset://sounds/clickfast.wav"
local BASS = "rbxasset://sounds/bass.wav"
local VOICE = "rbxasset://sounds/uuhhh.mp3"
local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local CLANG = "rbxasset://sounds/unsheath.wav"
local THUD = "rbxasset://sounds/action_jump_land.mp3"

-- Some are several sounds played at once, which sounds bigger than any one.
local list: { [string]: { SoundInfo } } = {
	Click = { { id = CLICK, volume = 0.4, speed = 1 } },
	Paid = { { id = PING, volume = 0.4, speed = 1.2 } },
	Refused = { { id = PING, volume = 0.3, speed = 0.5 } },
	Flashlight = { { id = CLICK, volume = 0.5, speed = 0.8 } },
	LightsOut = { { id = BASS, volume = 0.8, speed = 0.5 } },
	LightsBack = { { id = PING, volume = 0.4, speed = 0.8 } },
	Sunrise = { { id = "rbxasset://sounds/victory.wav", volume = 0.5, speed = 1 } },

	Shot = {
		{ id = BOOM, volume = 1, speed = 1.7, distortion = 0.4, reverb = true },
		{ id = THUD, volume = 1, speed = 0.7 },
	},
	Pump = { { id = CLANG, volume = 0.4, speed = 1.6 } },
	NoShells = { { id = CLICK, volume = 0.8, speed = 0.6 } },

	Knock = { { id = THUD, volume = 1.2, speed = 0.9, reverb = true } },
	DoorHit = {
		{ id = BOOM, volume = 0.8, speed = 0.8, distortion = 0.3, reverb = true },
		{ id = CLANG, volume = 0.6, speed = 0.4, reverb = true },
	},
	Creak = { { id = CLANG, volume = 0.5, speed = 0.18, reverb = true } },

	Heartbeat = { { id = BASS, volume = 0.7, speed = 0.8 } },
	Growl = { { id = VOICE, volume = 1, speed = 0.35, distortion = 0.5 } },
	Drone = { { id = BASS, volume = 0.9, speed = 0.25, reverb = true } },
	Crash = {
		{ id = CLANG, volume = 1.4, speed = 0.7, distortion = 0.3, reverb = true },
		{ id = "rbxasset://sounds/collide.wav", volume = 1.4, speed = 0.6, reverb = true },
	},
	Scream = {
		{ id = VOICE, volume = 2, speed = 2.1, distortion = 0.85 },
		{ id = VOICE, volume = 2, speed = 0.6, distortion = 0.7 },
		{ id = BOOM, volume = 1, speed = 1.1, distortion = 0.5 },
	},
}

local Sounds = {}

local function create(name: string, parent: Instance): { Sound }
	local infos = list[name]
	assert(infos, `Unknown sound "{name}"`)
	local sounds = {}
	for _, info in infos do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = info.id
		sound.Volume = info.volume
		sound.PlaybackSpeed = info.speed
		sound.RollOffMinDistance = 10
		sound.RollOffMaxDistance = 120
		if info.distortion then
			local distortion = Instance.new("DistortionSoundEffect")
			distortion.Level = info.distortion
			distortion.Parent = sound
		end
		if info.reverb then
			local reverb = Instance.new("ReverbSoundEffect")
			reverb.DecayTime = 2.5
			reverb.WetLevel = -4
			reverb.Parent = sound
		end
		sound.Parent = parent
		table.insert(sounds, sound)
	end
	return sounds
end

local loaded: { [string]: { Sound } } = {}

-- Plays a sound that isn't coming from anywhere in the kitchen.
function Sounds.play(name: string)
	local sounds = loaded[name]
	if not sounds then
		sounds = create(name, SoundService)
		loaded[name] = sounds
	end
	for _, sound in sounds do
		SoundService:PlayLocalSound(sound)
	end
end

-- Plays a sound from a spot in the world, so players can tell where it is.
function Sounds.playAt(name: string, position: Vector3)
	local part = Instance.new("Part")
	part.Name = "SoundSpot"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	part.Parent = Workspace
	for _, sound in create(name, part) do
		sound:Play()
	end
	Debris:AddItem(part, 8)
end

return Sounds

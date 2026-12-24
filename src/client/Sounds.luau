--!strict
-- Every sound the client plays. These are placeholders that come with Roblox,
-- so the game has sound before anyone picks real ones. To swap one, replace its
-- id with "rbxassetid://<number>" from the Creator Store.

local SoundService = game:GetService("SoundService")

export type SoundInfo = {
	id: string,
	volume: number,
	speed: number, -- 1 is normal; lower is deeper and slower
}

local list = {
	Click = { id = "rbxasset://sounds/clickfast.wav", volume = 0.4, speed = 1 },
	Paid = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.4, speed = 1.2 },
	Refused = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.3, speed = 0.5 },
	Flashlight = { id = "rbxasset://sounds/clickfast.wav", volume = 0.5, speed = 0.8 },
	LightsOut = { id = "rbxasset://sounds/bass.wav", volume = 0.8, speed = 0.5 },
	LightsBack = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.4, speed = 0.8 },
	Heartbeat = { id = "rbxasset://sounds/bass.wav", volume = 0.7, speed = 0.8 },
	Growl = { id = "rbxasset://sounds/uuhhh.mp3", volume = 1, speed = 0.35 },
	Caught = { id = "rbxasset://sounds/uuhhh.mp3", volume = 2, speed = 0.5 },
	Sunrise = { id = "rbxasset://sounds/victory.wav", volume = 0.5, speed = 1 },
} :: { [string]: SoundInfo }

local Sounds = {}

function Sounds.create(name: string, parent: Instance): Sound
	local info = list[name]
	assert(info, `Unknown sound "{name}"`)
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = info.id
	sound.Volume = info.volume
	sound.PlaybackSpeed = info.speed
	sound.Parent = parent
	return sound
end

local loaded: { [string]: Sound } = {}

-- Plays a sound that isn't coming from anywhere in the store.
function Sounds.play(name: string)
	local sound = loaded[name]
	if not sound then
		sound = Sounds.create(name, SoundService)
		loaded[name] = sound
	end
	SoundService:PlayLocalSound(sound)
end

return Sounds

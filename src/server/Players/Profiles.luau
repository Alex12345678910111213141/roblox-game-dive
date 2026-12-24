--!strict
-- Loads and saves each player's money and upgrades.
--
-- The live values are the player's attributes. Only the server can change
-- those for everyone, so they are safe to save from.
--
-- A save belongs to one visit at a time. While a player is here, their save is
-- marked with this visit's id. Another server has to wait for that mark to be
-- removed, or to go stale if this server crashed, so an old copy can never
-- overwrite a newer one.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Attributes = require(ReplicatedStorage.Shared.Attributes)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)

local Stats = require(script.Parent.Stats)

-- Testing in Studio must not touch real players' saves.
local STORE_NAME = if RunService:IsStudio() then "Players_Studio" else "Players"
local ATTEMPTS = 4
local AUTOSAVE_SECONDS = 60
-- Longer than two autosaves, so a busy server never looks crashed.
local STALE_SECONDS = 150
local WAIT_FOR_OTHER_VISIT = 5
local CLOSE_SECONDS = 25 -- Roblox allows 30

type Save = {
	money: number?,
	upgrades: { [string]: number }?,
	visit: { id: string, at: number }?,
}

type Profile = {
	visitId: string,
	-- True while this visit owns the save. Nothing is written otherwise.
	owned: boolean,
	-- False when Studio has no data store: the game works, but nothing is kept.
	stored: boolean,
	left: boolean,
	-- Money earned before the save arrived.
	earnedEarly: number,
}

local Profiles = {}

local profiles: { [Player]: Profile } = {}
local savesRunning = 0

local store: GlobalDataStore? = nil
do
	-- This fails in a Studio place that was never published.
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn(`[Profiles] No data store: {result}`)
	end
end

local function key(player: Player): string
	return `player_{player.UserId}`
end

-- Changes a save, trying again if Roblox has a problem. `change` may run more
-- than once. Returning nil from it leaves the save as it was.
local function update(player: Player, change: (Save) -> Save?): boolean
	local target = store
	if not target then
		return false
	end
	for attempt = 1, ATTEMPTS do
		local ok, problem = pcall(function()
			target:UpdateAsync(key(player), function(old: any)
				return change(if type(old) == "table" then old else {})
			end)
		end)
		if ok then
			return true
		end
		warn(`[Profiles] Save data problem for {player.UserId}, attempt {attempt}: {problem}`)
		if attempt < ATTEMPTS then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return false
end

-- Saved data should always be right, but a bad number would spread everywhere.
local function wholeNumber(value: unknown, highest: number): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, highest)
end

local function show(player: Player, profile: Profile, save: Save)
	local levels: { [string]: number } = if type(save.upgrades) == "table" then save.upgrades else {}
	for _, upgrade in Upgrades.list do
		Attributes.UpgradeLevel[upgrade.id].set(player, wholeNumber(levels[upgrade.id], #upgrade.prices))
	end
	Attributes.Player.Money.set(player, wholeNumber(save.money, 2 ^ 53) + profile.earnedEarly)
	Stats.apply(player)
	Attributes.Player.SaveStatus.set(player, "Ready")
end

-- Writes the current values. With `leaving`, also gives up the save so the
-- player's next server can use it straight away.
local function write(player: Player, profile: Profile, leaving: boolean)
	if not profile.owned or not profile.stored then
		return
	end
	local money = Attributes.Player.Money.get(player)
	local levels = {}
	for _, upgrade in Upgrades.list do
		levels[upgrade.id] = Attributes.UpgradeLevel[upgrade.id].get(player)
	end

	savesRunning += 1
	local lost = false
	update(player, function(save: Save): Save?
		lost = not save.visit or save.visit.id ~= profile.visitId
		if lost then
			return nil
		end
		save.money = money
		-- Keep levels of upgrades this version of the game doesn't know.
		local upgrades = save.upgrades or {}
		for id, level in levels do
			upgrades[id] = level
		end
		save.upgrades = upgrades
		save.visit = if leaving then nil else { id = profile.visitId, at = os.time() }
		return save
	end)
	savesRunning -= 1

	if lost and not profile.left then
		-- Another server took over, so what we have here is out of date.
		profile.owned = false
		Attributes.Player.SaveStatus.set(player, "Failed")
	end
end

-- Yields until the save has loaded or failed.
function Profiles.load(player: Player)
	local profile: Profile = {
		visitId = HttpService:GenerateGUID(false),
		owned = false,
		stored = true,
		left = false,
		earnedEarly = 0,
	}
	profiles[player] = profile

	while not profile.left do
		local loaded: Save? = nil
		local reached = update(player, function(save: Save): Save?
			loaded = nil
			local visit = save.visit
			if visit and visit.id ~= profile.visitId and os.time() - visit.at < STALE_SECONDS then
				return nil
			end
			save.visit = { id = profile.visitId, at = os.time() }
			loaded = save
			return save
		end)

		if loaded and reached then
			profile.owned = true
			if profile.left then
				-- They left while it loaded. Hand it back unchanged.
				update(player, function(save: Save): Save?
					if not save.visit or save.visit.id ~= profile.visitId then
						return nil
					end
					save.visit = nil
					return save
				end)
			else
				show(player, profile, loaded)
			end
			return
		elseif not reached then
			if profile.left then
				return
			end
			if RunService:IsStudio() then
				-- So the shop can be tried without setting up saving.
				warn("[Profiles] Saving is off in Studio. Money and upgrades will be gone when you stop.")
				profile.owned = true
				profile.stored = false
				show(player, profile, {})
			else
				Attributes.Player.SaveStatus.set(player, "Failed")
			end
			return
		end
		-- The player's last server hasn't finished saving yet.
		task.wait(WAIT_FOR_OTHER_VISIT)
	end
end

function Profiles.save(player: Player)
	local profile = profiles[player]
	if profile then
		write(player, profile, false)
	end
end

-- Call when a player leaves. Yields until their data is saved.
function Profiles.unload(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	profiles[player] = nil
	profile.left = true
	write(player, profile, true)
end

function Profiles.addMoney(player: Player, amount: number)
	local profile = profiles[player]
	if profile and Attributes.Player.SaveStatus.get(player) == "Loading" then
		profile.earnedEarly += amount
	end
	Attributes.Player.Money.set(player, Attributes.Player.Money.get(player) + amount)
end

function Profiles.start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in table.clone(profiles) do
				task.spawn(Profiles.save, player)
			end
		end
	end)

	game:BindToClose(function()
		for _, player in PlayersService:GetPlayers() do
			task.spawn(Profiles.unload, player)
		end
		local deadline = os.clock() + CLOSE_SECONDS
		while savesRunning > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
end

return Profiles

--!strict
-- Help with finding and using things: the button prompts only show while you
-- are working, and the power box glows through walls when it needs a reset.

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared:WaitForChild("Attributes"))
local World = require(Shared:WaitForChild("World"))

local Client = script.Parent.Parent
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)

local StoreGuides = {}

local glows: { [Instance]: Highlight } = {}

function StoreGuides.start()
	World.observe("PowerBox", function(object)
		local glow: Highlight = make.new("Highlight", {
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
			FillColor = Theme.Main,
			FillTransparency = 0.6,
			OutlineColor = Theme.Main,
			Enabled = false,
			Parent = object,
		})
		glows[object] = glow
		return function()
			glows[object] = nil
			glow:Destroy()
		end
	end)

	every(0.2, function()
		local playing = State.isPlaying()
		ProximityPromptService.Enabled = playing
		for _, glow in glows do
			glow.Enabled = playing and not Attributes.Game.LightsOn.get(Workspace)
		end
	end)
end

return StoreGuides

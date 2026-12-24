--!strict
-- Shakes the camera for scares and shots.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local STRONGEST = 1
local FADE_PER_SECOND = 1.8
local MOST_DEGREES = 4

local Shake = {}

local strength = 0
local applied = CFrame.identity

-- From 0 to 1. Does nothing for players who asked their device for less motion.
function Shake.add(amount: number)
	if not GuiService.ReducedMotionEnabled then
		strength = math.min(STRONGEST, strength + amount)
	end
end

function Shake.start()
	-- Roblox's camera works from where it was last frame, so take the old shake
	-- off before it runs and put a new one on after. Otherwise the view drifts.
	RunService:BindToRenderStep("UndoShake", Enum.RenderPriority.Camera.Value - 1, function()
		local camera = Workspace.CurrentCamera
		if camera and applied ~= CFrame.identity then
			camera.CFrame *= applied:Inverse()
			applied = CFrame.identity
		end
	end)
	RunService:BindToRenderStep("Shake", Enum.RenderPriority.Camera.Value + 1, function(delta: number)
		local camera = Workspace.CurrentCamera
		if strength <= 0 or not camera then
			return
		end
		strength = math.max(0, strength - FADE_PER_SECOND * delta)
		local size = math.rad(MOST_DEGREES) * strength * strength
		local function wobble(seed: number): number
			return math.noise(os.clock() * 18, seed) * 2 * size
		end
		applied = CFrame.Angles(wobble(1), wobble(2), wobble(3))
		camera.CFrame *= applied
	end)
end

return Shake

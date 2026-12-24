--!strict
-- Creates a full-screen layer to put interface pieces on.
--
-- Pieces are laid out in pixels for a screen of the design size, and the whole
-- layer shrinks or grows to fit the real one, from a phone to a TV.

local Players = game:GetService("Players")

local make = require(script.Parent.make)

export type Options = {
	name: string,
	-- Higher layers draw on top.
	order: number,
	design: Vector2,
	minScale: number?,
	maxScale: number?,
}

local function screen(options: Options): (ScreenGui, Frame)
	local gui: ScreenGui = make.new("ScreenGui", {
		Name = options.name,
		DisplayOrder = options.order,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local root = make.frame({ Name = "Root", Size = UDim2.fromScale(1, 1), Parent = gui })
	local uiScale: UIScale = make.new("UIScale", { Parent = root })

	local function fit()
		local size = gui.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local wanted = math.min(size.X / options.design.X, size.Y / options.design.Y)
		local scale = math.clamp(wanted, options.minScale or 0.3, options.maxScale or 1.5)
		uiScale.Scale = scale
		-- UIScale also shrinks the root, so make it bigger by the same amount.
		root.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fit()
	return gui, root
end

return screen

--!strict
-- A round button near Roblox's jump button, for players on touch screens. Only
-- shows during the shift.

local Client = script.Parent.Parent
local Controls = require(Client.Controls)
local State = require(Client.State)
local Theme = require(Client.Ui.Theme)
local every = require(Client.every)
local make = require(Client.Ui.make)
local screen = require(Client.Ui.screen)

export type Options = {
	text: string,
	-- Above the jump button, or to the left of it.
	place: "Above" | "Left",
	-- Drawn in the bright color while this is true.
	isLit: () -> boolean,
}

-- Real pixels from the bottom right corner, to fit around the jump button,
-- which Roblox makes bigger on tablets.
local PHONE = { size = 66, Above = Vector2.new(28, 104), Left = Vector2.new(112, 24) }
local TABLET = { size = 100, Above = Vector2.new(60, 226), Left = Vector2.new(190, 96) }

local function touchButton(options: Options, onPress: () -> ())
	-- A design size of 1 by 1 with both limits at 1 means real pixels.
	local _, root = screen({
		name = `{options.text}Button`,
		order = 11,
		design = Vector2.new(1, 1),
		minScale = 1,
		maxScale = 1,
	})
	local button = make.button({
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 0.25,
		TextSize = 15,
		Text = options.text,
		Visible = false,
		Parent = root,
	}, onPress)
	every(0.1, function()
		button.Visible = Controls.usingTouch() and State.isPlaying()
		local screenSize = root.AbsoluteSize
		local layout = if math.min(screenSize.X, screenSize.Y) <= 500 then PHONE else TABLET
		local corner = if options.place == "Above" then layout.Above else layout.Left
		button.Size = UDim2.fromOffset(layout.size, layout.size)
		button.Position = UDim2.new(1, -corner.X, 1, -corner.Y)
		local lit = options.isLit()
		button.BackgroundColor3 = if lit then Theme.Main else Theme.Raised
		button.TextColor3 = if lit then Theme.DarkText else Theme.Text
	end)
end

return touchButton

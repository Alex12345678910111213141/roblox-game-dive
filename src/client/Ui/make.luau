--!strict
-- Short ways to build interface pieces in code.

local Theme = require(script.Parent.Theme)

type Props = { [string]: any }

local make = {}

local function build(className: string, defaults: Props, props: Props): any
	local object: any = Instance.new(className :: any)
	for name, value in defaults do
		if props[name] == nil then
			object[name] = value
		end
	end
	-- Parent goes last, so the piece appears complete.
	for name, value in props do
		if name ~= "Parent" then
			object[name] = value
		end
	end
	object.Parent = props.Parent
	return object
end

function make.new(className: string, props: Props): any
	return build(className, {}, props)
end

function make.frame(props: Props): Frame
	return build("Frame", { BorderSizePixel = 0, BackgroundTransparency = 1 }, props)
end

function make.corner(parent: Instance, radius: number)
	build("UICorner", {}, { CornerRadius = UDim.new(0, radius), Parent = parent })
end

-- A rounded dark box to put things in.
function make.panel(props: Props): Frame
	local panel: Frame = build("Frame", {
		BorderSizePixel = 0,
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
	}, props)
	make.corner(panel, 12)
	build("UIStroke", {}, { Color = Theme.Outline, Transparency = 0.4, Parent = panel })
	return panel
end

function make.label(props: Props): TextLabel
	return build("TextLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = Theme.Font,
		TextColor3 = Theme.Text,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}, props)
end

-- onPress runs for a click, a tap or the gamepad's A button.
function make.button(props: Props, onPress: () -> ()): TextButton
	local button: TextButton = build("TextButton", {
		BorderSizePixel = 0,
		BackgroundColor3 = Theme.Main,
		Font = Theme.BoldFont,
		TextColor3 = Theme.DarkText,
		TextSize = 20,
		Text = "",
	}, props)
	make.corner(button, 10)
	button.Activated:Connect(function()
		onPress()
	end)
	return button
end

-- A bar that fills from the left. Set the size of the result to fill it:
-- fill.Size = UDim2.fromScale(0.5, 1) is half full.
function make.bar(props: Props): Frame
	local back: Frame = build("Frame", { BorderSizePixel = 0, BackgroundColor3 = Theme.Off }, props)
	make.corner(back, 5)
	local fill: Frame = build("Frame", {}, {
		Name = "Fill",
		BorderSizePixel = 0,
		BackgroundColor3 = Theme.Good,
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	make.corner(fill, 5)
	return fill
end

-- Stacks everything in the parent from top to bottom.
function make.list(parent: Instance, gap: number, align: Enum.HorizontalAlignment?): UIListLayout
	return build("UIListLayout", {}, {
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
		Parent = parent,
	})
end

return make

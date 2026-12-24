--!strict
-- What gives an anomaly away, in words players can be shown: on a poster, in a
-- how-to-play screen, or after a mistake.
--
-- This list is no secret. Which visitor has which tell is: the server just
-- builds the visitor's body that way, and never labels it.

local Types = require(script.Parent.Types)

export type Tell = {
	id: Types.TellId,
	title: string,
	hint: string,
}

local list: { Tell } = {
	{ id = "BlackEyes", title = "Black eyes", hint = "People have whites in their eyes." },
	{ id = "WideSmile", title = "Too wide a smile", hint = "Nobody is that happy at 3 AM." },
	{ id = "LongArms", title = "Long arms", hint = "Hands shouldn't hang past the knees." },
	{ id = "BentNeck", title = "Bent neck", hint = "Heads don't rest at that angle." },
	{ id = "TooStill", title = "Too still", hint = "People breathe, blink and shift their feet." },
}

return list

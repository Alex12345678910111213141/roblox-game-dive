--!strict
-- The full list of messages between the client and the server.
-- Agree on an entry here BEFORE front end and back end build against it.
--
--   from:        who sends it, "client" or "server"
--   description: what it means, and what each argument is
--   check:       required when from = "client". Returns true only if the
--                arguments have the right types. Players can send anything, so
--                messages that fail are dropped before any server code runs.

export type Message = {
	from: "client" | "server",
	description: string,
	check: ((...unknown) -> boolean)?,
}

local Messages: { [string]: Message } = {
	ClientReady = {
		from = "client",
		description = "The player's scripts have loaded. No arguments.",
		check = function(...: unknown): boolean
			return select("#", ...) == 0
		end,
	},
	Welcome = {
		from = "server",
		description = "Reply to ClientReady. text: string",
	},
}

return Messages

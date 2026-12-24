--!strict
-- Runs a function now, and again every so many seconds.
--
-- Screens redraw this way from the current values. They then can't get stuck
-- on something old, whatever order the server's updates arrive in.

local function every(seconds: number, run: () -> ())
	task.spawn(function()
		while true do
			-- In its own thread, so one error doesn't stop later runs.
			task.spawn(run)
			task.wait(seconds)
		end
	end)
end

return every

--!strict
-- First person during the shift, so faces at the door are seen up close.
-- Third person the rest of the time, with the mouse free for menus.

local Client = script.Parent.Parent
local State = require(Client.State)
local every = require(Client.every)

local THIRD_PERSON_DISTANCE = 8

local FirstPerson = {}

function FirstPerson.start()
	local player = State.player
	every(0.1, function()
		if State.isPlaying() then
			player.CameraMinZoomDistance = 0.5
			player.CameraMode = Enum.CameraMode.LockFirstPerson
		else
			player.CameraMode = Enum.CameraMode.Classic
			-- Without this, the camera would stay zoomed all the way in.
			player.CameraMinZoomDistance = THIRD_PERSON_DISTANCE
		end
	end)
end

return FirstPerson

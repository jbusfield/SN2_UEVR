-- Physical Driving 2: the TadPole's yoke is a libs/mechanisms Steering entry, set up in the Mechanisms Dev Config (class
-- BP_Tadpole_C, type Steering). This is the game's side of it: the libs/mechanisms game adapter's steering table.
--
-- How the TadPole steers (measured 2026-12-06):
-- - While piloting, the pawn is the TadPole (BP_Tadpole_C, which has BPC_PowerCell); the pilot's body is pawn.Pilot.
-- - The TadPole's rotation follows the controller's ControlRotation, which the right stick turns (X yaw, Y pitch) as a rate; the
--   game eases the TadPole after it. The left stick moves it (up/down ascends and descends).
-- - The yoke is part of the TadPole's mesh (CharacterMesh0): steeringColumn_pivot, steeringColumn_1..3, steeringWheel and per side
--   steeringWheel_base/armslide/arm/handle/trigger_l/r. The game's control rig poses it from the TadPole's turn rate
--   (ActorRotationDelta), not from the stick. The steeringWheel bone's X axis runs along the column; the handles are 37 cm apart
--   along the TadPole's right axis.
--
-- Its entry's settings: Hand Spots On the Mesh with spots on steeringWheel_handle_l/r (so the hands ride the game's yoke), Turn
-- Moves Right Stick Left/Right, Pitch Moves Right Stick Up/Down, Column Direction Socket X Axis on steeringWheel.
-- While the yoke is held, the player's own right stick up/down moves the TadPole up and down (see steering.onInput below).
--
-- Usage (main.lua): mechanisms.setGameAdapter(tadpole.getGameAdapter()) before mechanisms.init(); tadpole.setEnabled(value) from
-- the Physical Driving 2 checkbox.

local uevrUtils = require("libs/uevr_utils")
local ui = require("libs/ui")
local GRIP_PRIORITY = require("helpers/grip_priority")

local M = {}

-- The config's Physical Driving 2.
local enabled = false

-- The TadPole the player pilots, or nil.
local function getDrivenTadpole()
	local player = uevrUtils.getValid(pawn)
	if player == nil or player.BPC_PowerCell == nil then return nil end
	return player
end

-- The player pilots this TadPole now, with Physical Driving 2 on.
local function isDriving(actor)
	if not enabled or actor == nil then return false end
	local tadpole = getDrivenTadpole()
	return tadpole ~= nil and tadpole:get_address() == actor:get_address()
end

-- While a hand holds the yoke, the right stick's up/down moves the TadPole up and down (the game's RB rises, LB sinks).
-- libs/mechanisms calls steering.onInput every input frame the yoke is held (post-input, priority -100), before
-- it sets the yoke's pitch on the right stick, so the stick read there is still the player's. The button is pressed later in that
-- frame (VERTICAL_PRIORITY), after libs/grip hides the yoke hands' grip buttons from the game (post-input, priority -150).
local VERTICAL_DEADZONE = 22000 -- as main.lua's swim up/down
local VERTICAL_PRIORITY = -200
local verticalButton = nil -- this frame's button for up/down, or nil

local steering = {
	isAvailable = isDriving,
	-- Not in menus and interactive UI, cutscenes or pause.
	isAllowed = function()
		return enabled and ui.isRemapDisabled() ~= true and not uevrUtils.isInCutscene() and not uevrUtils.isGamePaused()
	end,
	gripPriority = GRIP_PRIORITY.YOKE,
	onInput = function(actor, state)
		local stickY = state.Gamepad.sThumbRY
		if stickY > VERTICAL_DEADZONE then
			verticalButton = XINPUT_GAMEPAD_RIGHT_SHOULDER
		elseif stickY < -VERTICAL_DEADZONE then
			verticalButton = XINPUT_GAMEPAD_LEFT_SHOULDER
		end
	end,
}

uevrUtils.registerOnPostInputGetStateCallback(function(retval, user_index, state)
	if verticalButton == nil then return end
	uevrUtils.pressButton(state, verticalButton)
	verticalButton = nil
end, VERTICAL_PRIORITY)

function M.getGameAdapter()
	return {
		steering = steering,
		-- The Mechanisms Dev Config's "In front of you": the TadPole the player pilots (to add its entry).
		getCurrent = function() return getDrivenTadpole() end,
	}
end

function M.setEnabled(value)
	enabled = value == true
end

return M

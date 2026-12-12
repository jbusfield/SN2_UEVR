--[[
	Shows a dot at the game's mouse cursor inside the UI, so the cursor is visible in VR.

	The game cursor is an OS cursor drawn only on the flat window. This draws a small image on a viewport widget,
	which UEVR shows on its UI layer, at the same position. It is shown while libs/mouse drives the cursor
	(the ui "controllerMouse" state is on) and the game shows its cursor.

	Usage:
		local vrCursor = require('helpers/vr_cursor')
		vrCursor.setEnabled(true)
]]--

local uevrUtils = require('libs/uevr_utils')
local widgetModule = require('libs/widget')

local M = {}

-- The game's own cursor. It is a hardware cursor (UserInterfaceSettings.HardwareCursors, EMouseCursor::Default),
-- shipped as a raw .png in the pak, so it has no Texture2D asset; widget.lua loads it from the pak by its /Game/ path.
-- The hotspot is the game's HardwareCursors HotSpot value, as a fraction of the image.
local GAME_CURSOR_PATH = "/Game/UI/UI_Assets/UI_texture_MouseCursor/"
local GAME_CURSOR_FILE = "T_UI_DefaultCursor_32x32.png"
local GAME_CURSOR_HOTSPOT = {0.21875, 0.1875}
local CURSOR_SIZE = 32 -- slate units, the image's own size
-- Used when the game's cursor image cannot be loaded
local DOT_SIZE = 14 -- slate units
local DOT_COLOR = "#FFD000FF"
local DOT_HOTSPOT = {0.5, 0.5}
local Z_ORDER = 10000 -- above game menus
local HOST_RETRY_SECONDS = 2.0
local VISIBILITY_HIT_TEST_INVISIBLE = 3 -- ESlateVisibility: drawn, but never takes the mouse from the buttons under it

local enabled = true
---@type table?
local host = nil -- a widgetModule.UserWidget
---@type table?
local dot = nil
local hotspot = DOT_HOTSPOT
local shown = false
local lastX, lastY = nil, nil
local nextHostAttempt = 0

local function removeCursor()
	if dot ~= nil then dot:remove() end
	dot = nil
	-- remove() is safe after widgetModule.destroyAll has already removed the host
	if host ~= nil then host:remove() end
	host = nil
	shown = false
	lastX, lastY = nil, nil
end

local function ensureCursor()
	if host ~= nil and host:isLive() and dot ~= nil then return true end
	removeCursor()
	if os.clock() < nextHostAttempt then return false end
	nextHostAttempt = os.clock() + HOST_RETRY_SECONDS
	-- the host borrows a game widget class, so keep ui from treating it as that game widget
	host = widgetModule.UserWidget.new({ zOrder = Z_ORDER, visibility = VISIBILITY_HIT_TEST_INVISIBLE, ignoreInUI = true })
	if host == nil then return false end
	dot = widgetModule.Image.new(CURSOR_SIZE)
	if dot:setTexture(GAME_CURSOR_FILE, GAME_CURSOR_PATH) then
		hotspot = GAME_CURSOR_HOTSPOT
	else
		uevr.params.functions.log_error("[vr_cursor] Could not load the game cursor image; using a dot")
		dot = widgetModule.Image.new(DOT_SIZE)
		dot:setColor(DOT_COLOR)
		hotspot = DOT_HOTSPOT
	end
	if not dot:addToWidget(host) then
		removeCursor()
		return false
	end
	dot:setVisible(false)
	return true
end

local function setShown(value)
	if shown == value then return end
	shown = value
	if dot ~= nil then dot:setVisible(value) end
end

local function shouldShow()
	if not enabled then return false end
	if uevrUtils.executeUEVRCallbacksWithPriorityResult("is_controller_mouse_enabled") ~= true then return false end
	local pc = uevr.api:get_player_controller(0)
	return pc ~= nil and pc.bShowMouseCursor == true
end

function M.setEnabled(value)
	enabled = value == true
	if not enabled then setShown(false) end
end

uevr.sdk.callbacks.on_pre_engine_tick(function(engine, delta)
	if not shouldShow() then
		setShown(false)
		return
	end
	if WidgetLayoutLibrary == nil or not ensureCursor() or dot == nil then return end
	-- Viewport slate units (pixels / DPI scale), the canvas units of a full-screen viewport widget
	local pos = WidgetLayoutLibrary:GetMousePositionOnViewport(uevrUtils.get_world())
	if pos == nil then return end
	if pos.X ~= lastX or pos.Y ~= lastY then
		lastX, lastY = pos.X, pos.Y
		dot:setLayout({
			align = widgetModule.Image.ALIGN.TOP_LEFT,
			alignment = uevrUtils.vector2D(hotspot[1], hotspot[2]),
			position = uevrUtils.vector2D(pos.X, pos.Y),
			zOrder = Z_ORDER,
		})
	end
	setShown(true)
end)

-- widget.lua removes its images before a level change; drop the host with them and rebuild on demand
uevrUtils.registerPreLevelChangeCallback(function()
	removeCursor()
	nextHostAttempt = 0
end)

uevr.params.sdk.callbacks.on_script_reset(function()
	removeCursor()
end)

return M

--[[
Steering's settings panel in the Mechanisms Dev Config (libs/config/mechanisms_config_dev), for libs/mechanisms/steering. Developer
mode only: libs/config/mechanisms_config_dev loads it and calls new(ui) once.

    new(ui) -> panel    panel: {getWidgets(), refresh(ctx), registerHandlers(helpers)} (see mechanisms_config_dev's Type settings)
        ui: what the config gives its panels: mechanisms (libs/mechanisms), widgetPrefix, refresh(), ...
]]

local configui = require("libs/configui")
local uevrUtils = require("libs/uevr_utils")

local M = {}

function M.new(ui)
	local mechanismsModule, widgetPrefix = ui.mechanisms, ui.widgetPrefix

	-- Saved Steering settings apply on the next grip.
	local PREFIX = widgetPrefix .. "steering_"
	local AXIS_LABELS = {"Headset Forward (level)", "Headset To Socket", "Socket X Axis", "Socket Y Axis", "Socket Z Axis"}
	local PITCH_MODE_LABELS = {"Direct", "Joystick"} -- mechanisms.SteerPitchMode's order
	-- Input IDs in the order offered.
	local inputIDs = {}
	local function getInputLabels()
		local labels = {}
		inputIDs = {}
		for i, item in ipairs(mechanismsModule.getSteeringInputs()) do inputIDs[i], labels[i] = item.id, item.label end
		return labels
	end
	local function indexOfInput(id)
		for i, inputID in ipairs(inputIDs) do
			if inputID == id then return i end
		end
		return 1
	end

	-- Socket: "(the component itself)" (""), then the sockets and bones of the Hand Spots On component on the thing in front of
	-- you (the entry's actor, else its nearest), sorted. Unreal gives them as a TArray (GetAllSocketNames), read through the
	-- uevr_utils plugin bridge (uevrUtils.getSocketNames). Read as the panel refreshes, and again only once that component changes.
	-- A saved name not on it is kept and listed as not found.
	local SOCKET_COMPONENT_LABEL = "(the component itself)"
	local socketIDs = {""}
	local socketsOf = {address = nil, names = {}}
	local function getSocketNames(ctx)
		local mechanism = ctx.mechanism
		if mechanism == nil then return {} end
		local component = mechanism:getAccessoryComponent(mechanism:getEditorActor(ctx.variation))
		if component == nil then return {} end
		local address = component:get_address()
		if socketsOf.address ~= address then
			local names = {}
			uevrUtils.getSocketNames(component, function(list)
				for _, name in ipairs(list or {}) do
					local text = (tostring(name):gsub("%z", ""))
					if text ~= "" and text ~= "None" then names[#names + 1] = text end
				end
			end)
			table.sort(names)
			-- An empty read (the bridge not ready) is tried again on the next refresh.
			if #names > 0 then socketsOf.address = address end
			socketsOf.names = names
		end
		return socketsOf.names
	end
	local function refreshSocketChoices(ctx, saved)
		local labels, current = {SOCKET_COMPONENT_LABEL}, 1
		socketIDs = {""}
		for _, name in ipairs(getSocketNames(ctx)) do
			socketIDs[#socketIDs + 1], labels[#labels + 1] = name, name
			if name == saved then current = #socketIDs end
		end
		if current == 1 and saved ~= "" then
			socketIDs[#socketIDs + 1], labels[#labels + 1] = saved, saved .. " (not found nearby)"
			current = #socketIDs
		end
		configui.setSelections(PREFIX .. "steerSocket", labels)
		configui.setValue(PREFIX .. "steerSocket", current, true)
	end

	local panel = {
		getWidgets = function()
			local inputLabels = getInputLabels()
			return {
				{widgetType = "begin_group", id = PREFIX .. "settings_group", isHidden = false},
					{widgetType = "drag_float", id = PREFIX .. "contactDistance", label = "Reach (cm)", speed = 0.5, range = {1, 1000}, initialValue = 14.5},
					{widgetType = "text", label = "Turn (twist about the column)"},
					{widgetType = "indent", width = 20},
						{widgetType = "combo", id = PREFIX .. "steerInput", label = "Turn Moves", selections = inputLabels, initialValue = 5},
						{widgetType = "begin_group", id = PREFIX .. "turn_group", isHidden = false},
							{widgetType = "drag_float", id = PREFIX .. "steerRange", label = "Full Lock (hand degrees)", speed = 0.5, range = {1, 360}, initialValue = 45},
							{widgetType = "drag_float", id = PREFIX .. "steerDeadzone", label = "Deadzone (hand degrees)", speed = 0.1, range = {0, 45}, initialValue = 2},
							{widgetType = "checkbox", id = PREFIX .. "steerReverse", label = "Reverse", initialValue = false},
							{widgetType = "begin_group", id = PREFIX .. "turn_stick_group", isHidden = false},
								{widgetType = "drag_float", id = PREFIX .. "steerStickFloor", label = "Game Ignores Stick Below (0 to 0.95)", speed = 0.005, range = {0, 0.95}, initialValue = 0.25},
							{widgetType = "end_group"},
							{widgetType = "begin_group", id = PREFIX .. "speed_group", isHidden = false},
								{widgetType = "drag_float", id = PREFIX .. "steerRangeFast", label = "Full Lock At Speed (hand degrees, 0 = same)", speed = 0.5, range = {0, 360}, initialValue = 0},
								{widgetType = "drag_float", id = PREFIX .. "steerFastSpeed", label = "Speed (cm/s, 0 = off)", speed = 5, range = {0, 100000}, initialValue = 0},
							{widgetType = "end_group"},
						{widgetType = "end_group"},
					{widgetType = "unindent", width = 20},
					{widgetType = "text", label = "Pitch (tilt across the column)"},
					{widgetType = "indent", width = 20},
						{widgetType = "combo", id = PREFIX .. "steerPitchInput", label = "Pitch Moves", selections = inputLabels, initialValue = 6},
						{widgetType = "begin_group", id = PREFIX .. "pitch_group", isHidden = false},
							{widgetType = "combo", id = PREFIX .. "steerPitchMode", label = "Pitch Mode", selections = PITCH_MODE_LABELS, initialValue = 1},
							{widgetType = "begin_group", id = PREFIX .. "pitch_angle_group", isHidden = false},
								{widgetType = "drag_float", id = PREFIX .. "steerPitchOffset", label = "Hand Pitch Offset (degrees)", speed = 0.5, range = {-90, 90}, initialValue = -15},
								{widgetType = "drag_float", id = PREFIX .. "steerPitchSensitivity", label = "Sensitivity (0 to 1, 0.5 = one to one)", speed = 0.005, range = {0, 1}, initialValue = 0.405},
							{widgetType = "end_group"},
							{widgetType = "begin_group", id = PREFIX .. "pitch_rate_group", isHidden = true},
								{widgetType = "drag_float", id = PREFIX .. "steerPitchRange", label = "Full Tilt (hand degrees)", speed = 0.5, range = {1, 180}, initialValue = 40},
								{widgetType = "drag_float", id = PREFIX .. "steerPitchDeadzone", label = "Deadzone (hand degrees)", speed = 0.1, range = {0, 45}, initialValue = 4},
							{widgetType = "end_group"},
							{widgetType = "checkbox", id = PREFIX .. "steerPitchInvert", label = "Inverse", initialValue = false},
							{widgetType = "same_line"},
							{widgetType = "checkbox", id = PREFIX .. "steerPitchReverse", label = "Reverse", initialValue = false},
							{widgetType = "begin_group", id = PREFIX .. "pitch_stick_group", isHidden = false},
								{widgetType = "drag_float", id = PREFIX .. "steerPitchStickFloor", label = "Game Ignores Stick Below (0 to 0.95)", speed = 0.005, range = {0, 0.95}, initialValue = 0.4},
							{widgetType = "end_group"},
						{widgetType = "drag_float", id = PREFIX .. "steerPitchUpper", label = "Highest Pitch (degrees, 90 = none)", speed = 0.5, range = {-90, 90}, initialValue = 26},
						{widgetType = "drag_float", id = PREFIX .. "steerPitchLower", label = "Lowest Pitch (degrees, -90 = none)", speed = 0.5, range = {-90, 90}, initialValue = -30},
						{widgetType = "end_group"},
					{widgetType = "unindent", width = 20},
					{widgetType = "combo", id = PREFIX .. "steerAxis", label = "Column Direction", selections = AXIS_LABELS, initialValue = 1},
					{widgetType = "begin_group", id = PREFIX .. "socket_group", isHidden = false}, {widgetType = "indent", width = 20},
						{widgetType = "combo", id = PREFIX .. "steerSocket", label = "Socket (on Hand Spots On)", selections = {SOCKET_COMPONENT_LABEL}, initialValue = 1},
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
				{widgetType = "end_group"},
			}
		end,
		-- A variation using the Default shows none.
		refresh = function(ctx)
			local settings = ctx.settings
			configui.setHidden(PREFIX .. "settings_group", ctx.usesDefault)
			configui.setValue(PREFIX .. "contactDistance", tonumber(settings.contactDistance) or 14.5, true)
			configui.setSelections(PREFIX .. "steerInput", getInputLabels())
			configui.setSelections(PREFIX .. "steerPitchInput", getInputLabels())
			local turnInput = type(settings.steerInput) == "string" and settings.steerInput or "rightX"
			local pitchInput = type(settings.steerPitchInput) == "string" and settings.steerPitchInput or "rightY"
			configui.setValue(PREFIX .. "steerInput", indexOfInput(turnInput), true)
			configui.setValue(PREFIX .. "steerPitchInput", indexOfInput(pitchInput), true)
			configui.setHidden(PREFIX .. "turn_group", turnInput == "none")
			configui.setHidden(PREFIX .. "pitch_group", pitchInput == "none")
			configui.setHidden(PREFIX .. "speed_group", not mechanismsModule.hasAdapterFunction("steering.getSpeed"))
			configui.setValue(PREFIX .. "steerRange", tonumber(settings.steerRange) or 45, true)
			configui.setValue(PREFIX .. "steerDeadzone", tonumber(settings.steerDeadzone) or 2, true)
			configui.setValue(PREFIX .. "steerReverse", settings.steerReverse == true, true)
			-- The game's stick deadzone only with a stick input.
			local function isStick(id) return id ~= "none" and id ~= mechanismsModule.DIAL_CUSTOM_INPUT end
			configui.setHidden(PREFIX .. "turn_stick_group", not isStick(turnInput))
			-- Angle uses its Sensitivity instead.
			configui.setHidden(PREFIX .. "pitch_stick_group", not isStick(pitchInput)
				or tonumber(settings.steerPitchMode) ~= mechanismsModule.SteerPitchMode.Rate)
			configui.setValue(PREFIX .. "steerStickFloor", tonumber(settings.steerStickFloor) or 0.25, true)
			configui.setValue(PREFIX .. "steerPitchStickFloor", tonumber(settings.steerPitchStickFloor) or 0.4, true)
			configui.setValue(PREFIX .. "steerRangeFast", tonumber(settings.steerRangeFast) or 0, true)
			configui.setValue(PREFIX .. "steerFastSpeed", tonumber(settings.steerFastSpeed) or 0, true)
			local pitchMode = tonumber(settings.steerPitchMode) == mechanismsModule.SteerPitchMode.Rate and mechanismsModule.SteerPitchMode.Rate
				or mechanismsModule.SteerPitchMode.Angle
			configui.setValue(PREFIX .. "steerPitchMode", pitchMode, true)
			configui.setHidden(PREFIX .. "pitch_angle_group", pitchMode ~= mechanismsModule.SteerPitchMode.Angle)
			configui.setHidden(PREFIX .. "pitch_rate_group", pitchMode ~= mechanismsModule.SteerPitchMode.Rate)
			configui.setValue(PREFIX .. "steerPitchOffset", tonumber(settings.steerPitchOffset) or -15, true)
			configui.setValue(PREFIX .. "steerPitchSensitivity", tonumber(settings.steerPitchSensitivity) or 0.405, true)
			configui.setValue(PREFIX .. "steerPitchRange", tonumber(settings.steerPitchRange) or 40, true)
			configui.setValue(PREFIX .. "steerPitchDeadzone", tonumber(settings.steerPitchDeadzone) or 4, true)
			configui.setValue(PREFIX .. "steerPitchReverse", settings.steerPitchReverse == true, true)
			configui.setValue(PREFIX .. "steerPitchInvert", settings.steerPitchInvert == true, true)
			configui.setValue(PREFIX .. "steerPitchUpper", tonumber(settings.steerPitchUpper) or 26, true)
			configui.setValue(PREFIX .. "steerPitchLower", tonumber(settings.steerPitchLower) or -30, true)
			local axis = tonumber(settings.steerAxis) or mechanismsModule.SteerAxis.HeadForward
			configui.setValue(PREFIX .. "steerAxis", axis, true)
			configui.setHidden(PREFIX .. "socket_group", axis == mechanismsModule.SteerAxis.HeadForward)
			-- The socket list only while it is shown, so the bridge is asked only then.
			if axis ~= mechanismsModule.SteerAxis.HeadForward then
				refreshSocketChoices(ctx, type(settings.steerSocket) == "string" and (settings.steerSocket:gsub("%z", "")) or "")
			end
			local custom = turnInput == mechanismsModule.DIAL_CUSTOM_INPUT or pitchInput == mechanismsModule.DIAL_CUSTOM_INPUT
			if not mechanismsModule.hasAdapterFunction("steering.isAvailable") then
				configui.setLabel(widgetPrefix .. "type_status", "The game code has no steering.isAvailable: nothing is steered.")
			elseif custom and not mechanismsModule.hasAdapterFunction("steering.setSteer") then
				configui.setLabel(widgetPrefix .. "type_status", "Custom needs the game code's steering.setSteer: choose a stick axis.")
			end
		end,
		registerHandlers = function(helpers)
			configui.onUpdate(PREFIX .. "contactDistance", function(value) helpers.saveSetting("contactDistance", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerInput", function(value)
				local id = inputIDs[tonumber(value) or 1]
				if id ~= nil then helpers.saveSetting("steerInput", id) end
				helpers.refresh()
			end)
			configui.onUpdate(PREFIX .. "steerPitchInput", function(value)
				local id = inputIDs[tonumber(value) or 1]
				if id ~= nil then helpers.saveSetting("steerPitchInput", id) end
				helpers.refresh()
			end)
			configui.onUpdate(PREFIX .. "steerRange", function(value) helpers.saveSetting("steerRange", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerDeadzone", function(value) helpers.saveSetting("steerDeadzone", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerReverse", function(value) helpers.saveSetting("steerReverse", value == true) end)
			configui.onUpdate(PREFIX .. "steerStickFloor", function(value) helpers.saveSetting("steerStickFloor", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerPitchStickFloor", function(value) helpers.saveSetting("steerPitchStickFloor", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerRangeFast", function(value) helpers.saveSetting("steerRangeFast", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerFastSpeed", function(value) helpers.saveSetting("steerFastSpeed", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerPitchMode", function(value)
				helpers.saveSetting("steerPitchMode", tonumber(value) or mechanismsModule.SteerPitchMode.Angle)
				helpers.refresh()
			end)
			configui.onUpdate(PREFIX .. "steerPitchOffset", function(value) helpers.saveSetting("steerPitchOffset", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerPitchSensitivity", function(value) helpers.saveSetting("steerPitchSensitivity", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerPitchRange", function(value) helpers.saveSetting("steerPitchRange", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerPitchDeadzone", function(value) helpers.saveSetting("steerPitchDeadzone", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerPitchReverse", function(value) helpers.saveSetting("steerPitchReverse", value == true) end)
			configui.onUpdate(PREFIX .. "steerPitchInvert", function(value) helpers.saveSetting("steerPitchInvert", value == true) end)
			configui.onUpdate(PREFIX .. "steerPitchUpper", function(value) helpers.saveSetting("steerPitchUpper", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerPitchLower", function(value) helpers.saveSetting("steerPitchLower", tonumber(value)) end)
			configui.onUpdate(PREFIX .. "steerAxis", function(value)
				helpers.saveSetting("steerAxis", tonumber(value) or 1)
				helpers.refresh()
			end)
			configui.onUpdate(PREFIX .. "steerSocket", function(value)
				helpers.saveSetting("steerSocket", socketIDs[tonumber(value) or 1] or "")
			end)
		end,
	}

	return panel
end

return M

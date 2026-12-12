--[[
Dial's settings panel in the Mechanisms Dev Config (libs/config/mechanisms_config_dev), for libs/mechanisms/dial. Developer mode
only: libs/config/mechanisms_config_dev loads it and calls new(ui) once.

    new(ui) -> panel    panel: {getWidgets(), refresh(ctx), registerHandlers(helpers)} (see mechanisms_config_dev's Type settings)
        ui: what the config gives its panels: mechanisms (libs/mechanisms), widgetPrefix, refresh(), isPanelBuilt(),
            getButtonSettingWidgets(prefix), refreshButtonSettings(prefix, ctx, hidden), registerButtonSettingHandlers(prefix,
            helpers), getSideAccessoryKeys(), getSpotWidgets(key, label), getSpotsGroupID(key), setShownSideSpotKey(key)
]]

local configui = require("libs/configui")

local M = {}

function M.new(ui)
	local mechanismsModule, widgetPrefix = ui.mechanisms, ui.widgetPrefix

	-- Saved Dial settings apply on the next grip.
	local DIAL_PREFIX = widgetPrefix .. "dial_"
	local DIAL_TURN_MODE_LABELS = {"From Where I Grab It", "Wrist Angle Picks Where It Is"}
	-- Input IDs in the order offered for the selected control.
	local dialInputIDs = {}
	local dialActionIDs = {}
	-- Whether a System Toggle id is one of libs/mechanisms' buttons.
	local function isButtonToggle(id)
		for _, entry in ipairs(mechanismsModule.getSystemToggleBase()) do
			if entry.id == id then return entry.button ~= nil end
		end
		return false
	end
	-- Whether a System Toggle id is a stick axis.
	local function isStickInput(id)
		for _, input in ipairs(mechanismsModule.DIAL_INPUTS) do
			if input.id == id then return input.field ~= nil end
		end
		return false
	end
	local panel = {
		getWidgets = function()
			local inputLabels = {}
			dialInputIDs = {}
			for i, item in ipairs(mechanismsModule.getDialInputs()) do dialInputIDs[i], inputLabels[i] = item.id, item.label end
			return {
				{widgetType = "begin_group", id = DIAL_PREFIX .. "settings_group", isHidden = false},
					{widgetType = "drag_float", id = DIAL_PREFIX .. "contactDistance", label = "Reach (cm)", speed = 0.5, range = {1, 1000}, initialValue = 20},
					{widgetType = "combo", id = DIAL_PREFIX .. "dialInput", label = "System Toggle", selections = inputLabels, initialValue = 1},
					{widgetType = "begin_group", id = DIAL_PREFIX .. "stick_group", isHidden = true}, {widgetType = "indent", width = 20},
						{widgetType = "checkbox", id = DIAL_PREFIX .. "dialStickReverse", label = "Stick Reversed (left or down turns it up)", initialValue = false},
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
					{widgetType = "combo", id = DIAL_PREFIX .. "dialAction", label = "Perform Action", selections = {"None"}, initialValue = 1},
					{widgetType = "slider_int", id = DIAL_PREFIX .. "dialPositions", label = "Positions (0 = No Steps)", range = {0, 12}, initialValue = 2},
					{widgetType = "begin_group", id = DIAL_PREFIX .. "steps_group", isHidden = false}, {widgetType = "indent", width = 20},
						{widgetType = "slider_float", id = DIAL_PREFIX .. "dialPulse", label = "Step Pulse (0 = None)", range = {0, 1}, initialValue = 0.6},
						{widgetType = "begin_group", id = DIAL_PREFIX .. "settle_group", isHidden = false},
							{widgetType = "checkbox", id = DIAL_PREFIX .. "dialSettle", label = "Settle On A Position When Let Go", initialValue = true},
						{widgetType = "end_group"},
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
					{widgetType = "combo", id = DIAL_PREFIX .. "dialTurnMode", label = "Turn Mode", selections = DIAL_TURN_MODE_LABELS, initialValue = 1},
					{widgetType = "drag_float", id = DIAL_PREFIX .. "dialTurnRange", label = "Turn Range (wrist degrees, end to end)", speed = 1, range = {10, 360}, initialValue = 90},
					{widgetType = "checkbox", id = DIAL_PREFIX .. "dialReverse", label = "Counter-Clockwise Turns It Up", initialValue = false},
				{widgetType = "end_group"},
			}
		end,
		-- A variation using the Default shows none.
		refresh = function(ctx)
			local settings = ctx.settings
			configui.setHidden(DIAL_PREFIX .. "settings_group", ctx.usesDefault)
			configui.setValue(DIAL_PREFIX .. "contactDistance", tonumber(settings.contactDistance) or 20, true)
			local actionLabels, selectedAction = {"None"}, 1
			dialActionIDs = {"none"}
			for _, action in ipairs(mechanismsModule.getDialActions()) do
				actionLabels[#actionLabels + 1] = action.label
				dialActionIDs[#dialActionIDs + 1] = action.id
				if settings.dialAction == action.id then selectedAction = #dialActionIDs end
			end
			configui.setSelections(DIAL_PREFIX .. "dialAction", actionLabels)
			configui.setValue(DIAL_PREFIX .. "dialAction", selectedAction, true)
			local capabilities = mechanismsModule.getDialCapabilities(ctx.mechanism, ctx.variation)
			local labels = {}
			dialInputIDs = {}
			for _, choice in ipairs(mechanismsModule.getDialInputs()) do
				if choice.id ~= mechanismsModule.DIAL_CUSTOM_INPUT or settings.dialInput == choice.id or (capabilities and capabilities.custom) then
					labels[#labels + 1] = choice.label
					dialInputIDs[#dialInputIDs + 1] = choice.id
				end
			end
			configui.setSelections(DIAL_PREFIX .. "dialInput", labels)
			local message
			if settings.dialInput == "auto" and not (capabilities and capabilities.custom) then
				message = "Choose the stick axis that turns this dial."
			elseif capabilities and settings.dialInput == mechanismsModule.DIAL_CUSTOM_INPUT and not capabilities.custom then
				message = "Choose another System Toggle for this dial: its game code can't set it."
			elseif math.floor(tonumber(settings.dialPositions) or 2) < 2 and isButtonToggle(settings.dialInput) then
				message = "A button is pressed once for each position passed: give this dial Positions."
			elseif capabilities and not capabilities.feedback and settings.dialTurnMode == mechanismsModule.DialTurnMode.WristAngle then
				message = "Use From Where I Grab It. This dial has no position readback."
			end
			if message then configui.setLabel(widgetPrefix .. "type_status", message) end
			local inputIndex = 1
			for i, id in ipairs(dialInputIDs) do
				if id == settings.dialInput then inputIndex = i end
			end
			configui.setValue(DIAL_PREFIX .. "dialInput", inputIndex, true)
			configui.setHidden(DIAL_PREFIX .. "stick_group", not isStickInput(dialInputIDs[inputIndex]))
			configui.setValue(DIAL_PREFIX .. "dialStickReverse", settings.dialStickReverse == true, true)
			local positions = math.floor(tonumber(settings.dialPositions) or 2)
			configui.setValue(DIAL_PREFIX .. "dialPositions", positions, true)
			-- The pulse only with positions; settling only with them and Custom (a stick leaves the game where it stepped to).
			configui.setHidden(DIAL_PREFIX .. "steps_group", positions < 2)
			configui.setHidden(DIAL_PREFIX .. "settle_group", not mechanismsModule.isCustomDialInput(dialInputIDs[inputIndex]) and not (dialInputIDs[inputIndex] == "auto" and capabilities and capabilities.custom))
			configui.setValue(DIAL_PREFIX .. "dialPulse", tonumber(settings.dialPulse) or 0, true)
			configui.setValue(DIAL_PREFIX .. "dialSettle", settings.dialSettle ~= false, true)
			configui.setValue(DIAL_PREFIX .. "dialTurnMode", tonumber(settings.dialTurnMode) or 1, true)
			configui.setValue(DIAL_PREFIX .. "dialTurnRange", tonumber(settings.dialTurnRange) or 90, true)
			configui.setValue(DIAL_PREFIX .. "dialReverse", settings.dialReverse == true, true)
		end,
		registerHandlers = function(helpers)
			configui.onUpdate(DIAL_PREFIX .. "contactDistance", function(value) helpers.saveSetting("contactDistance", tonumber(value)) end)
			-- The id is saved; Settle shows only with Custom.
			configui.onUpdate(DIAL_PREFIX .. "dialInput", function(value)
				local id = dialInputIDs[tonumber(value) or 1]
				if id ~= nil then helpers.saveSetting("dialInput", id) end
				helpers.refresh()
			end)
			configui.onUpdate(DIAL_PREFIX .. "dialAction", function(value)
				local id = dialActionIDs[tonumber(value) or 1]
				if id then helpers.saveSetting("dialAction", id) end
			end)
			configui.onUpdate(DIAL_PREFIX .. "dialPositions", function(value)
				helpers.saveSetting("dialPositions", math.floor(tonumber(value) or 2))
				helpers.refresh()
			end)
			configui.onUpdate(DIAL_PREFIX .. "dialPulse", function(value) helpers.saveSetting("dialPulse", tonumber(value)) end)
			configui.onUpdate(DIAL_PREFIX .. "dialSettle", function(value) helpers.saveSetting("dialSettle", value == true) end)
			configui.onUpdate(DIAL_PREFIX .. "dialTurnMode", function(value) helpers.saveSetting("dialTurnMode", tonumber(value) or 1) end)
			configui.onUpdate(DIAL_PREFIX .. "dialTurnRange", function(value) helpers.saveSetting("dialTurnRange", tonumber(value)) end)
			configui.onUpdate(DIAL_PREFIX .. "dialReverse", function(value) helpers.saveSetting("dialReverse", value == true) end)
			configui.onUpdate(DIAL_PREFIX .. "dialStickReverse", function(value) helpers.saveSetting("dialStickReverse", value == true) end)
		end,
	}

	return panel
end

return M
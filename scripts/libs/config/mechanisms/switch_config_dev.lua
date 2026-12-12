--[[
Switch's settings panel in the Mechanisms Dev Config (libs/config/mechanisms_config_dev), for libs/mechanisms/switch. Developer mode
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

	-- Saved Switch settings apply on the next grip.
	local SWITCH_PREFIX = widgetPrefix .. "switch_"
	local SWITCH_DIRECTION_LABELS = {"Up", "Down", "Left", "Right", "Toward Me", "Away From Me"} -- mechanisms.SwitchDirection's order
	-- Release: its choices (mechanisms.Release values), in the order listed.
	local SWITCH_RELEASE_IDS = {mechanismsModule.Release.GripReleased, mechanismsModule.Release.AfterTime, mechanismsModule.Release.GameFinishes}
	local SWITCH_RELEASE_LABELS = {"When I Release Grip", "After A Set Time", "When The Game Finishes"}
	-- Input and action IDs in the order offered for the selected switch.
	local switchInputIDs = {}
	local switchActionIDs = {}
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
			switchInputIDs = {}
			for i, item in ipairs(mechanismsModule.getSwitchInputs()) do switchInputIDs[i], inputLabels[i] = item.id, item.label end
			return {
				{widgetType = "begin_group", id = SWITCH_PREFIX .. "settings_group", isHidden = false},
					{widgetType = "drag_float", id = SWITCH_PREFIX .. "contactDistance", label = "Reach (cm)", speed = 0.5, range = {1, 1000}, initialValue = 20},
					{widgetType = "combo", id = SWITCH_PREFIX .. "switchInput", label = "System Toggle", selections = inputLabels, initialValue = 1},
					{widgetType = "begin_group", id = SWITCH_PREFIX .. "stick_group", isHidden = true}, {widgetType = "indent", width = 20},
						{widgetType = "checkbox", id = SWITCH_PREFIX .. "switchStickReverse", label = "Stick Reversed (left or down turns it On)", initialValue = false},
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
					{widgetType = "combo", id = SWITCH_PREFIX .. "switchAction", label = "Perform Action", selections = {"None"}, initialValue = 1},
					{widgetType = "combo", id = SWITCH_PREFIX .. "switchOnDirection", label = "Moves To On", selections = SWITCH_DIRECTION_LABELS, initialValue = 1},
					{widgetType = "drag_float", id = SWITCH_PREFIX .. "switchThrowDistance", label = "Throw Distance (cm)", speed = 0.1, range = {0.5, 30}, initialValue = 5},
					{widgetType = "slider_float", id = SWITCH_PREFIX .. "switchPulse", label = "Toggle Pulse (0 = None)", range = {0, 1}, initialValue = 0.6},
					{widgetType = "combo", id = SWITCH_PREFIX .. "switchRelease", label = "Release", selections = SWITCH_RELEASE_LABELS, initialValue = 1},
					{widgetType = "begin_group", id = SWITCH_PREFIX .. "release_after_group", isHidden = true}, {widgetType = "indent", width = 20},
						{widgetType = "drag_float", id = SWITCH_PREFIX .. "releaseAfter", label = "Time (secs)", speed = 0.05, range = {0, 30}, initialValue = 1.5},
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
				{widgetType = "end_group"},
			}
		end,
		-- A variation using the Default shows none.
		refresh = function(ctx)
			local settings = ctx.settings
			configui.setHidden(SWITCH_PREFIX .. "settings_group", ctx.usesDefault)
			configui.setValue(SWITCH_PREFIX .. "contactDistance", tonumber(settings.contactDistance) or 20, true)
			local actionLabels, selectedAction = {"None"}, 1
			switchActionIDs = {"none"}
			for _, action in ipairs(mechanismsModule.getSwitchActions()) do
				actionLabels[#actionLabels + 1] = action.label
				switchActionIDs[#switchActionIDs + 1] = action.id
				if settings.switchAction == action.id then selectedAction = #switchActionIDs end
			end
			configui.setSelections(SWITCH_PREFIX .. "switchAction", actionLabels)
			configui.setValue(SWITCH_PREFIX .. "switchAction", selectedAction, true)
			-- Custom only when the switch's game code can set it (or it is already saved).
			local input = settings.switchInput or "auto"
			local capabilities = mechanismsModule.getSwitchCapabilities(ctx.mechanism, ctx.variation)
			local labels = {}
			switchInputIDs = {}
			for _, choice in ipairs(mechanismsModule.getSwitchInputs()) do
				if choice.id ~= mechanismsModule.DIAL_CUSTOM_INPUT or input == choice.id or (capabilities and capabilities.custom) then
					labels[#labels + 1] = choice.label
					switchInputIDs[#switchInputIDs + 1] = choice.id
				end
			end
			configui.setSelections(SWITCH_PREFIX .. "switchInput", labels)
			local message
			if input == "auto" and not (capabilities and capabilities.custom) then
				message = "Choose the stick axis that toggles this switch."
			elseif capabilities and input == mechanismsModule.DIAL_CUSTOM_INPUT and not capabilities.custom then
				message = "Choose another System Toggle for this switch: its game code can't set it."
			end
			if message then configui.setLabel(widgetPrefix .. "type_status", message) end
			local inputIndex = 1
			for i, id in ipairs(switchInputIDs) do
				if id == input then inputIndex = i end
			end
			configui.setValue(SWITCH_PREFIX .. "switchInput", inputIndex, true)
			configui.setHidden(SWITCH_PREFIX .. "stick_group", not isStickInput(switchInputIDs[inputIndex]))
			configui.setValue(SWITCH_PREFIX .. "switchStickReverse", settings.switchStickReverse == true, true)
			configui.setValue(SWITCH_PREFIX .. "switchOnDirection", tonumber(settings.switchOnDirection) or 1, true)
			configui.setValue(SWITCH_PREFIX .. "switchThrowDistance", tonumber(settings.switchThrowDistance) or 5, true)
			configui.setValue(SWITCH_PREFIX .. "switchPulse", tonumber(settings.switchPulse) or 0, true)
			local releaseIndex = 1
			for i, id in ipairs(SWITCH_RELEASE_IDS) do
				if id == tonumber(settings.switchRelease) then releaseIndex = i end
			end
			configui.setValue(SWITCH_PREFIX .. "switchRelease", releaseIndex, true)
			-- Its time only with After A Set Time.
			configui.setHidden(SWITCH_PREFIX .. "release_after_group", SWITCH_RELEASE_IDS[releaseIndex] ~= mechanismsModule.Release.AfterTime)
			configui.setValue(SWITCH_PREFIX .. "releaseAfter", tonumber(settings.releaseAfter) or 1.5, true)
		end,
		registerHandlers = function(helpers)
			configui.onUpdate(SWITCH_PREFIX .. "contactDistance", function(value) helpers.saveSetting("contactDistance", tonumber(value)) end)
			-- The id is saved, not the list position.
			configui.onUpdate(SWITCH_PREFIX .. "switchInput", function(value)
				local id = switchInputIDs[tonumber(value) or 1]
				if id ~= nil then helpers.saveSetting("switchInput", id) end
				helpers.refresh()
			end)
			configui.onUpdate(SWITCH_PREFIX .. "switchAction", function(value)
				local id = switchActionIDs[tonumber(value) or 1]
				if id then helpers.saveSetting("switchAction", id) end
			end)
			configui.onUpdate(SWITCH_PREFIX .. "switchOnDirection", function(value) helpers.saveSetting("switchOnDirection", math.floor(tonumber(value) or 1)) end)
			configui.onUpdate(SWITCH_PREFIX .. "switchThrowDistance", function(value) helpers.saveSetting("switchThrowDistance", tonumber(value)) end)
			configui.onUpdate(SWITCH_PREFIX .. "switchPulse", function(value) helpers.saveSetting("switchPulse", tonumber(value)) end)
			configui.onUpdate(SWITCH_PREFIX .. "switchRelease", function(value)
				helpers.saveSetting("switchRelease", SWITCH_RELEASE_IDS[tonumber(value) or 1] or mechanismsModule.Release.GripReleased)
				helpers.refresh()
			end)
			configui.onUpdate(SWITCH_PREFIX .. "releaseAfter", function(value) helpers.saveSetting("releaseAfter", tonumber(value)) end)
			configui.onUpdate(SWITCH_PREFIX .. "switchStickReverse", function(value) helpers.saveSetting("switchStickReverse", value == true) end)
		end,
	}

	return panel
end

return M
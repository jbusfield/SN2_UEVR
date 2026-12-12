--[[
PushButton's settings panel in the Mechanisms Dev Config (libs/config/mechanisms_config_dev), for libs/mechanisms/pushbutton. Developer mode
only: libs/config/mechanisms_config_dev loads it and calls new(ui) once.

    new(ui) -> panel    panel: {getWidgets(), refresh(ctx), registerHandlers(helpers)} (see mechanisms_config_dev's Type settings)
        ui: what the config gives its panels: mechanisms (libs/mechanisms), widgetPrefix, refresh(), isPanelBuilt(),
            getButtonSettingWidgets(prefix), refreshButtonSettings(prefix, ctx, hidden), registerButtonSettingHandlers(prefix,
            helpers), getSideAccessoryKeys(), getSpotWidgets(key, label), getSpotsGroupID(key), setShownSideSpotKey(key)

    A PushButton's User Toggle (what the player does with the hand at its spot: Reach Only, Grip, Trigger, Button A/X or
    Button B/Y) and System Toggle (the button pressed for the game at each press, or None) are separate settings; Grip and a grip
    System Toggle are never offered together. Perform Action is the game code's. Snap Hand To Hand Spot puts the hand on its spot
    while it presses; otherwise the spot only measures how near the hand is.
]]

local configui = require("libs/configui")
local common = require("libs/mechanisms/common")

local M = {}

function M.new(ui)
	local mechanismsModule, widgetPrefix = ui.mechanisms, ui.widgetPrefix

	-- Saved PushButton settings apply on the next press. User Toggle and System Toggle are listed by id (User Toggle saved by index,
	-- System Toggle by id); Grip and a grip System Toggle (Left or Right Bumper) are never offered together: libs/grip would clear the
	-- grip pressed for the game.
	local PUSH_PREFIX = widgetPrefix .. "push_"
	local pushUserToggleIDs, pushSystemToggleIDs, pushActionIDs = {}, {}, {}
	-- Release: its choices (mechanisms.PUSH_RELEASE_LET_GO, then mechanisms.Release values), in the order listed.
	local PUSH_RELEASE_IDS = {mechanismsModule.PUSH_RELEASE_LET_GO, mechanismsModule.Release.AfterTime, mechanismsModule.Release.GameFinishes}
	local PUSH_RELEASE_LABELS = {"When I Let Go", "After A Set Time", "When The Game Finishes"}
	-- The position of id in ids, else 1.
	local function indexOfID(ids, id)
		for i, value in ipairs(ids) do
			if value == id then return i end
		end
		return 1
	end
	local panel = {
		getWidgets = function()
			return {
				{widgetType = "begin_group", id = PUSH_PREFIX .. "settings_group", isHidden = false},
					{widgetType = "drag_float", id = PUSH_PREFIX .. "contactDistance", label = "Reach (cm)", speed = 0.5, range = {1, 1000}, initialValue = 8},
					{widgetType = "combo", id = PUSH_PREFIX .. "pushUserToggle", label = "User Toggle", selections = mechanismsModule.PUSH_USER_TOGGLES, initialValue = 1},
					-- Reach Only's: how far past Reach the hand moves before it can press again.
					{widgetType = "begin_group", id = PUSH_PREFIX .. "release_margin_group", isHidden = true}, {widgetType = "indent", width = 20},
						{widgetType = "drag_float", id = PUSH_PREFIX .. "pushReleaseMargin", label = "Pull Back Distance (cm)", speed = 0.1, range = {0, 30}, initialValue = 2},
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
					{widgetType = "combo", id = PUSH_PREFIX .. "pushSystemToggle", label = "System Toggle", selections = {"None"}, initialValue = 1},
					{widgetType = "combo", id = PUSH_PREFIX .. "pushAction", label = "Perform Action", selections = {"None"}, initialValue = 1},
					{widgetType = "checkbox", id = PUSH_PREFIX .. "pushSnapHand", label = "Snap Hand To Hand Spot", initialValue = false},
					-- With the hand snapped: when it lets go.
					{widgetType = "begin_group", id = PUSH_PREFIX .. "release_group", isHidden = true}, {widgetType = "indent", width = 20},
						{widgetType = "combo", id = PUSH_PREFIX .. "pushRelease", label = "Release", selections = PUSH_RELEASE_LABELS, initialValue = 1},
						{widgetType = "begin_group", id = PUSH_PREFIX .. "release_after_group", isHidden = true}, {widgetType = "indent", width = 20},
							{widgetType = "drag_float", id = PUSH_PREFIX .. "releaseAfter", label = "Time (secs)", speed = 0.05, range = {0, 30}, initialValue = 1.5},
						{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
				{widgetType = "end_group"},
			}
		end,
		-- A variation using the Default shows none.
		refresh = function(ctx)
			local settings = ctx.settings
			configui.setHidden(PUSH_PREFIX .. "settings_group", ctx.usesDefault)
			configui.setValue(PUSH_PREFIX .. "contactDistance", tonumber(settings.contactDistance) or 8, true)
			local grip = mechanismsModule.PushUserToggle.Grip
			local user = tonumber(settings.pushUserToggle) or mechanismsModule.PushUserToggle.Reach
			local system = common.toSystemToggleId(settings.pushSystemToggle)
			-- Saved together anyway, Grip works as Reach Only (libs/mechanisms), and is shown so.
			if user == grip and mechanismsModule.isGripToggle(system) then user = mechanismsModule.PushUserToggle.Reach end
			local userLabels = {}
			pushUserToggleIDs = {}
			for id, label in ipairs(mechanismsModule.PUSH_USER_TOGGLES) do
				if id ~= grip or not mechanismsModule.isGripToggle(system) then
					pushUserToggleIDs[#pushUserToggleIDs + 1], userLabels[#userLabels + 1] = id, label
				end
			end
			configui.setSelections(PUSH_PREFIX .. "pushUserToggle", userLabels)
			configui.setValue(PUSH_PREFIX .. "pushUserToggle", indexOfID(pushUserToggleIDs, user), true)
			configui.setHidden(PUSH_PREFIX .. "release_margin_group", user ~= mechanismsModule.PushUserToggle.Reach)
			configui.setValue(PUSH_PREFIX .. "pushReleaseMargin", tonumber(settings.pushReleaseMargin) or mechanismsModule.PUSH_RELEASE_MARGIN, true)
			local systemLabels = {}
			pushSystemToggleIDs = {}
			for _, entry in ipairs(mechanismsModule.getPushButtonSystemToggles(user)) do
				pushSystemToggleIDs[#pushSystemToggleIDs + 1], systemLabels[#systemLabels + 1] = entry.id, entry.label
			end
			configui.setSelections(PUSH_PREFIX .. "pushSystemToggle", systemLabels)
			configui.setValue(PUSH_PREFIX .. "pushSystemToggle", indexOfID(pushSystemToggleIDs, system), true)
			local actionLabels = {"None"}
			pushActionIDs = {"none"}
			for _, action in ipairs(mechanismsModule.getPushButtonActions()) do
				pushActionIDs[#pushActionIDs + 1], actionLabels[#actionLabels + 1] = action.id, action.label
			end
			configui.setSelections(PUSH_PREFIX .. "pushAction", actionLabels)
			configui.setValue(PUSH_PREFIX .. "pushAction", indexOfID(pushActionIDs, settings.pushAction), true)
			configui.setValue(PUSH_PREFIX .. "pushSnapHand", settings.pushSnapHand == true, true)
			-- Release only with the hand snapped; its time only with After A Set Time.
			configui.setHidden(PUSH_PREFIX .. "release_group", settings.pushSnapHand ~= true)
			local releaseIndex = indexOfID(PUSH_RELEASE_IDS, tonumber(settings.pushRelease) or mechanismsModule.PUSH_RELEASE_LET_GO)
			configui.setValue(PUSH_PREFIX .. "pushRelease", releaseIndex, true)
			configui.setHidden(PUSH_PREFIX .. "release_after_group", PUSH_RELEASE_IDS[releaseIndex] ~= mechanismsModule.Release.AfterTime)
			configui.setValue(PUSH_PREFIX .. "releaseAfter", tonumber(settings.releaseAfter) or 1.5, true)
		end,
		registerHandlers = function(helpers)
			configui.onUpdate(PUSH_PREFIX .. "contactDistance", function(value) helpers.saveSetting("contactDistance", tonumber(value)) end)
			-- The ids are saved, not the list positions; each toggle's list depends on the other.
			configui.onUpdate(PUSH_PREFIX .. "pushUserToggle", function(value)
				local id = pushUserToggleIDs[tonumber(value) or 1]
				if id ~= nil then helpers.saveSetting("pushUserToggle", id) end
				helpers.refresh()
			end)
			configui.onUpdate(PUSH_PREFIX .. "pushSystemToggle", function(value)
				local id = pushSystemToggleIDs[tonumber(value) or 1]
				if id ~= nil then helpers.saveSetting("pushSystemToggle", id) end
				helpers.refresh()
			end)
			configui.onUpdate(PUSH_PREFIX .. "pushAction", function(value)
				local id = pushActionIDs[tonumber(value) or 1]
				if id ~= nil then helpers.saveSetting("pushAction", id) end
			end)
			configui.onUpdate(PUSH_PREFIX .. "pushSnapHand", function(value)
				helpers.saveSetting("pushSnapHand", value == true)
				helpers.refresh()
			end)
			configui.onUpdate(PUSH_PREFIX .. "pushRelease", function(value)
				helpers.saveSetting("pushRelease", PUSH_RELEASE_IDS[tonumber(value) or 1] or mechanismsModule.PUSH_RELEASE_LET_GO)
				helpers.refresh()
			end)
			configui.onUpdate(PUSH_PREFIX .. "releaseAfter", function(value) helpers.saveSetting("releaseAfter", tonumber(value)) end)
			configui.onUpdate(PUSH_PREFIX .. "pushReleaseMargin", function(value) helpers.saveSetting("pushReleaseMargin", tonumber(value)) end)
		end,
	}

	return panel
end

return M
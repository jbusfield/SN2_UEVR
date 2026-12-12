--[[
Ladder's settings panel in the Mechanisms Dev Config (libs/config/mechanisms_config_dev), for libs/mechanisms/ladder. Developer mode
only: libs/config/mechanisms_config_dev loads it and calls new(ui) once.

    new(ui) -> panel    panel: {getWidgets(), refresh(ctx), registerHandlers(helpers)} (see mechanisms_config_dev's Type settings)
        ui: what the config gives its panels: mechanisms (libs/mechanisms), widgetPrefix, refresh(), isPanelBuilt(),
            getButtonSettingWidgets(prefix), refreshButtonSettings(prefix, ctx, hidden), registerButtonSettingHandlers(prefix,
            helpers), getSideAccessoryKeys(), getSpotWidgets(key, label), getSpotsGroupID(key), setShownSideSpotKey(key)
]]

local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")

local M = {}

local function addAll(target, list)
	for _, widget in ipairs(list or {}) do target[#target + 1] = widget end
end

function M.new(ui)
	local mechanismsModule, widgetPrefix = ui.mechanisms, ui.widgetPrefix

	-- Ladder: Getting on (Use Getting On Stage and, while it is ticked, Button's settings) and Climbing (Snap Hands To Hand Spots).
	local LADDER_PREFIX = widgetPrefix .. "ladder_"
	-- Climbing's Grip Animation: Default (the hand spot's), then the hands parameters file's grip animations. The ids pair with the
	-- entries after Default.
	local ladderGripAnimationIDs, ladderGripAnimationLabels = {}, {"Default"}
	local function setLadderGripAnimations(ids, labels)
		ladderGripAnimationIDs, ladderGripAnimationLabels = {}, {"Default"}
		for i, id in ipairs(ids or {}) do
			ladderGripAnimationIDs[i] = id
			ladderGripAnimationLabels[i + 1] = labels ~= nil and labels[i] ~= nil and tostring(labels[i]) or tostring(id)
		end
		if ui.isPanelBuilt() then
			configui.setSelections(LADDER_PREFIX .. "climbGripAnimation", ladderGripAnimationLabels)
			ui.refresh()
		end
	end
	local panel = {
		getWidgets = function()
			local widgets = {
				{widgetType = "begin_group", id = LADDER_PREFIX .. "settings_group", isHidden = false},
					{widgetType = "text", id = LADDER_PREFIX .. "geton_label", label = "Getting on"},
					{widgetType = "indent", width = 20},
					{widgetType = "checkbox", id = LADDER_PREFIX .. "useGetOn", label = "Use Getting On Stage", initialValue = true},
			}
			addAll(widgets, ui.getButtonSettingWidgets(LADDER_PREFIX))
			addAll(widgets, {
					{widgetType = "unindent", width = 20},
					{widgetType = "text", id = LADDER_PREFIX .. "climb_label", label = "Climbing"},
					{widgetType = "indent", width = 20},
					{widgetType = "checkbox", id = LADDER_PREFIX .. "rungGrip", label = "Hold Rungs", initialValue = true},
					{widgetType = "begin_group", id = LADDER_PREFIX .. "rung_group", isHidden = false}, {widgetType = "indent", width = 20},
						{widgetType = "checkbox", id = LADDER_PREFIX .. "snapHands", label = "Snap Hands To Hand Spots", initialValue = true},
						{widgetType = "begin_group", id = LADDER_PREFIX .. "snap_near_group", isHidden = false}, {widgetType = "indent", width = 20},
							{widgetType = "checkbox", id = LADDER_PREFIX .. "rungKeepAlong", label = "Keep Position Along Rung", initialValue = false},
							{widgetType = "checkbox", id = LADDER_PREFIX .. "snapNear", label = "Only Snap Near A Rung", initialValue = false},
							{widgetType = "begin_group", id = LADDER_PREFIX .. "snap_distance_group", isHidden = true}, {widgetType = "indent", width = 20},
								{widgetType = "drag_float", id = LADDER_PREFIX .. "snapDistance", label = "Snap Distance (cm)", speed = 0.25, range = {1, 30}, initialValue = 5},
							{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
						{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
						{widgetType = "combo", id = LADDER_PREFIX .. "climbGripAnimation", label = "Rung Grip Animation", selections = ladderGripAnimationLabels, initialValue = 1},
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
					{widgetType = "checkbox", id = LADDER_PREFIX .. "sideGrip", label = "Hold Sides", initialValue = false},
					{widgetType = "begin_group", id = LADDER_PREFIX .. "side_group", isHidden = true}, {widgetType = "indent", width = 20},
						{widgetType = "drag_float", id = LADDER_PREFIX .. "sideStart", label = "Sides Start At (cm from centre)", speed = 0.25, range = {0, 60}, initialValue = 16},
						{widgetType = "checkbox", id = LADDER_PREFIX .. "sideSnap", label = "Snap To Side (Keeps Height)", initialValue = false},
						{widgetType = "text", id = LADDER_PREFIX .. "side_spots_note", wrapped = true, label = "A hand with no side hand location uses its hand location below."},
			})
			-- The side hand spots' editor of every Ladder key, each shown only while it is the selection's.
			for _, key in ipairs(ui.getSideAccessoryKeys()) do addAll(widgets, ui.getSpotWidgets(key, "Side Hand Locations")) end
			addAll(widgets, {
					{widgetType = "unindent", width = 20}, {widgetType = "end_group"},
					{widgetType = "checkbox", id = LADDER_PREFIX .. "animateSteps", label = "Animate Steps With Hands", initialValue = false},
					{widgetType = "unindent", width = 20},
				{widgetType = "end_group"},
			})
			return widgets
		end,
		-- A variation using the Default shows none.
		refresh = function(ctx)
			local useGetOn = ctx.settings.useGetOn ~= false
			configui.setHidden(LADDER_PREFIX .. "settings_group", ctx.usesDefault)
			configui.setValue(LADDER_PREFIX .. "useGetOn", useGetOn, true)
			ui.refreshButtonSettings(LADDER_PREFIX, ctx, ctx.usesDefault or not useGetOn)
			local snapHands, snapNear = ctx.settings.snapHands ~= false, ctx.settings.snapNear == true
			configui.setValue(LADDER_PREFIX .. "snapHands", snapHands, true)
			-- Only Snap Near A Rung only while snapping; its distance only while it is ticked.
			configui.setHidden(LADDER_PREFIX .. "snap_near_group", not snapHands)
			configui.setValue(LADDER_PREFIX .. "snapNear", snapNear, true)
			configui.setHidden(LADDER_PREFIX .. "snap_distance_group", not snapNear)
			configui.setValue(LADDER_PREFIX .. "snapDistance", tonumber(ctx.settings.snapDistance) or 5, true)
			-- A part's settings only while it is held.
			local rungGrip, sideGrip = ctx.settings.rungGrip ~= false, ctx.settings.sideGrip == true
			configui.setValue(LADDER_PREFIX .. "rungGrip", rungGrip, true)
			configui.setHidden(LADDER_PREFIX .. "rung_group", not rungGrip)
			configui.setValue(LADDER_PREFIX .. "sideGrip", sideGrip, true)
			configui.setHidden(LADDER_PREFIX .. "side_group", not sideGrip)
			configui.setValue(LADDER_PREFIX .. "sideStart", tonumber(ctx.settings.sideStart) or 16, true)
			configui.setValue(LADDER_PREFIX .. "sideSnap", ctx.settings.sideSnap == true, true)
			-- Side hand spots: the selection's editor, or (a variation using the Default) none.
			local sideKey = not ctx.usesDefault and ctx.mechanism:getSideAccessoryKey(ctx.variation) or nil
			ui.setShownSideSpotKey(sideKey)
			for _, key in ipairs(ui.getSideAccessoryKeys()) do configui.setHidden(ui.getSpotsGroupID(key), key ~= sideKey) end
			configui.setValue(LADDER_PREFIX .. "rungKeepAlong", ctx.settings.rungKeepAlong == true, true)
			-- Grip Animations: the saved id's entry, else (none saved, or one no longer in the list) Default.
			local function getGripIndex(saved)
				local index = 1
				for i, id in ipairs(ladderGripAnimationIDs) do
					if id == saved then index = i + 1 end
				end
				return index
			end
			configui.setValue(LADDER_PREFIX .. "climbGripAnimation", getGripIndex(ctx.settings.climbGripAnimation), true)
			configui.setValue(LADDER_PREFIX .. "animateSteps", ctx.settings.animateSteps == true, true)
		end,
		registerHandlers = function(helpers)
			ui.registerButtonSettingHandlers(LADDER_PREFIX, helpers)
			configui.onUpdate(LADDER_PREFIX .. "useGetOn", function(value)
				helpers.saveSetting("useGetOn", value == true)
				helpers.refresh()
			end)
			configui.onUpdate(LADDER_PREFIX .. "snapHands", function(value)
				helpers.saveSetting("snapHands", value == true)
				helpers.refresh()
			end)
			configui.onUpdate(LADDER_PREFIX .. "snapNear", function(value)
				helpers.saveSetting("snapNear", value == true)
				helpers.refresh()
			end)
			configui.onUpdate(LADDER_PREFIX .. "snapDistance", function(value) helpers.saveSetting("snapDistance", tonumber(value)) end)
			-- The id is saved, not the list position (the list follows the hands parameters file). Default saves "".
			configui.onUpdate(LADDER_PREFIX .. "climbGripAnimation", function(value)
				local index = tonumber(value) or 1
				helpers.saveSetting("climbGripAnimation", index > 1 and ladderGripAnimationIDs[index - 1] or "")
			end)
			configui.onUpdate(LADDER_PREFIX .. "rungGrip", function(value)
				helpers.saveSetting("rungGrip", value == true)
				helpers.refresh()
			end)
			configui.onUpdate(LADDER_PREFIX .. "sideGrip", function(value)
				helpers.saveSetting("sideGrip", value == true)
				helpers.refresh()
			end)
			configui.onUpdate(LADDER_PREFIX .. "sideStart", function(value) helpers.saveSetting("sideStart", tonumber(value)) end)
			configui.onUpdate(LADDER_PREFIX .. "sideSnap", function(value) helpers.saveSetting("sideSnap", value == true) end)
			configui.onUpdate(LADDER_PREFIX .. "rungKeepAlong", function(value) helpers.saveSetting("rungKeepAlong", value == true) end)
			-- Applies from the next time the player gets on a ladder.
			configui.onUpdate(LADDER_PREFIX .. "animateSteps", function(value) helpers.saveSetting("animateSteps", value == true) end)
		end,
	}

	-- Climbing's grip animations: those sent before this was loaded, then each change.
	setLadderGripAnimations(mechanismsModule.getHandAnimations())
	uevrUtils.registerUEVRCallback("on_hand_animation_ids_changed", function(info)
		if type(info) == "table" then setLadderGripAnimations(info.ids, info.labels) end
	end)
	return panel
end

return M
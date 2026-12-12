--[[
Usage
    Dev configuration panel for libs/grabbable. Loaded by grabbable.init() in developer mode only, which adds the tab:
        grabbable.init()

    Design
        One tab, "Grabbable Config Dev", for the game's grabbable (games make one grabbable.new call, serving both hands). Its
        settings follow a grab from start to end, one collapsible section each:
            Finding Items  - how a grip picks its item: Contact, Prompt, Ray (in priority order)
            Grip           - press handling (toggle grip, claim priorities)
            Flight         - the item flying into the hand
            Holding        - while it is in the hand (hand taken, hand to hand)
            Release        - throwing and dropping (kinematic fall or real physics, rescale)
            Collect        - collecting at the collect gesture
            Haptics        - every vibration in one place
        Settings are shared by both hands, except where hands differ by nature (what finds items, ray origin and display,
        dropping when the hand is taken): those are shown per hand.

    Values
        The panel shows the grabbable's effective values: the options given in code, with grabbable_parameters.json laid over
        them. A changed widget is reported to grabbable, which saves it in grabbable_parameters.json (the result, used in release
        builds too) and applies it at once. This panel's own file, dev/grabbable_config_dev.json, only keeps the widgets' state
        for development. Opening the panel saves nothing; Reset To Code Values empties grabbable_parameters.json. The Enabled
        checkbox turns the grabbable on and off live, and isn't saved: the game's code decides when it is on.
]]

local uevrUtils = require("libs/uevr_utils") -- also spliceableInlineArray, expandArray
local configui = require("libs/configui")

local M = {}

local configFileName = "dev/grabbable_config_dev"
local configTabLabel = "Grabbable Config Dev"
local widgetPrefix = "uevr_grabbable_"

-- Trace channels (ETraceTypeQuery) for the ray: the first two have engine names, the rest are the project's.
local TRACE_CHANNELS = {"Visibility", "Camera"}
for i = 3, 32 do TRACE_CHANNELS[#TRACE_CHANNELS + 1] = "TraceTypeQuery" .. i end

------------------- Layout helpers -------------------
local function id(name)
	return widgetPrefix .. name
end

-- A titled, boxed block inside a section.
local function beginBox(title)
	return spliceableInlineArray{
		{ widgetType = "indent", width = 10 }, { widgetType = "text", label = title }, { widgetType = "begin_rect" },
	}
end

local function endBox()
	return spliceableInlineArray{
		{ widgetType = "end_rect", additionalSize = 12, rounding = 5 }, { widgetType = "unindent", width = 10 }, { widgetType = "new_line" },
	}
end

local function section(name, label, initialOpen)
	return { widgetType = "tree_node", id = id(name), initialOpen = initialOpen == true, label = label }
end

local function sectionEnd()
	return { widgetType = "tree_pop" }
end

local function floatField(name, label, initialValue, speed, range)
	return { widgetType = "drag_float", id = id(name), label = label, speed = speed, range = range, initialValue = initialValue }
end

local function checkbox(name, label, initialValue)
	return { widgetType = "checkbox", id = id(name), label = label, initialValue = initialValue == true }
end

-- duration / frequency / amplitude, plus an on/off switch.
local function hapticBlock(name, title, enabled, duration, amplitude)
	return spliceableInlineArray{
		expandArray(beginBox, title),
			checkbox(name .. "_enabled", "Enabled", enabled),
			floatField(name .. "_duration", "Duration (s)", duration, 0.005, {0, 1}),
			floatField(name .. "_frequency", "Frequency (Hz)", 1000, 10, {0, 2000}),
			floatField(name .. "_amplitude", "Amplitude", amplitude, 0.01, {0, 1}),
		expandArray(endBox),
	}
end

-- How a hand's ray is shown. Each type has its own settings group, shown while it is chosen.
local INTERACTION_TYPES = {"None", "Laser Pointer", "Reticule", "Custom"}
local INTERACTION_TYPE_GROUPS = {[2] = "laser", [3] = "reticule", [4] = "custom"}
local DISPLAYS = {"none", "laser", "reticule", "custom"} -- grabbable's ray.display for each of INTERACTION_TYPES
local HANDS = {"left", "right"}

-- XINPUT buttons for the button combos: names and values (None is 0).
local BUTTON_NAMES = {"None", "A", "B", "X", "Y", "Left Shoulder", "Right Shoulder", "Left Thumb", "Right Thumb", "Start", "Back",
	"D-Pad Up", "D-Pad Down", "D-Pad Left", "D-Pad Right"}
local BUTTON_VALUES = {0, 0x1000, 0x2000, 0x4000, 0x8000, 0x0100, 0x0200, 0x0040, 0x0080, 0x0010, 0x0020, 0x0001, 0x0002, 0x0004, 0x0008}
-- A grip always has a button, so the grip combos leave out None.
local GRIP_BUTTON_NAMES = {table.unpack(BUTTON_NAMES, 2)}

-- What the grip presses grabbable takes are hidden from (libs/grip's Hide values).
local GRIP_HIDE_NAMES = {"The game", "The game and later mod input code", "Nothing (the game sees them)"}
local GRIP_HIDE_VALUES = {"game", "systems", "none"}

local function buttonCombo(name, label, selections)
	return { widgetType = "combo", id = id(name), label = label, selections = selections or BUTTON_NAMES, initialValue = 1, width = 150 }
end

local function typeGroup(hand, name)
	return id("ray_" .. hand .. "_" .. name .. "_group")
end

-- The ray's per-hand values: on/off, aim, and how it is shown.
local function rayHandBlock(hand, label)
	local p = "ray_" .. hand .. "_"
	return spliceableInlineArray{
		{ widgetType = "tree_node", id = id("ray_" .. hand), initialOpen = true, label = label },
			checkbox(p .. "enabled", "Enabled", true),
			{ widgetType = "drag_float3", id = id(p .. "location_offset"), label = "Location Offset (cm, fwd/right/up)", speed = 0.1, range = {-100, 100}, initialValue = {0, 0, 0} },
			{ widgetType = "drag_float3", id = id(p .. "rotation_offset"), label = "Rotation Offset (pitch/yaw/roll)", speed = 0.5, range = {-180, 180}, initialValue = {0, 0, 0} },
			{ widgetType = "combo", id = id(p .. "interaction_type"), label = "Interaction Type", selections = INTERACTION_TYPES, initialValue = 1, width = 150 },
			{ widgetType = "begin_group", id = typeGroup(hand, "laser"), isHidden = true }, { widgetType = "indent", width = 20 },
				{ widgetType = "input_text", id = id(p .. "laser_color"), label = "Color (#RRGGBBAA)", initialValue = "#4080FFFF", width = 120 },
				{ widgetType = "input_text", id = id(p .. "laser_target_color"), label = "On Item Color (#RRGGBBAA)", initialValue = "#40FF80FF", width = 120 },
				checkbox(p .. "laser_emissive", "Emissive", true),
				checkbox(p .. "laser_only_on_item", "Only While On An Item", false),
			{ widgetType = "unindent", width = 20 }, { widgetType = "end_group" },
			{ widgetType = "begin_group", id = typeGroup(hand, "reticule"), isHidden = true }, { widgetType = "indent", width = 20 },
				{ widgetType = "input_text", id = id(p .. "reticule_mesh"), label = "Mesh", initialValue = "StaticMesh /Engine/BasicShapes/Sphere.Sphere", width = 300 },
				{ widgetType = "input_text", id = id(p .. "reticule_material"), label = "Material (empty: mesh's own)", initialValue = "", width = 300 },
				{ widgetType = "drag_float3", id = id(p .. "reticule_scale"), label = "Scale", speed = 0.001, range = {0.001, 5}, initialValue = {0.02, 0.02, 0.02} },
				floatField(p .. "reticule_target_scale", "On Item Scale (x)", 1.5, 0.01, {0.1, 10}),
				checkbox(p .. "reticule_only_on_item", "Only While On An Item", false),
			{ widgetType = "unindent", width = 20 }, { widgetType = "end_group" },
			{ widgetType = "begin_group", id = typeGroup(hand, "custom"), isHidden = true }, { widgetType = "indent", width = 20 },
				{ widgetType = "text", id = id(p .. "custom_info"), label = "Drawn by the game's code (ray.draw): -" },
			{ widgetType = "unindent", width = 20 }, { widgetType = "end_group" },
		{ widgetType = "tree_pop" },
	}
end

------------------- Layout -------------------
local function getConfigWidgets()
	return spliceableInlineArray{
		{ widgetType = "new_line" },
		-- The game's grabbable: whether it is on (live only).
		{ widgetType = "indent", width = 10 },
		checkbox("enabled", "Enabled", true),
		{ widgetType = "unindent", width = 10 },
		{ widgetType = "new_line" },

		-- Live, read-only: what each hand is doing.
		expandArray(beginBox, "Live Status"),
			{ widgetType = "text", id = id("status_left"), label = "Left:  -" },
			{ widgetType = "text", id = id("status_right"), label = "Right: -" },
		expandArray(endBox),

		section("finding", "Finding Items", true),
			{ widgetType = "text", label = "A grip takes the first of: Contact, Prompt (if grabbable), Ray, Prompt (not grabbable: interact button)." },
			{ widgetType = "new_line" },
			section("contact", "Contact (touch)"),
				{ widgetType = "text", label = "Enabled for:" },
				{ widgetType = "same_line" },
				checkbox("touch_enabled_left", "Left Hand", false),
				{ widgetType = "same_line" },
				checkbox("touch_enabled_right", "Right Hand", false),
				floatField("touch_distance", "Reach (cm, sphere overlap only)", 15, 0.5, {1, 100}),
				floatField("touch_flight_time", "Flight Time (s)", 0.1, 0.01, {0, 2}),
				{ widgetType = "text", id = id("touch_contacts_info"), label = "Contacts from: -" },
			sectionEnd(),
			section("prompt", "Prompt (game interaction target)"),
				{ widgetType = "text", label = "Enabled for:" },
				{ widgetType = "same_line" },
				checkbox("prompt_enabled_left", "Left Hand", true),
				{ widgetType = "same_line" },
				checkbox("prompt_enabled_right", "Right Hand", true),
				{ widgetType = "text", id = id("prompt_info"), label = "Interaction target: -" },
				buttonCombo("interact_button", "Interact Button (held on a target it can't grab)"),
			sectionEnd(),
			section("ray", "Ray", true),
				expandArray(rayHandBlock, "left", "Left Hand"),
				expandArray(rayHandBlock, "right", "Right Hand"),
				floatField("ray_max_distance", "Max Distance (cm)", 500, 5, {10, 5000}),
				floatField("ray_assist_radius", "Aim Assist Radius (cm, 0 = off)", 0, 0.5, {0, 50}),
				floatField("ray_hold_time", "Target Hold Time (s)", 0.15, 0.01, {0, 1}),
				{ widgetType = "combo", id = id("ray_channel"), label = "Trace Channel", selections = TRACE_CHANNELS, initialValue = 1, width = 200 },
				checkbox("ray_trace_complex", "Trace Complex", false),
				{ widgetType = "text", id = id("ray_highlight_info"), label = "Item highlight: -" },
				{ widgetType = "text", label = "Ray haptic: see Haptics." },
			sectionEnd(),
		sectionEnd(),

		section("grip", "Grip"),
			checkbox("toggle_grip", "Toggle Grip (dev: press to grab, press again to drop)", false),
			buttonCombo("grip_button_left", "Left Grip Button", GRIP_BUTTON_NAMES),
			buttonCombo("grip_button_right", "Right Grip Button", GRIP_BUTTON_NAMES),
			{ widgetType = "combo", id = id("grip_hide"), label = "Hide Grabbing Grip Presses From", selections = GRIP_HIDE_NAMES, initialValue = 1, width = 250 },
			{ widgetType = "drag_int", id = id("claim_priority"), label = "Claim Priority", speed = 1, range = {0, 1000}, initialValue = 100 },
			{ widgetType = "drag_int", id = id("held_priority"), label = "Held Priority", speed = 1, range = {0, 1000}, initialValue = 200 },
			{ widgetType = "drag_int", id = id("handoff_priority"), label = "Hand To Hand Priority", speed = 1, range = {0, 1000}, initialValue = 200 },
		sectionEnd(),

		section("flight", "Flight"),
			floatField("flight_time", "Flight Time (s)", 0.4, 0.01, {0, 3}),
			floatField("flight_distance", "Full-Time Distance (cm, 0 = off)", 0, 1, {0, 1000}),
			floatField("min_flight_time", "Min Flight Time (s)", 0.03, 0.005, {0, 1}),
			floatField("arc_height", "Arc Height (cm)", 15, 0.5, {0, 200}),
			checkbox("catch_enabled", "Catch Moving Items Straight To Hand", true),
			floatField("catch_flight_time", "Catch Flight Time (s)", 0, 0.01, {0, 1}),
			floatField("catch_speed", "Catch Speed (cm/s)", 100, 5, {0, 2000}),
		sectionEnd(),

		section("holding", "Holding"),
			{ widgetType = "text", label = "Drop when the game puts something else in the hand:" },
			checkbox("drop_when_taken_left", "Left Hand", false),
			{ widgetType = "same_line" },
			checkbox("drop_when_taken_right", "Right Hand", false),
			floatField("handoff_distance", "Hand To Hand Distance (cm, 0 = off)", 15, 0.5, {0, 100}),
		sectionEnd(),

		section("release", "Release"),
			expandArray(beginBox, "Throw"),
				floatField("throw_scale", "Speed Scale", 1.3, 0.01, {0.1, 5}),
				floatField("throw_window", "Measure Window (s)", 0.06, 0.005, {0.01, 0.5}),
				floatField("sample_history", "Sample History (s)", 0.2, 0.01, {0.05, 1}),
				floatField("throw_min_speed", "Min Speed (cm/s, slower drops)", 100, 5, {0, 2000}),
				floatField("throw_max_speed", "Max Speed (cm/s)", 1500, 10, {100, 10000}),
			expandArray(endBox),
			expandArray(beginBox, "Drop"),
				{ widgetType = "combo", id = id("drop_mode"), label = "Released Items Use", selections = {"Kinematic Fall", "Real Physics"}, initialValue = 1, width = 200 },
				{ widgetType = "begin_group", id = id("kinematic_group"), isHidden = false },
					floatField("gravity", "Gravity (cm/s^2)", 980, 10, {0, 5000}),
					floatField("max_fall_distance", "Max Fall (cm)", 1000, 10, {0, 10000}),
					floatField("floor_normal_z", "Floor Normal Z", 0.7, 0.01, {0, 1}),
				{ widgetType = "end_group" },
				{ widgetType = "begin_group", id = id("physics_group"), isHidden = true },
					{ widgetType = "text", id = id("physics_info"), label = "Physics: -" },
					{ widgetType = "text", label = "Changing a value below turns on managed physics if the game didn't use it." },
					floatField("physics_linear_damping", "Linear Damping", 0, 0.01, {0, 20}),
					floatField("physics_angular_damping", "Angular Damping", 0, 0.01, {0, 20}),
					{ widgetType = "text", label = "Lock Rotation:" },
					checkbox("physics_lock_roll", "Roll", false), { widgetType = "same_line" },
					checkbox("physics_lock_pitch", "Pitch", false), { widgetType = "same_line" },
					checkbox("physics_lock_yaw", "Yaw", false),
					floatField("physics_settle_min_time", "Settle Min Time (s)", 0.5, 0.05, {0, 10}),
				{ widgetType = "end_group" },
			expandArray(endBox),
			expandArray(beginBox, "Back To Own Size"),
				checkbox("keep_drop_scale", "Keep Size At Release", false),
				floatField("drop_rescale_time", "Rescale Time (s)", 0.5, 0.01, {0, 5}),
				floatField("drop_rescale_ease", "Rescale Ease Power", 1, 0.1, {1, 5}),
				floatField("drop_rescale_delay", "Rescale Delay (s)", 0, 0.01, {0, 5}),
			expandArray(endBox),
		sectionEnd(),

		section("collect", "Collect"),
			{ widgetType = "text", id = id("collect_info"), label = "Collect by: -" },
			buttonCombo("collect_button", "Collect Button (pressed for Button Frames)"),
			{ widgetType = "drag_int", id = id("collect_frames"), label = "Button Frames", speed = 1, range = {1, 60}, initialValue = 6 },
			floatField("collect_timeout", "Timeout (s, then dropped)", 0.5, 0.05, {0.1, 5}),
		sectionEnd(),

		section("haptics", "Haptics"),
			expandArray(hapticBlock, "haptic_arrive", "Item Reaches Hand", true, 0.03, 0.3),
			expandArray(hapticBlock, "haptic_collect", "Item Collected", false, 0.05, 1),
			expandArray(hapticBlock, "haptic_ray", "Ray Moves Onto Item", false, 0.02, 0.2),
		sectionEnd(),


		{ widgetType = "new_line" },
		{ widgetType = "indent", width = 10 },
		{ widgetType = "button", id = id("reset_to_code"), label = "Reset To Code Values", size = {180, 22} },
		{ widgetType = "unindent", width = 10 },
	}
end

function M.getConfigurationWidgets(options)
	return configui.applyOptionsToConfigWidgets(getConfigWidgets(), options)
end

function M.showConfiguration(saveFileName, options)
	configui.createConfigPanel(configTabLabel, saveFileName or configFileName, spliceableInlineArray{expandArray(M.getConfigurationWidgets, options)})
end

------------------- Values -------------------
-- Each widget and the parameter it sets: a key path in grabbable_parameters.json (following grabbable.new's options, hands as
-- "left"/"right"), and how a value converts each way (default: as it is).
local bindings = {}

local function bind(name, key, toParam, toWidget)
	bindings[#bindings + 1] = {id = id(name), key = key, toParam = toParam, toWidget = toWidget}
end

-- A drag_float3 value as an array of three numbers.
local function toArray(value)
	local native = uevrUtils.getNativeValue(value)
	if type(native) ~= "table" then return {0, 0, 0} end
	return {native[1] or native.X or 0, native[2] or native.Y or 0, native[3] or native.Z or 0}
end

local function fromVector(value)
	return {value.X or value[1] or 0, value.Y or value[2] or 0, value.Z or value[3] or 0}
end

local function fromRotator(value)
	return {value.Pitch or value[1] or 0, value.Yaw or value[2] or 0, value.Roll or value[3] or 0}
end

local function toDisplay(index)
	return DISPLAYS[index] or "none"
end

local function fromDisplay(display)
	for index, name in ipairs(DISPLAYS) do
		if name == display then return index end
	end
	return 1
end

for _, hand in ipairs(HANDS) do
	local p = "ray_" .. hand .. "_"
	local function rayKey(...) return {"ray", "perHand", hand, ...} end
	bind("touch_enabled_" .. hand, {"touch", "enabled", hand})
	bind("prompt_enabled_" .. hand, {"prompt", "enabled", hand})
	bind("drop_when_taken_" .. hand, {"dropWhenHandTaken", hand})
	bind(p .. "enabled", rayKey("enabled"))
	bind(p .. "location_offset", rayKey("locationOffset"), toArray, fromVector)
	bind(p .. "rotation_offset", rayKey("rotationOffset"), toArray, fromRotator)
	bind(p .. "interaction_type", rayKey("display"), toDisplay, fromDisplay)
	bind(p .. "laser_color", rayKey("beam", "color"))
	bind(p .. "laser_target_color", rayKey("beam", "targetColor"))
	bind(p .. "laser_emissive", rayKey("beam", "useEmissive"))
	bind(p .. "laser_only_on_item", rayKey("beam", "onlyOnItem"))
	bind(p .. "reticule_mesh", rayKey("reticule", "mesh"))
	bind(p .. "reticule_material", rayKey("reticule", "material"))
	bind(p .. "reticule_scale", rayKey("reticule", "scale"), toArray, fromVector)
	bind(p .. "reticule_target_scale", rayKey("reticule", "targetScale"))
	bind(p .. "reticule_only_on_item", rayKey("reticule", "onlyOnItem"))
end
bind("touch_distance", {"touch", "distance"})
bind("touch_flight_time", {"touch", "flightTime"})
bind("ray_max_distance", {"ray", "maxDistance"})
bind("ray_assist_radius", {"ray", "assistRadius"})
bind("ray_hold_time", {"ray", "holdTime"})
bind("ray_channel", {"ray", "collisionChannel"}, function(index) return index - 1 end, function(channel) return channel + 1 end)
bind("ray_trace_complex", {"ray", "traceComplex"})
-- Button combos: the index into BUTTON_VALUES (offset by one for the grip combos, which have no None) and the XINPUT value.
local function buttonIndex(value, offset)
	for index, button in ipairs(BUTTON_VALUES) do
		if button == value then return math.max(index - offset, 1) end
	end
	return 1
end
bind("interact_button", {"interactButton"}, function(index) return BUTTON_VALUES[index] or 0 end, function(value) return buttonIndex(value, 0) end)
bind("collect_button", {"collectButton"}, function(index) return BUTTON_VALUES[index] or 0 end, function(value) return buttonIndex(value, 0) end)
for _, hand in ipairs(HANDS) do
	bind("grip_button_" .. hand, {"gripButton", hand}, function(index) return BUTTON_VALUES[index + 1] end, function(value) return buttonIndex(value, 1) end)
end
bind("grip_hide", {"gripHide"}, function(index) return GRIP_HIDE_VALUES[index] or "game" end, function(value)
	for index, hide in ipairs(GRIP_HIDE_VALUES) do
		if hide == value then return index end
	end
	return 1
end)
bind("toggle_grip", {"toggleGrip"})
bind("claim_priority", {"claimPriority"})
bind("held_priority", {"heldPriority"})
bind("handoff_priority", {"handoffPriority"})
bind("flight_time", {"flightTime"})
bind("flight_distance", {"flightDistance"})
bind("min_flight_time", {"minFlightTime"})
bind("arc_height", {"arcHeight"})
bind("catch_speed", {"catchSpeed"})
bind("handoff_distance", {"handoffDistance"})
bind("throw_scale", {"throwScale"})
bind("throw_window", {"throwWindow"})
bind("sample_history", {"sampleHistory"})
bind("throw_min_speed", {"throwMinSpeed"})
bind("throw_max_speed", {"throwMaxSpeed"})
bind("drop_mode", {"realPhysics"}, function(index) return index == 2 end, function(real) return real and 2 or 1 end)
bind("gravity", {"gravity"})
bind("max_fall_distance", {"maxFallDistance"})
bind("floor_normal_z", {"floorNormalZ"})
bind("physics_linear_damping", {"physics", "linearDamping"})
bind("physics_angular_damping", {"physics", "angularDamping"})
bind("physics_lock_roll", {"physics", "lockRotation", "roll"})
bind("physics_lock_pitch", {"physics", "lockRotation", "pitch"})
bind("physics_lock_yaw", {"physics", "lockRotation", "yaw"})
bind("physics_settle_min_time", {"physics", "settleMinTime"})
bind("keep_drop_scale", {"keepDropScale"})
bind("drop_rescale_time", {"dropRescaleTime"})
bind("drop_rescale_ease", {"dropRescaleEase"})
bind("drop_rescale_delay", {"dropRescaleDelay"})
bind("collect_frames", {"collectFrames"})
bind("collect_timeout", {"collectTimeout"})
for name, key in pairs({haptic_arrive = {"arriveHaptic"}, haptic_collect = {"collectHaptic"}, haptic_ray = {"ray", "haptic"}}) do
	for _, field in ipairs({"enabled", "duration", "frequency", "amplitude"}) do
		local fieldKey = {}
		for _, part in ipairs(key) do fieldKey[#fieldKey + 1] = part end
		fieldKey[#fieldKey + 1] = field
		bind(name .. "_" .. field, fieldKey)
	end
end

-- grabbable's callbacks (see init): onParameterChanged(key, value), onReset(), onSetEnabled(value).
local callbacks = {}

local function report(name, ...)
	local callback = callbacks[name]
	if callback ~= nil then callback(...) end
end

local function getPath(value, key)
	for _, field in ipairs(key) do
		if type(value) ~= "table" then return nil end
		value = value[field]
	end
	return value
end

-- Shows each hand the settings of the interaction type it has chosen, and the chosen drop mode's settings.
local function refreshGroups()
	for _, hand in ipairs(HANDS) do
		local index = configui.getValue(id("ray_" .. hand .. "_interaction_type"))
		for groupIndex, name in pairs(INTERACTION_TYPE_GROUPS) do
			configui.setHidden(typeGroup(hand, name), index ~= groupIndex)
		end
	end
	local realPhysics = configui.getValue(id("drop_mode")) == 2
	configui.setHidden(id("kinematic_group"), realPhysics)
	configui.setHidden(id("physics_group"), not realPhysics)
end

-- Shows a grabbable's effective values (view, in the parameters file's layout) and what its code supplies (info). Nothing set
-- here is reported, so nothing is saved.
function M.setValues(view, info)
	for _, binding in ipairs(bindings) do
		local value = getPath(view, binding.key)
		if value ~= nil then
			if binding.toWidget ~= nil then value = binding.toWidget(value) end
			configui.setValue(binding.id, value, true)
		end
	end
	local catch = view.catchFlightTime
	configui.setValue(id("catch_enabled"), catch ~= false, true)
	if type(catch) == "number" then configui.setValue(id("catch_flight_time"), catch, true) end
	if info ~= nil then
		configui.setLabel(id("touch_contacts_info"), info.touchContacts)
		configui.setLabel(id("prompt_info"), info.prompt)
		configui.setLabel(id("ray_highlight_info"), info.rayHighlight)
		configui.setLabel(id("physics_info"), info.physics)
		configui.setLabel(id("collect_info"), info.collect)
		for _, hand in ipairs(HANDS) do configui.setLabel(id("ray_" .. hand .. "_custom_info"), info.rayDraw) end
	end
	refreshGroups()
end

local shownStatus = {}
-- A hand's Live Status line; the label only changes when its text does.
function M.setStatus(hand, text)
	if shownStatus[hand] == text then return end
	shownStatus[hand] = text
	configui.setLabel(id("status_" .. hand), (hand == "left" and "Left:  " or "Right: ") .. text)
end

local shownEnabled = nil
-- Keeps the Enabled checkbox in step with the grabbable, which the game's code turns on and off.
function M.setEnabled(value)
	if shownEnabled == value then return end
	shownEnabled = value
	configui.setValue(id("enabled"), value, true)
end

-- Called by grabbable.init in developer mode, with grabbable's callbacks.
function M.init(grabbableCallbacks)
	callbacks = grabbableCallbacks or {}
	M.showConfiguration(configFileName)
	refreshGroups()
end

-- A changed widget is reported to grabbable, which saves it. onUpdate runs only for changes made in the panel, not when it loads
-- its own file or when setValues shows values.
for _, binding in ipairs(bindings) do
	configui.onUpdate(binding.id, function(value)
		if binding.toParam ~= nil then value = binding.toParam(value) end
		report("onParameterChanged", binding.key, value)
	end)
end
-- Catch Flight Time is false (a normal flight) while the catch checkbox is off.
configui.onUpdate(id("catch_enabled"), function(value)
	report("onParameterChanged", {"catchFlightTime"}, value == true and (configui.getValue(id("catch_flight_time")) or 0) or false)
end)
configui.onUpdate(id("catch_flight_time"), function(value)
	if configui.getValue(id("catch_enabled")) ~= false then report("onParameterChanged", {"catchFlightTime"}, value) end
end)
configui.onUpdate(id("enabled"), function(value)
	shownEnabled = value == true
	report("onSetEnabled", value == true)
end)
configui.onUpdate(id("reset_to_code"), function()
	report("onReset")
end)

-- Panel behavior only: the interaction type and drop mode groups follow their combos.
for _, hand in ipairs(HANDS) do
	configui.onCreateOrUpdate(id("ray_" .. hand .. "_interaction_type"), refreshGroups)
end
configui.onCreateOrUpdate(id("drop_mode"), refreshGroups)

return M

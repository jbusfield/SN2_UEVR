--[[
Code shared by more than one of libs/mechanisms' types (libs/mechanisms/dial, libs/mechanisms/switch, ...), which require it. Not a
type: libs/mechanisms doesn't load it itself. Each section says which types use it.

Stick input (Dial, Switch): their stick inputs, and the stick to push until the game has a dial or switch where the hand put it.
    common.CUSTOM_INPUT                 "custom": the game code moves the game (setValue); libs/mechanisms' DIAL_CUSTOM_INPUT
    common.INPUTS                       list of {id, label, field}: None, Custom, then each stick axis; libs/mechanisms' DIAL_INPUTS
    common.inputFields[id] -> field     a stick input's field in the XInput frame (sThumbLX...), nil for None and Custom
    common.toPosition(value, count)     a share of the travel (0 to 1) as its nearest position (0 to count - 1)
    common.stickToward(value, position, count, current) -> stick   the stick to push, positive toward up (see below)
    common.STICK_FULL                   a stick pushed fully

Values, frames, settings and buttons (libs/mechanisms itself and every type):
    common.HANDS                        {Handed.Left, Handed.Right}
    common.TAP_DURATION                 seconds a tapped button is held
    common.SIDE_SPOTS_SUFFIX            added to a Ladder's hand spots' accessory key for its side hand spots
    common.default(value, fallback)     value, else fallback when it is nil
    common.xyz(value, fallback) -> {x, y, z}    a table given as {1, 2, 3} or {x =, y =, z =}; fallback when it isn't a table
    common.readFrameAxes(frame) -> axes|nil     an actor's or scene component's origin and axes, read once
    common.toAxesSpace(axes, location) -> x, y, z       a world location in those axes (no game calls)
    common.pickSetting(override, entry, key)    a setting: the variation's own (override), else the entry's (the Default)
    common.getSpotOwners(actor) -> list         the thing, then what it is attached to, and so on (Hand Spots On's owners)
    common.resolveSpotComponent(actor, id) -> component|nil     a saved Hand Spots On choice ("<depth>:<name>") on a thing
    common.pressEntryButton(state, index)       presses libs/mechanisms' BUTTONS[index] in an XInput state (a trigger fully)
    common.BUTTON_IDS                   the System Toggle ids of libs/mechanisms' BUTTONS, in the same order ("a" ... "rightTrigger")
    common.buttonIndexOf(id) -> index|nil       a button id's index into libs/mechanisms' BUTTONS
    common.toSystemToggleId(value) -> id        a saved System Toggle value as an id (an old button index as its id, 0 as "none")
    common.tapButton(owner, index)      presses BUTTONS[index] for the game for TAP_DURATION (one tap per owner at a time), whether the
                                        mechanism is still held or not; nothing while libs/mechanisms is off or paused
    common.POST_INPUT_PRIORITY          the post-input priority the game's buttons are pressed at (after the other input callbacks)

Game adapter (Ladder, Dial, Switch, PushButton):
    common.callTable(adapter, tableName, name, ...)     a function of the adapter's table for a type (adapter.dial, ...), called
                                                        with ...; nil when it has none
    common.callBehavior(tableCall, name, actor, facts, ...)     a function of a thing's resolved behavior (facts.behavior), called
                                                        with the actor; without a behavior, tableCall(name, actor, facts, ...)
    common.getCapabilities(behavior) -> {custom, feedback}      whether a behavior can set the thing (setValue) and read it
                                                        (getValue), for the config UI

Finding things (Dial, Switch, PushButton):
    common.findStageActor(findNearestAcceptedActor, stage, accept) -> actor|nil     a stage's thing: the entry's nearest within 5
                                                        meters of the camera that accept says yes to; with more than one, the
                                                        one whose hand spot a hand reaches; one no hand holds is passed to the
                                                        stage driver's whileIdle

Hands (Dial, Switch, Ladder):
    common.getWorkingHand(mechanism, current) -> hand|nil       the hand working it: current while it still holds on, else the
                                                        last of the hands holding on
    common.readPose(index) -> position, rotation | nil  a device's raw tracking-space pose (metres; x right, y up, z back), valid
                                                        until the next read; nil while it isn't tracked

Release (Switch, PushButton):
    common.newFinishWatch(adapterCall, getActorState, busyState) -> watch      "the game finished" for When The Game Finishes:
                                                        watch.isDone(actor) is the game adapter's isFinished, else the game having
                                                        been busy with the thing (getActorState == busyState) and no longer being;
                                                        watch.reset() as it engages

Disable Mechanisms (Dial, Switch):
    common.releaseOnPause(instances, release, typeName)     lets go of every mechanism of the type held when Disable Mechanisms is
                                                        ticked (libs/mechanisms' mechanisms_paused event)
]]

local uevrUtils = require("libs/uevr_utils")

local M = {}

local HANDS = {Handed.Left, Handed.Right}

------------------- Values, frames, settings and buttons (libs/mechanisms and every type) -------------------
M.HANDS = HANDS
M.TAP_DURATION = 0.15 -- seconds a tapped button is held
-- A Ladder's side hand spots are saved under its hand spots' accessory key with this added (Mechanism:getSideAccessoryKey).
M.SIDE_SPOTS_SUFFIX = "_sides"

function M.default(value, fallback)
	if value == nil then return fallback end
	return value
end

-- {x, y, z} from a table given either as {1, 2, 3} or {x = 1, y = 2, z = 3}.
function M.xyz(value, fallback)
	if type(value) ~= "table" then return fallback end
	return {x = tonumber(value.x or value[1]) or 0, y = tonumber(value.y or value[2]) or 0, z = tonumber(value.z or value[3]) or 0}
end

-- A mechanism's zone is fixed to a frame: an actor or a scene component. Hand positions are expressed in its axes.
-- The frame's origin and axes, read from the game once so several locations can be put in them (readFrameAxes, then
-- toAxesSpace for each location). nil when the frame is neither an actor nor a scene component, or a read fails.
function M.readFrameAxes(frame)
	if frame == nil then return nil end
	local origin, forward, right, up
	if frame.K2_GetActorLocation ~= nil then
		origin, forward, right, up = frame:K2_GetActorLocation(), frame:GetActorForwardVector(), frame:GetActorRightVector(), frame:GetActorUpVector()
	elseif frame.K2_GetComponentLocation ~= nil then
		origin, forward, right, up = frame:K2_GetComponentLocation(), frame:GetForwardVector(), frame:GetRightVector(), frame:GetUpVector()
	end
	if origin == nil or forward == nil or right == nil or up == nil then return nil end
	return {origin = origin, forward = forward, right = right, up = up}
end
M.readFrameAxes = uevrUtils.profiler:wrap("MECHANISMS: readFrameAxes", M.readFrameAxes)

-- A world location in axes from readFrameAxes. No game calls.
function M.toAxesSpace(axes, location)
	if axes == nil or location == nil then return nil end
	local origin, forward, right, up = axes.origin, axes.forward, axes.right, axes.up
	local dx, dy, dz = location.X - origin.X, location.Y - origin.Y, location.Z - origin.Z
	return dx * forward.X + dy * forward.Y + dz * forward.Z, dx * right.X + dy * right.Y + dz * right.Z, dx * up.X + dy * up.Y + dz * up.Z
end

-- A setting: the variation's own when it has settings of its own, else the entry's (the Default).
function M.pickSetting(override, entry, key)
	local value = nil
	if override ~= nil then value = override[key] end
	if value == nil and entry ~= nil then value = entry[key] end
	return value
end

-- Hand Spots On (spotComponent): the scene components a thing's hand spots can be on, the thing's and those of what it is attached
-- to (a part that moves on its parent's mesh, e.g. a door handle on a vehicle's), up to SPOT_PARENT_DEPTH actors up. A choice is
-- saved as "<depth>:<property name>", so it is found again on every thing of the variation.
local SPOT_PARENT_DEPTH = 2

-- The thing, then what it is attached to, and so on.
function M.getSpotOwners(actor)
	local owners = {actor}
	local current = actor
	for _ = 1, SPOT_PARENT_DEPTH do
		local parent = uevrUtils.getValid(current:GetAttachParentActor())
		if parent == nil then break end
		owners[#owners + 1] = parent
		current = parent
	end
	return owners
end

-- A saved choice's component on a thing, or nil when it isn't there.
function M.resolveSpotComponent(actor, id)
	local depth, name = string.match(id, "^(%d+):(.+)$")
	local owner = depth ~= nil and M.getSpotOwners(actor)[tonumber(depth) + 1] or nil
	return owner ~= nil and uevrUtils.getValid(owner, {name}) or nil
end

-- libs/mechanisms' BUTTONS as XInput button bits, by index (made when first needed: the XInput globals); its triggers (9, 10) are
-- analog values instead.
local buttonValues = nil
local TRIGGER_BUTTONS = {[9] = "bLeftTrigger", [10] = "bRightTrigger"}
local TRIGGER_FULL = 255

-- Presses an entry's button (an index into libs/mechanisms' BUTTONS) in an XInput state.
function M.pressEntryButton(state, index)
	local trigger = TRIGGER_BUTTONS[tonumber(index) or 1]
	if trigger ~= nil then
		state.Gamepad[trigger] = TRIGGER_FULL
		return
	end
	if buttonValues == nil then
		buttonValues = {XINPUT_GAMEPAD_A, XINPUT_GAMEPAD_B, XINPUT_GAMEPAD_X, XINPUT_GAMEPAD_Y, XINPUT_GAMEPAD_LEFT_SHOULDER,
			XINPUT_GAMEPAD_RIGHT_SHOULDER, XINPUT_GAMEPAD_LEFT_THUMB, XINPUT_GAMEPAD_RIGHT_THUMB}
	end
	uevrUtils.pressButton(state, buttonValues[tonumber(index) or 1] or buttonValues[1])
end

-- System Toggle (libs/mechanisms.getSystemToggleBase): the ids of libs/mechanisms' BUTTONS, in the same order. Saved by id.
M.BUTTON_IDS = {"a", "b", "x", "y", "leftBumper", "rightBumper", "leftThumb", "rightThumb", "leftTrigger", "rightTrigger"}

function M.buttonIndexOf(id)
	for index, buttonID in ipairs(M.BUTTON_IDS) do
		if buttonID == id then return index end
	end
	return nil
end

-- A saved System Toggle value as an id. PushButton saved its System Toggle as a button's index (0: none) before it was saved by id.
function M.toSystemToggleId(value)
	local index = tonumber(value)
	if index ~= nil then return M.BUTTON_IDS[index] or "none" end
	if type(value) == "string" and value ~= "" then return value end
	return "none"
end

-- Button taps for the game (System Toggle's buttons): pressed post-input, so remaps don't change them, for TAP_DURATION from the tap,
-- whether the mechanism is still held or not. One per owner (a mechanism or a driver) at a time. libs/mechanisms says whether they
-- may reach the game (setTapAllowed: on and not paused). Registered with the first tap.
M.POST_INPUT_PRIORITY = -100
local taps = {}
local tapsHooked = false
local tapAllowed = function() return true end

function M.setTapAllowed(fn)
	if type(fn) == "function" then tapAllowed = fn end
end

local function pressTaps(_, userIndex, state)
	if userIndex ~= 0 or state == nil or state.Gamepad == nil or next(taps) == nil or not tapAllowed() then return end
	for _, tap in pairs(taps) do M.pressEntryButton(state, tap.button) end
end

local function countTaps(_, delta)
	for owner, tap in pairs(taps) do
		tap.remaining = tap.remaining - (tonumber(delta) or 0)
		if tap.remaining <= 0 then taps[owner] = nil end
	end
end

function M.tapButton(owner, index)
	if owner == nil or tonumber(index) == nil then return end
	taps[owner] = {button = tonumber(index), remaining = M.TAP_DURATION}
	if tapsHooked then return end
	tapsHooked = true
	uevrUtils.registerOnPostInputGetStateCallback(pressTaps, M.POST_INPUT_PRIORITY)
	uevrUtils.registerPostEngineTickCallback(countTaps)
	uevrUtils.registerPreLevelChangeCallback(function() taps = {} end)
end

------------------- Stick input (Dial, Switch) -------------------
M.STICK_FULL = 32767
local VALUE_TOLERANCE = 0.02 -- how near the hand's value a stepless dial has to be before a stick input stops pushing

-- A dial's input (dialDriver's getSettings input, the Dial type's dialInput): Custom, where the game code moves the game (setValue),
-- or a stick axis of the input frame, which this module pushes until the game has the dial where the hand turned it (getValue). New
-- ones go at the end: entries save the id.
M.CUSTOM_INPUT = "custom"
M.INPUTS = {
	{id = "none", label = "None (grip only)"},
	{id = M.CUSTOM_INPUT, label = "Custom"},
	{id = "leftX", label = "Left Stick Left/Right", field = "sThumbLX"},
	{id = "leftY", label = "Left Stick Up/Down", field = "sThumbLY"},
	{id = "rightX", label = "Right Stick Left/Right", field = "sThumbRX"},
	{id = "rightY", label = "Right Stick Up/Down", field = "sThumbRY"},
}
M.inputFields = {}
for _, input in ipairs(M.INPUTS) do
	if input.field ~= nil then M.inputFields[input.id] = input.field end
end

-- A share of a dial's travel (0 to 1) as its nearest position (0 to count - 1).
function M.toPosition(value, count)
	return math.max(0, math.min(count - 1, math.floor(value * (count - 1) + 0.5)))
end

-- The stick a stick input pushes until the game has a dial or switch where the hand moved it (dialDriver, switchDriver): toward the
-- hand's position from the game's (with count positions), or with no positions toward the hand's value within VALUE_TOLERANCE, so a
-- step is never overshot; 0 once there, and while where the game has it isn't known (current nil). Positive (right, up) is toward
-- up: the types' Stick Reversed setting turns it round.
function M.stickToward(value, position, count, current)
	if current == nil then return 0 end
	local want = 0
	if count >= 2 then
		local at = M.toPosition(current, count)
		if position > at then want = 1 elseif position < at then want = -1 end
	elseif value > current + VALUE_TOLERANCE then
		want = 1
	elseif value < current - VALUE_TOLERANCE then
		want = -1
	end
	return want * M.STICK_FULL
end

------------------- Game adapter (Ladder, Dial, Switch, PushButton) -------------------
-- The answer of a function of the adapter's table for a type (e.g. adapter.dial), or nil when it has none.
function M.callTable(adapter, tableName, name, ...)
	local facts = adapter ~= nil and adapter[tableName] or nil
	local fn = type(facts) == "table" and facts[name] or nil
	if type(fn) ~= "function" then return nil end
	return fn(...)
end

-- A function of the thing's resolved behavior (called with the actor), else the adapter table's through tableCall (with the actor
-- and the thing's facts).
function M.callBehavior(tableCall, name, actor, facts, ...)
	if facts.behavior == nil then return tableCall(name, actor, facts, ...) end
	local fn = facts.behavior[name]
	if fn then return fn(actor, ...) end
end

-- Editor capabilities of a behavior (the same one a grab uses): custom (setValue) and feedback (getValue).
function M.getCapabilities(behavior)
	return {custom = type(behavior.setValue) == "function", feedback = type(behavior.getValue) == "function"}
end

------------------- Finding things (Dial, Switch, PushButton) -------------------
-- A stage's thing: the entry's nearest within 5 meters of the camera that accept says yes to, whatever the game shows
-- (findNearestAcceptedActor, libs/mechanisms' ctx). With more than one, the one whose hand spot a hand reaches
-- (Mechanism:getReachedCandidate): things at the same place are told apart by their hand spots. One found that no hand holds is
-- passed to the stage driver's whileIdle, when it has one, so it is kept as the game has it.
function M.findStageActor(findNearestAcceptedActor, stage, accept)
	local candidates = {}
	local actor = findNearestAcceptedActor(stage.id, accept, candidates)
	local mechanism = stage.mechanism
	if actor ~= nil and mechanism ~= nil and next(candidates, next(candidates)) ~= nil then
		actor = mechanism:getReachedCandidate(candidates) or actor
	end
	if actor ~= nil and mechanism ~= nil and not mechanism:isEngaged() and stage.driver ~= nil and stage.driver.whileIdle ~= nil then
		stage.driver.whileIdle(actor)
	end
	return actor
end

------------------- Hands (Dial, Switch, Ladder) -------------------
-- The hand working it: current while it still holds on, else the last of the hands holding on; nil with none.
function M.getWorkingHand(mechanism, current)
	if current ~= nil and mechanism:isHandEngaged(current) then return current end
	local found = nil
	for _, hand in ipairs(HANDS) do
		if mechanism:isHandEngaged(hand) then found = hand end
	end
	return found
end

-- A device's raw tracking-space pose: its position (metres; x right, y up, z back) and rotation, both valid until the next read;
-- nil while it isn't tracked (the identity pose at the origin then) or with no index. Raw poses, so the view or the player moving
-- doesn't move them.
---@type any
local posePosition = nil
---@type any
local poseRotation = nil
function M.readPose(index)
	if index == nil then return nil end
	if posePosition == nil then posePosition, poseRotation = Vector3f.new(0, 0, 0), Quaternionf.new(0, 0, 0, 0) end
	uevr.params.vr.get_pose(index, posePosition, poseRotation)
	local p = posePosition
	if p.X * p.X + p.Y * p.Y + p.Z * p.Z < 1e-8 then return nil end
	return p, poseRotation
end
M.readPose = uevrUtils.profiler:wrap("MECHANISMS: common.readPose", M.readPose)

------------------- Release (Switch, PushButton) -------------------
-- "The game finished", for a mechanism released When The Game Finishes, as Button's is told: the game adapter's isFinished, else the
-- game having been busy with the thing since it engaged (getActorState: libs/mechanisms' ctx) and no longer being. Each mechanism has
-- its own, reset as it engages.
function M.newFinishWatch(adapterCall, getActorState, busyState)
	local watch = {seenBusy = false}
	function watch.reset() watch.seenBusy = false end
	function watch.isDone(actor)
		if adapterCall("isFinished", actor) == true then return true end
		if getActorState(actor) == busyState then
			watch.seenBusy = true
			return false
		end
		return watch.seenBusy
	end
	return watch
end

------------------- Disable Mechanisms (Dial, Switch) -------------------
-- Disable Mechanisms (libs/mechanisms' mechanisms_paused event) lets go of every mechanism of the type held.
function M.releaseOnPause(instances, release, typeName)
	uevrUtils.registerUEVRCallback("mechanisms_paused", function(isPaused)
		if not isPaused then return end
		for _, mechanism in ipairs(instances) do
			if mechanism.typeName == typeName then release(mechanism, "disabled") end
		end
	end)
end

return M

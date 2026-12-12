--[[
Dial, a type of libs/mechanisms (see its Types section: "dial"), and libs/mechanisms' dialDriver (see its Drivers section).
libs/mechanisms loads this module and calls its register; it is not required on its own. Its stick input is in libs/mechanisms/common.

A grip within reach of a hand spot takes hold, and rolling the wrist turns it (dialDriver), with the game's side from the game
adapter's dial table.

Driver (put on libs/mechanisms; see its Drivers section)
    mechanisms.dialDriver(options) -> driver
        Turns a dial with the wrist, as a real dial is turned: the hand holding on (the last to take hold while two do) rolls
        its wrist and the dial's value (0 to 1, its share of its travel) follows, clockwise as the player sees it raising it.
        A pulse on the hand marks each position passed. The game is told by the dial's input:
            Custom (mechanisms.DIAL_CUSTOM_INPUT): setValue, every tick a hand turns it.
            A stick axis (mechanisms.DIAL_INPUTS): the stick is pushed toward where the hand turned it from where getValue
                says the game has it (with positions, until the game's position is the hand's, so a step is never
                overshot; with none, until it is within 0.02), and held at rest while no hand turns it, so the player's own
                stick doesn't turn it either. The stick's positive way (right, up) turns it up, its negative way with
                stickReverse.
        Each call makes a driver for one mechanism. Usually with kind "contact", hand spots, options.grip, hands = 1 and
        releaseGrace = 0. The Dial type uses it; a mechanism made in code can too.
        options:
            getSettings: function(actor) -> table (required) - asked as it engages:
                positions (default 2; under 2: no steps), turnMode (M.DialTurnMode, default FromGrab), turnRange (wrist
                degrees end to end, default 90), reverse (default false), pulse (0 to 1, default 0), settle (default true),
                input (an id of mechanisms.DIAL_INPUTS, default Custom, or a button's id: tapped once at each position passed),
                stickReverse (default false) (see the Dial type's settings)
            getValue: function(actor) -> 0 to 1 (optional for relative stick input) - where the game has it (with a stick input, where it is turning
                it to)
            setValue: function(actor, value, position, count) (needed for Custom) - as the Dial type's dial.setValue
            take: function(actor) -> true|"pending"|false (optional) - as it engages; "pending" keeps it engaged for up to 5
                seconds while isHeld is false
            release: function(actor) (optional) - as the engagement ends
            isHeld: function(actor) -> boolean (optional) - the game lets it be turned now; it is its isActive. Default true
            getLimits: function(actor) -> low, high (optional) - the share of its travel it may be turned to now
            onTick: function(actor) (optional), onInput: function(actor, state, turning) (optional) - as dial.onTick, onInput
            whileIdle: function(actor) (optional) - called through the driver's whileIdle(actor), which the mechanism's find
                calls while it is found and not held (not with Disable Mechanisms on)
        The driver also has reset(), for a level change.

Type (see libs/mechanisms' Types section)
    "dial" (Dial): one stage, Turning ("turn", the entry's ID), with no game state: its things are the entry's nearest
        within 5 meters of the camera. A grip at a hand spot takes hold. Optional game integration can restrict
        availability, acquire the prop, and read its current position. Without readback, relative wrist motion drives the selected axis.
        Settings:
            contactDistance, spotComponent   as Button's
            dialInput       its System Toggle: None, a button of mechanisms.BUTTONS (by its id, tapped once each time it
                            passes one of its positions, either way; none without positions; not the bumpers, as a Dial is
                            taken hold of with the grip), Custom, a stick axis, an entry of the adapter's dial.turnMethods,
                            or "auto": Custom when the adapter's resolve gives setValue, else one has to be chosen
            dialPositions   its number of positions (default 2); under 2: no steps, any value from 0 to 1
            dialTurnMode    M.DialTurnMode: FromGrab (default), turned from where it is when grabbed; WristAngle, the
                            wrist's angle picks where it is (the middle of the wrist's roll range its middle)
            dialTurnRange   wrist degrees from one end of its travel to the other (default 90)
            dialReverse     counter-clockwise turns it up (default false: clockwise, as the player sees it)
            dialStickReverse    with a stick input, the stick's negative way (left, down) turns it up (default false)
            dialPulse       the pulse on the hand at each position, 0 to 1 (default 0.6; 0: none)
            dialSettle      Custom with positions: it is set exactly at its position as it is let go (default true)

Game adapter (libs/mechanisms.setGameAdapter's adapter.dial)
    dial: optional game integration. resolve(actor, spotComponent, input) returns callbacks for this actor (as the switch
        table's). Resolved callbacks take actor followed by any operation arguments. Without resolve, the dial table's own
        functions are called with the actor and the thing's dial (actor, dial, ...).
        isAvailable: function(actor, dial) -> boolean - it can be grabbed now (asked of each of the entry's things
            within 5 meters of the camera, whatever the game shows)
        getValue: function(actor, dial) -> 0 to 1 - where the game has it now. With a stick input, where the game is
            turning it to: the stick is pushed until that is where the hand turned it
        setValue: function(actor, dial, value, position, count) (needed only for the Custom input) - the hand turned it
            to value (0 to 1); with positions, position is the one it is nearest (0 to count - 1). Called on every tick
            a hand turns it, and once more as it is let go with Settle On (value then exactly at position)
        take: function(actor, dial) -> true|"pending"|false (optional) - a hand took hold: the game takes it up.
            "pending": the game is still getting ready (it is worked while isHeld turns true within 5 seconds)
        release: function(actor, dial) (optional) - the last hand let go
        isHeld: function(actor, dial) -> boolean (optional) - the game holds it for the hands, so turning it works;
            false after the start timeout lets go of it. Without it, always held
        getLimits: function(actor, dial) -> low, high (optional) - the share of its travel it may be turned to now
        onTick: function(actor, dial) (optional) - every tick while held
        onInput: function(actor, dial, state, turning) (optional) - every input frame while held (XInput state),
            before a stick input is pushed; turning: a hand turned it this tick
        whileIdle: function(actor, dial) (optional) - while it is found and no hand holds it
        isAllowed: function() -> boolean (optional) - false keeps every Dial from engaging and lets go of one held
        gripPriority: number (optional, default 200) - the turn's grip claim priority in libs/grip

Put on libs/mechanisms: dialDriver, DialTurnMode, DIAL_CUSTOM_INPUT and DIAL_INPUTS (libs/mechanisms/common's), and for the config
UI isCustomDialInput(id), getDialActions(), getDialCapabilities(mechanism, variation), getDialInputs().
]]

local uevrUtils = require("libs/uevr_utils")
local mathLib = require("libs/core/math_lib")
local common = require("libs/mechanisms/common")

local M = {}

local HANDS = common.HANDS

-- libs/mechanisms and the internals it gives its types (register's ctx), kept here for the per-frame paths.
---@type any
local mechanisms = nil
---@type function
local defineType
---@type function
local getActorSetting
---@type function
local findNearestAcceptedActor
---@type function
local adapterCall
---@type function
local hasAdapterFunction
---@type function
local getAdapter
---@type function
local getEntriesVersion
---@type function
local release
local instances = {}
local resolveSpotComponent = common.resolveSpotComponent

------------------- dialDriver -------------------
-- Dial (dialDriver). A hand's wrist roll: a turn about one axis in the controller's own frame. Measured on a right hand turning a
-- dial fully both ways several times (The Invincible, 2026-12-01): 98% of the motion was about DIAL_ROLL_AXIS, mostly the
-- controller's up axis (25 degrees off it), not its pointing direction (66 degrees off), which saw only part of the turn. Measured
-- against the room's up direction about that axis, it turned between about -30 (fully counter-clockwise) and 140 (fully clockwise)
-- degrees, the same each time: DIAL_ROLL_RANGE. The left hand is taken as the right's mirror image (its controller frame mirrored
-- across its up/forward plane; not measured). The poses are raw tracking-space ones, so the view moving doesn't turn a dial.
local DIAL_ROLL_AXIS = {-0.086, -0.908, -0.410} -- the right hand's roll axis in its controller frame (x right, y up, z back)
local DIAL_ROLL_RANGE = {-30, 140} -- the right wrist's roll, degrees: fully counter-clockwise, fully clockwise
local DIAL_STEP_HAPTIC = {duration = 0.03, frequency = 1000} -- its amplitude is the dial's pulse setting
local DIAL_PENDING_TIMEOUT = 5 -- seconds the game may take getting ready after take answers "pending"
local DialTurnMode = {FromGrab = 1, WristAngle = 2}

local function normalizeComponents(x, y, z)
	local length = math.sqrt(x * x + y * y + z * z)
	if length < 1e-8 then return 0, 0, 0 end
	return x / length, y / length, z / length
end

-- Each hand's roll axis and a reference across it, in its controller frame (the left hand mirrors the right), and its roll range.
local dialRollFrames = {}
for _, hand in ipairs(HANDS) do
	local mirror = hand == Handed.Left and -1 or 1
	local ax, ay, az = normalizeComponents(DIAL_ROLL_AXIS[1] * mirror, DIAL_ROLL_AXIS[2], DIAL_ROLL_AXIS[3])
	-- The controller's right axis (mirrored: toward the same side of the hand), made perpendicular to the roll axis.
	local rx, ry, rz = normalizeComponents(mirror - ax * (ax * mirror), -ay * (ax * mirror), -az * (ax * mirror))
	local low, high = DIAL_ROLL_RANGE[1], DIAL_ROLL_RANGE[2]
	if mirror < 0 then low, high = -high, -low end
	dialRollFrames[hand] = {ax = ax, ay = ay, az = az, rx = rx, ry = ry, rz = rz, low = low, high = high}
end

-- A hand's wrist roll in degrees, positive clockwise as the player sees it; nil while it isn't tracked (the identity pose at the
-- origin then) or points straight up or down.
local function getWristRoll(hand)
	local _, q = common.readPose(uevrUtils.getControllerIndex(hand))
	if q == nil then return nil end
	local frame = dialRollFrames[hand]
	-- The roll axis and the reference, in tracking space (y up).
	local tx, ty, tz = mathLib.vectorRotate_Components(q.X, q.Y, q.Z, q.W, frame.ax, frame.ay, frame.az)
	local rx, ry, rz = mathLib.vectorRotate_Components(q.X, q.Y, q.Z, q.W, frame.rx, frame.ry, frame.rz)
	-- Up and the reference, both across the axis.
	local ux, uy, uz = -ty * tx, 1 - ty * ty, -ty * tz
	local d = rx * tx + ry * ty + rz * tz
	rx, ry, rz = rx - d * tx, ry - d * ty, rz - d * tz
	if ux * ux + uy * uy + uz * uz < 1e-4 then return nil end
	-- The angle from up to the reference, about the axis.
	local cx, cy, cz = uy * rz - uz * ry, uz * rx - ux * rz, ux * ry - uy * rx
	return math.deg(math.atan(cx * tx + cy * ty + cz * tz, ux * rx + uy * ry + uz * rz))
end
getWristRoll = uevrUtils.profiler:wrap("MECHANISMS: getWristRoll", getWristRoll)

-- An angle in degrees brought into -180..180.
local function wrapDegrees(angle)
	return (angle + 180) % 360 - 180
end

local function dialDriver(options)
	options = options or {}
	local getSettings, getValue, setValue = options.getSettings, options.getValue, options.setValue
	if type(getValue) ~= "function" then getValue = function(_) return nil end end
	if type(getSettings) ~= "function" then
		mechanisms.print("dialDriver: getSettings is required", LogLevel.Warning)
		return {}
	end
	-- For each engagement: its settings (read as it engages), the hand turning it, that hand's roll and the value when it took hold
	-- (moved along at either end), the position last reached, whether a hand turns it now, whether the game is still getting ready
	-- to be worked (take's "pending"), and with a stick input: the stick to push (positive toward up).
	local turn = {}
	-- This driver's button taps (common.tapButton's owner).
	local tapOwner = {}
	local function reset()
		if options.onReset then options.onReset() end
		turn = {settings = nil, hand = nil, baseHand = nil, baseRoll = nil, baseValue = nil, position = nil, turning = false, pending = false,
			stick = 0}
	end
	reset()

	local function readSettings(actor)
		local given = getSettings(actor)
		given = type(given) == "table" and given or {}
		local positions = math.floor(tonumber(given.positions) or 2)
		return {
			positions = positions >= 2 and positions or 0,
			wristAngle = tonumber(given.turnMode) == DialTurnMode.WristAngle,
			range = math.max(1, math.abs(tonumber(given.turnRange) or 90)),
			direction = given.reverse == true and -1 or 1,
			pulse = math.max(0, math.min(1, tonumber(given.pulse) or 0)),
			settle = given.settle ~= false,
			-- The stick input's field in the input frame; nil for Custom and None.
			field = common.inputFields[given.input],
			-- A button input: its index into mechanisms.BUTTONS, tapped at each position passed.
			button = common.buttonIndexOf(given.input),
			-- None: the game is told nothing.
			none = given.input == "none",
			-- A stick input's stick for up: 1 positive (right, up), -1 negative.
			stickSign = given.stickReverse == true and -1 or 1,
		}
	end

	-- The share of its travel it may be turned to now (0 to 1 without getLimits).
	local function getLimits(actor)
		if type(options.getLimits) ~= "function" then return 0, 1 end
		local low, high = options.getLimits(actor)
		low = math.max(0, math.min(1, tonumber(low) or 0))
		return low, math.max(low, math.min(1, tonumber(high) or 1))
	end

	local function isHeld(actor)
		return type(options.isHeld) ~= "function" or options.isHeld(actor) == true
	end


	-- The value the wrist asks for, inside the limits.
	local function getWantedValue(actor, settings, hand, roll)
		local low, high = getLimits(actor)
		if settings.wristAngle then
			-- The middle of the wrist's roll range is the middle of the dial's travel.
			local frame = dialRollFrames[hand]
			local share = 0.5 + settings.direction * (roll - (frame.low + frame.high) / 2) / settings.range
			return math.max(low, math.min(high, share))
		end
		-- Taken from where it is when a hand takes hold (again, when the other hand takes over).
		if turn.baseHand ~= hand then
			-- getValue may return nothing at all (not even nil); the parentheses make that nil for tonumber.
			turn.baseHand, turn.baseRoll, turn.baseValue = hand, roll, tonumber((getValue(actor))) or 0
		end
		local value = turn.baseValue + settings.direction * wrapDegrees(roll - turn.baseRoll) / settings.range
		-- Past an end it stays there, and the wrist's roll there becomes the new start, so turning back moves it at once.
		if value < low or value > high then
			value = math.max(low, math.min(high, value))
			turn.baseRoll, turn.baseValue = roll, value
		end
		return value
	end

	return {
		onEngage = function(actor)
			reset()
			if actor == nil then return end
			turn.settings = readSettings(actor)
			-- Not with Disable Mechanisms on (onEngage is called then too; only onTick and onInput are paused).
			if not mechanisms.isPaused() then
				local result
				if options.take then result = options.take(actor) end
				turn.acquired = result ~= false
				turn.pending = result == "pending"
			end
		end,
		-- Working it while the game holds it for the hands, or while it is still getting ready to (for DIAL_PENDING_TIMEOUT).
		isActive = function(actor, engagedFor)
			if turn.acquired == false then return false end
			if isHeld(actor) then
				turn.pending = false
				return true
			end
			return turn.pending and (tonumber(engagedFor) or 0) < DIAL_PENDING_TIMEOUT
		end,
		onTick = function(actor, _, _, mechanism)
			turn.turning, turn.stick = false, 0
			if actor == nil or turn.settings == nil then return end
			if not turn.acquired then return end
			if type(options.onTick) == "function" then options.onTick(actor) end
			-- The hand turning it: the one so far while it still holds on, else the last of the hands holding on.
			turn.hand = common.getWorkingHand(mechanism, turn.hand)
			if turn.hand == nil or not isHeld(actor) then turn.lastRoll = nil; return end
			local roll = getWristRoll(turn.hand)
			if roll == nil then turn.lastRoll = nil; return end
			local settings = turn.settings
			-- As above: nothing returned becomes nil.
			local current = tonumber((getValue(actor)))
			if settings.field and current == nil then
				if not settings.wristAngle and turn.lastRoll and turn.lastHand == turn.hand then
					local delta = wrapDegrees(roll - turn.lastRoll) * settings.direction
					if math.abs(delta) >= 0.25 then
						turn.stick = (delta > 0 and 1 or -1) * common.STICK_FULL
						turn.lastRoll = roll
					end
				else
					turn.lastRoll = roll
				end
				turn.lastHand = turn.hand
				return
			end
			local count = settings.positions
			if count >= 2 and turn.position == nil then turn.position = common.toPosition(current or 0, count) end
			local value = getWantedValue(actor, settings, turn.hand, roll)
			turn.turning = true
			local position = nil
			if count >= 2 then
				position = common.toPosition(value, count)
				if position ~= turn.position then
					turn.position = position
					if options.onPositionChanged then options.onPositionChanged(actor, position, count) end
					if settings.button ~= nil then common.tapButton(tapOwner, settings.button) end
					if settings.pulse > 0 then
						uevrUtils.triggerHapticVibration(turn.hand, 0, DIAL_STEP_HAPTIC.duration, DIAL_STEP_HAPTIC.frequency, settings.pulse)
					end
				end
			end
			if settings.field ~= nil then
				turn.stick = common.stickToward(value, position, count, current)
			elseif settings.button == nil and not settings.none and type(setValue) == "function" then
				setValue(actor, value, position, count)
			end
		end,
		-- A stick input is pushed after the game code's own onInput (cleared while no hand turns it, so the player's own stick doesn't
		-- turn it either).
		onInput = function(actor, state)
			if actor == nil or not turn.acquired or not isHeld(actor) then return end
			if type(options.onInput) == "function" then options.onInput(actor, state, turn.turning) end
			local field = turn.settings ~= nil and turn.settings.field or nil
			if field ~= nil then state.Gamepad[field] = turn.stick * turn.settings.stickSign end
		end,
		-- Custom: settles on the position it was turned to (with settle). Then lets the game have it back.
		onEnd = function(actor)
			local settings = turn.settings
			if actor ~= nil and turn.acquired and isHeld(actor) and settings ~= nil and settings.field == nil and settings.button == nil and not settings.none and type(setValue) == "function" and settings.settle
				and settings.positions >= 2 and turn.position ~= nil and not mechanisms.isPaused() then
				setValue(actor, turn.position / (settings.positions - 1), turn.position, settings.positions)
			end
			if actor ~= nil and turn.acquired and type(options.release) == "function" then options.release(actor) end
			reset()
		end,
		-- For the mechanism's find to call while the dial is found and no hand holds it (nothing with Disable Mechanisms on).
		whileIdle = function(actor)
			if actor ~= nil and type(options.whileIdle) == "function" and not mechanisms.isPaused() then options.whileIdle(actor) end
		end,
		reset = reset,
	}
end

------------------- Dial type -------------------
-- Dial (see Types). The game's side comes from the adapter's dial table, given each thing's dial: its input (dialInput).
local DIAL_GRIP_PRIORITY = 200 -- the turn's grip claim, when the adapter's dial table gives none
local DIAL_START_TIMEOUT = 1 -- seconds for the game to take it up (dial.take; longer while take says "pending")

-- The answer of a function of the adapter's dial table, or nil when it has none.
local function dialCall(name, ...)
	return common.callTable(getAdapter(), "dial", name, ...)
end
dialCall = uevrUtils.profiler:wrap("MECHANISMS: dialCall", dialCall)

-- Games can supply ordered dial.turnMethods entries {id, label, resolve(actor, componentID, getComponent)}.
-- Each resolves to pose callbacks for the selected component. IDs must be distinct from the built-in inputs.
local function isCustomDialInput(id)
	if id == common.CUSTOM_INPUT then return true end
	local adapter = getAdapter()
	for _, method in ipairs(adapter and adapter.dial and adapter.dial.turnMethods or {}) do
		if method.id == id then return true, method end
	end
	return false
end

-- Adapter actions receive the actor, zero-based position and position count once per detent change.
local function getDialActions()
	local adapter = getAdapter()
	return adapter and adapter.dial and adapter.dial.actions or {}
end

-- A thing's dial for the adapter: {input, behavior, performAction}, from its variation's (else the Default's) dialInput (else
-- Custom) and dialAction, with behavior from the adapter's dial.resolve. Kept for the last thing asked until an entry changes.
local dialOfCache = {address = nil, version = -1, id = nil, dial = nil}
local function getDialOf(id, actor)
	local address = actor:get_address()
	local cached = dialOfCache
	local version = getEntriesVersion()
	if cached.address == address and cached.version == version and cached.id == id then return cached.dial end
	local input = getActorSetting(id, actor, "dialInput")
	if type(input) ~= "string" or input == "" then input = common.CUSTOM_INPUT end
	local dial = {input = input}
	local actionID = getActorSetting(id, actor, "dialAction")
	for _, action in ipairs(getDialActions()) do
		if action.id == actionID then dial.performAction = action.perform; break end
	end
	local _, method = isCustomDialInput(input)
	if method then
		local componentID = getActorSetting(id, actor, "spotComponent")
		dial.input = common.CUSTOM_INPUT
		dial.behavior = method.resolve(actor, componentID, resolveSpotComponent) or {}
	elseif hasAdapterFunction("dial.resolve") then
		dial.behavior = dialCall("resolve", actor, getActorSetting(id, actor, "spotComponent"), input) or {}
		if input == "auto" and dial.behavior.setValue then dial.input = common.CUSTOM_INPUT end
	end
	dialOfCache = {address = address, version = version, id = id, dial = dial}
	return dial
end
getDialOf = uevrUtils.profiler:wrap("MECHANISMS: getDialOf", getDialOf)

uevrUtils.registerLevelChangeCallback(function() dialOfCache = {} end)

-- A function of the thing's resolved behavior (called with the actor), else the adapter's dial table's (with the actor and the
-- thing's dial).
local function callDialBehavior(name, actor, dial, ...)
	return common.callBehavior(dialCall, name, actor, dial, ...)
end

-- Turning's things: the entry's nearest within 5 meters of the camera that the adapter says can be worked now (dial.isAvailable),
-- whatever the game shows. One found that no hand holds is kept as the game has it (dial.whileIdle). stage: the stage's context, with
-- its driver once built.
local function findDialActor(stage, isIncluded)
	local id = stage.id
	return common.findStageActor(findNearestAcceptedActor, stage, function(candidate)
		if isIncluded ~= nil and not isIncluded(candidate) then return false end
		local dial = getDialOf(id, candidate)
		if dial.input == "auto" then return false end
		local adapter = getAdapter()
		local behavior = dial.behavior or (adapter and adapter.dial) or {}
		if common.inputFields[dial.input] and not behavior.getValue and getActorSetting(id, candidate, "dialTurnMode") == DialTurnMode.WristAngle then return false end
		if dial.input == common.CUSTOM_INPUT and not behavior.setValue then return false end
		return callDialBehavior("isAvailable", candidate, dial) ~= false
	end)
end
findDialActor = uevrUtils.profiler:wrap("MECHANISMS: findDialActor", findDialActor)

-- Whether the Default or a variation with settings of its own has the Custom input: the adapter's dial.setValue is then needed.
local function getDialNeeds(entry)
	if hasAdapterFunction("dial.resolve") then return {} end
	local function isCustom(value)
		return value == nil or value == "" or value == common.CUSTOM_INPUT
	end
	local own = entry ~= nil and entry.dialInput or nil
	if isCustom(own) then return {"dial.setValue"} end
	for _, variation in pairs(entry ~= nil and type(entry.variations) == "table" and entry.variations or {}) do
		if type(variation) == "table" and variation.useDefault == false and variation.removed ~= true then
			local value = variation.dialInput
			if value == nil then value = own end
			if isCustom(value) then return {"dial.setValue"} end
		end
	end
	return {}
end

-- Editor capabilities for the selected variation. Resolve the same behavior used by a grab.
local function getDialCapabilities(mechanism, variation)
	local actor = mechanism:getEditorActor(variation)
	if not actor then return nil end
	local dial = getDialOf(mechanism.entryID, actor)
	local adapter = getAdapter()
	return common.getCapabilities(dial.behavior or (adapter and adapter.dial) or {})
end

-- Turning: a grip within reach of a hand spot takes hold, and rolling the wrist turns it (dialDriver), with the settings of the
-- thing's variation and the game's side from the adapter's dial table.
local function buildDialStage(stage)
	local activeDial
	local function dialOf(actor) return activeDial or getDialOf(stage.id, actor) end
	local driver = dialDriver({
		onReset = function() activeDial = nil end,
		getSettings = function(actor)
			return {
				positions = getActorSetting(stage.id, actor, "dialPositions"),
				turnMode = getActorSetting(stage.id, actor, "dialTurnMode"),
				turnRange = getActorSetting(stage.id, actor, "dialTurnRange"),
				reverse = getActorSetting(stage.id, actor, "dialReverse"),
				pulse = getActorSetting(stage.id, actor, "dialPulse"),
				settle = getActorSetting(stage.id, actor, "dialSettle"),
				input = dialOf(actor).input,
				stickReverse = getActorSetting(stage.id, actor, "dialStickReverse"),
			}
		end,
		onPositionChanged = function(actor, position, count)
			local perform = dialOf(actor).performAction
			if perform then perform(actor, position, count) end
		end,
		getValue = function(actor) return callDialBehavior("getValue", actor, dialOf(actor)) end,
		setValue = function(actor, value, position, count) callDialBehavior("setValue", actor, dialOf(actor), value, position, count) end,
		take = function(actor)
			activeDial = getDialOf(stage.id, actor)
			local result = callDialBehavior("take", actor, activeDial)
			if result == false then activeDial = nil end
			return result
		end,
		release = function(actor)
			callDialBehavior("release", actor, dialOf(actor))
			activeDial = nil
		end,
		-- Without the adapter's isHeld it is always held.
		isHeld = function(actor)
			return callDialBehavior("isHeld", actor, dialOf(actor)) ~= false
		end,
		getLimits = function(actor) return callDialBehavior("getLimits", actor, dialOf(actor)) end,
		onTick = function(actor) callDialBehavior("onTick", actor, dialOf(actor)) end,
		onInput = function(actor, state, turning) callDialBehavior("onInput", actor, dialOf(actor), state, turning) end,
		whileIdle = function(actor) callDialBehavior("whileIdle", actor, dialOf(actor)) end,
	})
	stage.driver = driver
	local adapter = getAdapter()
	local facts = adapter ~= nil and adapter.dial or nil
	local priority = type(facts) == "table" and tonumber(facts.gripPriority) or nil
	return {
		kind = "contact",
		grip = {priority = priority or DIAL_GRIP_PRIORITY},
		-- One hand turns it; letting go with the last hand lets go of it at once.
		hands = 1,
		keepHands = 1,
		releaseGrace = 0,
		startTimeout = DIAL_START_TIMEOUT,
		isAllowed = function() return adapterCall("isAllowed") ~= false and dialCall("isAllowed") ~= false end,
		driver = driver,
	}
end


-- Its System Toggle choices ({id, label}), for the config UI: libs/mechanisms' (None and the buttons, but not the bumpers: a Dial is
-- taken hold of with the grip), then its own (Custom and the stick axes), then the adapter's dial.turnMethods.
local function getDialInputs()
	local list = {}
	for _, entry in ipairs(mechanisms.getSystemToggleBase()) do
		if not mechanisms.isGripToggle(entry.id) then list[#list + 1] = {id = entry.id, label = entry.label} end
	end
	for _, input in ipairs(common.INPUTS) do
		if input.id ~= "none" then list[#list + 1] = {id = input.id, label = input.label} end
	end
	local adapter = getAdapter()
	for _, method in ipairs(adapter and adapter.dial and adapter.dial.turnMethods or {}) do
		list[#list + 1] = {id = method.id, label = method.label}
	end
	return list
end

-- Called once by libs/mechanisms as it loads: keeps its internals, puts Dial's public values and functions on it, and defines the
-- type.
function M.register(m, ctx)
	mechanisms = m
	defineType, getActorSetting, findNearestAcceptedActor = ctx.defineType, ctx.getActorSetting, ctx.findNearestAcceptedActor
	adapterCall, hasAdapterFunction, getAdapter, getEntriesVersion, release = ctx.adapterCall, ctx.hasAdapterFunction, ctx.getAdapter,
		ctx.getEntriesVersion, ctx.release
	instances = ctx.instances

	m.DialTurnMode = DialTurnMode
	-- Shared with Switch (libs/mechanisms/common), which puts them on libs/mechanisms too.
	m.DIAL_CUSTOM_INPUT = common.CUSTOM_INPUT
	m.DIAL_INPUTS = common.INPUTS
	m.dialDriver = dialDriver
	m.isCustomDialInput = isCustomDialInput
	m.getDialActions = getDialActions
	m.getDialCapabilities = getDialCapabilities
	m.getDialInputs = getDialInputs

	-- Dial's settings: its reach and what its hand spots are on (as Button's), its input and action, then how it turns.
	defineType("dial", {
		label = "Dial",
		settingKeys = {"contactDistance", "spotComponent", "dialInput", "dialAction", "dialPositions", "dialTurnMode",
			"dialTurnRange", "dialReverse", "dialPulse", "dialSettle", "dialStickReverse"},
		settingDefaults = {contactDistance = m.ENTRY_DEFAULTS.contactDistance, spotComponent = "",
			dialInput = common.CUSTOM_INPUT, dialAction = "none", dialPositions = 2, dialTurnMode = DialTurnMode.FromGrab, dialTurnRange = 90,
			dialReverse = false, dialPulse = 0.6, dialSettle = true, dialStickReverse = false},
		stages = {
			{name = "turn", label = "Turning", find = findDialActor, getNeeds = getDialNeeds,
				build = buildDialStage},
		},
		editorTestTarget = true,
		editorSpots = true,
		-- A new Dial starts with its input picked automatically.
		onSetType = function(mechanism, params)
			if params:get({mechanism.entryID, "dialInput"}) == nil then params:set({mechanism.entryID, "dialInput"}, "auto", true) end
		end,
	})

	-- Disable Mechanisms lets go of every Dial held.
	common.releaseOnPause(instances, release, "dial")
end

return M

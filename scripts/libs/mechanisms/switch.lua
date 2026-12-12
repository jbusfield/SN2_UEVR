--[[
Switch, a type of libs/mechanisms (see its Types section: "switch"), and libs/mechanisms' switchDriver (see its Drivers section).
libs/mechanisms loads this module and calls its register; it is not required on its own. Its stick input is in libs/mechanisms/common.

A grip within reach of a hand spot takes hold, and moving the hand throws it between Off and On (switchDriver), with the game's side
from the game adapter's switch table.

Driver (put on libs/mechanisms; see its Drivers section)
    mechanisms.switchDriver(options) -> driver
        Throws a two-position switch by moving the hand, as a real switch is thrown: the hand holding on (the last to take hold
        while two do) moves distance (cm) in the switch's On direction from where it took hold, and it goes On; while it is On,
        the same distance the other way puts it Off. Moving back as far while still holding throws it back. The hand is
        measured in raw tracking space (the room), so the game moving the view doesn't move it: up is the room's up, right the
        headset's right (level), and away from the player from the headset to the hand (level), taken as it engages. A pulse on the
        hand marks each throw. The game is told by the switch's input, as a Dial's: Custom (setValue at each throw); a stick
        axis (pushed until getValue says the game has it at the hand's position; with no getValue, pushed for 0.3 seconds at
        each throw; its positive way, right or up, toward On, its negative way with stickReverse); None. Each call makes a
        driver for one mechanism. Usually with kind "contact",
        hand spots, options.grip, hands = 1 and releaseGrace = 0. The Switch type uses it.
        options:
            getSettings: function(actor) -> table (required) - asked as it engages: direction (M.SwitchDirection, the way
                that throws it On, default Up), distance (cm, default 5), pulse (0 to 1, default 0), input (an id of
                mechanisms.DIAL_INPUTS, or a button's id: tapped once at each throw), stickReverse (default false)
            getValue: function(actor) -> 0 to 1 (optional) - where the game has it (at 0.5 or more it is On); without it, the
                position it was last thrown to (Off at first)
            setValue: function(actor, value, position, count) (needed for Custom) - value and position 0 or 1, count 2
            onToggle: function(actor, position, count) (optional) - after each throw
            holdsHands: function(actor, thrown) -> boolean (optional) - the hand stays on after its grip is let go of (the
                mechanism's holdsHands); thrown: it has been thrown since it took hold. When it says yes for a thrown switch,
                the switch is thrown only once while held: moving back doesn't throw it back until it lets go and takes hold again
            isDone: function(actor, thrown, sinceThrow) -> done, waitForClear (optional) - the mechanism's isDone; sinceThrow:
                seconds since it was last thrown
            take, release, isHeld, onTick, whileIdle (optional) - as dialDriver's
            onInput: function(actor, state, holding) (optional) - every input frame while held; holding: a hand holds it
        The driver also has reset(), for a level change.

Type (see libs/mechanisms' Types section)
    "switch" (Switch): one stage, Toggling ("toggle", the entry's ID), with no game state: its things are the entry's
        nearest within 5 meters of the camera that the adapter's switch.isAvailable allows. A grip at a hand spot takes hold,
        and moving the hand throws it between Off and On (switchDriver).
        Settings:
            contactDistance, spotComponent   as Button's
            switchInput     its System Toggle: None, a button of mechanisms.BUTTONS (by its id, tapped once at every
                            throw, either way; not the bumpers, as a Switch is taken hold of with the grip), Custom, a
                            stick axis, an entry of the adapter's switch.toggleMethods, or "auto" (default): Custom when
                            the adapter's resolve gives setValue, else one has to be chosen
            switchAction    an id of the adapter's switch.actions, run on each throw (default "none")
            switchOnDirection   M.SwitchDirection: the way the hand moves it On (default Up): Up, Down, Left, Right (as the
                            player sees it), Toward (the player) or Away (from the player); Off is the other way
            switchThrowDistance cm the hand moves to throw it (default 5)
            switchStickReverse  with a stick input, the stick's negative way (left, down) is toward On (default false)
            switchPulse     the pulse on the hand at each throw, 0 to 1 (default 0.6; 0: none)
            switchRelease   when the hand lets go (M.Release): GripReleased (default) as its grip is let go of; AfterTime,
                            releaseAfter seconds after it was last thrown; GameFinishes, when the game finishes what it was
                            told (the adapter's isFinished, else the game busy with it and then no longer). With the last two
                            the hand stays on until then once it has been thrown, its grip let go of or not (before that,
                            letting go of the grip lets go), it isn't thrown again meanwhile, and a grip still held then
                            needs a new press to take hold again
            releaseAfter    AfterTime's seconds (default as Button's)

Game adapter (libs/mechanisms.setGameAdapter's adapter.switch)
    switch: optional game integration for the Switch type. resolve(actor, spotComponent, input) returns callbacks for
        this actor, each taking the actor followed by its operation's arguments: isAvailable, getValue, setValue(actor,
        value, position, count), take, release, isHeld, onTick, onInput(actor, state, holding), whileIdle, as the dial
        table's, and isFinished(actor) -> boolean (optional): with Release When The Game Finishes, whether what the last
        throw started is over (in place of the game busy with it and then no longer, for things the game isn't busy with,
        e.g. a lever's own animation). Without resolve, the switch table's own functions are called with (actor, switch, ...).
        actions: list of {id, label, perform(actor, position, count)} (optional) - for switchAction, run on each throw
        toggleMethods: list of {id, label, resolve(actor, spotComponent, getComponent)} (optional) - more System Toggle
            choices (ids distinct from mechanisms.DIAL_INPUTS'), each a Custom input: resolve returns the thing's
            callbacks as above (at least setValue), for things the game doesn't offer (getComponent(actor, id) finds a
            spotComponent id's component)
        isAllowed: function() -> boolean (optional) - false keeps every Switch from engaging and lets go of one held
        gripPriority: number (optional, default 200) - the throw's grip claim priority in libs/grip

Put on libs/mechanisms: switchDriver, SwitchDirection, DIAL_CUSTOM_INPUT and DIAL_INPUTS (libs/mechanisms/common's), and for the
config UI getSwitchActions(), getSwitchCapabilities(mechanism, variation), getSwitchInputs().
]]

local uevrUtils = require("libs/uevr_utils")
local mathLib = require("libs/core/math_lib")
local common = require("libs/mechanisms/common")

local M = {}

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
---@type function
local getActorState
local instances = {}
local resolveSpotComponent = common.resolveSpotComponent

------------------- switchDriver -------------------
-- Switch (switchDriver). A switch is thrown as a real one is: the hand holding it moves throwDistance up, down, left or right, as the
-- player sees it, from where it took hold. The hand is measured in raw tracking space (the room), as a Dial's wrist is, so the game
-- moving the view or the player (a rail camera turning to the switch while it is held) doesn't move the hand: measured in the world,
-- a hand moved at least 10 cm read as at most 6 (radar power switch, The Invincible, 2026-12-05). Its On direction is taken as it engages: up is the
-- room's, right the headset's right, level, and away the way from the headset to the hand, level (a lever pulled toward the player:
-- the command transporter's, 2026-12-05), or with the hand nearly straight above or below the headset the headset's facing, level.
-- While it is Off the hand throws it toward On, while it is On back the other way.
local SWITCH_PULSE_HAPTIC = {duration = 0.04, frequency = 1000} -- its amplitude is the switch's pulse setting
local SWITCH_PENDING_TIMEOUT = 5 -- seconds the game may take getting ready after take answers "pending"
local SWITCH_BLIND_STICK_SECONDS = 0.3 -- with a stick input and no getValue: how long the stick is pushed for each throw
-- Saved by number: new ones go at the end.
local SwitchDirection = {Up = 1, Down = 2, Left = 3, Right = 4, Toward = 5, Away = 6}
local SWITCH_AWAY_MIN_DISTANCE = 10 -- cm, the headset to the hand, level, under which Toward and Away take the headset's facing
-- Where a switch the game gives no value for was last thrown (0 or 1), by its address. Forgotten on a level change.
local switchPositions = {}
uevrUtils.registerLevelChangeCallback(function() switchPositions = {} end)

-- A device's raw tracking-space pose (common.readPose) with its position in cm (x right, y up, z back), and its rotation (valid until
-- the next read), or nil while it isn't tracked.
---@return number|nil x, number|nil y, number|nil z, any rotation
local function readPoseCm(index)
	local p, q = common.readPose(index)
	if p == nil then return nil end
	return p.X * 100, p.Y * 100, p.Z * 100, q
end

local function switchDriver(options)
	options = options or {}
	local getSettings, getValue, setValue = options.getSettings, options.getValue, options.setValue
	if type(getValue) ~= "function" then getValue = function(_) return nil end end
	if type(getSettings) ~= "function" then
		mechanisms.print("switchDriver: getSettings is required", LogLevel.Warning)
		return {}
	end
	-- For each engagement: its settings (read as it engages), the On direction in tracking space (dx, dy, dz), the position it is at
	-- (0 Off, 1 On), the hand throwing it and where the throw is measured from in tracking space, whether the game took it up (acquired) or
	-- is still getting ready to (take's "pending"), whether it was thrown this tick, and with a stick input: the stick to push and,
	-- with no getValue, the push for a throw and how much longer it lasts.
	local sw = {}
	-- This driver's button taps (common.tapButton's owner).
	local tapOwner = {}
	local function reset()
		if options.onReset then options.onReset() end
		sw = {settings = nil, dx = nil, dy = nil, dz = nil, position = 0, hand = nil, baseX = nil, baseY = nil, baseZ = nil, acquired = nil,
			pending = false, toggled = false, thrown = false, sinceThrow = 0, stick = 0, blindStick = 0, blindTime = 0}
	end
	reset()

	local function readSettings(actor)
		local given = getSettings(actor)
		given = type(given) == "table" and given or {}
		return {
			direction = math.floor(tonumber(given.direction) or SwitchDirection.Up),
			distance = math.max(0.5, tonumber(given.distance) or 5),
			pulse = math.max(0, math.min(1, tonumber(given.pulse) or 0)),
			-- The stick input's field in the input frame; nil for Custom and None.
			field = common.inputFields[given.input],
			-- A button input: its index into mechanisms.BUTTONS, tapped at each throw.
			button = common.buttonIndexOf(given.input),
			-- None: the game is told nothing.
			none = given.input == "none",
			-- A stick input's stick toward On: 1 positive (right, up), -1 negative.
			stickSign = given.stickReverse == true and -1 or 1,
		}
	end

	local function isHeld(actor)
		return type(options.isHeld) ~= "function" or options.isHeld(actor) == true
	end

	-- A throw holds the hands on until it is done (options.holdsHands, asked as thrown).
	local function holdsAfterThrow(actor)
		return type(options.holdsHands) == "function" and options.holdsHands(actor, true) == true
	end

	-- The On direction in tracking space (see above), or nil while the headset (or, for Toward and Away, the hand and the headset's
	-- facing) gives none.
	local function readDirection(direction, hand)
		local x, y, z = 0, 1, 0
		if direction == SwitchDirection.Left or direction == SwitchDirection.Right then
			local headX, _, _, q = readPoseCm(uevr.params.vr.get_hmd_index())
			if headX == nil then return nil end
			-- The headset's right (its x axis), level.
			local rx, _, rz = mathLib.vectorRotate_Components(q.X, q.Y, q.Z, q.W, 1, 0, 0)
			local length = math.sqrt(rx * rx + rz * rz)
			if length < 1e-3 then return nil end
			x, y, z = rx / length, 0, rz / length
		elseif direction == SwitchDirection.Toward or direction == SwitchDirection.Away then
			-- Away: from the headset to the hand, level. Its facing (its -z axis, level) is read first: a pose read overwrites the last's
			-- rotation, and it is the way taken when the hand is nearly straight above or below the headset.
			local headX, _, headZ, q = readPoseCm(uevr.params.vr.get_hmd_index())
			if headX == nil then return nil end
			local fx, _, fz = mathLib.vectorRotate_Components(q.X, q.Y, q.Z, q.W, 0, 0, -1)
			local handX, _, handZ = readPoseCm(uevrUtils.getControllerIndex(hand))
			local ax, az = fx, fz
			if handX ~= nil then
				local dx, dz = handX - headX, handZ - headZ
				if dx * dx + dz * dz >= SWITCH_AWAY_MIN_DISTANCE * SWITCH_AWAY_MIN_DISTANCE then ax, az = dx, dz end
			end
			local length = math.sqrt(ax * ax + az * az)
			if length < 1e-3 then return nil end
			x, y, z = ax / length, 0, az / length
		end
		if direction == SwitchDirection.Down or direction == SwitchDirection.Left or direction == SwitchDirection.Toward then
			x, y, z = -x, -y, -z
		end
		return x, y, z
	end


	-- Where the game has it (0 to 1), or nil without getValue. getValue may return nothing at all (not even nil); the parentheses
	-- make that nil for tonumber.
	local function readValue(actor)
		return tonumber((getValue(actor)))
	end

	-- Thrown to position (0 or 1): a pulse on the hand, and the game told (Custom: setValue; a stick input with no getValue: a push
	-- for SWITCH_BLIND_STICK_SECONDS, positive toward On; a stick input with getValue is pushed every tick in onTick).
	local function throw(actor, position)
		sw.position, sw.thrown, sw.sinceThrow = position, true, 0
		switchPositions[actor:get_address()] = position
		local settings = sw.settings
		if settings.pulse > 0 then
			uevrUtils.triggerHapticVibration(sw.hand, 0, SWITCH_PULSE_HAPTIC.duration, SWITCH_PULSE_HAPTIC.frequency, settings.pulse)
		end
		if settings.field ~= nil then
			sw.blindStick, sw.blindTime = position == 1 and common.STICK_FULL or -common.STICK_FULL, SWITCH_BLIND_STICK_SECONDS
		elseif settings.button ~= nil then
			common.tapButton(tapOwner, settings.button)
		elseif not settings.none and type(setValue) == "function" then
			setValue(actor, position, position, 2)
		end
		if type(options.onToggle) == "function" then options.onToggle(actor, position, 2) end
	end

	return {
		onEngage = function(actor)
			reset()
			if actor == nil then return end
			sw.settings = readSettings(actor)
			local value = readValue(actor)
			if value ~= nil then
				sw.position = value >= 0.5 and 1 or 0
			else
				sw.position = switchPositions[actor:get_address()] or 0
			end
			-- Not with Disable Mechanisms on (onEngage is called then too; only onTick and onInput are paused).
			if not mechanisms.isPaused() then
				local result
				if options.take then result = options.take(actor) end
				sw.acquired = result ~= false
				sw.pending = result == "pending"
			end
		end,
		-- Working it while the game holds it for the hands, or while it is still getting ready to (for SWITCH_PENDING_TIMEOUT).
		isActive = function(actor, engagedFor)
			if sw.acquired == false then return false end
			if isHeld(actor) then
				sw.pending = false
				return true
			end
			return sw.pending and (tonumber(engagedFor) or 0) < SWITCH_PENDING_TIMEOUT
		end,
		onTick = function(actor, delta, _, mechanism)
			sw.toggled, sw.stick = false, 0
			if actor == nil or sw.settings == nil or not sw.acquired then return end
			if sw.thrown then sw.sinceThrow = sw.sinceThrow + (tonumber(delta) or 0) end
			if type(options.onTick) == "function" then options.onTick(actor) end
			local settings = sw.settings
			-- The hand throwing it: the one so far while it still holds on, else the last of the hands holding on.
			local hand = common.getWorkingHand(mechanism, sw.hand)
			if hand == nil or not isHeld(actor) then
				sw.hand = nil
				return
			end
			if sw.dx == nil then
				sw.dx, sw.dy, sw.dz = readDirection(settings.direction, hand)
				if sw.dx == nil then return end
			end
			local x, y, z = readPoseCm(uevrUtils.getControllerIndex(hand))
			if x == nil then return end
			-- Measured from where the hand took hold (again, when the other hand takes over).
			if hand ~= sw.hand or sw.baseX == nil then
				sw.hand, sw.baseX, sw.baseY, sw.baseZ = hand, x, y, z
			end
			local way = sw.position == 0 and 1 or -1
			local travel = way * ((x - sw.baseX) * sw.dx + (y - sw.baseY) * sw.dy + (z - sw.baseZ) * sw.dz)
			if travel < 0 then
				-- Moved the other way: measured from there, so a throw is always throwDistance from the furthest point back.
				sw.baseX, sw.baseY, sw.baseZ = x, y, z
			elseif travel >= settings.distance and not (sw.thrown and holdsAfterThrow(actor)) then
				-- Thrown; moving back as far throws it back. Not once a throw holds the hands on until it is done (holdsHands: the
				-- Switch type's Release When The Game Finishes or After A Set Time): then it is thrown once per hold.
				sw.baseX, sw.baseY, sw.baseZ = x, y, z
				sw.toggled = true
				throw(actor, 1 - sw.position)
			end
			if settings.field ~= nil then
				local current = readValue(actor)
				if current ~= nil then
					sw.stick = common.stickToward(sw.position, sw.position, 2, current)
				elseif sw.blindTime > 0 then
					sw.blindTime = sw.blindTime - (tonumber(delta) or 0)
					sw.stick = sw.blindStick
				end
			end
		end,
		-- A stick input is pushed after the game code's own onInput (cleared while it isn't thrown, so the player's own stick doesn't
		-- move it either). onInput's third argument: a hand holds it.
		onInput = function(actor, state)
			if actor == nil or not sw.acquired or not isHeld(actor) then return end
			if type(options.onInput) == "function" then options.onInput(actor, state, sw.hand ~= nil) end
			local field = sw.settings ~= nil and sw.settings.field or nil
			if field ~= nil then state.Gamepad[field] = sw.stick * sw.settings.stickSign end
		end,
		onEnd = function(actor)
			if actor ~= nil and sw.acquired and type(options.release) == "function" then options.release(actor) end
			reset()
		end,
		-- Done (options.isDone, with its waitForClear), told whether it has been thrown and how long ago.
		isDone = function(actor)
			if actor == nil or type(options.isDone) ~= "function" then return false end
			return options.isDone(actor, sw.thrown, sw.sinceThrow)
		end,
		-- The hand stays on after its grip is let go of (options.holdsHands, told whether it has been thrown).
		holdsHands = function(actor)
			return actor ~= nil and type(options.holdsHands) == "function" and options.holdsHands(actor, sw.thrown) == true
		end,
		-- For the mechanism's find to call while the switch is found and no hand holds it (nothing with Disable Mechanisms on).
		whileIdle = function(actor)
			if actor ~= nil and type(options.whileIdle) == "function" and not mechanisms.isPaused() then options.whileIdle(actor) end
		end,
		reset = reset,
	}
end

------------------- Switch type -------------------
-- Switch (see Types). The game's side comes from the adapter's switch table, given each thing's switch: its input (switchInput).
local SWITCH_GRIP_PRIORITY = 200 -- the throw's grip claim, when the adapter's switch table gives none
local SWITCH_START_TIMEOUT = 1 -- seconds for the game to take it up (switch.take; longer while take says "pending")
local SWITCH_AUTO_INPUT = "auto" -- the adapter's resolve picks: Custom when it gives setValue; else a stick axis has to be chosen

-- The answer of a function of the adapter's switch table, or nil when it has none.
local function switchCall(name, ...)
	return common.callTable(getAdapter(), "switch", name, ...)
end
switchCall = uevrUtils.profiler:wrap("MECHANISMS: switchCall", switchCall)

-- The adapter's switch actions ({id, label, perform(actor, position, count)}), run on each throw (switchAction).
local function getSwitchActions()
	local adapter = getAdapter()
	return adapter and adapter.switch and adapter.switch.actions or {}
end

-- A thing's switch for the adapter: {input, behavior, performAction}, from its variation's (else the Default's) switchInput and
-- switchAction, with behavior from the adapter's switch.resolve. Kept for the last thing asked until an entry changes.
local switchOfCache = {address = nil, version = -1, id = nil, facts = nil}
local function getSwitchOf(id, actor)
	local address = actor:get_address()
	local cached = switchOfCache
	local version = getEntriesVersion()
	if cached.address == address and cached.version == version and cached.id == id then return cached.facts end
	local input = getActorSetting(id, actor, "switchInput")
	if type(input) ~= "string" or input == "" then input = SWITCH_AUTO_INPUT end
	local facts = {input = input}
	local actionID = getActorSetting(id, actor, "switchAction")
	for _, action in ipairs(getSwitchActions()) do
		if action.id == actionID then facts.performAction = action.perform; break end
	end
	-- An adapter toggle method (switch.toggleMethods) is a Custom input whose behavior the method resolves for the thing.
	local adapter = getAdapter()
	local method = nil
	for _, item in ipairs(adapter and adapter.switch and adapter.switch.toggleMethods or {}) do
		if item.id == input then method = item; break end
	end
	if method then
		facts.input = common.CUSTOM_INPUT
		facts.behavior = method.resolve(actor, getActorSetting(id, actor, "spotComponent"), resolveSpotComponent) or {}
	elseif hasAdapterFunction("switch.resolve") then
		facts.behavior = switchCall("resolve", actor, getActorSetting(id, actor, "spotComponent"), input) or {}
		if input == SWITCH_AUTO_INPUT and facts.behavior.setValue then facts.input = common.CUSTOM_INPUT end
	end
	switchOfCache = {address = address, version = version, id = id, facts = facts}
	return facts
end
getSwitchOf = uevrUtils.profiler:wrap("MECHANISMS: getSwitchOf", getSwitchOf)

uevrUtils.registerLevelChangeCallback(function() switchOfCache = {} end)

-- A function of the thing's resolved behavior (called with the actor), else the adapter's switch table's (with the actor and the
-- thing's switch).
local function callSwitchBehavior(name, actor, facts, ...)
	return common.callBehavior(switchCall, name, actor, facts, ...)
end

-- Toggling's things: the entry's nearest within 5 meters of the camera that the adapter says can be worked now (switch.isAvailable),
-- whatever the game shows. One found that no hand holds is kept as the game has it (switch.whileIdle).
local function findSwitchActor(stage, isIncluded)
	local id = stage.id
	return common.findStageActor(findNearestAcceptedActor, stage, function(candidate)
		if isIncluded ~= nil and not isIncluded(candidate) then return false end
		local facts = getSwitchOf(id, candidate)
		if facts.input == SWITCH_AUTO_INPUT then return false end
		local adapter = getAdapter()
		local behavior = facts.behavior or (adapter and adapter.switch) or {}
		if facts.input == common.CUSTOM_INPUT and not behavior.setValue then return false end
		return callSwitchBehavior("isAvailable", candidate, facts) ~= false
	end)
end
findSwitchActor = uevrUtils.profiler:wrap("MECHANISMS: findSwitchActor", findSwitchActor)

-- Without the adapter's switch.resolve: whether the Default or a variation with settings of its own has the Custom input, which then
-- needs the adapter's switch.setValue.
local function getSwitchNeeds(entry)
	if hasAdapterFunction("switch.resolve") then return {} end
	local own = entry ~= nil and entry.switchInput or nil
	if own == common.CUSTOM_INPUT then return {"switch.setValue"} end
	for _, variation in pairs(entry ~= nil and type(entry.variations) == "table" and entry.variations or {}) do
		if type(variation) == "table" and variation.useDefault == false and variation.removed ~= true then
			local value = variation.switchInput
			if value == nil then value = own end
			if value == common.CUSTOM_INPUT then return {"switch.setValue"} end
		end
	end
	return {}
end

-- Editor capabilities for the selected variation, from the same behavior a grab uses: custom (setValue) and feedback (getValue).
local function getSwitchCapabilities(mechanism, variation)
	local actor = mechanism:getEditorActor(variation)
	if not actor then return nil end
	local facts = getSwitchOf(mechanism.entryID, actor)
	local adapter = getAdapter()
	return common.getCapabilities(facts.behavior or (adapter and adapter.switch) or {})
end

-- Toggling: a grip within reach of a hand spot takes hold, and moving the hand throws it (switchDriver), with the settings of the
-- thing's variation and the game's side from the adapter's switch table. Its directions are measured on its hand spots' component.
local function buildSwitchStage(stage)
	local activeSwitch
	local function switchOf(actor) return activeSwitch or getSwitchOf(stage.id, actor) end
	-- Release: When The Game Finishes (switchRelease).
	local finishWatch = common.newFinishWatch(adapterCall, getActorState, mechanisms.State.Busy)
	local driver = switchDriver({
		onReset = function()
			activeSwitch = nil
			finishWatch.reset()
		end,
		-- Release: After A Set Time and When The Game Finishes hold the hand on once it has been thrown (before that nothing was
		-- started, so letting go of the grip lets go).
		holdsHands = function(actor, thrown)
			local mode = tonumber(getActorSetting(stage.id, actor, "switchRelease"))
			return thrown == true and (mode == mechanisms.Release.AfterTime or mode == mechanisms.Release.GameFinishes)
		end,
		-- AfterTime: releaseAfter seconds after the last throw; GameFinishes: when the game finishes it. The hands then have to
		-- leave (let go of their grip) before it takes hold again.
		isDone = function(actor, thrown, sinceThrow)
			local mode = tonumber(getActorSetting(stage.id, actor, "switchRelease"))
			if mode == mechanisms.Release.AfterTime then
				local after = tonumber(getActorSetting(stage.id, actor, "releaseAfter")) or mechanisms.ENTRY_DEFAULTS.releaseAfter
				return thrown == true and (tonumber(sinceThrow) or 0) >= after, true
			end
			if mode ~= mechanisms.Release.GameFinishes then return false end
			-- Its System Toggle's own isFinished, once thrown; else the game busy with it and then no longer.
			local finished = callSwitchBehavior("isFinished", actor, switchOf(actor))
			if finished ~= nil then return thrown == true and finished == true, true end
			return finishWatch.isDone(actor), true
		end,
		getSettings = function(actor)
			return {
				direction = getActorSetting(stage.id, actor, "switchOnDirection"),
				distance = getActorSetting(stage.id, actor, "switchThrowDistance"),
				pulse = getActorSetting(stage.id, actor, "switchPulse"),
				input = switchOf(actor).input,
				stickReverse = getActorSetting(stage.id, actor, "switchStickReverse"),
			}
		end,
		onToggle = function(actor, position, count)
			local perform = switchOf(actor).performAction
			if perform then perform(actor, position, count) end
		end,
		getValue = function(actor) return callSwitchBehavior("getValue", actor, switchOf(actor)) end,
		setValue = function(actor, value, position, count) callSwitchBehavior("setValue", actor, switchOf(actor), value, position, count) end,
		take = function(actor)
			activeSwitch = getSwitchOf(stage.id, actor)
			local result = callSwitchBehavior("take", actor, activeSwitch)
			if result == false then activeSwitch = nil end
			return result
		end,
		release = function(actor)
			callSwitchBehavior("release", actor, switchOf(actor))
			activeSwitch = nil
		end,
		-- Without the adapter's isHeld it is always held.
		isHeld = function(actor)
			return callSwitchBehavior("isHeld", actor, switchOf(actor)) ~= false
		end,
		onTick = function(actor) callSwitchBehavior("onTick", actor, switchOf(actor)) end,
		onInput = function(actor, state, holding) callSwitchBehavior("onInput", actor, switchOf(actor), state, holding) end,
		whileIdle = function(actor) callSwitchBehavior("whileIdle", actor, switchOf(actor)) end,
	})
	stage.driver = driver
	local adapter = getAdapter()
	local facts = adapter ~= nil and adapter.switch or nil
	local priority = type(facts) == "table" and tonumber(facts.gripPriority) or nil
	return {
		kind = "contact",
		grip = {priority = priority or SWITCH_GRIP_PRIORITY},
		-- One hand throws it; letting go with the last hand lets go of it at once.
		hands = 1,
		keepHands = 1,
		releaseGrace = 0,
		startTimeout = SWITCH_START_TIMEOUT,
		isAllowed = function() return adapterCall("isAllowed") ~= false and switchCall("isAllowed") ~= false end,
		driver = driver,
	}
end

-- Its System Toggle choices ({id, label}), for the config UI: libs/mechanisms' (None and the buttons, but not the bumpers: a Switch
-- is taken hold of with the grip), then its own (Custom and the stick axes), then the adapter's switch.toggleMethods.
local function getSwitchInputs()
	local list = {}
	for _, entry in ipairs(mechanisms.getSystemToggleBase()) do
		if not mechanisms.isGripToggle(entry.id) then list[#list + 1] = {id = entry.id, label = entry.label} end
	end
	for _, input in ipairs(common.INPUTS) do
		if input.id ~= "none" then list[#list + 1] = {id = input.id, label = input.label} end
	end
	local adapter = getAdapter()
	for _, method in ipairs(adapter and adapter.switch and adapter.switch.toggleMethods or {}) do
		list[#list + 1] = {id = method.id, label = method.label}
	end
	return list
end

-- Called once by libs/mechanisms as it loads: keeps its internals, puts Switch's public values and functions on it, and defines the
-- type.
function M.register(m, ctx)
	mechanisms = m
	defineType, getActorSetting, findNearestAcceptedActor = ctx.defineType, ctx.getActorSetting, ctx.findNearestAcceptedActor
	adapterCall, hasAdapterFunction, getAdapter, getEntriesVersion, release = ctx.adapterCall, ctx.hasAdapterFunction, ctx.getAdapter,
		ctx.getEntriesVersion, ctx.release
	instances = ctx.instances
	getActorState = ctx.getActorState

	m.SwitchDirection = SwitchDirection
	-- Shared with Dial (libs/mechanisms/common), which puts them on libs/mechanisms too.
	m.DIAL_CUSTOM_INPUT = common.CUSTOM_INPUT
	m.DIAL_INPUTS = common.INPUTS
	m.switchDriver = switchDriver
	m.getSwitchActions = getSwitchActions
	m.getSwitchCapabilities = getSwitchCapabilities
	m.getSwitchInputs = getSwitchInputs

	-- Switch's settings: its reach and what its hand spots are on (as Button's), its input and action, then how it is thrown.
	defineType("switch", {
		label = "Switch",
		settingKeys = {"contactDistance", "spotComponent", "switchInput", "switchAction", "switchOnDirection", "switchThrowDistance",
			"switchPulse", "switchRelease", "releaseAfter", "switchStickReverse"},
		settingDefaults = {contactDistance = m.ENTRY_DEFAULTS.contactDistance, spotComponent = "", switchInput = SWITCH_AUTO_INPUT,
			switchAction = "none", switchOnDirection = SwitchDirection.Up, switchThrowDistance = 5, switchPulse = 0.6,
			switchRelease = m.Release.GripReleased, releaseAfter = m.ENTRY_DEFAULTS.releaseAfter, switchStickReverse = false},

		stages = {
			{name = "toggle", label = "Toggling", find = findSwitchActor, getNeeds = getSwitchNeeds, build = buildSwitchStage},
		},
		editorTestTarget = true,
		editorSpots = true,
	})

	-- Disable Mechanisms lets go of every Switch held.
	common.releaseOnPause(instances, release, "switch")
end

return M

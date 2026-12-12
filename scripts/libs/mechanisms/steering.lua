--[[
Steering, a type of libs/mechanisms (see its Types section: "steering"), and libs/mechanisms' steeringDriver (see its Drivers
section). libs/mechanisms loads this module and calls its register; it is not required on its own.

A grip within reach of a hand spot takes hold of a vehicle's steering wheel or yoke, and turning the hands steers: one hand or two,
for as long as a grip is held. Two axes, each optional:
    Turn    the hands' twist about the steering column (a wheel turned, a yoke rolled), positive clockwise as the driver sees it
    Pitch   the hands' twist about the horizontal axis across the column (a yoke tilted), positive tilting the top back
Each axis gives the game a value from -1 to 1: its full lock is a set number of hand degrees, and turning past it slips in the
hands (the extra turn is dropped, so turning back moves it at once). What the value means is the game's: a wheel's angle (a car) or
a turn rate (a submarine's yoke). With two hands on, each axis is their average.

A stick axis is given past the game's own stick deadzone: each axis has the share of the stick the game ignores (stickFloor), and
any value but 0 is pushed at least that far (the rest of the stick spread over the rest of the value), so the smallest hand
movement past the axis's own deadzone moves the vehicle. Custom values are given as they are.

The pitch axis has two modes (M.SteerPitchMode), both for a game whose pitch input is a rate:
    Angle   the hands' angle sets the vehicle's pitch: their controllers' pitch (UEVR's motion controller components, 0 for a
            controller held level; averaged for two hands), scaled by a sensitivity (one to one at 0.5, up to
            PITCH_SENSITIVITY_SPAN times at 1 and down to its inverse at 0) plus a set offset, is the pitch the vehicle is
            steered to. The axis pushes toward that pitch from the vehicle's own (the actor's, K2_GetActorRotation), fully from
            PITCH_ANGLE_EASE degrees away, easing to 0 as it gets there, and none within PITCH_ANGLE_SETTLE degrees of it. Its
            deadzone and stick floor aren't used.
    Rate    the hands' tilt since they took hold is the value given, as the turn axis's is: held tilted, the vehicle keeps
            pitching.
Either way the vehicle's pitch can be kept between a highest and a lowest pitch: in Angle the pitch steered to is held inside them;
in Rate the axis eases to 0 over the last PITCH_LIMIT_EASE degrees before the limit the hands ask for. The hands tilted back
(before Reverse) ask for the nose up, as on a yoke; Reverse turns round which way the axis moves the vehicle (for a game whose stick runs the other way); pitch's Invert turns round the hands' pitch (tilted up asks for the nose down).

The turn axis and Rate's pitch are measured from the raw VR controller poses (tracking space), so the view following the vehicle as it turns doesn't
turn a hand held still. The column's direction is taken once as the hands take hold or let go (from the game's world, through the
headset's own axes), and points away from the driver whichever way its source points.

Driver (put on libs/mechanisms; see its Drivers section)
    mechanisms.steeringDriver(options) -> driver
        Each call makes a driver for one mechanism. Usually with kind "contact", hand spots, options.grip, hands = 1, keepHands = 1
        and releaseGrace = 0. The Steering type uses it; a mechanism made in code can too.
        options:
            getSettings: function(actor) -> table (required) - asked as it engages:
                input, pitchInput (an id of mechanisms.STEERING_INPUTS: "none", Custom, or a stick axis; defaults "rightX", "rightY"),
                range, pitchRange (hand degrees for full lock; defaults 45, 40), rangeFast and fastSpeed (a full lock blended
                toward rangeFast as the speed nears fastSpeed, cm/s; off while either is 0 or there is no getSpeed), deadzone,
                pitchDeadzone (hand degrees around the middle that give 0; defaults 2, 4), reverse, pitchReverse (booleans: the game's stick runs the other way), pitchInvert (boolean: the hands' pitch turned round),
                stickFloor, pitchStickFloor (the share of the stick the game ignores, 0 to 0.95; defaults 0.25, 0.4; pitchStickFloor
                is Rate's only), pitchMode (M.SteerPitchMode, default Angle), pitchOffset (Angle: degrees added to the hands'
                pitch, default -15), pitchSensitivity (Angle: 0 to 1, how far the vehicle pitches for the hands' pitch; default 0.405,
                one to one at 0.5), pitchUpper, pitchLower (the highest and lowest pitch of the vehicle, degrees; defaults 26, -30; 90, -90: none), axis
                (M.SteerAxis, default HeadForward), socket (a socket or bone name on the hand spots' component, "" for the
                component itself)
            getComponent: function(actor, mechanism) -> scene component (optional) - what socket is on (default: the
                mechanism's hand spots' component, mechanism:getAccessoryComponent)
            isAvailable: function(actor) -> boolean (optional) - the player is driving it now; false lets go. Default true
            getSteer: function(actor) -> -1 to 1 (optional) - where the game has the turn axis now: a wheel no hand held is taken
                from there (else from the middle)
            setSteer: function(actor, turn, pitch, delta) (needed for Custom) - every tick a hand holds it; turn and pitch are
                nil unless that axis's input is Custom
            getSpeed: function(actor) -> cm/s (optional) - for rangeFast
            onInput: function(actor, state, turn, pitch) (optional) - every input frame while held (XInput state), before the
                stick axes are set; turn and pitch: the values (nil for an axis that is off)
        The driver also has reset(), for a level change.

Type (see libs/mechanisms' Types section)
    "steering" (Steering): one stage, Steering ("steer", the entry's ID), with no game state: its things are the entry's nearest
        within 5 meters of the camera that the adapter's steering.isAvailable says the player drives now. A grip at a hand spot
        takes hold; letting go with the last hand lets go of it.
        Settings:
            contactDistance, spotComponent   as Button's (contactDistance default 14.5)
            steerInput          what the turn axis moves: an id of mechanisms.STEERING_INPUTS (default "rightX")
            steerRange          hand degrees for full lock (default 45)
            steerDeadzone       hand degrees around the middle that give 0 (default 2)
            steerReverse        counter-clockwise steers right (default false)
            steerRangeFast      hand degrees for full lock at steerFastSpeed (default 0: as steerRange); needs steering.getSpeed
            steerFastSpeed      cm/s at which steerRangeFast fully applies (default 0: off)
            steerStickFloor     with a stick input, the share of the stick the game ignores, 0 to 0.95 (default 0.25)
            steerPitchInput     what the pitch axis moves (default "rightY"; "none": not measured)
            steerPitchMode      M.SteerPitchMode: Angle (default), the hands' angle sets the vehicle's pitch; Rate, their tilt
                                is a pitch rate
            steerPitchRange, steerPitchDeadzone, steerPitchReverse, steerPitchStickFloor   as above, for pitch (defaults 40, 4,
                                false, 0.4); the range, deadzone and stick floor are Rate's only
            steerPitchOffset    Angle: degrees added to the hands' pitch (default -15)
            steerPitchSensitivity   Angle: 0 to 1, how far the vehicle pitches for the hands' pitch (default 0.405; 0.5: one to one)
            steerPitchInvert    the hands' pitch turned round: tilted up asks for the nose down (default false)
            steerPitchUpper, steerPitchLower   the highest and lowest pitch of the vehicle, degrees (defaults 26, -30; 90, -90: none)
            steerAxis           where the column's direction comes from (M.SteerAxis, default HeadForward):
                                HeadForward: the way the headset faces, level; HeadToSocket: from the headset to steerSocket;
                                SocketX, SocketY, SocketZ: that axis of steerSocket
            steerSocket         a socket or bone name on the hand spots' component ("" for the component itself)

Game adapter (libs/mechanisms.setGameAdapter's adapter.steering)
    steering: table
        isAvailable: function(actor) -> boolean (required) - the player drives it now (asked of each of the entry's things within
            5 meters of the camera, and while held)
        isAllowed: function() -> boolean (optional) - false keeps every Steering from engaging and lets go of one held
        getSteer, setSteer, getSpeed, onInput: as steeringDriver's (optional; setSteer needed for a Custom input)
        gripPriority: number (optional, default 150) - the hold's grip claim priority in libs/grip

Put on libs/mechanisms: steeringDriver, SteerAxis, SteerPitchMode and STEERING_INPUTS, and for the config UI getSteeringInputs().
]]

local uevrUtils = require("libs/uevr_utils")
local controllers = require("libs/controllers")
local mathLib = require("libs/core/math_lib")
local common = require("libs/mechanisms/common")

local M = {}

local HANDS = common.HANDS
local HMD = 2 -- controller ID of the headset in libs/controllers

-- libs/mechanisms and the internals it gives its types (register's ctx).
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
local getAdapter
---@type function
local release
local instances = {}

local SteerAxis = {HeadForward = 1, HeadToSocket = 2, SocketX = 3, SocketY = 4, SocketZ = 5}
-- Saved by number: new ones go at the end.
local SteerPitchMode = {Angle = 1, Rate = 2}
local PITCH_LIMIT_EASE = 5 -- Rate: degrees before a pitch limit over which the pitch axis eases to 0
local PITCH_ANGLE_EASE = 15 -- Angle: degrees from the pitch steered to at which the pitch axis is pushed fully
local PITCH_ANGLE_SETTLE = 0.5 -- Angle: degrees from the pitch steered to within which the pitch axis gives 0
local PITCH_SENSITIVITY_SPAN = 4 -- Angle: sensitivity 1 multiplies the hands' pitch by this, 0 divides it by this
local MAX_STICK_FLOOR = 0.95 -- the most of the stick a game may be set to ignore

------------------- Measuring the hands -------------------
-- A hand's rotation in tracking space, as four numbers; nil while it isn't tracked.
local function getHandRotation(hand)
	local _, q = common.readPose(uevrUtils.getControllerIndex(hand))
	if q == nil then return nil end
	return q.X, q.Y, q.Z, q.W
end

-- The headset's rotation in tracking space, as four numbers; nil while it isn't tracked.
local function getHeadRotation()
	local _, q = common.readPose(uevrUtils.getControllerIndex(HMD))
	if q == nil then return nil end
	return q.X, q.Y, q.Z, q.W
end

-- The headset's forward, right and up axes in tracking space (forward -Z, right +X, up +Y); nil while it isn't tracked.
local function getHeadAxes()
	local qx, qy, qz, qw = getHeadRotation()
	if qx == nil then return nil end
	local bx, by, bz = mathLib.quatAxisVector_Components(qx, qy, qz, qw, "Z")
	local rx, ry, rz = mathLib.quatAxisVector_Components(qx, qy, qz, qw, "X")
	local ux, uy, uz = mathLib.quatAxisVector_Components(qx, qy, qz, qw, "Y")
	return {fx = -bx, fy = -by, fz = -bz, rx = rx, ry = ry, rz = rz, ux = ux, uy = uy, uz = uz}
end

-- A world direction in tracking space. The headset component's world axes and the headset's tracking-space axes are the same
-- orientation, so the direction, put in the component's world axes, is rebuilt from its tracking axes. nil while either is missing.
local function worldToTracking(direction)
	local hmd = controllers.getController(HMD, true)
	if hmd == nil or direction == nil then return nil end
	local wf, wr, wu = hmd:GetForwardVector(), hmd:GetRightVector(), hmd:GetUpVector()
	local head = getHeadAxes()
	if wf == nil or wr == nil or wu == nil or head == nil then return nil end
	local a = direction.X * wf.X + direction.Y * wf.Y + direction.Z * wf.Z
	local b = direction.X * wr.X + direction.Y * wr.Y + direction.Z * wr.Z
	local c = direction.X * wu.X + direction.Y * wu.Y + direction.Z * wu.Z
	local x, y, z = mathLib.vectorSafeNormalize_Components(a * head.fx + b * head.rx + c * head.ux, a * head.fy + b * head.ry + c * head.uy,
		a * head.fz + b * head.rz + c * head.uz)
	if x == 0 and y == 0 and z == 0 then return nil end
	return {x = x, y = y, z = z}
end

-- The column's direction in tracking space, pointing away from the driver; nil while it can't be measured.
local socketNames = {}
local function getColumnAxis(settings, component)
	if settings.axis == SteerAxis.HeadForward or component == nil then
		local head = getHeadAxes()
		if head == nil then return nil end
		-- Level: the headset's tilt doesn't tilt the column.
		local x, y, z = mathLib.vectorSafeNormalize_Components(head.fx, 0, head.fz)
		if x == 0 and y == 0 and z == 0 then return nil end
		return {x = x, y = y, z = z}
	end
	local location, rotation
	if settings.socket ~= "" then
		local name = socketNames[settings.socket]
		if name == nil then
			name = uevrUtils.fname_from_string(settings.socket)
			socketNames[settings.socket] = name
		end
		location, rotation = component:GetSocketLocation(name), component:GetSocketRotation(name)
	else
		location, rotation = component:K2_GetComponentLocation(), component:K2_GetComponentRotation()
	end
	local hmd = controllers.getController(HMD, true)
	local head = hmd ~= nil and hmd:K2_GetComponentLocation() or nil
	if location == nil or rotation == nil or head == nil then return nil end
	local toSocket = {X = location.X - head.X, Y = location.Y - head.Y, Z = location.Z - head.Z}
	local direction
	if settings.axis == SteerAxis.HeadToSocket then
		direction = toSocket
	elseif settings.axis == SteerAxis.SocketY then
		direction = kismet_math_library:GetRightVector(rotation)
	elseif settings.axis == SteerAxis.SocketZ then
		direction = kismet_math_library:GetUpVector(rotation)
	else
		direction = kismet_math_library:GetForwardVector(rotation)
	end
	if direction == nil then return nil end
	-- Away from the driver, whichever way the socket's axis points.
	if direction.X * toSocket.X + direction.Y * toSocket.Y + direction.Z * toSocket.Z < 0 then
		direction = {X = -direction.X, Y = -direction.Y, Z = -direction.Z}
	end
	return worldToTracking(direction)
end

-- The horizontal axis across the column, toward the driver's right (column x up, tracking space y up); nil when the column is
-- vertical.
local function getPitchAxis(column)
	local x, y, z = mathLib.vectorSafeNormalize_Components(-column.z, 0, column.x)
	if x == 0 and y == 0 and z == 0 then return nil end
	return {x = x, y = y, z = z}
end

-- A value of -1 to 1 with the deadzone (hand degrees about the middle) taken out, so the output starts at 0 at its edge.
local function applyDeadzone(value, range, deadzone)
	local degrees = math.abs(value) * range
	if degrees <= deadzone then return 0 end
	if range <= deadzone then return value > 0 and 1 or -1 end
	local shaped = math.min(1, (degrees - deadzone) / (range - deadzone))
	return value > 0 and shaped or -shaped
end

------------------- steeringDriver -------------------
local function steeringDriver(options)
	options = options or {}
	local getSettings = options.getSettings
	if type(getSettings) ~= "function" then
		mechanisms.print("steeringDriver: getSettings is required", LogLevel.Warning)
		return {}
	end

	local function readSettings(actor)
		local given = getSettings(actor)
		given = type(given) == "table" and given or {}
		local function axisSettings(input, range, deadzone, reverse, stickFloor, defaultInput, defaultRange, defaultDeadzone)
			if type(input) ~= "string" or input == "" then input = defaultInput end
			return {
				on = input ~= "none",
				field = common.inputFields[input],
				custom = input == common.CUSTOM_INPUT,
				range = math.max(1, math.abs(tonumber(range) or defaultRange)),
				deadzone = math.max(0, tonumber(deadzone) or defaultDeadzone),
				direction = reverse == true and -1 or 1,
				stickFloor = math.max(0, math.min(MAX_STICK_FLOOR, tonumber(stickFloor) or 0.25)),
			}
		end
		local settings = {
			turn = axisSettings(given.input, given.range, given.deadzone, given.reverse, given.stickFloor, "rightX", 45, 2),
			pitch = axisSettings(given.pitchInput, given.pitchRange, given.pitchDeadzone, given.pitchReverse, common.default(given.pitchStickFloor, 0.4), "rightY",
				40, 4),
			rangeFast = math.abs(tonumber(given.rangeFast) or 0),
			fastSpeed = math.abs(tonumber(given.fastSpeed) or 0),
			pitchMode = tonumber(given.pitchMode) == SteerPitchMode.Rate and SteerPitchMode.Rate or SteerPitchMode.Angle,
			pitchOffset = tonumber(given.pitchOffset) or -15,
			pitchSensitivity = math.max(0, math.min(1, tonumber(given.pitchSensitivity) or 0.405)),
			pitchUpper = tonumber(given.pitchUpper) or 26,
			pitchLower = tonumber(given.pitchLower) or -30,
			axis = tonumber(given.axis) or SteerAxis.HeadForward,
			socket = type(given.socket) == "string" and given.socket or "",
		}
		-- Angle eases the stick to 0 as the vehicle arrives, with its sensitivity in place of a stick floor.
		if settings.pitchMode == SteerPitchMode.Angle then settings.pitch.stickFloor = 0 end
		-- Invert turns round the hands' pitch (Reverse, the stick's direction).
		settings.pitch.invert = given.pitchInvert == true and -1 or 1
		return settings
	end

	-- For each engagement: its settings, which hands it was measured for ("L", "R", "LR", "" none), the column and pitch axes,
	-- each holding hand's rotation as it took hold, and for each axis: the value when the hands last changed (base), each hand's
	-- twist since then (unwrapped: accum, last), and the value the hands ask for. out: the values given to the game.
	local state = {}
	local function newAxis()
		return {base = 0, value = 0, accum = {}, last = {}, out = nil}
	end
	local function reset()
		state = {settings = nil, key = "", column = nil, pitchAxis = nil, refs = {}, turn = newAxis(), pitch = newAxis(), held = false}
	end
	reset()

	-- (Re)bases as a hand takes hold or lets go: the axes again and a new reference rotation for each holding hand. Taking hold of
	-- one no hand held starts the turn from the game's (getSteer, else the middle) and pitch from the middle; a hand joining or
	-- leaving goes on from what the hands last asked for.
	local function rebase(actor, mechanism, key)
		local settings = state.settings
		local component
		if type(options.getComponent) == "function" then
			component = options.getComponent(actor, mechanism)
		elseif mechanism ~= nil then
			component = mechanism:getAccessoryComponent(actor)
		end
		local column = getColumnAxis(settings, uevrUtils.getValid(component))
		if column == nil then return false end
		local refs = {}
		for _, hand in ipairs(HANDS) do
			if key:find(hand == Handed.Left and "L" or "R", 1, true) ~= nil then
				local qx, qy, qz, qw = getHandRotation(hand)
				if qx == nil then return false end
				refs[hand] = {x = qx, y = qy, z = qz, w = qw}
			end
		end
		local fresh = state.key == ""
		local startTurn = 0
		if fresh and type(options.getSteer) == "function" then
			startTurn = math.max(-1, math.min(1, tonumber((options.getSteer(actor))) or 0))
		end
		state.turn.base = fresh and startTurn or state.turn.value
		state.pitch.base = fresh and 0 or state.pitch.value
		state.key, state.column, state.pitchAxis, state.refs = key, column, getPitchAxis(column), refs
		for _, axis in ipairs({state.turn, state.pitch}) do
			axis.accum, axis.last = {}, {}
			for hand in pairs(refs) do axis.accum[hand], axis.last[hand] = 0, 0 end
		end
		return true
	end

	-- The full lock of the turn axis now: blended toward rangeFast with the speed.
	local function getTurnRange(actor, settings)
		local range = settings.turn.range
		if settings.rangeFast <= 0 or settings.fastSpeed <= 0 or type(options.getSpeed) ~= "function" then return range end
		local t = math.min(1, math.abs(tonumber((options.getSpeed(actor))) or 0) / settings.fastSpeed)
		return math.max(1, range + (settings.rangeFast - range) * t)
	end

	-- One axis's value from the holding hands' twist about its direction (nil: the axis is off or not measured yet).
	local function updateAxis(axis, axisSettings, direction, rotations, range)
		if not axisSettings.on or direction == nil then
			axis.out = nil
			return
		end
		local count, sum = 0, 0
		for hand, ref in pairs(state.refs) do
			local q = rotations[hand]
			if q ~= nil and axis.last[hand] ~= nil then
				local angle = mathLib.computeParentSpaceTwistDegAroundAxis_Components(ref.x, ref.y, ref.z, ref.w, q.x, q.y, q.z, q.w,
					direction.x, direction.y, direction.z)
				if angle ~= nil then
					axis.accum[hand] = axis.accum[hand] + mathLib.normalizeDeg180(angle - axis.last[hand])
					axis.last[hand] = angle
				end
				sum = sum + axis.accum[hand]
				count = count + 1
			end
		end
		if count > 0 then
			local value = axis.base + axisSettings.direction * (axisSettings.invert or 1) * (sum / count) / range
			if value > 1 or value < -1 then
				-- At full lock it slips in the hands: the turn past it is dropped, so turning back moves it at once.
				value = value > 1 and 1 or -1
				axis.base = value
				for hand in pairs(axis.accum) do axis.accum[hand] = 0 end
			end
			axis.value = value
		end
		axis.out = applyDeadzone(axis.value, range, axisSettings.deadzone)
	end

	-- The vehicle's pitch (the actor's, nose up positive, -180 to 180), or nil.
	local function getActorPitch(actor)
		local rotation = actor:K2_GetActorRotation()
		local pitch = rotation ~= nil and tonumber(rotation.Pitch) or nil
		if pitch == nil then return nil end
		return mathLib.normalizeDeg180(pitch)
	end

	-- Angle: the pitch the hands steer the vehicle to is their controllers' pitch (averaged over the holding, tracked hands)
	-- (negated by Invert) scaled by pitchSensitivity's gain, plus pitchOffset, inside the limits. The pitch is UEVR's motion controller component's, which reads 0 for a controller held
	-- level (the raw pose is the grip, whose forward points well above it). The axis pushes toward it from the vehicle's pitch,
	-- fully from PITCH_ANGLE_EASE degrees away and not at all within PITCH_ANGLE_SETTLE. A tick with no hand read keeps the last
	-- value.
	local function updatePitchAngle(actor, settings, handRotations)
		local axis, pitchSettings = state.pitch, settings.pitch
		if not pitchSettings.on then
			axis.out = nil
			return
		end
		local count, sum = 0, 0
		for hand in pairs(handRotations) do
			local controller = controllers.getController(hand, true)
			local rotation = controller ~= nil and controller:K2_GetComponentRotation() or nil
			local pitch = rotation ~= nil and tonumber(rotation.Pitch) or nil
			if pitch ~= nil then
				sum = sum + pitch
				count = count + 1
			end
		end
		if count == 0 then return end
		-- 0.5 is one to one; 1 multiplies by PITCH_SENSITIVITY_SPAN, 0 divides by it.
		local gain = PITCH_SENSITIVITY_SPAN ^ ((settings.pitchSensitivity - 0.5) * 2)
		local handPitch = mathLib.normalizeDeg180(pitchSettings.invert * sum / count * gain + settings.pitchOffset) or 0
		local target = math.max(settings.pitchLower, math.min(settings.pitchUpper, handPitch))
		local vehicle = getActorPitch(actor)
		if vehicle == nil or math.abs(target - vehicle) <= PITCH_ANGLE_SETTLE then
			axis.out = 0
			return
		end
		axis.out = pitchSettings.direction * math.max(-1, math.min(1, (target - vehicle) / PITCH_ANGLE_EASE))
	end

	local rotations = {}
	local function update(actor, mechanism)
		local left, right = mechanism:isHandEngaged(Handed.Left), mechanism:isHandEngaged(Handed.Right)
		local key = left and (right and "LR" or "L") or (right and "R" or "")
		if key == "" then
			state.key, state.turn.out, state.pitch.out = "", nil, nil
			return
		end
		-- A rebase that fails this frame is tried again on the next; until a first one works nothing is measured.
		if key ~= state.key and not rebase(actor, mechanism, key) and state.key == "" then return end
		local holding = {[Handed.Left] = left, [Handed.Right] = right}
		for _, hand in ipairs(HANDS) do
			rotations[hand] = nil
			if holding[hand] and state.refs[hand] ~= nil then
				local qx, qy, qz, qw = getHandRotation(hand)
				if qx ~= nil then rotations[hand] = {x = qx, y = qy, z = qz, w = qw} end
			end
		end
		local settings = state.settings
		updateAxis(state.turn, settings.turn, state.column, rotations, getTurnRange(actor, settings))
		if settings.pitchMode == SteerPitchMode.Angle then
			updatePitchAngle(actor, settings, rotations)
		else
			updateAxis(state.pitch, settings.pitch, state.pitchAxis, rotations, settings.pitch.range)
		end
	end

	-- Rate: eases the pitch axis to 0 as the vehicle's pitch nears the limit the hands ask for: tilted back (before Reverse) the
	-- highest, tilted forward the lowest. Asking the other way is never held back.
	local function limitPitch(actor, settings)
		local out = state.pitch.out
		if settings.pitchMode ~= SteerPitchMode.Rate or out == nil or out == 0 or (settings.pitchUpper >= 90 and settings.pitchLower <= -90) then
			return
		end
		local pitch = getActorPitch(actor)
		if pitch == nil then return end
		local noseUp = out * settings.pitch.direction > 0
		local room = noseUp and settings.pitchUpper - pitch or pitch - settings.pitchLower
		state.pitch.out = out * math.max(0, math.min(1, room / PITCH_LIMIT_EASE))
	end

	local function isAvailable(actor)
		return type(options.isAvailable) ~= "function" or options.isAvailable(actor) == true
	end

	-- An axis's value as the stick to push: past the share of the stick the game ignores (stickFloor), unless it is 0.
	local function toStick(value, axisSettings)
		if value == nil or value == 0 then return 0 end
		local floor = axisSettings.stickFloor
		local magnitude = floor + (1 - floor) * math.min(1, math.abs(value))
		return math.floor((value > 0 and magnitude or -magnitude) * common.STICK_FULL)
	end

	return {
		onEngage = function(actor)
			reset()
			if actor == nil then return end
			state.settings = readSettings(actor)
			state.held = true
		end,
		-- Held while the player still drives it.
		isActive = function(actor)
			return isAvailable(actor)
		end,
		onTick = function(actor, delta, _, mechanism)
			if actor == nil or state.settings == nil or mechanism == nil then return end
			update(actor, mechanism)
			limitPitch(actor, state.settings)
			local settings = state.settings
			if (settings.turn.custom or settings.pitch.custom) and type(options.setSteer) == "function"
				and (state.turn.out ~= nil or state.pitch.out ~= nil) then
				options.setSteer(actor, settings.turn.custom and state.turn.out or nil, settings.pitch.custom and state.pitch.out or nil, delta)
			end
		end,
		-- The stick axes are set after the game code's own onInput, so the player's own stick doesn't steer while a hand holds on.
		onInput = function(actor, inputState)
			local settings = state.settings
			if actor == nil or settings == nil then return end
			if type(options.onInput) == "function" then options.onInput(actor, inputState, state.turn.out, state.pitch.out) end
			local gamepad = inputState.Gamepad
			if settings.turn.field ~= nil then gamepad[settings.turn.field] = toStick(state.turn.out, settings.turn) end
			if settings.pitch.field ~= nil then gamepad[settings.pitch.field] = toStick(state.pitch.out, settings.pitch) end
		end,
		onEnd = function()
			reset()
		end,
		reset = reset,
	}
end

------------------- Steering type -------------------
local STEER_GRIP_PRIORITY = 150 -- the hold's grip claim, when the adapter's steering table gives none
local STEER_START_TIMEOUT = 0.5 -- seconds before isAvailable false counts (the player stopped driving)

-- The answer of a function of the adapter's steering table, or nil when it has none.
local function steeringCall(name, ...)
	return common.callTable(getAdapter(), "steering", name, ...)
end

-- Steering's things: the entry's nearest within 5 meters of the camera that the adapter says the player drives now.
local function findSteeringActor(stage, isIncluded)
	return common.findStageActor(findNearestAcceptedActor, stage, function(candidate)
		if isIncluded ~= nil and not isIncluded(candidate) then return false end
		return steeringCall("isAvailable", candidate) == true
	end)
end

-- steering.isAvailable always; steering.setSteer while the Default or a variation with settings of its own has a Custom input.
local function getSteeringNeeds(entry)
	local needs = {"steering.isAvailable"}
	local function usesCustom(settings)
		return settings ~= nil and (settings.steerInput == common.CUSTOM_INPUT or settings.steerPitchInput == common.CUSTOM_INPUT)
	end
	local custom = usesCustom(entry)
	for _, variation in pairs(entry ~= nil and type(entry.variations) == "table" and entry.variations or {}) do
		if type(variation) == "table" and variation.useDefault == false and variation.removed ~= true and usesCustom(variation) then
			custom = true
		end
	end
	if custom then needs[#needs + 1] = "steering.setSteer" end
	return needs
end

-- Steering: a grip within reach of a hand spot takes hold, and turning the hands steers (steeringDriver), with the settings of the
-- thing's variation and the game's side from the adapter's steering table.
local function buildSteeringStage(stage)
	local driver = steeringDriver({
		getSettings = function(actor)
			local function setting(key) return getActorSetting(stage.id, actor, key) end
			return {
				input = setting("steerInput"), range = setting("steerRange"), deadzone = setting("steerDeadzone"),
				reverse = setting("steerReverse"), rangeFast = setting("steerRangeFast"), fastSpeed = setting("steerFastSpeed"),
				pitchInput = setting("steerPitchInput"), pitchRange = setting("steerPitchRange"),
				pitchDeadzone = setting("steerPitchDeadzone"), pitchReverse = setting("steerPitchReverse"),
				pitchMode = setting("steerPitchMode"), pitchOffset = setting("steerPitchOffset"),
				pitchSensitivity = setting("steerPitchSensitivity"), pitchInvert = setting("steerPitchInvert"),
				stickFloor = setting("steerStickFloor"), pitchStickFloor = setting("steerPitchStickFloor"),
				pitchUpper = setting("steerPitchUpper"), pitchLower = setting("steerPitchLower"),
				axis = setting("steerAxis"), socket = setting("steerSocket"),
			}
		end,
		isAvailable = function(actor) return steeringCall("isAvailable", actor) == true end,
		-- Without the adapter's getSteer a wheel no hand held starts from the middle; without getSpeed rangeFast doesn't apply.
		getSteer = function(actor) return steeringCall("getSteer", actor) end,
		setSteer = function(actor, turn, pitch, delta) steeringCall("setSteer", actor, turn, pitch, delta) end,
		getSpeed = function(actor) return steeringCall("getSpeed", actor) end,
		onInput = function(actor, state, turn, pitch) steeringCall("onInput", actor, state, turn, pitch) end,
	})
	stage.driver = driver
	local adapter = getAdapter()
	local facts = adapter ~= nil and adapter.steering or nil
	local priority = type(facts) == "table" and tonumber(facts.gripPriority) or nil
	return {
		kind = "contact",
		-- A hand reaching its spot while the other already holds on can join: without it the "contact" kind asks the spots only
		-- before engaging, so the second hand's grip would never be claimed.
		latchContact = true,
		grip = {priority = priority or STEER_GRIP_PRIORITY},
		-- One hand is enough; letting go with the last hand lets go of it at once.
		hands = 1,
		keepHands = 1,
		releaseGrace = 0,
		startTimeout = STEER_START_TIMEOUT,
		isAllowed = function() return adapterCall("isAllowed") ~= false and steeringCall("isAllowed") ~= false end,
		driver = driver,
	}
end

-- The inputs an axis can move ({id, label}), for the config UI: None, Custom and the stick axes.
local function getSteeringInputs()
	local list = {}
	for _, input in ipairs(common.INPUTS) do
		list[#list + 1] = {id = input.id, label = input.id == "none" and "None" or input.label}
	end
	return list
end

-- Called once by libs/mechanisms as it loads: keeps its internals, puts Steering's public values and functions on it, and defines
-- the type.
function M.register(m, ctx)
	mechanisms = m
	defineType, getActorSetting, findNearestAcceptedActor = ctx.defineType, ctx.getActorSetting, ctx.findNearestAcceptedActor
	adapterCall, getAdapter, release = ctx.adapterCall, ctx.getAdapter, ctx.release
	instances = ctx.instances

	m.SteerAxis = SteerAxis
	m.SteerPitchMode = SteerPitchMode
	m.STEERING_INPUTS = common.INPUTS
	m.steeringDriver = steeringDriver
	m.getSteeringInputs = getSteeringInputs

	defineType("steering", {
		label = "Steering",
		settingKeys = {"contactDistance", "spotComponent", "steerInput", "steerRange", "steerDeadzone", "steerReverse", "steerRangeFast",
			"steerFastSpeed", "steerPitchInput", "steerPitchRange", "steerPitchDeadzone", "steerPitchReverse", "steerPitchUpper",
			"steerPitchLower", "steerAxis", "steerSocket", "steerPitchMode", "steerPitchOffset", "steerStickFloor", "steerPitchStickFloor",
			"steerPitchSensitivity", "steerPitchInvert"},
		settingDefaults = {contactDistance = 14.5, spotComponent = "", steerInput = "rightX", steerRange = 45,
			steerDeadzone = 2, steerReverse = false, steerRangeFast = 0, steerFastSpeed = 0, steerPitchInput = "rightY", steerPitchRange = 40,
			steerPitchDeadzone = 4, steerPitchReverse = false, steerPitchUpper = 26, steerPitchLower = -30, steerAxis = SteerAxis.HeadForward,
			steerSocket = "", steerPitchMode = SteerPitchMode.Angle, steerPitchOffset = -15, steerStickFloor = 0.25, steerPitchStickFloor = 0.4,
			steerPitchSensitivity = 0.405, steerPitchInvert = false},
		stages = {
			{name = "steer", label = "Steering", find = findSteeringActor, getNeeds = getSteeringNeeds, build = buildSteeringStage},
		},
		editorTestTarget = true,
		editorSpots = true,
	})

	-- Disable Mechanisms lets go of every Steering held.
	common.releaseOnPause(instances, release, "steering")
end

return M

--[[
Ladder, a type of libs/mechanisms (see its Types section: "ladder"), with libs/mechanisms' "ladder" kind (see Kinds) and climbDriver
(see Drivers). libs/mechanisms loads this module and calls its register; it is not required on its own.

Two stages: Getting on (Button's, while the game offers the ladder) and Climbing (a grip on the rungs or sides takes hold and pulling
down climbs, climbDriver), with the game's side from the game adapter's ladder table.

Kind (registered with libs/mechanisms' registerKind; see its Kinds section)
    "ladder": the hands take hold of a ladder's rungs (usually with options.grip and climbDriver). A hand is in contact in a
        strip in front of the rung plane: at most reach in front of it on the player's side and at most behind past it, within
        halfWidth of its centre line, and between the ladder's bottom and aboveTop over its top. Its value is the hand's height
        above the bottom, in cm. options:
        ladder: table
            origin: {x, y, z} (default {0, 0, 0}) - a point on the rung plane's centre line, in the frame
            normal: "x" or "y" (default "x") - the frame axis the rung plane faces along (the rungs run along the other one)
            side: 1 or -1 (default 1) - the player climbs on the + (1) or - (-1) side of the rungs, along normal
            reach: cm (default 30), behind: cm (default 30), halfWidth: cm (default 45), aboveTop: cm (default 40)
            getBounds: function(actor) -> bottom, top (optional) - the ladder's bottom and top in the frame's z, in cm. Asked
                once per ladder (kept by its address) once it gives them. Without it the strip has no height limits, and the
                value is the height above origin.
            getAxes: function(actor) -> normal, side (optional) - normal and side for each ladder, in place of the ones
                above. Asked and kept with getBounds.
            allowAt: function(actor, across) -> boolean (optional) - false: a hand at across (cm along the rungs from the
                centre line, signed) is not in contact, e.g. on a part of the ladder that is switched off. Asked each time.

Driver (put on libs/mechanisms; see its Drivers section)
    mechanisms.climbDriver(options) -> driver
        Moves the player with the hands, for things the game climbs a step at a time (a ladder). While the game rests on the
        thing (isIdle), the most recent hand to take hold keeps its place: its real-world height change moves the player the
        opposite way. Letting go with one hand never makes the player jump. The player stays inside the range the game rests
        in; pulling dismountOvershoot past either end pushes the stick toward that end, until the game starts its own way off
        (isDismounting) or for dismountStickSeconds, while the mechanism stays engaged. While a hand holds on at rest, the
        stick's up/down is cleared so the game doesn't also step. The game has to keep a location written while it rests and
        start its next step from there. Each call makes a driver for one mechanism (it keeps that mechanism's climbing).
        Usually with kind "ladder", options.grip and hands = 1.
        options:
            isIdle: function(actor) -> boolean (required) - the game is resting on the thing, between its own steps. Asked on
                every tick while engaged.
            getRange: function(actor) -> lowZ, highZ (required) - the player's world Z (actor location) range the game rests
                in. Asked when it engages, and again until it gives both.
            getRungPitch: function(actor) -> cm (optional) - for a pulse at each rung passed (counted up from lowZ)
            isDismounting: function(actor) -> boolean (optional) - the game started its own way off; ends the stick push
            dismountOvershoot: cm (default 15)
            dismountStickSeconds: seconds (default 1.5)
            getPawn: function() -> actor (default: the local pawn)
            moveBody: function(pawn, location) (optional) - moves the player (default: K2_SetActorLocation, teleporting)
            grabHaptic: {duration, frequency, amplitude} | false (default a short pulse) - on the hand, as it takes hold
            rungHaptic: {duration, frequency, amplitude} | false (default a faint pulse) - on the holding hand, at each rung
            steps: table (optional) - plays the game's own step while the hands climb, so the body steps instead of sliding.
                At rest, a pull of startDistance from where the game came to rest pushes the stick for one step that way (only
                while the next rest, length on, is inside the range). As the game's step starts it is held still at the hands'
                share of length, and the body goes on moving with the hands. It plays on from near its end once the hands are
                finishPhase of length on, back reverseDistance past where it started, or have let go, and the game comes to
                rest where the body is. Off for an engagement that isEnabled says no to; without every function, always off.
                isEnabled: function(actor) -> boolean - asked as it engages
                getLength: function(actor) -> cm - how far one of the game's steps moves the player; asked as it engages
                getStep: function(actor) -> step, direction - the game's step now playing (1 up, -1 down), or nil
                hold: function(actor, step, phase) - keeps the step still at phase (0 to 1) of it, and the player from moving
                    on by itself. Called on every tick while it is held.
                finish: function(actor, step) - lets the step play on from near its end. Also called when the engagement ends
                    with a step held.
                start: function(actor, direction) (optional) - the stick is about to be pushed for a step (1 up, -1 down), the
                    tick before the game starts it (e.g. to keep the step's first tick from moving the player).
                cancel: function(actor) (optional) - a step asked for with start ended without finish: the game didn't step
                    within startSeconds, came to rest by itself while it was held, or the engagement ended before it started.
                startDistance: cm (default 3), finishPhase: 0 to 1 (default 0.95), reverseDistance: cm (default 3),
                startSeconds: how long to wait for the step after pushing the stick (default 0.5), finishSeconds: how long to
                    wait for the rest after finish (default 1)
            isActive, isDone, getProgress, getPhase: as above (optional)

Type (see libs/mechanisms' Types section)
    "ladder" (Ladder): two stages.
        Getting on ("geton", the entry's ID), while the game offers the ladder: Button's stage, with Button's settings and
            the entry's hand spots. Off for a variation with useGetOn = false (a game that puts the player on a ladder by
            itself), and while the player is at the ladder's top (above the middle of the adapter's ladder.getRange),
            where nothing is changed: the game's own prompt and button get the player on.
        Climbing ("climb"), while the ladder is busy (the player is on it): a grip on the ladder takes hold (kind "ladder",
            options.grip), and pulling down with it climbs (climbDriver): only while the game rests between its own steps,
            inside the range it rests in; pulling past either end pushes the stick so the game plays its own way off; the
            stick's up/down is cleared while a hand holds on; a pulse only as a hand takes hold. Needs the busy state and
            the adapter's ladder functions. A hand holds one of two parts of the ladder, each with settings of its own:
            Rungs (rungGrip, default true; with sideGrip off, the whole width): with snapHands (default true), a hand
                that takes hold is put on its hand spot (the entry's), moved by whole rungs to
                the rung it took; with rungKeepAlong (default false) also moved along the rung to the hand, so only its
                height and depth are snapped. With snapNear (default false), only a hand that takes hold within snapDistance (cm, up
                or down; default 5) of its rung takes hold (and is put on it); a grip further away doesn't take hold, so
                it doesn't climb. climbGripAnimation (an id of the hands parameters file's grip animations; default "",
                the Default) is the grip animation the game gives a hand holding a rung (Mechanism:getGripAnimation);
                with the Default the hand uses its hand spot's.
            Sides (sideGrip, default false): from sideStart (cm, default 16) out from the rungs' centre line, either
                way. A hand holds on where it took hold; with sideSnap (default false) it is put on its side hand spot
                (Mechanism:getSideAccessoryKey; with none for that hand, its hand spot) at the height it took hold at:
                lined up with the side, never moved up or down. Its grip animation is its spot's.
            With animateSteps (default false) and the
            adapter's step functions, the game's own step plays as the hands pull (climbDriver's steps), so the body
            steps instead of sliding; off, climbing is as above.
        Settings: useGetOn (default true), Button's, snapHands, snapNear, snapDistance, climbGripAnimation, animateSteps,
            rungGrip, rungKeepAlong, sideGrip, sideStart, sideSnap.

Game adapter (libs/mechanisms.setGameAdapter's adapter.ladder)
    ladder: table - what the Ladder type's Climbing needs to know (see Types):
        isIdle: function(actor) -> boolean - the game rests between its own steps (asked on every tick while climbing)
        getRange: function(actor) -> lowZ, highZ - the player's world Z (actor location) range the game rests in
        getRungs: function(actor) -> count, topZ, pitch - how many rungs, the top one's world Z, and their spacing
            (cm). The ladder stands upright. Asked once per ladder.
        getFrame: function(actor) -> frame, normal, side - what the rung zone is fixed to (the actor or a scene
            component, with the rungs' centre line through its origin), the frame axis the rungs face along ("x" or
            "y"), and the player's side along it (1 or -1)
        isDismounting: function(actor) -> boolean (optional) - the game started its own way off
        gripPriority: number (optional, default 1000) - the climb's grip claim priority in libs/grip
        For animateSteps (optional; without all four, steps stay off):
        getStep: function(actor) -> step, direction - the game's climbing step now playing (1 up, -1 down), or nil
        holdStep: function(actor, step, phase) - keeps it still at phase (0 to 1), and the player from moving by itself
        finishStep: function(actor, step) - lets it play on from near its end
        startStep: function(actor, direction) (optional) - the stick is about to be pushed for a step (climbDriver's
            steps.start)
        cancelStep: function(actor) (optional) - a step asked for ended without finishStep (climbDriver's steps.cancel)
        stepLength: cm - how far one of the game's steps moves the player
]]

local uevrUtils = require("libs/uevr_utils")
local grip = require("libs/grip")
local common = require("libs/mechanisms/common")

local M = {}

local HANDS = common.HANDS
local default, xyz, readFrameAxes, toAxesSpace = common.default, common.xyz, common.readFrameAxes, common.toAxesSpace
local SIDE_SPOTS_SUFFIX = common.SIDE_SPOTS_SUFFIX
-- Required here, not at the top, as libs/mechanisms does: only things with hand spots use it.
local function getAccessories() return require("libs/accessories") end

-- libs/mechanisms and the internals it gives its types (register's ctx), kept here for the per-frame paths.
---@type any
local mechanisms = nil
---@type function
local defineType
---@type function
local getActorSetting
---@type function
local getActorState
---@type function
local hasAdapterFunction
---@type function
local getAdapter
---@type function
local buildButtonStage

-- What each hand's hand spot is put on while it holds the ladder, and the rungs of the last ladder asked.
local ladderState = {rungTargets = {}, rungs = nil}

------------------- "ladder" kind -------------------
-- A ladder's bottom and top (frame z) and its axes (normal along y, side), from options.ladder's getBounds and getAxes (else the
-- options' own normal and side). Kept by the ladder's address once it gives them, so one not ready yet is asked again.
local function getLadderShape(settings, actor)
	local address = actor:get_address()
	if settings.shape.address == address then return settings.shape end
	local bottom, top, normal, side = nil, nil, nil, nil
	if settings.getBounds ~= nil then bottom, top = settings.getBounds(actor) end
	if settings.getAxes ~= nil then normal, side = settings.getAxes(actor) end
	bottom, top = tonumber(bottom), tonumber(top)
	local shape = {address = nil, bottom = bottom, top = top, normalY = settings.normalY, side = settings.side}
	if normal ~= nil then shape.normalY = normal == "y" end
	if side ~= nil then shape.side = (tonumber(side) or 1) < 0 and -1 or 1 end
	local ready = (settings.getBounds == nil or bottom ~= nil or top ~= nil) and (settings.getAxes == nil or normal ~= nil)
	if ready then
		shape.address = address
		settings.shape = shape
	end
	return shape
end

-- Ladder: the hands take hold of a ladder's rungs. A hand is in contact in a strip in front of the rung plane, on the player's side of
-- it (or a little past it), near its centre line, and between the ladder's bottom and a little above its top. Its value is the hand's
-- height above the bottom, in cm. Registered with libs/mechanisms' registerKind by register.
local ladderKind = {
	configure = function(options)
		local ladder = type(options.ladder) == "table" and options.ladder or {}
		return {
			origin = xyz(ladder.origin, {x = 0, y = 0, z = 0}),
			normalY = ladder.normal == "y",
			side = (tonumber(ladder.side) or 1) < 0 and -1 or 1,
			reach = default(tonumber(ladder.reach), 30),
			behind = default(tonumber(ladder.behind), 30),
			halfWidth = default(tonumber(ladder.halfWidth), 45),
			aboveTop = default(tonumber(ladder.aboveTop), 40),
			getBounds = type(ladder.getBounds) == "function" and ladder.getBounds or nil,
			getAxes = type(ladder.getAxes) == "function" and ladder.getAxes or nil,
			allowAt = type(ladder.allowAt) == "function" and ladder.allowAt or nil,
			-- The shape of the last ladder asked (getLadderShape), by its address: a ladder doesn't change.
			shape = {address = nil},
		}
	end,
	evaluate = function(settings, x, y, z, engaged, headX, headY, headZ, actor)
		local origin = settings.origin
		local normalY, side, bottom, top = settings.normalY, settings.side, nil, nil
		if actor ~= nil and (settings.getBounds ~= nil or settings.getAxes ~= nil) then
			local shape = getLadderShape(settings, actor)
			normalY, side, bottom, top = shape.normalY, shape.side, shape.bottom, shape.top
		end
		-- Along the rung plane's normal and along the rungs, in the frame.
		local along, across = x - origin.x, y - origin.y
		if normalY then along, across = across, along end
		-- How far the hand is in front of the rung plane, on the player's side (negative: past it).
		local depth = along * side
		if depth > settings.reach or depth < -settings.behind or math.abs(across) > settings.halfWidth then return false, nil end
		-- A part of the ladder the hands may not hold (allowAt), e.g. one switched off.
		if settings.allowAt ~= nil and actor ~= nil and not settings.allowAt(actor, across) then return false, nil end
		local height = z - (bottom or origin.z)
		if bottom ~= nil and z < bottom then return false, height end
		if top ~= nil and z > top + settings.aboveTop then return false, height end
		return true, height
	end,
}

------------------- climbDriver -------------------
-- Climbing (climbDriver). A controller's height in tracking space, in metres: unaffected by the player moving in the world, so a hand
-- holding still on a rung reads the same while the body climbs. nil while it isn't tracked (the identity pose at the origin then).
local function readHandHeight(hand)
	local p = common.readPose(uevrUtils.getControllerIndex(hand))
	if p == nil then return nil end
	return p.Y
end
readHandHeight = uevrUtils.profiler:wrap("MECHANISMS: readHandHeight", readHandHeight)

local function getWorldScale()
	return tonumber(string.match(uevr.params.vr:get_mod_value("VR_WorldScale") or "", "[%-%d%.]+")) or 1
end

local STICK_FULL = 32767
local CLIMB_GRAB_HAPTIC = {duration = 0.04, frequency = 1000, amplitude = 0.4}
local CLIMB_RUNG_HAPTIC = {duration = 0.02, frequency = 1000, amplitude = 0.15}

local function climbPulse(hand, haptic)
	if haptic then uevrUtils.triggerHapticVibration(hand, 0, haptic.duration, haptic.frequency, haptic.amplitude) end
end

local function climbDriver(options)
	options = options or {}
	local isIdle, getRange = options.isIdle, options.getRange
	if type(isIdle) ~= "function" or type(getRange) ~= "function" then
		mechanisms.print("climbDriver: isIdle and getRange functions are required", LogLevel.Warning)
		isIdle = function(_) return false end
	end
	local getRungPitch, isDismounting, moveBody = options.getRungPitch, options.isDismounting, options.moveBody
	local getPawn = type(options.getPawn) == "function" and options.getPawn or function() return pawn end
	local overshootLimit = default(tonumber(options.dismountOvershoot), 15)
	local stickSeconds = default(tonumber(options.dismountStickSeconds), 1.5)
	local grabHaptic = default(options.grabHaptic, CLIMB_GRAB_HAPTIC)
	local rungHaptic = default(options.rungHaptic, CLIMB_RUNG_HAPTIC)
	-- options.steps, kept only with every function it needs (otherwise the driver works as without it).
	local steps = type(options.steps) == "table" and options.steps or nil
	if steps ~= nil then
		for _, name in ipairs({"isEnabled", "getLength", "getStep", "hold", "finish"}) do
			if type(steps[name]) ~= "function" then
				mechanisms.print("climbDriver: steps." .. name .. " is missing, so steps are off", LogLevel.Warning)
				steps = nil
				break
			end
		end
	end
	local stepOptions = steps or {}
	local stepStartDistance = default(tonumber(stepOptions.startDistance), 3)
	local stepFinishPhase = default(tonumber(stepOptions.finishPhase), 0.95)
	local stepReverseDistance = default(tonumber(stepOptions.reverseDistance), 3)
	local stepStartSeconds = default(tonumber(stepOptions.startSeconds), 0.5)
	local stepFinishSeconds = default(tonumber(stepOptions.finishSeconds), 1)
	-- A step asked for ended without finish (steps.cancel, optional).
	local function cancelStep(actor)
		if steps ~= nil and type(steps.cancel) == "function" then steps.cancel(actor) end
	end

	-- This driver's climbing: each holding hand's height when last read (metres), the holding hands (most recent grab last), the
	-- motion pulled past an end of the range, and the stick pushed toward that end.
	---@class MechanismClimbState
	---@field heights table<integer, number>
	---@field order integer[]
	---@field overshoot number
	---@field idle boolean
	---@field unitsPerMeter number
	---@field dismountStick integer|nil
	---@field dismountFor number
	---@field lowZ number|nil
	---@field highZ number|nil
	---@field pitch number|nil
	---@field rung integer|nil
	---@field stepLength number|nil
	---@field restZ number|nil
	---@field step MechanismClimbStep|nil
	-- With options.steps (stepLength: this engagement plays steps): where the game came to rest, and the game's step the hands
	-- play: starting (the stick pushed, waiting for it), held (kept still at the hands' share of it), or finishing (playing on,
	-- waiting for the rest). z is where the body is put.
	---@class MechanismClimbStep
	---@field state string
	---@field direction integer
	---@field startZ number
	---@field z number
	---@field elapsed number
	---@field handle any
	---@type MechanismClimbState
	local climb = {heights = {}, order = {}, overshoot = 0, idle = false, unitsPerMeter = 100, dismountFor = 0}
	local function clear()
		climb.heights, climb.order, climb.overshoot, climb.idle = {}, {}, 0, false
		climb.unitsPerMeter, climb.dismountStick, climb.dismountFor = 100, nil, 0
		climb.lowZ, climb.highZ, climb.pitch, climb.rung = nil, nil, nil, nil
		climb.stepLength, climb.restZ, climb.step = nil, nil, nil
	end
	clear()

	local function letGo(hand)
		climb.heights[hand] = nil
		for i = #climb.order, 1, -1 do
			if climb.order[i] == hand then table.remove(climb.order, i) end
		end
	end

	local function grab(hand)
		local height = readHandHeight(hand)
		if height == nil then return end
		letGo(hand)
		climb.heights[hand] = height
		climb.order[#climb.order + 1] = hand
		climbPulse(hand, grabHaptic)
	end

	-- The body's height change (world cm, up positive) since the last tick, from the most recent grab still holding. Every holding
	-- hand is read again, so letting go with one hand never makes the body jump.
	local function consumeBodyDelta()
		local active = climb.order[#climb.order]
		local delta = 0
		for _, hand in ipairs(climb.order) do
			local height = readHandHeight(hand)
			if height ~= nil then
				if hand == active then delta = (climb.heights[hand] - height) * climb.unitsPerMeter end
				climb.heights[hand] = height
			end
		end
		return delta
	end

	local function readRange(actor)
		local low, high = getRange(actor)
		climb.lowZ, climb.highZ = tonumber(low), tonumber(high)
	end

	local function rungPulse(z, hand)
		if climb.pitch == nil or climb.pitch <= 0 or climb.lowZ == nil then return end
		local rung = math.floor((z - climb.lowZ) / climb.pitch)
		if climb.rung ~= nil and rung ~= climb.rung then climbPulse(hand, rungHaptic) end
		climb.rung = rung
	end

	-- Steps (options.steps): a pull of startDistance from where the game came to rest starts one of its steps that way, while the
	-- next rest is inside the range. z: where the body is now.
	local function startStep(actor, z)
		local restZ, lowZ, highZ, length = climb.restZ, climb.lowZ, climb.highZ, climb.stepLength
		if restZ == nil or lowZ == nil or highZ == nil or length == nil then return end
		local moved = z - restZ
		if math.abs(moved) < stepStartDistance then return end
		local direction = moved > 0 and 1 or -1
		local nextRest = restZ + direction * length
		if nextRest > highZ + 1 or nextRest < lowZ - 1 then return end
		climb.step = {state = "starting", direction = direction, startZ = restZ, z = z, elapsed = 0}
		if steps ~= nil and type(steps.start) == "function" then steps.start(actor, direction) end
	end

	-- While a step is played: the body keeps going with the hands (written on every tick, over the game's own motion), the step is
	-- held at the hands' share of it, and it plays on from near its end once they are past it, back past where it started, or gone.
	local function stepTick(actor, delta, bodyDelta, hand)
		local step = climb.step
		local length = climb.stepLength
		if step == nil or length == nil or steps == nil then
			climb.step = nil
			return
		end
		step.elapsed = step.elapsed + (tonumber(delta) or 0)
		local player = uevrUtils.getValid(getPawn())
		if player ~= nil then
			local location = player:K2_GetActorLocation()
			-- Never push the player further outside the range than they are.
			local low, high = math.min(climb.lowZ or step.z, step.z), math.max(climb.highZ or step.z, step.z)
			step.z = math.max(low, math.min(high, step.z + bodyDelta))
			if location.Z ~= step.z then
				location.Z = step.z
				if moveBody ~= nil then
					moveBody(player, location)
				else
					player:K2_SetActorLocation(location, false, reusable_hit_result, true)
				end
				if hand ~= nil and bodyDelta ~= 0 then rungPulse(step.z, hand) end
			end
		end
		if step.state == "starting" then
			local handle, direction = steps.getStep(actor)
			if handle == nil then
				-- The game didn't step: the next pull from where the body is tries again.
				if step.elapsed > stepStartSeconds then
					climb.step, climb.restZ = nil, nil
					cancelStep(actor)
				end
				return
			end
			step.state, step.handle, step.elapsed = "held", handle, 0
			if direction == 1 or direction == -1 then step.direction = direction end
		end
		if step.state == "held" then
			-- The game rests again by itself: nothing left to play.
			if climb.idle then
				climb.step, climb.restZ = nil, step.z
				cancelStep(actor)
				return
			end
			local progress = (step.z - step.startZ) * step.direction
			if hand == nil or progress >= stepFinishPhase * length or progress <= -stepReverseDistance then
				steps.finish(actor, step.handle)
				step.state, step.elapsed = "finishing", 0
			else
				steps.hold(actor, step.handle, math.max(0, math.min(1, progress / length)))
			end
			return
		end
		-- Finishing: done once the game rests again, where the body is.
		if climb.idle or step.elapsed > stepFinishSeconds then climb.step, climb.restZ = nil, step.z end
	end

	return {
		isActive = options.isActive,
		isDone = options.isDone,
		getProgress = options.getProgress,
		getPhase = options.getPhase,
		onEngage = function(actor)
			clear()
			climb.unitsPerMeter = 100 * getWorldScale()
			climb.pitch = getRungPitch ~= nil and tonumber(getRungPitch(actor)) or nil
			readRange(actor)
			-- Steps (options.steps) are on or off for the whole engagement.
			if steps ~= nil and steps.isEnabled(actor) == true then
				local length = tonumber(steps.getLength(actor))
				if length ~= nil and length > 0 then climb.stepLength = length end
			end
		end,
		-- A step held still is let play on, so the game isn't left in the middle of it; one asked for that hasn't started is
		-- cancelled.
		onEnd = function(actor)
			local step = climb.step
			if steps ~= nil and step ~= nil and step.state == "held" and step.handle ~= nil then
				steps.finish(actor, step.handle)
			elseif step ~= nil and step.state == "starting" then
				cancelStep(actor)
			end
			clear()
		end,
		onTick = function(actor, delta, engagedFor, mechanism)
			-- Hands that took hold or let go since the last tick (a grab while a hand isn't tracked is tried again next tick).
			for _, hand in ipairs(HANDS) do
				local holding = mechanism:isHandEngaged(hand)
				if holding and climb.heights[hand] == nil then
					grab(hand)
				elseif not holding and climb.heights[hand] ~= nil then
					letGo(hand)
				end
			end
			-- The stick push toward an end stops once the game starts its own way off, or after stickSeconds. The hands' heights are
			-- read again on every tick (below), so motion during the push or a game step is never applied afterwards.
			if climb.dismountStick ~= nil then
				climb.dismountFor = climb.dismountFor + (tonumber(delta) or 0)
				if (isDismounting ~= nil and isDismounting(actor) == true) or climb.dismountFor > stickSeconds then
					climb.dismountStick = nil
				end
			end

			climb.idle = isIdle(actor) == true
			local bodyDelta = consumeBodyDelta()
			local hand = climb.order[#climb.order]
			if climb.step ~= nil then
				stepTick(actor, delta, bodyDelta, hand)
				return
			end
			-- Where the game came to rest (steps only) is taken again after each of its own steps.
			if not climb.idle then climb.restZ = nil end
			if not climb.idle or hand == nil or climb.dismountStick ~= nil then
				climb.overshoot = 0
				return
			end
			if bodyDelta == 0 then return end
			if climb.lowZ == nil or climb.highZ == nil then readRange(actor) end
			local player = uevrUtils.getValid(getPawn())
			local lowZ, highZ = climb.lowZ, climb.highZ
			if player == nil or lowZ == nil or highZ == nil then return end

			local location = player:K2_GetActorLocation()
			if climb.stepLength ~= nil and climb.restZ == nil then climb.restZ = location.Z end
			-- Never push the player further outside the range than the game put them.
			local low, high = math.min(lowZ, location.Z), math.max(highZ, location.Z)
			-- Motion past an end adds up in overshoot, and has to be undone before the player moves back.
			local wanted = location.Z + climb.overshoot + bodyDelta
			local z = math.max(low, math.min(high, wanted))
			climb.overshoot = wanted - z
			if math.abs(climb.overshoot) >= overshootLimit then
				climb.dismountStick = climb.overshoot > 0 and STICK_FULL or -STICK_FULL
				climb.dismountFor = 0
				climb.overshoot = 0
			end
			if z ~= location.Z then
				location.Z = z
				if moveBody ~= nil then
					moveBody(player, location)
				else
					player:K2_SetActorLocation(location, false, reusable_hit_result, true)
				end
				rungPulse(z, hand)
			end
			if climb.stepLength ~= nil and climb.dismountStick == nil then startStep(actor, z) end
		end,
		-- While a hand holds on at rest the hands climb, so the stick can't start a step under them; a pull past an end pushes it.
		onInput = function(actor, state)
			if climb.dismountStick ~= nil then
				state.Gamepad.sThumbLX = 0
				state.Gamepad.sThumbLY = climb.dismountStick
			elseif climb.step ~= nil then
				-- A step being started is asked for with the stick; while one is played, the stick can't start another.
				state.Gamepad.sThumbLX = 0
				state.Gamepad.sThumbLY = climb.step.state == "starting" and climb.step.direction * STICK_FULL or 0
			elseif climb.idle and #climb.order > 0 then
				state.Gamepad.sThumbLY = 0
			end
		end,
	}
end

------------------- Ladder type -------------------
-- Ladder (see Types). The game's facts come from the adapter's ladder table.
local LADDER_GRIP_PRIORITY = 1000 -- the climb's grip claim, when the adapter's ladder table gives none
local SCENE_COMPONENT_CLASS = "Class /Script/Engine.SceneComponent"

-- The answer of a function of the adapter's ladder table, or nil when it has none.
local function ladderCall(name, ...)
	return common.callTable(getAdapter(), "ladder", name, ...)
end
ladderCall = uevrUtils.profiler:wrap("MECHANISMS: ladderCall", ladderCall)

-- The player is at the ladder's top, not its foot: above the middle of the range the game rests in while climbing (getRange).
local function isAtLadderTop(actor)
	local player = uevrUtils.getValid(pawn)
	local low, high = ladderCall("getRange", actor)
	low, high = tonumber(low), tonumber(high)
	if player == nil or low == nil or high == nil then return false end
	return player:K2_GetActorLocation().Z > (low + high) / 2
end
isAtLadderTop = uevrUtils.profiler:wrap("MECHANISMS: isAtLadderTop", isAtLadderTop)

-- A ladder's rungs: {address, count, topZ (world), pitch}. Kept for the last ladder asked, once it gives them.
local function getLadderRungs(actor)
	local address = actor:get_address()
	local cached = ladderState.rungs
	if cached ~= nil and cached.address == address then return cached end
	local count, topZ, pitch = ladderCall("getRungs", actor)
	count, topZ, pitch = tonumber(count), tonumber(topZ), tonumber(pitch)
	if count == nil or count < 1 or topZ == nil or pitch == nil or pitch <= 0 then return nil end
	ladderState.rungs = {address = address, count = count, topZ = topZ, pitch = pitch}
	return ladderState.rungs
end
getLadderRungs = uevrUtils.profiler:wrap("MECHANISMS: getLadderRungs", getLadderRungs)

-- What a hand's spot is put on while it holds a rung: one scene component per hand, made when first needed (a hand holds one rung
-- of one ladder at a time).
local function getRungTarget(hand)
	local component = uevrUtils.getValid(ladderState.rungTargets[hand])
	if component == nil then
		component = uevrUtils.create_component_of_class(SCENE_COMPONENT_CLASS)
		ladderState.rungTargets[hand] = component
	end
	return uevrUtils.getValid(component)
end
getRungTarget = uevrUtils.profiler:wrap("MECHANISMS: getRungTarget", getRungTarget)

-- Climbing: a grip on the ladder takes hold and pulling climbs. A hand holds its rungs or (sideGrip) its sides, each with settings of
-- its own. On a rung (snapHands), a hand that takes hold is put on its hand spot moved by whole rungs to the rung it took, so the
-- spot's pose and grip are the same on every rung. On a side, it holds on where it took hold, or (sideSnap) is put on its hand spot
-- at that height.
local function buildClimbStage(stage)
	local function getFrame(actor)
		local frame = ladderCall("getFrame", actor)
		return uevrUtils.getValid(frame) or actor
	end
	-- The part of the ladder at a distance along the rungs from their centre line: "side" from sideStart out (with sideGrip on),
	-- else "rung".
	local function getPartAcross(actor, across)
		if getActorSetting(stage.id, actor, "sideGrip") ~= true then return "rung" end
		local start = tonumber(getActorSetting(stage.id, actor, "sideStart")) or 0
		return math.abs(across) >= start and "side" or "rung"
	end
	-- The part of the ladder at a world location.
	local function getPartAt(actor, location)
		if getActorSetting(stage.id, actor, "sideGrip") ~= true then return "rung" end
		local x, y = mechanisms.toFrameSpace(getFrame(actor), location)
		if x == nil then return "rung" end
		local _, normal = ladderCall("getFrame", actor)
		return getPartAcross(actor, normal == "y" and x or y)
	end
	-- A side grip with sideSnap: the spot component moved straight up or down, so the spot is at the height the hand took hold at
	-- (lined up with the side, never moved along it). Without sideSnap, or with no spot, the hand holds on where it is.
	local function getSideTarget(actor, hand, handLocation, spot)
		if spot == nil or getActorSetting(stage.id, actor, "sideSnap") ~= true then return nil end
		local spotComponent = stage.mechanism ~= nil and stage.mechanism:getAccessoryComponent(actor) or nil
		local target = getRungTarget(hand)
		if spotComponent == nil or target == nil then return nil end
		local origin = spotComponent:K2_GetComponentLocation()
		-- The spot is spot.location.z above the component (the ladder stands upright).
		local z = handLocation.Z - spot.location.z
		target:K2_SetWorldLocationAndRotation(uevrUtils.vector(origin.X, origin.Y, z), spotComponent:K2_GetComponentRotation(), false, reusable_hit_result, true)
		return target
	end
	local adapter = getAdapter()
	local facts = adapter ~= nil and adapter.ladder or nil
	local priority = type(facts) == "table" and tonumber(facts.gripPriority) or nil
	return {
		kind = "ladder",
		-- Hidden from the game only: the mod's own input callbacks still see the grip, so a hand animation can close the hand.
		grip = {priority = priority or LADDER_GRIP_PRIORITY, hide = grip.Hide.Game},
		-- One hand holding on climbs; letting go with both lets go of the ladder.
		hands = 1,
		keepHands = 1,
		-- The driver pulses each hand as it takes hold.
		haptics = {engage = false},
		getFrame = getFrame,
		ladder = {
			halfWidth = 35,
			reach = 30,
			behind = 20,
			-- The bottom and top rungs, in the frame's z (the ladder stands upright).
			getBounds = function(actor)
				local rungs = getLadderRungs(actor)
				local frame = getFrame(actor)
				if rungs == nil or frame == nil then return nil end
				local location = frame.K2_GetActorLocation ~= nil and frame:K2_GetActorLocation() or frame:K2_GetComponentLocation()
				return rungs.topZ - (rungs.count - 1) * rungs.pitch - location.Z, rungs.topZ - location.Z
			end,
			getAxes = function(actor)
				local _, normal, side = ladderCall("getFrame", actor)
				return normal or "x", side or 1
			end,
			-- A part switched off (rungGrip, sideGrip) isn't held.
			allowAt = function(actor, across)
				if getPartAcross(actor, across) == "side" then return true end
				return getActorSetting(stage.id, actor, "rungGrip") ~= false
			end,
		},
		placeHands = {
			-- A side grip takes the side hand spots (the hand spots' key with SIDE_SPOTS_SUFFIX), else, with none for that hand, the
			-- hand spots, as a rung grip does.
			getSpotKeys = function(actor, hand, handLocation, key)
				if getPartAt(actor, handLocation) == "side" then return {key .. SIDE_SPOTS_SUFFIX, key} end
				return {key}
			end,
			-- On a side: getSideTarget. On a rung: the spot component (where the spots were placed) moved by whole rungs, from the
			-- spot's rung to the rung nearest the hand.
			getTarget = function(actor, hand, handLocation, spot)
				if getPartAt(actor, handLocation) == "side" then return getSideTarget(actor, hand, handLocation, spot) end
				if spot == nil or getActorSetting(stage.id, actor, "snapHands") == false then return nil end
				local rungs = getLadderRungs(actor)
				local spotComponent = stage.mechanism ~= nil and stage.mechanism:getAccessoryComponent(actor) or nil
				if rungs == nil or spotComponent == nil then return nil end
				local target = getRungTarget(hand)
				if target == nil then return nil end
				local origin = spotComponent:K2_GetComponentLocation()
				local spotRung = math.floor((rungs.topZ - (origin.Z + spot.location.z)) / rungs.pitch + 0.5)
				local handRung = math.floor((rungs.topZ - handLocation.Z) / rungs.pitch + 0.5)
				handRung = math.max(0, math.min(rungs.count - 1, handRung))
				-- snapNear: a hand further than snapDistance (up or down) from that rung doesn't take hold, so it doesn't climb.
				if getActorSetting(stage.id, actor, "snapNear") == true then
					local limit = tonumber(getActorSetting(stage.id, actor, "snapDistance")) or 0
					if math.abs(handLocation.Z - (rungs.topZ - handRung * rungs.pitch)) > limit then return false end
				end
				local x, y, z = origin.X, origin.Y, origin.Z + (spotRung - handRung) * rungs.pitch
				-- rungKeepAlong: also moved along the rung to the hand, so the hand keeps its place along it.
				if getActorSetting(stage.id, actor, "rungKeepAlong") == true then
					local axes = readFrameAxes(getFrame(actor))
					local spotPoint = getAccessories().getTargetAccessoryLocation(spot.key, spot.id, spotComponent)
					if axes ~= nil and spotPoint ~= nil then
						local _, normal = ladderCall("getFrame", actor)
						local handX, handY = toAxesSpace(axes, handLocation)
						local spotX, spotY = toAxesSpace(axes, spotPoint)
						local along, shift = axes.right, handY - spotY
						if normal == "y" then along, shift = axes.forward, handX - spotX end
						x, y, z = x + along.X * shift, y + along.Y * shift, z + along.Z * shift
					end
				end
				target:K2_SetWorldLocationAndRotation(uevrUtils.vector(x, y, z), spotComponent:K2_GetComponentRotation(), false, reusable_hit_result, true)
				return target
			end,
		},
		driver = climbDriver({
			isActive = function(actor) return getActorState(actor) == mechanisms.State.Busy end,
			isIdle = function(actor) return ladderCall("isIdle", actor) == true end,
			getRange = function(actor) return ladderCall("getRange", actor) end,
			getRungPitch = function(actor)
				local rungs = getLadderRungs(actor)
				return rungs ~= nil and rungs.pitch or nil
			end,
			isDismounting = function(actor) return ladderCall("isDismounting", actor) == true end,
			-- The hand stays on the rung it holds, so nothing passes under it: only taking hold pulses.
			rungHaptic = false,
			-- animateSteps: the game's own step plays as the hands pull (only with the adapter's step functions).
			steps = {
				isEnabled = function(actor)
					return getActorSetting(stage.id, actor, "animateSteps") == true and hasAdapterFunction("ladder.getStep")
						and hasAdapterFunction("ladder.holdStep") and hasAdapterFunction("ladder.finishStep")
				end,
				getLength = function()
					local current = getAdapter()
					local ladder = current ~= nil and current.ladder or nil
					return type(ladder) == "table" and tonumber(ladder.stepLength) or nil
				end,
				getStep = function(actor) return ladderCall("getStep", actor) end,
				hold = function(actor, step, phase) ladderCall("holdStep", actor, step, phase) end,
				finish = function(actor, step) ladderCall("finishStep", actor, step) end,
				start = function(actor, direction) ladderCall("startStep", actor, direction) end,
				cancel = function(actor) ladderCall("cancelStep", actor) end,
			},
		}),
	}
end

-- Ladder's settings: useGetOn, Button's (for Getting on), then Climbing's.
local function getLadderSettings(m)
	local keys = {"useGetOn"}
	---@type table<string, any>
	local defaults = {useGetOn = true}
	for _, key in ipairs(m.SETTING_KEYS) do
		keys[#keys + 1] = key
		defaults[key] = m.ENTRY_DEFAULTS[key]
	end
	keys[#keys + 1] = "snapHands"
	defaults.snapHands = true
	-- Snapping only a hand that takes hold near a rung, and how near (cm, up or down).
	keys[#keys + 1] = "snapNear"
	keys[#keys + 1] = "snapDistance"
	defaults.snapNear = false
	defaults.snapDistance = 5
	-- The grip animation of a hand holding the rungs (an id of the hands parameters file's); "" (Default): its hand spot's.
	keys[#keys + 1] = "climbGripAnimation"
	defaults.climbGripAnimation = ""
	-- Playing the game's own step as the hands pull (climbDriver's steps).
	keys[#keys + 1] = "animateSteps"
	defaults.animateSteps = false
	-- Holding the rungs (off: a ladder held only by its sides).
	keys[#keys + 1] = "rungGrip"
	defaults.rungGrip = true
	-- Snapping to a rung keeps the hand's place along it (only its height and depth are snapped).
	keys[#keys + 1] = "rungKeepAlong"
	defaults.rungKeepAlong = false
	-- Holding the sides: from sideStart (cm) out from the rungs' centre line, either way. sideSnap: a hand is lined up with the side on
	-- its hand spot, at the height it took hold at.
	keys[#keys + 1] = "sideGrip"
	keys[#keys + 1] = "sideStart"
	keys[#keys + 1] = "sideSnap"
	defaults.sideGrip = false
	defaults.sideStart = 16
	defaults.sideSnap = false
	return keys, defaults
end

-- The rung targets go with the level (their actor is the level's); on a script reset they are destroyed.
uevrUtils.registerPreLevelChangeCallback(function()
	ladderState.rungTargets, ladderState.rungs = {}, nil
end)
uevr.params.sdk.callbacks.on_script_reset(function()
	for _, component in pairs(ladderState.rungTargets) do
		if uevrUtils.getValid(component) ~= nil then uevrUtils.destroyComponent(component, true) end
	end
	ladderState.rungTargets, ladderState.rungs = {}, nil
end)

-- Called once by libs/mechanisms as it loads: keeps its internals, registers the "ladder" kind, puts climbDriver on it, and defines
-- the type.
function M.register(m, ctx)
	mechanisms = m
	defineType, getActorSetting, getActorState, hasAdapterFunction, getAdapter = ctx.defineType, ctx.getActorSetting, ctx.getActorState,
		ctx.hasAdapterFunction, ctx.getAdapter
	buildButtonStage = ctx.buildButtonStage

	m.registerKind("ladder", ladderKind)
	m.climbDriver = climbDriver

	local keys, defaults = getLadderSettings(m)
	defineType("ladder", {
		label = "Ladder",
		settingKeys = keys,
		settingDefaults = defaults,
		stages = {
			-- At the top the hands can't reach the rungs, so the game's own prompt and button get the player on there.
			{name = "geton", label = "Getting on", state = m.State.Offered, switch = "useGetOn", buttonSettings = true, build = buildButtonStage,
				leaveOut = isAtLadderTop},
			{name = "climb", label = "Climbing", state = m.State.Busy, needs = {"ladder.isIdle", "ladder.getRange", "ladder.getRungs", "ladder.getFrame"},
				build = buildClimbStage},
		},
		-- Climbing's sides have hand spots of their own.
		sideSpots = true,
		-- Climbing's rungs: climbGripAnimation for the actor's variation, or nil for the Default (the hand spot's own).
		getGripAnimation = function(self)
			if self.stageName ~= "climb" then return nil end
			local actor = uevrUtils.getValid(self.actor)
			if actor == nil then return nil end
			local id = getActorSetting(self.entryID, actor, "climbGripAnimation")
			if type(id) ~= "string" or id == "" then return nil end
			return id
		end,
	})
end

return M

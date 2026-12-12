--[[
Usage
    Drop the libs folder containing this file into your project folder
    Add code like this in your script:
        local grabbable = require("libs/grabbable")

    Lets a VR hand grab world items. A grip flies the item into the hand, it is carried while the grip is held, and releasing
    throws it with the hand's velocity (or drops it), or collects it when released during a collect gesture. The game-specific
    parts (what can be grabbed, what the game currently offers to interact with, how it collects) are supplied as callbacks.

    How holding works
        The item's mesh is its root component when that has a static mesh, otherwise its Mesh property; items with neither are not
        grabbed. Item meshes may refuse attachment, so the real item is not attached (unless options.holdReal asks for it, see there).
        When a grab starts, a hidden copy of the item's
        static mesh (with its materials) is created and exposed through getHeldMesh(). grabbable attaches it like any other hand
        attachment through libs/attachments' grip update, with a callback of its own below the game's (priority -10): the hand
        holding a copy gets it, on the mesh and socket the game's grip callback gives for that hand, unless the game's callback
        puts something in that hand itself (a game can also return the copy from its own callback, with its own options). Its
        transform is configured per item in the attachments UI. The real item
        flies to the copy's live transform (location, rotation and scale) and is then hidden while the copy is shown. Releasing
        puts the real item back at the copy's transform, where it falls under gravity and eases back to its own size. The fall is
        kinematic (swept steps with the gravity option) unless grabbable.useRealPhysics(true) is set; then the released item simulates
        physics, starting with the throw velocity.

    Grip arbitration
        Uses libs/grip. Each grabbable registers a start claim under its name: claimPriority when a starting press would grab or
        interact, and heldPriority when an item is already flying or held (so toggle mode presses keep going to it). It only acts on
        presses it owns, and grip.lua hides owned presses from the game for the whole press. Other systems take precedence over it
        by claiming above claimPriority (e.g. an open menu), or by returning false from canClaim.

    Available functions:

    grabbable.new(options) -> Grabbable
        options:
            name: string (default "grabbable") - owner name used in grip claims
            claimPriority: number (default grip.NORMAL) - grip claim for a press that would grab or interact
            heldPriority: number (default 200) - grip claim for a press while an item is flying or held
            hand: Handed (default Handed.Left)
            gripButton: XINPUT button (default the hand's shoulder button). With hands, a table sets it per hand, e.g.
                {[Handed.Left] = XINPUT_GAMEPAD_LEFT_SHOULDER, [Handed.Right] = XINPUT_GAMEPAD_RIGHT_SHOULDER}
            isGrabbable: function(actor, component) -> boolean (required)
                component is the touched component for a touch grab with touch.getContacts, nil otherwise.
            getMesh: function(actor) -> component|nil (optional)
                The item's mesh component, for items that keep it somewhere other than their root or a Mesh property
                (e.g. on a child actor). When set it is the only place looked, and it may also give a skeletal mesh component
                (the held copy is then a skeletal mesh, in its reference pose); an item it gives no mesh asset for is not grabbed.
            holdReal: function(actor) -> boolean (optional)
                true: the real item is held instead of the copy (e.g. a creature, which then keeps animating). It still flies to
                the copy's place; on arrival its root component is attached to the hand in the copy's place (configured in the
                attachments UI under the root's own ID), with its root's and mesh's collision off while held. Releasing detaches it
                where it is, then goes on as for a copy (easing back to its own size, setPhysics).
            resolveItem: function(actor, component) -> actor|nil (optional)
                The actor to grab in place of the chosen one (e.g. a pickup spawned for a world decoration that can't be
                picked up itself). Called once, as a grab starts (never from the grip claim, which must have no side effects);
                component is the touched component for a touch grab with touch.getContacts, nil otherwise. nil: nothing is grabbed.
            gripHide: grip.Hide value (default grip.Hide.Game) - what this grabbable's owned grip presses are hidden from
                (libs/grip). grip.Hide.None for a game whose own input code already decides what the game sees of the grips.

            inputPriority: number (default 0) - priority of the pre-input callback that reads the grip, for a game whose own
                pre-input callback rewrites the grip buttons (grabbable must read them first).
            canClaim: function(state) -> boolean (optional)
                Return false to leave a starting grip to something else (e.g. head gestures).
            getInteractTarget: function(state) -> actor|nil (optional)
                The game's current interaction target (e.g. what its prompt is on). A grip on a grabbable target grabs it;
                any other target gets interactButton held for as long as the grip.
            prompt: table (optional)
                enabled: boolean | {[Handed] = boolean} (default true) - false: getInteractTarget isn't asked, so a grip never takes
                    the interaction target. A table sets it per hand, e.g. {[Handed.Left] = true, [Handed.Right] = false}; a hand
                    missing from it has the prompt off.
            interactButton: XINPUT button (optional; 0 is none)
            isCollectGesture: function(state) -> boolean (optional)
                Checked every frame while carrying; releasing the grip during the gesture collects the item.
            collectButton: XINPUT button (optional; 0 is none)
                Pressed for collectFrames on a collect release. The game is expected to collect (destroy) the item within
                collectTimeout seconds, otherwise it is dropped.
            collectCallback: function(actor) (optional)
                Called once on a collect release with the real item, instead of pressing collectButton (it wins when both are
                set), for games that collect by calling something. The game is expected to collect (destroy) the item within
                collectTimeout seconds, otherwise it is dropped.
            collectFrames: number (default 6)
            collectTimeout: seconds (default 0.5)
            collectHaptic: table (optional) - vibrates the hand when a collect succeeds (the game removed the item within
                collectTimeout): {duration = seconds, frequency = Hz, amplitude = 0-1}, each defaulting to
                uevrUtils.triggerHapticVibration's (0.05, 1000, 1). Absent: no vibration.
            arriveHaptic: table|false (default {duration = 0.03, amplitude = 0.3}) - vibrates the hand when a grabbed item
                reaches it: {duration = seconds, frequency = Hz, amplitude = 0-1}, missing fields defaulting to
                uevrUtils.triggerHapticVibration's (0.05, 1000, 1). false: no vibration.
            toggleGrip: boolean (default false)
                Dev: the grip toggles (press to grab, the item stays after release, press again to collect or drop), for
                adjusting attachment transforms hands-free. No throwing in this mode.
            touch: table (optional) - a grip that starts with the hand touching a grabbable item grabs it (before the interaction
                target, which stays the fallback). One overlap around the hand on the press frame; the nearest grabbable item wins.
                enabled: boolean | {[Handed] = boolean} (default false) - a table turns touch on per hand, e.g.
                    {[Handed.Left] = true, [Handed.Right] = false}; a hand missing from it has touch off
                getContacts: function(hand) -> {component} (optional) - the components the hand is touching, from the game's
                    own hand collider (e.g. a libs/collision overlap profile), instead of the sphere overlap. Each component's
                    owner is a candidate item, judged by isGrabbable with that component; the nearest such component's item wins.
                distance: cm (default 15) - sphere overlap only
                objectTypes: {EObjectTypeQuery} (default all) - sphere overlap only; all, so items are found whatever collision
                    channel they use
                flightTime: seconds (default 0.1) - the item is already at the hand, so its flight is short
            ray: table (optional) - a grip grabs the grabbable item a line trace from the controller hits first. Whatever the trace
                channel blocks on (walls, terrain) stops it. Comes after touch and the interaction target: a press takes the touched
                item, else a grabbable interaction target, else the ray's item, else (interactButton) a target that can't be grabbed.
                Without feedback it traces only when a grip press starts;
                with highlight, haptic or a display it traces every tick while the hand is empty, to show what a grip would grab.
                enabled: boolean (default false)
                locationOffset: {X, Y, Z} cm (default 0) - ray origin in the controller's space (X forward, Y right, Z up)
                rotationOffset: {Pitch, Yaw, Roll} degrees (default 0) - ray direction relative to the controller's forward
                maxDistance: cm (default 500)
                assistRadius: cm (default 0 = off) - aim assist: when the line misses a grabbable item, a sphere of this radius
                    swept along the same line catches one it just missed. Walls and terrain still stop it.
                holdTime: seconds (default 0.15, with feedback) - the item stays the target this long after the ray slips off it,
                    so it doesn't flicker at its edge. With feedback, a grip takes the item being shown.
                collisionChannel: ECollisionChannel/ETraceTypeQuery (default 0, Visibility) - an item that doesn't block it
                    can't be picked by the ray
                traceComplex: boolean (default false)
                highlight: function(actor, on) (optional) - the item the ray is on (with hands: function(actor, on, hand))
                haptic: table (optional) - vibrates the hand when the ray moves onto an item: {duration, frequency, amplitude}
                    as for collectHaptic
                display: "none" | "laser" | "reticule" | "custom" (default "laser" when beam is given, otherwise "none") - how the
                    ray is shown while the hand is empty
                beam: table (optional) - the "laser" display (libs/laser): {color = "#RRGGBBAA" (default "#4080FFFF"),
                    targetColor = "#RRGGBBAA" (while on an item, default color), useEmissive = boolean,
                    onlyOnItem = boolean (default false; true: shown only while the ray is on an item)}
                reticule: table (optional) - the "reticule" display, a mesh at the ray's end: {mesh = path (default
                    "StaticMesh /Engine/BasicShapes/Sphere.Sphere"), material = path (default the mesh's own), scale = {X, Y, Z}
                    (default 0.02 each), targetScale = number (default 1.5, multiplies scale while on an item), onlyOnItem = boolean}
                draw: function(origin, finish, actor) (optional) - the "custom" display, drawn by the game: called every tick with
                    the ray's origin and end and the item it is on (or nil), and with all nil to hide it. With hands:
                    function(origin, finish, actor, hand)
                perHand: {[Handed] = table} (optional) - per-hand values that replace the ones above for that hand,
                    e.g. {[Handed.Right] = {enabled = true, rotationOffset = {Pitch = -30, Yaw = 0, Roll = 0}, display = "reticule"}}
            pointing: COMMENTED OUT in the code (see "Palm pointing"), so this option is ignored. When restored:
                table (optional) - choose items by pointing the palm at them instead of by interaction target
                enabled: boolean
                highlight: function(actor, on) (optional)
                shouldScan: function() -> boolean (optional) - gate for the overlap scan, which goes through the plugin bridge
                objectTypes: {EObjectTypeQuery} (default {1, 3}: WorldDynamic, PhysicsBody)
                maxDistance: cm (default 400)
                selectAngle: degrees (default 15) - cone around the palm axis that selects an item
                keepAngle: degrees (default 20) - wider cone that keeps the current item selected
                switchMargin: cosine (default 0.02) - another item must be this much closer to the palm axis to take over
                palmSign: 1|-1 (default 1) - the palm faces along the controller's right vector times palmSign
                scanInterval: ms (default 250)
            flightTime: seconds (default 0.4)
            flightDistance: cm (optional) - flights take their full time from this far away or more and proportionally less from
                closer (measured once, when the grab starts), so a grab right next to the hand is almost immediate
            minFlightTime: seconds (default 0.03) - the shortest flight with flightDistance
            catchFlightTime: seconds|false (default 0) - flight time for a catch, an item moving faster than catchSpeed when the
                grab starts: by default straight into the hand, so a late catch doesn't fly back up to it. false: the normal flight
            catchSpeed: cm/s (default 100)
            arcHeight: cm (default 15)
            sampleHistory: seconds of hand positions kept while carrying (default 0.2)
            throwWindow: seconds of hand movement measured for a throw (default 0.06)
            throwScale: (default 1.3) - VR throws feel weak at the hand's raw speed
            throwMinSpeed: cm/s (default 100) - slower releases just drop
            throwMaxSpeed: cm/s (default 1500)
            gravity: cm/s^2 (default 980)
            maxFallDistance: cm (default 1000)
            floorNormalZ: (default 0.7) - a hit surface whose normal points at least this far up counts as ground
            dropRescaleTime: seconds (default 0.5) - time a released item takes to ease back to its own size
            dropRescaleEase: number (default 1) - ease-in power for that: 1 is linear, 2 or 3 change little at first and most
                near the end
            dropRescaleDelay: seconds (default 0) - how long a released item keeps its release size before easing back
            keepDropScale: boolean (default false) - released items keep the size they had at release instead of easing back
                to their own; that size counts as their own from then on
            setPhysics: function(actor, mesh, velocity) (optional, real physics only)
                Called instead of simulating the item's mesh when a released item starts real physics, after the item is back
                at the copy's transform with its visibility and collision restored. velocity is the throw velocity {x, y, z} in
                cm/s, or nil for a drop. The caller starts (and later ends) the physics itself.
            physics: table (optional, real physics only; setPhysics takes precedence) - grabbable runs the released item's physics
                on a chosen body and puts it back once it comes to rest (see "Managed physics" in the code):
                getBody: function(actor, mesh) -> component (default the item mesh) - e.g. a simple collision shape when the mesh
                    has no simple collision
                linearDamping, angularDamping: numbers (optional) - while simulating
                lockRotation: {roll = boolean, pitch = boolean, yaw = boolean} (optional) - e.g. to stop a capsule rolling like a pin
                settleMinTime: seconds (default 0.5) - how long it simulates before being asleep counts as having come to rest
            stopPhysics: function(actor, mesh) (optional, with setPhysics) - ends the game's own physics on an item that is grabbed
                while still moving (e.g. thrown up and caught), before its flight to the hand starts. Without it, a simulating item
                mesh is simply stopped.
            dropWhenHandTaken: boolean (default false) - drops a held item when the game's grip callback puts something else in
                its hand (e.g. a weapon is drawn). Leave it off where the game's callback shows something else there for a while
                and the item should wait (e.g. a menu that takes the hand). With hands, a table sets it per hand, e.g.
                {[Handed.Right] = true}.
            hands: {Handed, ...} (optional) - one grabbable serving several hands (e.g. {Handed.Left, Handed.Right}) instead of
                options.hand. Each hand gets its own grab (its own grip claim, flight, hold, throw and collect); a hand doesn't
                grab the item another hand holds or is pulling in, and doesn't claim while the game's grip callback has something
                in it (e.g. a weapon). The callbacks get the hand as an extra argument: isGrabbable(actor, hand, component),
                canClaim(state, hand), getInteractTarget(state, hand), isCollectGesture(state, hand), collectCallback(actor, hand),
                setPhysics(actor, mesh, velocity, hand), resolveItem(actor, component, hand), ray.highlight(actor, on, hand).
                touch.getContacts(hand) already has it. For a ray grab, component is the component the ray hit.
            isHandFree: function(hand, attachment) -> boolean (optional, with hands) - asked when the game's grip callback has
                something in a hand; true lets that hand grab anyway (e.g. a weapon that is part of the body, with nothing to see).
                The game's grip callback then has to give the hand up while it holds an item (getHeldMesh(hand) is set from the
                start of the grab), or the held copy can't be attached there. Without it, a hand with something in it never grabs.
            names: {[Handed] = string} (optional, with hands) - each hand's grip claim name. Default name .. "_left"/"_right"
            handoffDistance: cm (default 12, with hands; 0 or false disables) - a grip that starts with an empty, free hand this
                close to the item the other hand holds moves it to that hand (no flight; the hold, throw and collect go with it)
            handoffPriority: number (default heldPriority, with hands) - grip claim for such a press

    grabbable.init(isDeveloperMode)
        isDeveloperMode (default uevrUtils.getDeveloperMode()): true adds the "Grabbable Config Dev" tab
        (libs/config/grabbable_config_dev). Grabbables work without init; the parameters file is read by the first grabbable.new.

    Parameters (grabbable_parameters.json, in the profile folder)
        The values set in the dev panel are saved here and laid over the options of every grabbable.new call, in release builds
        too: the options given in code are the defaults. Only values changed in the panel are saved, so everything else keeps
        following the code; the panel's Reset To Code Values empties the file. Its layout follows the options, with hands as
        "left"/"right", e.g.
            {"flightTime": 0.3, "touch": {"enabled": {"left": true}}, "arriveHaptic": {"enabled": false},
             "ray": {"maxDistance": 600, "perHand": {"right": {"enabled": false}, "left": {"display": "reticule"}}}}
        Haptics are {enabled, duration, frequency, amplitude}; realPhysics takes the place of grabbable.useRealPhysics; a physics
        value turns on managed physics (options.physics) for a game that didn't use it. Buttons are XINPUT values (0 is none),
        gripButton per hand: {"gripButton": {"left": 256, "right": 512}}; gripHide is "game", "systems" or "none". Callbacks stay
        in code.

    grabbable.useRealPhysics(value)
        true: released items simulate physics (engine gravity, bouncing, tumbling) instead of the kinematic fall. Default false.
        The gravity, maxFallDistance and floorNormalZ options only apply to the kinematic fall. The parameters file's realPhysics
        takes precedence.

    Grabbable:setEnabled(value)
        Disabling drops anything held where it is and removes any highlight.
    Grabbable:isEnabled() -> boolean
    Grabbable:getHeldMesh() -> component|nil
        The copy to attach to the hand, from the start of a grab (hidden during the flight).
    Grabbable:getHeldActor() -> actor|nil
        The real item from the start of a grab until it is released, or nil.
    Grabbable:setToggleGrip(value)
    Grabbable:setRayEnabled(value)
        Turns options.ray on or off.

    With options.hands, new returns an object with the same methods, each taking an optional hand (nil: any or all hands):
        setEnabled(value), isEnabled(), getHeldMesh(hand), getHeldActor(hand), isHolding(hand), setToggleGrip(value), reset(),
        setRayEnabled(value, hand)
        canGrab(actor, hand) -> boolean - whether hand would grab actor now (enabled, empty, not busy, grabbable, not the other
            hand's), apart from canClaim, which needs the input state. For things like a prompt icon.
    Grabbable:isHolding() -> boolean
        True while an item is in the hand, and for the rest of a grip press that grabbed, collected or dropped one.
    Grabbable:reset()
        Also runs on level change and script reset.

    Events
        While a hand has an item (flying or held, whether or not its grip is down), it is marked busy through libs/grip:
            uevrUtils.executeUEVRCallbacks(grip.HAND_BUSY_EVENT, hand, name, busy)
        fired when that changes, so other grip systems (e.g. grip.registerInteract's prompt) know the hand's next press is the item's.
]]

local uevrUtils = require("libs/uevr_utils")
local controllers = require("libs/controllers")
local attachments = require("libs/attachments")
local plugin = require("libs/core/plugin")
local physics = require("libs/physics")
local grip = require("libs/grip")
local paramModule = require("libs/core/params")

local M = {}

local realPhysics = false -- as set by grabbable.useRealPhysics; the parameters file's realPhysics takes precedence

------------------- Parameters (grabbable_parameters.json) -------------------
-- The values set in the dev panel, saved in the profile's grabbable_parameters.json and laid over the options of every grabbable.new
-- call, in every build (see "Parameters" above, and "Parameters laid over the options" below).
local paramManager = paramModule.new("grabbable_parameters", {}, true)
local parametersLoaded = false
local grabbableConfigDev = nil -- the dev panel (libs/config/grabbable_config_dev), loaded by grabbable.init in developer mode only

local function getParameters()
	if not parametersLoaded then
		parametersLoaded = true
		paramManager:load()
	end
	return paramManager:getAll() or {}
end

local function isRealPhysics()
	local value = getParameters().realPhysics
	if value ~= nil then return value == true end
	return realPhysics
end

-- Held copies are attached through libs/attachments' grip update, below the game's own callback (priority 0): a hand holding a copy
-- gets it unless the game's callback puts something there itself, and the hand's mesh and socket come from the game's callback.
local GRIP_UPDATE_PRIORITY = -10
-- How a held copy is attached: it has no origin to return to, so it is only detached (in place) on release.
local HELD_ATTACH_OPTIONS = {
	detachFromOriginOnGrip = false,
	detachFromParentOnRelease = true,
	maintainWorldPositionOnDetachFromParent = true,
	reattachToOriginOnRelease = false,
	allowChildVisibilityHandling = false,
	allowChildHiddenInGameHandling = false,
	allowRenderInMainPassHandling = false,
	useCurrentAttachedSocketName = false,
}
-- How a real item (options.holdReal) is attached: detached in place on release, its mobility changed if it refuses attachment.
local REAL_ATTACH_OPTIONS = {
	detachFromOriginOnGrip = false,
	maintainWorldPositionOnDetachFromOrigin = true,
	detachFromParentOnRelease = true,
	maintainWorldPositionOnDetachFromParent = true,
	reattachToOriginOnRelease = false,
	restoreTransformToOriginOnReattach = false,
	useZeroTransformOnReattach = false,
	allowChildVisibilityHandling = false,
	allowChildHiddenInGameHandling = false,
	allowRenderInMainPassHandling = false,
	useCurrentAttachedSocketName = false,
	allowMobiltyChange = true,
}
local KEEP_WORLD = 1 -- EDetachmentRule
local instances = {}

-- The copy (or real item) held or flying in hand, from any grabbable, and its attach options.
local function getHandCopy(hand)
	for _, instance in ipairs(instances) do
		if instance.hand == hand then
			local copy = uevrUtils.getValid(instance.copy)
			if copy ~= nil then return copy, instance.holdingReal and REAL_ATTACH_OPTIONS or HELD_ATTACH_OPTIONS end
		end
	end
	return nil, nil
end

local function registerGripUpdate()
	attachments.registerOnGripUpdateCallback(function()
		local right, rightOptions = getHandCopy(Handed.Right)
		local left, leftOptions = getHandCopy(Handed.Left)
		return right, nil, nil, left, nil, nil, rightOptions, leftOptions
	end, GRIP_UPDATE_PRIORITY)
end

-- true: released items are handed to the physics engine (SetSimulatePhysics) instead of the built-in kinematic fall. The parameters
-- file's realPhysics takes precedence.
function M.useRealPhysics(value)
	realPhysics = value == true
end

------------------- Managed physics (options.physics) -------------------
-- Released items simulate on a chosen body: the item mesh, or e.g. a simple collision shape when the mesh has no simple collision
-- (a simulating mesh without one falls through the world). The body blocks the world but not the player or the camera. A body that
-- isn't the actor's root is detached by simulating, so the actor follows it every tick, keeping the body's offset from it (measured
-- without scale, as held items can be mirrored). Once the body has come to rest (asleep after settleMinTime) it is put back as it
-- was: re-attached in place with its own collision profile, gravity, damping and rotation locks. An item grabbed while its body
-- still simulates (e.g. caught in the air) is settled first, where it is. Everything still simulating settles on level change,
-- script reset, and when a grabbable using this is disabled. The body's collision is restored by profile name, so a body with a
-- custom (unnamed) collision setup isn't restored exactly.
local SNAP_TO_TARGET = 2 -- EAttachmentRule
local SIX_DOF = 1 -- EDOFMode
local managed = {} -- actor address -> what following and settling need
local managedTickRegistered = false

local function unscaledTransform(location, rotation)
	return kismet_math_library:MakeTransform(location, rotation, uevrUtils.vector(1, 1, 1))
end

-- Moves the actor (location and rotation; grabbable owns its scale) to where the body's offset from it puts it.
local function followBody(entry, actor, body)
	local bodyWorld = unscaledTransform(body:K2_GetComponentLocation(), body:K2_GetComponentRotation())
	local location = kismet_math_library:TransformLocation(bodyWorld, kismet_math_library:InverseTransformLocation(entry.offset, uevrUtils.vector(0, 0, 0)))
	local rotation = kismet_math_library:TransformRotation(bodyWorld, kismet_math_library:InverseTransformRotation(entry.offset, uevrUtils.rotator(0, 0, 0)))
	actor:K2_SetActorLocationAndRotation(location, rotation, false, reusable_hit_result, true)
end

local function settleBody(entry)
	local actor, body = uevrUtils.getValid(entry.actor), uevrUtils.getValid(entry.body)
	if actor == nil or body == nil then return end
	body:SetSimulatePhysics(false)
	if not entry.isRoot then
		followBody(entry, actor, body)
		local parent = uevrUtils.getValid(entry.parent)
		if parent ~= nil then
			body:K2_AttachToComponent(parent, entry.socket, SNAP_TO_TARGET, SNAP_TO_TARGET, SNAP_TO_TARGET, false)
			body:K2_SetRelativeLocationAndRotation(entry.relLocation, entry.relRotation, false, reusable_hit_result, true)
		end
	end
	body:SetEnableGravity(entry.gravity)
	body:SetLinearDamping(entry.linearDamping)
	body:SetAngularDamping(entry.angularDamping)
	local instance = body.BodyInstance
	instance.bLockXRotation, instance.bLockYRotation, instance.bLockZRotation = entry.lockX, entry.lockY, entry.lockZ
	body:SetConstraintMode(entry.dofMode)
	body:SetCollisionProfileName(entry.profile, true)
end

local function settleAllManaged()
	for key, entry in pairs(managed) do
		settleBody(entry)
		managed[key] = nil
	end
end

-- Settles the actor's body where it is if it is still simulating; true if it was.
local function settleManaged(actor)
	local key = actor:get_address()
	local entry = managed[key]
	if entry == nil then return false end
	settleBody(entry)
	managed[key] = nil
	return true
end

local function registerManagedTick()
	if managedTickRegistered then return end
	managedTickRegistered = true
	uevrUtils.registerPostEngineTickCallback(function(_, delta)
		for key, entry in pairs(managed) do
			entry.elapsed = entry.elapsed + delta
			local body, actor = uevrUtils.getValid(entry.body), uevrUtils.getValid(entry.actor)
			if body == nil or actor == nil then
				managed[key] = nil
			elseif entry.elapsed >= entry.settleMinTime and not body:IsAnyRigidBodyAwake() then
				settleBody(entry)
				managed[key] = nil
			elseif not entry.isRoot then
				followBody(entry, actor, body)
			end
		end
	end)
	uevrUtils.registerLevelChangeCallback(settleAllManaged)
	uevr.params.sdk.callbacks.on_script_reset(settleAllManaged)
end

-- The item is at the hand's copy transform with its visibility and collision restored; velocity is the throw velocity or nil.
local function startManagedPhysics(config, actor, mesh, velocity)
	local body = config.getBody ~= nil and uevrUtils.getValid(config.getBody(actor, mesh)) or mesh
	if body == nil then return end
	local root = uevrUtils.getValid(actor, {"RootComponent"})
	local isRoot = root ~= nil and root:get_address() == body:get_address()
	local parent = uevrUtils.getValid(body, {"AttachParent"})
	if not isRoot and parent == nil then return end
	local location, rotation = body.RelativeLocation, body.RelativeRotation
	local instance = body.BodyInstance
	managed[actor:get_address()] = {actor = actor, body = body, isRoot = isRoot, parent = parent, socket = body.AttachSocketName,
		relLocation = uevrUtils.vector(location.X, location.Y, location.Z), relRotation = uevrUtils.rotator(rotation.Pitch, rotation.Yaw, rotation.Roll),
		offset = kismet_math_library:MakeRelativeTransform(unscaledTransform(body:K2_GetComponentLocation(), body:K2_GetComponentRotation()),
			unscaledTransform(actor:K2_GetActorLocation(), actor:K2_GetActorRotation())),
		profile = body:GetCollisionProfileName(), gravity = body:IsGravityEnabled(), linearDamping = body:GetLinearDamping(),
		angularDamping = body:GetAngularDamping(), dofMode = instance.DOFMode, lockX = instance.bLockXRotation,
		lockY = instance.bLockYRotation, lockZ = instance.bLockZRotation, elapsed = 0, settleMinTime = config.settleMinTime}
	-- The body's own profile may ignore the world (e.g. an interaction-only collider), so every channel blocks first;
	-- makeComponentPhysicsGrippable then makes it a simulating PhysicsBody with gravity that ignores the player.
	body:SetCollisionResponseToAllChannels(ECollisionResponse.Block)
	physics.makeComponentPhysicsGrippable(body)
	body:SetCollisionResponseToChannel(ECollisionChannel.ECC_Camera, ECollisionResponse.Ignore)
	if config.linearDamping ~= nil then body:SetLinearDamping(config.linearDamping) end
	if config.angularDamping ~= nil then body:SetAngularDamping(config.angularDamping) end
	local lock = config.lockRotation
	if lock ~= nil then
		instance.bLockXRotation, instance.bLockYRotation, instance.bLockZRotation = lock.roll == true, lock.pitch == true, lock.yaw == true
		body:SetConstraintMode(SIX_DOF)
	end
	physics.applyThrowVelocity(body, velocity and uevrUtils.vector(velocity.x, velocity.y, velocity.z))
	registerManagedTick()
end
------------------- End managed physics -------------------

local Grabbable = {}
Grabbable.__index = Grabbable

local function default(value, fallback)
	if value == nil then return fallback end
	return value
end

-- A collected item stays valid while the game destroys it, so being destroyed counts as gone.
local function getLiveActor(actor)
	actor = uevrUtils.getValid(actor)
	if actor == nil or actor.bActorIsBeingDestroyed then return nil end
	return actor
end

-- component: the touched component for a touch grab with touch.getContacts, nil otherwise.
local function canGrab(self, actor, component)
	return actor ~= nil and not actor.bActorIsBeingDestroyed and self.isGrabbable(actor, component) == true
end

-- The item's static mesh component: the root when it has a static mesh (e.g. Hogwarts Legacy), otherwise the actor's Mesh property
-- (e.g. FateKeeper, whose items have a bare SceneComponent root). A Mesh without a StaticMesh (e.g. a skeletal mesh) is not used.
-- Further fallbacks can be added here as games need them. Resolved once per grab.
-- Unreal records whether a mesh is mirrored (an odd number of negative scale axes) when it builds the mesh's render data, so a mesh
-- whose mirroring changes while it is visible (e.g. a held copy moved to the other hand, or an item mirrored on release or at the
-- start of a flight) can draw inside out, looking see-through. Hiding and showing it again in the same frame rebuilds that data.
local function refreshMirroring(component)
	component = uevrUtils.getValid(component)
	if component == nil or not component:IsVisible() then return end
	component:SetVisibility(false, true)
	component:SetVisibility(true, true)
end

-- The skeletal mesh asset of a skeletal mesh component (SkeletalMesh, or SkinnedAsset in newer engines), or nil.
local function getSkeletalAsset(mesh)
	if mesh.StaticMesh ~= nil then return nil end
	return mesh.SkeletalMesh or mesh.SkinnedAsset
end

local function getItemMesh(self, actor)
	-- A game that keeps the mesh elsewhere (e.g. Silent Hill f, on a child actor) says where with options.getMesh, which may also
	-- give a skeletal mesh (e.g. Subnautica 2's small creatures).
	if self.getMesh ~= nil then
		local mesh = uevrUtils.getValid(self.getMesh(actor))
		if mesh ~= nil and (mesh.StaticMesh ~= nil or getSkeletalAsset(mesh) ~= nil) then return mesh end
		return nil
	end
	local root = uevrUtils.getValid(actor, {"RootComponent"})
	if root ~= nil and root.StaticMesh ~= nil then return root end
	local mesh = uevrUtils.getValid(actor, {"Mesh"})
	if mesh ~= nil and mesh.StaticMesh ~= nil then return mesh end
	return nil
end

-- Palm pointing is COMMENTED OUT (unused: tried in Hogwarts Legacy and dropped; the ray took its useful ideas). Kept for
-- reference: uncomment this block and the lines marked "palm pointing" below to restore it.
-- ------------------- Palm pointing -------------------
-- -- Self-contained: pointing the palm at a grabbable item highlights it, and a grip grabs it. Candidates come from an overlap
-- -- scan around the hand. Everything outside this block reaches it only through getSelected, clearPointing, scanPointing and
-- -- updatePointing.
local actorClass = nil -- also used by touch (findTouchTarget); stays

-- local function selectItem(self, actor)
-- 	local pointing = self.pointing
-- 	if actor == pointing.selected then return end
-- 	if pointing.highlight ~= nil then
-- 		if uevrUtils.getValid(pointing.selected) ~= nil then pointing.highlight(pointing.selected, false) end
-- 		if actor ~= nil then pointing.highlight(actor, true) end
-- 	end
-- 	pointing.selected = actor
-- end

-- -- The highlighted item a grip should grab, or nil.
-- local function getSelected(self)
-- 	return self.pointing.enabled and self.pointing.selected or nil
-- end

-- -- Removes the highlight and forgets the candidates (a grab started, or the grabbable stopped).
-- local function clearPointing(self)
-- 	selectItem(self, nil)
-- 	self.pointing.candidates = {}
-- end

-- -- Finds grabbable items around the hand. Runs on the scan interval, and only while nothing is flying or held.
-- local function scanPointing(self)
-- 	local pointing = self.pointing
-- 	if not pointing.enabled or not self.enabled or self.flight ~= nil or self.held ~= nil or uevrUtils.getValid(pawn) == nil
-- 		or (pointing.shouldScan ~= nil and not pointing.shouldScan()) then
-- 		pointing.candidates = {}
-- 		return
-- 	end
-- 	local hand = controllers.getControllerLocation(self.hand)
-- 	if hand == nil then
-- 		pointing.candidates = {}
-- 		return
-- 	end
-- 	actorClass = actorClass or uevrUtils.get_class("Class /Script/Engine.Actor")
-- 	-- SphereOverlapActors takes and returns TArrays, which native Lua does not marshal, so it goes through the plugin bridge.
-- 	local result = plugin.executeFunction(kismet_system_library, "SphereOverlapActors", uevrUtils.get_world(), hand, pointing.maxDistance, pointing.objectTypes, actorClass, {pawn}, {})
-- 	local found = {}
-- 	for _, actor in ipairs(result and result.OutActors or {}) do
-- 		if canGrab(self, actor) then found[#found + 1] = actor end
-- 	end
-- 	pointing.candidates = found
-- end
-- scanPointing = uevrUtils.profiler:wrap("Grabbable: pointing scan", scanPointing)

-- -- Highlights the candidate closest to the palm axis. Runs every tick while nothing is flying or held.
-- local function updatePointing(self)
-- 	local pointing = self.pointing
-- 	if not pointing.enabled then return end
-- 	if #pointing.candidates == 0 then
-- 		selectItem(self, nil)
-- 		return
-- 	end
-- 	local hand = controllers.getControllerLocation(self.hand)
-- 	local palm = controllers.getControllerRightVector(self.hand)
-- 	if hand == nil or palm == nil then return end
-- 	local best, bestCos, currentCos = nil, pointing.selectCos, nil
-- 	for _, actor in ipairs(pointing.candidates) do
-- 		if uevrUtils.getValid(actor) ~= nil then
-- 			local loc = actor:K2_GetActorLocation()
-- 			local dx, dy, dz = loc.X - hand.X, loc.Y - hand.Y, loc.Z - hand.Z
-- 			local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
-- 			if distance > 1 and distance <= pointing.maxDistance then
-- 				local cos = (dx * palm.X + dy * palm.Y + dz * palm.Z) * pointing.palmSign / distance
-- 				if actor == pointing.selected then currentCos = cos end
-- 				if cos >= bestCos then best, bestCos = actor, cos end
-- 			end
-- 		end
-- 	end
-- 	-- Keep the current item inside the wider cone unless another is clearly closer to the palm axis, so items side by side don't flicker.
-- 	if currentCos ~= nil and currentCos >= pointing.keepCos and (best == nil or bestCos < currentCos + pointing.switchMargin) then
-- 		best = pointing.selected
-- 	end
-- 	selectItem(self, best)
-- end
-- ------------------- End palm pointing -------------------

------------------- Ray -------------------
-- A line trace from the controller (moved and turned by the ray's offsets) picks the grabbable item it hits first. Everything outside
-- this block reaches it only through findRayTarget, updateRay, clearRay and setRayEnabled.
local laser = nil -- libs/laser, loaded only for a beam

-- The ray's origin and rotation: the controller's, with locationOffset in the controller's space and rotationOffset applied locally.
local function getRayPose(self)
	local ray = self.ray
	local location = controllers.getControllerLocation(self.hand)
	local rotation = controllers.getControllerRotation(self.hand)
	if location == nil or rotation == nil then return nil, nil end
	local o = ray.locationOffset
	local x, y, z = location.X, location.Y, location.Z
	if o.X ~= 0 or o.Y ~= 0 or o.Z ~= 0 then
		local f = kismet_math_library:GetForwardVector(rotation)
		local r = kismet_math_library:GetRightVector(rotation)
		local u = kismet_math_library:GetUpVector(rotation)
		x = x + f.X * o.X + r.X * o.Y + u.X * o.Z
		y = y + f.Y * o.X + r.Y * o.Y + u.Y * o.Z
		z = z + f.Z * o.X + r.Z * o.Y + u.Z * o.Z
	end
	local ro = ray.rotationOffset
	if ro.Pitch ~= 0 or ro.Yaw ~= 0 or ro.Roll ~= 0 then
		rotation = kismet_math_library:ComposeRotators(uevrUtils.rotator(ro.Pitch, ro.Yaw, ro.Roll), rotation)
	end
	return uevrUtils.vector(x, y, z), rotation
end

-- One trace: the grabbable item hit first and the component hit (nil, nil when the first hit isn't one), and the trace's origin and
-- end (the hit, or maxDistance away) for the beam. The end is computed from plain numbers: the origin is a made vector (the offsets
-- are applied), and uevrUtils.getLineTraceHitResult's origin + direction * distance only works on vectors the engine returned.
local rayHitResult = nil

local function traceRay(self)
	local ray = self.ray
	local origin, rotation = getRayPose(self)
	local world = uevrUtils.get_world()
	if origin == nil or rotation == nil or world == nil then return nil, nil, nil, nil end
	local d = kismet_math_library:GetForwardVector(rotation)
	local length = ray.maxDistance
	local finish = uevrUtils.vector(origin.X + d.X * length, origin.Y + d.Y * length, origin.Z + d.Z * length)
	rayHitResult = rayHitResult or uevrUtils.get_struct_object("ScriptStruct /Script/Engine.HitResult")
	if rayHitResult == nil then return nil, nil, origin, finish end
	local ignore = {}
	local player = uevrUtils.getValid(pawn)
	if player ~= nil then ignore[1] = player end
	-- The exact line first.
	local lineEnd = finish
	if kismet_system_library:LineTraceSingle(world, origin, finish, ray.collisionChannel, ray.traceComplex, ignore, 0, rayHitResult, true, zero_color, zero_color, 1.0) then
		local details = uevrUtils.getCleanHitResult(rayHitResult)
		if details ~= nil then
			local at = details.Location
			if at ~= nil then lineEnd = uevrUtils.vector(at.X, at.Y, at.Z) end
			local actor = uevrUtils.getValid(details.Actor)
			local component = uevrUtils.getValid(details.Component)
			if actor ~= nil and canGrab(self, actor, component) then return actor, component, origin, lineEnd end
		end
	end
	-- Aim assist: a sphere swept along the same line catches an item the line just missed. Whatever blocks the channel (walls,
	-- terrain) still stops it, so nothing is found through them.
	if ray.assistRadius > 0 and kismet_system_library:SphereTraceSingle(world, origin, finish, ray.assistRadius, ray.collisionChannel, ray.traceComplex, ignore, 0, rayHitResult, true, zero_color, zero_color, 1.0) then
		local details = uevrUtils.getCleanHitResult(rayHitResult)
		if details ~= nil then
			local actor = uevrUtils.getValid(details.Actor)
			local component = uevrUtils.getValid(details.Component)
			if actor ~= nil and canGrab(self, actor, component) then
				local at = details.ImpactPoint or details.Location
				return actor, component, origin, at ~= nil and uevrUtils.vector(at.X, at.Y, at.Z) or lineEnd
			end
		end
	end
	return nil, nil, origin, lineEnd
end
traceRay = uevrUtils.profiler:wrap("Grabbable: ray trace", traceRay)

-- The item a starting grip would take by ray, and the component hit, or nil. With feedback it is the item being shown (the press can
-- jerk the hand off it); otherwise, or when nothing is shown, it is traced on the press frame.
local function findRayTarget(self)
	local ray = self.ray
	if not ray.enabled or uevrUtils.getValid(pawn) == nil then return nil, nil end
	if ray.hasFeedback then
		local shown = getLiveActor(ray.target)
		if shown ~= nil and canGrab(self, shown, ray.targetComponent) then return shown, ray.targetComponent end
	end
	local actor, component = traceRay(self)
	return actor, component
end

-- Feedback: the item the ray is on changed (highlight, haptic).
local function setRayTarget(self, actor, component)
	local ray = self.ray
	ray.targetComponent = actor ~= nil and component or nil
	if actor == ray.target then return end
	if ray.highlight ~= nil then
		if uevrUtils.getValid(ray.target) ~= nil then ray.highlight(ray.target, false) end
		if actor ~= nil then ray.highlight(actor, true) end
	end
	local haptic = ray.haptic
	if actor ~= nil and haptic ~= nil then uevrUtils.triggerHapticVibration(self.hand, 0, haptic.duration, haptic.frequency, haptic.amplitude) end
	ray.target = actor
end

-- How the ray is shown (ray.display): "laser", "reticule", "custom" (drawn by the game's ray.draw), or "none".
-- Laser: a beam (libs/laser) from the ray's origin to the trace's end.
local function hideRayBeam(ray)
	if ray.beamLaser ~= nil and ray.beamShown then ray.beamLaser:setVisibility(false) end
	ray.beamShown = false
end

local function drawRayBeam(self, origin, finish, onTarget)
	local ray = self.ray
	local beam = ray.beam
	if beam.onlyOnItem and not onTarget then
		hideRayBeam(ray)
		return
	end
	if ray.beamLaser == nil then
		laser = laser or require("libs/laser")
		ray.beamLaser = laser.new({laserColor = beam.color, useEmissive = beam.useEmissive, lengthSettings = {type = laser.LengthType.FIXED}})
		ray.beamColor = beam.color
	end
	local color = onTarget and beam.targetColor or beam.color
	if color ~= ray.beamColor then
		ray.beamLaser:setLaserColor(color)
		ray.beamColor = color
	end
	ray.beamLaser:draw(origin, finish)
	if not ray.beamShown then
		ray.beamLaser:setVisibility(true)
		ray.beamShown = true
	end
end

-- Reticule: a mesh without collision at the trace's end (the hit, or maxDistance away), scaled by targetScale while on an item.
local function hideRayReticule(ray)
	local component = uevrUtils.getValid(ray.reticuleComponent)
	if component ~= nil and ray.reticuleShown then component:SetVisibility(false, true) end
	ray.reticuleShown = false
end

local function drawRayReticule(self, finish, onTarget)
	local ray = self.ray
	local settings = ray.reticule
	if settings.onlyOnItem and not onTarget then
		hideRayReticule(ray)
		return
	end
	local component = uevrUtils.getValid(ray.reticuleComponent)
	if component == nil then
		-- A mesh that can't be made isn't tried again until the settings change.
		if ray.reticuleFailed then return end
		component = uevrUtils.createStaticMeshComponent(settings.mesh, {visible = false, collisionEnabled = false})
		if component == nil then
			ray.reticuleFailed = true
			return
		end
		if settings.material ~= nil then
			local material = uevrUtils.getSafeInstanceOf("Class /Script/Engine.MaterialInterface", settings.material)
			if material ~= nil then component:SetMaterial(0, material) end
		end
		ray.reticuleComponent, ray.reticuleShown, ray.reticuleOnTarget = component, false, nil
	end
	if ray.reticuleOnTarget ~= onTarget then
		local scale, factor = settings.scale, onTarget and settings.targetScale or 1
		component:SetWorldScale3D(uevrUtils.vector(scale.X * factor, scale.Y * factor, scale.Z * factor))
		ray.reticuleOnTarget = onTarget
	end
	component:K2_SetWorldLocation(finish, false, reusable_hit_result, false)
	if not ray.reticuleShown then
		component:SetVisibility(true, true)
		ray.reticuleShown = true
	end
end

-- Custom: the game draws it every tick with ray.draw(origin, finish, actor), and hides it on ray.draw(nil, nil, nil).
local function hideRayCustom(ray)
	if ray.customShown and ray.draw ~= nil then ray.draw(nil, nil, nil) end
	ray.customShown = false
end

-- actor: the item the ray is on, or nil.
local function drawRayFeedback(self, origin, finish, actor)
	local ray = self.ray
	if ray.display == "laser" then
		drawRayBeam(self, origin, finish, actor ~= nil)
	elseif ray.display == "reticule" then
		drawRayReticule(self, finish, actor ~= nil)
	elseif ray.display == "custom" and ray.draw ~= nil then
		ray.draw(origin, finish, actor)
		ray.customShown = true
	end
end

local function isRayShown(ray)
	return ray.beamShown or ray.reticuleShown or ray.customShown
end

-- Removes the feedback (highlight off, display hidden). destroyVisuals: also destroys the beam and reticule (level change, script
-- reset, changed display settings); they are made again when next shown.
local function clearRay(self, destroyVisuals)
	local ray = self.ray
	setRayTarget(self, nil)
	hideRayCustom(ray)
	if destroyVisuals then
		-- Their components may already be gone with the world, so they are destroyed without being hidden first.
		if ray.beamLaser ~= nil then ray.beamLaser:destroy() end
		local component = uevrUtils.getValid(ray.reticuleComponent)
		if component ~= nil then uevrUtils.destroyComponent(component, true) end
		ray.beamLaser, ray.beamColor, ray.reticuleComponent, ray.reticuleOnTarget, ray.reticuleFailed = nil, nil, nil, nil, nil
		ray.beamShown, ray.reticuleShown = false, false
	else
		hideRayBeam(ray)
		hideRayReticule(ray)
	end
end

-- Feedback, every tick while the hand is empty and free: what a grip would grab by ray.
local function updateRay(self)
	local ray = self.ray
	if not ray.hasFeedback then return end
	if not ray.enabled or not self.enabled or self.flight ~= nil or self.held ~= nil or uevrUtils.getValid(pawn) == nil
		or (self.isHandAvailable ~= nil and not self.isHandAvailable()) then
		if ray.target ~= nil or isRayShown(ray) then clearRay(self) end
		return
	end
	local actor, component, origin, finish = traceRay(self)
	if actor ~= nil then
		ray.targetSeen = self.clock
	elseif ray.target ~= nil and self.clock - (ray.targetSeen or 0) < ray.holdTime and getLiveActor(ray.target) ~= nil
		and canGrab(self, ray.target, ray.targetComponent) then
		-- Stickiness: the item stays the target for holdTime after the ray slips off it, so it doesn't flicker at its edge.
		actor, component = ray.target, ray.targetComponent
	end
	setRayTarget(self, actor, component)
	if origin ~= nil and finish ~= nil then
		drawRayFeedback(self, origin, finish, actor)
	elseif isRayShown(ray) then
		clearRay(self)
	end
end

local function setRayEnabled(self, value)
	self.ray.enabled = value == true
	if not self.ray.enabled then clearRay(self) end
end
------------------- End ray -------------------

-- Ends a flight or a hold: removes the copy from the hand and gives the real item back its visibility, collision and size.
-- An item in the hand is first put at the copy's transform. With dropToGround it then falls from where it is, moving with the
-- optional throw velocity and easing back to its own size. With useRealPhysics the engine moves it instead, starting with the throw
-- velocity.
local matchScaleSigns -- defined with the flight code below; also used for the release transform

local function clearHeld(self, updateGrip, dropToGround, velocity)
	local copy = uevrUtils.getValid(self.copy)
	local real = self.holdingReal == true
	if copy == nil and not real then return end
	local actor = getLiveActor(self.heldActor)
	local inHand = self.held ~= nil and copy ~= nil
	local location, rotation, copyScale = nil, nil, nil
	if inHand and copy ~= nil then location, rotation, copyScale = copy:K2_GetComponentLocation(), copy:K2_GetComponentRotation(), copy:K2_GetComponentScale() end
	-- A real item (holdReal) leaves the hand first, where it is, and gets its root's collision back; the release below then puts
	-- it back as it would a copy. It is the item itself, so it is never destroyed.
	if real then
		self.copy, self.held = nil, nil
		if copy ~= nil then
			if updateGrip then attachments.forceGripUpdate() end
			if uevrUtils.getValid(copy, {"AttachParent"}) ~= nil then copy:K2_DetachFromComponent(KEEP_WORLD, KEEP_WORLD, KEEP_WORLD, false) end
		end
		local root = uevrUtils.getValid(self.heldRoot)
		if root ~= nil and self.heldRootCollision ~= nil then root:SetCollisionEnabled(self.heldRootCollision) end
		copy = nil
	end
	if actor ~= nil then
		local scale = self.heldScale
		local simulate = dropToGround and isRealPhysics()
		local releaseScale = nil
		if location ~= nil and rotation ~= nil and copyScale ~= nil then
			local releaseRotation = uevrUtils.rotator(rotation.Pitch, rotation.Yaw, rotation.Roll)
			-- Easing back to its own size from a scale with other signs (e.g. a mirrored hand) would pass through 0 and shrink the item
			-- to nothing on the way, so the release transform is rewritten with the item's own signs (the same transform), and a mirror
			-- that remains is applied at once.
			if dropToGround and scale ~= nil and not self.keepDropScale then
				local mirrorAxis
				releaseRotation, releaseScale, mirrorAxis = matchScaleSigns(scale, releaseRotation, copyScale)
				if mirrorAxis ~= nil then releaseScale[mirrorAxis] = -releaseScale[mirrorAxis] end
			end
			actor:K2_SetActorLocationAndRotation(uevrUtils.vector(location.X, location.Y, location.Z), releaseRotation, false, reusable_hit_result, true)
		end
		if dropToGround and scale ~= nil then
			local from = releaseScale or copyScale or actor:GetActorScale3D()
			local fromScale = uevrUtils.vector(from.X, from.Y, from.Z)
			actor:SetActorScale3D(fromScale)
			local location = actor:K2_GetActorLocation()
			-- With real physics the engine moves the item, so its entry only eases the size back (it starts out landed).
			self.falling[#self.falling + 1] = {actor = actor, x = location.X, y = location.Y, z = location.Z, minZ = location.Z - self.maxFallDistance,
				vx = velocity and velocity.x or 0, vy = velocity and velocity.y or 0, vz = velocity and velocity.z or 0,
				fromScale = fromScale, toScale = self.keepDropScale and fromScale or scale, elapsed = 0, landed = simulate or nil}
			scale = nil -- the fall eases it back
		end
		if scale ~= nil then actor:SetActorScale3D(scale) end
		actor:SetActorHiddenInGame(false)
		refreshMirroring(self.heldMesh)
		local mesh = uevrUtils.getValid(self.heldMesh)
		if mesh ~= nil and self.heldCollision ~= nil then mesh:SetCollisionEnabled(self.heldCollision) end
		if mesh ~= nil and simulate then
			if self.setPhysics ~= nil then
				self.setPhysics(actor, mesh, velocity)
			elseif self.physics ~= nil then
				startManagedPhysics(self.physics, actor, mesh, velocity)
			else
				mesh:SetSimulatePhysics(true)
				if dropToGround and velocity ~= nil then
					mesh:SetPhysicsLinearVelocity(uevrUtils.vector(velocity.x, velocity.y, velocity.z), false, uevrUtils.fname_from_string(""))
				end
			end
		end
	end
	self.flight, self.held, self.copy, self.heldActor, self.heldMesh, self.heldCollision, self.heldScale = nil, nil, nil, nil, nil, nil, nil
	self.holdingReal, self.heldRoot, self.heldRootCollision = nil, nil, nil
	self.collectDeadline, self.handSamples = nil, {}
	-- Let the grip update detach the copy before it is destroyed.
	if copy ~= nil and updateGrip then attachments.forceGripUpdate() end
	if copy ~= nil then uevrUtils.destroyComponent(copy, true) end
end

-- The copy is made and attached to the hand, hidden, when the grab starts, so the real item can fly to the copy's transform
-- (including its attachment config scale) and be swapped for it on arrival.
local function startFlight(self, actor, flightTime)
	local mesh = getItemMesh(self, actor)
	if mesh == nil then return end
	-- An item caught while still falling stops falling, and its own size is the one it was easing back to. Any hand may have
	-- dropped or thrown it, so every grabbable's falling items are checked.
	local ownScale = nil
	for _, instance in ipairs(instances) do
		for i = #instance.falling, 1, -1 do
			if instance.falling[i].actor == actor then
				ownScale = instance.falling[i].toScale
				table.remove(instance.falling, i)
			end
		end
	end
	-- An item caught while it is still moving under physics (e.g. thrown up and caught) stops simulating first: settled where it
	-- is (managed physics), the game's own stopPhysics when it supplied setPhysics, otherwise the item's mesh, which grabbable
	-- itself set simulating.
	-- A catch (the item is moving fast when the grab starts) can use its own flight time. Measured before its physics stops, on the
	-- body that simulates (managed physics) or the item mesh.
	local caught = false
	if self.catchFlightTime ~= nil then
		local entry = managed[actor:get_address()]
		local body = entry ~= nil and uevrUtils.getValid(entry.body) or mesh
		local v = body:GetComponentVelocity()
		caught = v.X * v.X + v.Y * v.Y + v.Z * v.Z > self.catchSpeed * self.catchSpeed
	end
	if not settleManaged(actor) then
		if self.stopPhysics ~= nil then
			self.stopPhysics(actor, mesh)
		elseif mesh:IsAnySimulatingPhysics() then
			mesh:SetSimulatePhysics(false)
		end
	end
	-- A skeletal item (only given by options.getMesh) gets a skeletal copy, which holds in its reference pose. A new component has
	-- no collision (uevrUtils.create_component_of_class), and the copy is hidden below.
	local copy = nil
	if mesh.StaticMesh ~= nil then
		copy = uevrUtils.createStaticMeshComponent(mesh.StaticMesh, {visible = false, collisionEnabled = false})
	else
		copy = uevrUtils.createSkeletalMeshComponent(getSkeletalAsset(mesh))
	end
	if copy == nil then return end
	for i = 0, mesh:GetNumMaterials() - 1 do copy:SetMaterial(i, mesh:GetMaterial(i)) end
	copy:SetVisibility(false, true)
	local location, rotation, scale = actor:K2_GetActorLocation(), actor:K2_GetActorRotation(), actor:GetActorScale3D()
	self.copy, self.heldActor, self.heldMesh, self.heldCollision = copy, actor, mesh, mesh:GetCollisionEnabled()
	self.handSamples, self.collectDeadline = {}, nil
	self.heldScale = ownScale or uevrUtils.vector(scale.X, scale.Y, scale.Z)
	mesh:SetCollisionEnabled(ECollisionEnabled.NoCollision)
	self.flight = {actor = actor, elapsed = 0, duration = flightTime or self.flightTime, location = uevrUtils.vector(location.X, location.Y, location.Z),
		rotation = uevrUtils.rotator(rotation.Pitch, rotation.Yaw, rotation.Roll), scale = uevrUtils.vector(scale.X, scale.Y, scale.Z)}
	attachments.forceGripUpdate()
	if copy.AttachParent == nil then
		clearHeld(self, true)
		return
	end
	-- flightDistance: the flight takes its full time from that far away or more, and proportionally less when the item starts
	-- closer to the hand (measured once, from the item to the copy in the hand), down to minFlightTime.
	if self.flightDistance ~= nil and self.flightDistance > 0 then
		local at = copy:K2_GetComponentLocation()
		local dx, dy, dz = at.X - location.X, at.Y - location.Y, at.Z - location.Z
		local fraction = math.min(math.sqrt(dx * dx + dy * dy + dz * dz) / self.flightDistance, 1)
		self.flight.duration = math.max(self.flight.duration * fraction, self.minFlightTime)
	end
	if caught and self.flight ~= nil then self.flight.duration = math.max(self.catchFlightTime, 0.001) end
end

-- A target scale with negative axes (e.g. a left hand mirrored with scale -1) can't be eased to from the item's scale per axis
-- without passing through 0, which shrinks the item to nothing on the way. Negating two scale axes and turning 180 degrees about
-- the third gives the same transform, so the target is rewritten to match the item's signs. An odd number of differing signs is
-- a mirror, which can't be eased at all; it is left on X (not Z, which would turn the item upside down) and returned for the
-- flight to mirror the item once.
function matchScaleSigns(fromScale, toRotation, toScale)
	local scale = {X = toScale.X, Y = toScale.Y, Z = toScale.Z}
	local flip, count = {}, 0
	for _, axis in ipairs({"X", "Y", "Z"}) do
		flip[axis] = (scale[axis] < 0) ~= (fromScale[axis] < 0)
		if flip[axis] then count = count + 1 end
	end
	local mirrorAxis = nil
	if count % 2 == 1 then
		mirrorAxis = "X"
		flip.X = not flip.X
	end
	local turn = nil
	if flip.Y and flip.Z then turn = "X" elseif flip.X and flip.Z then turn = "Y" elseif flip.X and flip.Y then turn = "Z" end
	if turn ~= nil then
		for _, axis in ipairs({"X", "Y", "Z"}) do
			if flip[axis] then scale[axis] = -scale[axis] end
		end
		local axis = uevrUtils.vector(turn == "X" and 1 or 0, turn == "Y" and 1 or 0, turn == "Z" and 1 or 0)
		toRotation = kismet_math_library:ComposeRotators(kismet_math_library:RotatorFromAxisAndAngle(axis, 180), toRotation)
	end
	return toRotation, scale, mirrorAxis
end

-- Moves the real item from where it was toward the hidden copy's current transform, then swaps them.
local function updateFlight(self, delta)
	local flight = self.flight
	local copy = uevrUtils.getValid(self.copy)
	if getLiveActor(flight.actor) == nil or copy == nil then
		clearHeld(self, true)
		return
	end
	flight.elapsed = flight.elapsed + delta
	local t = math.min(flight.elapsed / flight.duration, 1)
	local eased = t * t * (3 - 2 * t)
	local toLocation = copy:K2_GetComponentLocation()
	local toRotation, toScale, mirrorAxis = matchScaleSigns(flight.scale, copy:K2_GetComponentRotation(), copy:K2_GetComponentScale())
	-- A mirror can't be eased; the item is mirrored once, on the flight's first frame.
	if mirrorAxis ~= nil then flight.scale[mirrorAxis] = -flight.scale[mirrorAxis] end
	local s, sc = flight.location, flight.scale
	local location = uevrUtils.vector(s.X + (toLocation.X - s.X) * eased, s.Y + (toLocation.Y - s.Y) * eased, s.Z + (toLocation.Z - s.Z) * eased + math.sin(math.pi * t) * self.arcHeight)
	flight.actor:K2_SetActorLocationAndRotation(location, kismet_math_library:RLerp(flight.rotation, toRotation, eased, true), false, reusable_hit_result, true)
	flight.actor:SetActorScale3D(uevrUtils.vector(sc.X + (toScale.X - sc.X) * eased, sc.Y + (toScale.Y - sc.Y) * eased, sc.Z + (toScale.Z - sc.Z) * eased))
	if mirrorAxis ~= nil then refreshMirroring(self.heldMesh) end
	if t >= 1 then
		self.flight = nil
		local root = self.holdReal ~= nil and self.holdReal(flight.actor) == true and uevrUtils.getValid(flight.actor, {"RootComponent"}) or nil
		if root ~= nil then
			-- holdReal: the real item's root takes the copy's place in the hand, so the item stays itself (e.g. a creature keeps
			-- animating). The item mesh's collision is already off; a separate root's goes off too while held.
			local mesh = uevrUtils.getValid(self.heldMesh)
			if mesh == nil or mesh:get_address() ~= root:get_address() then
				self.heldRootCollision = root:GetCollisionEnabled()
				root:SetCollisionEnabled(ECollisionEnabled.NoCollision)
			end
			self.copy, self.held, self.holdingReal, self.heldRoot = root, root, true, root
			attachments.forceGripUpdate()
			uevrUtils.destroyComponent(copy, true)
		else
			flight.actor:SetActorHiddenInGame(true)
			copy:SetVisibility(true, true)
			self.held = copy
		end
		local haptic = self.arriveHaptic
		if haptic then uevrUtils.triggerHapticVibration(self.hand, 0, haptic.duration, haptic.frequency, haptic.amplitude) end
	end
end

-- Released items move under gravity and ease back to their own size. Each step is swept with the item's own collision, so it
-- stops on whatever it would rest on (a Visibility trace misses some terrain and lets items fall through it).
local function updateFalling(self, delta)
	for i = #self.falling, 1, -1 do
		local fall = self.falling[i]
		local actor = getLiveActor(fall.actor)
		local done = actor == nil
		if actor ~= nil then
			if not fall.landed then
				fall.vz = fall.vz - self.gravity * delta
				local x, y, z = fall.x + fall.vx * delta, fall.y + fall.vy * delta, math.max(fall.z + fall.vz * delta, fall.minZ)
				actor:K2_SetActorLocation(uevrUtils.vector(x, y, z), true, reusable_hit_result, false)
				if reusable_hit_result.bBlockingHit then
					local location = actor:K2_GetActorLocation()
					x, y, z = location.X, location.Y, location.Z
					local normalZ = reusable_hit_result.ImpactNormal.Z
					-- A floor (or starting inside something) ends the fall; a wall stops the sideways motion and a ceiling the upward motion.
					if reusable_hit_result.bStartPenetrating or normalZ > self.floorNormalZ then
						fall.landed = true
					else
						fall.vx, fall.vy = 0, 0
						if normalZ < 0 and fall.vz > 0 then fall.vz = 0 end
					end
				end
				fall.x, fall.y, fall.z = x, y, z
				if z <= fall.minZ then fall.landed = true end
			end
			fall.elapsed = fall.elapsed + delta
			local t = math.min(math.max(fall.elapsed - self.dropRescaleDelay, 0) / self.dropRescaleTime, 1) ^ self.dropRescaleEase
			local a, b = fall.fromScale, fall.toScale
			actor:SetActorScale3D(uevrUtils.vector(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t))
			done = fall.landed and t >= 1
		end
		if done then table.remove(self.falling, i) end
	end
end

-- Puts items that are still falling on their ground at once, with one sweep down to where they would stop, at their own size.
local function landFalling(self)
	for _, fall in ipairs(self.falling) do
		local actor = getLiveActor(fall.actor)
		if actor ~= nil then
			if not fall.landed then actor:K2_SetActorLocation(uevrUtils.vector(fall.x, fall.y, fall.minZ), true, reusable_hit_result, false) end
			actor:SetActorScale3D(fall.toScale)
		end
	end
	self.falling = {}
end

-- Recent hand positions while an item is carried, for the throw velocity at release.
local function sampleHand(self)
	local hand = controllers.getControllerLocation(self.hand)
	if hand == nil then return end
	local samples = self.handSamples
	samples[#samples + 1] = {t = self.clock, x = hand.X, y = hand.Y, z = hand.Z}
	while self.clock - samples[1].t > self.sampleHistory do table.remove(samples, 1) end
end

-- Throw velocity from the hand's movement over about throwWindow; nil for a gentle release, which just drops.
local function getThrowVelocity(self)
	local samples = self.handSamples
	local last, first = samples[#samples], nil
	if last == nil then return nil end
	for i = #samples - 1, 1, -1 do
		first = samples[i]
		if last.t - first.t >= self.throwWindow then break end
	end
	local dt = first ~= nil and last.t - first.t or 0
	if dt <= 0 then return nil end
	local scale = self.throwScale
	local vx, vy, vz = (last.x - first.x) / dt * scale, (last.y - first.y) / dt * scale, (last.z - first.z) / dt * scale
	local speed = math.sqrt(vx * vx + vy * vy + vz * vz)
	if speed < self.throwMinSpeed then return nil end
	local k = math.min(1, self.throwMaxSpeed / speed)
	return {x = vx * k, y = vy * k, z = vz * k}
end

-- Collects the carried item during the collect gesture, otherwise throws it with the given velocity (or drops it when nil).
local function releaseItem(self, atCollect, velocity)
	if self.held ~= nil and atCollect and (self.collectCallback ~= nil or self.collectButton ~= nil) then
		if self.collectCallback ~= nil then self.collectCallback(self.heldActor) else self.collectFrames = self.collectFramesTotal end
		self.collectDeadline = self.clock + self.collectTimeout
	else
		clearHeld(self, true, true, velocity)
	end
end

-- The item a starting grip would grab or interact with, or nil. Remembered for the input callback that acts on the claim.
-- Every object type query (ObjectTypeQuery1..32), so a touch finds items whatever collision channel their collision uses.
local ALL_OBJECT_TYPES = {}
for i = 0, 31 do ALL_OBJECT_TYPES[#ALL_OBJECT_TYPES + 1] = i end

-- The grabbable item nearest the hand within touch reach, and with touch.getContacts the component touched, or nil. One overlap,
-- on the frame a grip press starts.
local function findTouchTarget(self)
	local touch = self.touch
	if not touch.enabled or uevrUtils.getValid(pawn) == nil then return nil end
	local hand = controllers.getControllerLocation(self.hand)
	if hand == nil then return nil end
	local best, bestComponent, bestDistance = nil, nil, nil
	local function consider(actor, component, at)
		local dx, dy, dz = at.X - hand.X, at.Y - hand.Y, at.Z - hand.Z
		local distance = dx * dx + dy * dy + dz * dz
		if bestDistance == nil or distance < bestDistance then best, bestComponent, bestDistance = actor, component, distance end
	end
	if touch.getContacts ~= nil then
		-- The game's own hand collider: each touched component's owner is a candidate, judged with that component.
		for _, contact in ipairs(touch.getContacts(self.hand) or {}) do
			local component = uevrUtils.getValid(contact)
			if component ~= nil then
				local actor = uevrUtils.getValid(component:GetOwner()) or nil
				if actor ~= nil and canGrab(self, actor, component) then consider(actor, component, component:K2_GetComponentLocation()) end
			end
		end
		return best, bestComponent
	end
	actorClass = actorClass or uevrUtils.get_class("Class /Script/Engine.Actor")
	-- SphereOverlapActors takes and returns TArrays, which native Lua does not marshal, so it goes through the plugin bridge.
	local result = plugin.executeFunction(kismet_system_library, "SphereOverlapActors", uevrUtils.get_world(), hand, touch.distance, touch.objectTypes, actorClass, {pawn}, {})
	for _, actor in ipairs(result and result.OutActors or {}) do
		if canGrab(self, actor) then
			-- The item's mesh, which a game's physics can carry away from the actor's own location.
			local mesh = getItemMesh(self, actor)
			consider(actor, nil, mesh ~= nil and mesh:K2_GetComponentLocation() or actor:K2_GetActorLocation())
		end
	end
	return best, nil
end

local function getClaimTarget(self, state)
	self.claimTarget, self.claimIsTouch, self.claimIsRay, self.claimComponent = nil, nil, nil, nil
	if not self.enabled or (self.canClaim ~= nil and not self.canClaim(state)) then return nil end
	-- An item within reach of the hand comes first, then the game's interaction target, then the ray's item.
	local touched, component = findTouchTarget(self)
	if touched ~= nil then
		self.claimTarget, self.claimIsTouch, self.claimComponent = touched, true, component
		return touched
	end
	local target = nil -- palm pointing: getSelected(self)
	if target == nil and self.getInteractTarget ~= nil and self.promptEnabled then
		target = self.getInteractTarget(state)
		-- Without an interact button, only a grabbable target is worth claiming the grip for.
		-- palm pointing: (self.pointing.enabled or not canGrab(self, target))
		if target ~= nil and self.interactButton == nil and not canGrab(self, target) then target = nil end
	end
	-- A prompt target this hand can't grab doesn't outrank an item the ray is on: the game's hover target can be something with no
	-- real prompt (e.g. Subnautica 2 reports the terrain), and its interactButton press is kept for when the ray finds nothing.
	if target == nil or not canGrab(self, target) then
		local hit, hitComponent = findRayTarget(self)
		if hit ~= nil then
			self.claimTarget, self.claimIsRay, self.claimComponent = hit, true, hitComponent
			return hit
		end
	end
	self.claimTarget = target
	return target
end

-- Starts the flight of the item a press grabs. options.resolveItem may swap it for another actor first (once, here, as the grab
-- starts); nothing is grabbed when it gives none.
local function startGrab(self, actor, component, flightTime)
	if self.resolveItem ~= nil then actor = getLiveActor(self.resolveItem(actor, component)) end
	if actor ~= nil then startFlight(self, actor, flightTime) end
end

-- Hold to carry: a grip grabs the item, and it is carried while the grip is held. Releasing during the collect gesture collects it;
-- releasing anywhere else throws it with the hand's velocity, or drops it if the hand is nearly still. A grip on an interaction
-- target that is not grabbed holds interactButton for as long as the grip.
local function onInput(self, state)
	local pressed = uevrUtils.isButtonPressed(state, self.gripButton)
	local carrying = self.flight ~= nil or (self.held ~= nil and self.collectDeadline == nil)
	if pressed and not self.gripWasPressed then
		if self.toggleGrip and carrying then
			-- Dev toggle mode: the next press collects (during the collect gesture) or drops.
			releaseItem(self, self.isCollectGesture ~= nil and self.isCollectGesture(state), nil)
			self.gripLatched = true
		elseif not carrying and self.held == nil and grip.isOwner(self.hand, self.name) and self.getHandoff ~= nil and self.getHandoff(state) ~= nil then
			-- Hand to hand (two-hand grabbables): the other hand's item moves to this one, and this press now holds it.
			self.onHandoff(self.getHandoff(state))
			self.gripLatched = true
		elseif not carrying and self.held == nil and grip.isOwner(self.hand, self.name) and self.claimTarget ~= nil then
			local target = self.claimTarget
			-- palm pointing: local selected = getSelected(self)
			if self.claimIsTouch then
				-- Within reach: the item is already at the hand, so the flight is short.
				-- palm pointing: clearPointing(self)
				startGrab(self, target, self.claimComponent, self.touch.flightTime)
			elseif self.claimIsRay then
				-- palm pointing: clearPointing(self)
				clearRay(self)
				startGrab(self, target, self.claimComponent)
			-- palm pointing:
			-- elseif selected ~= nil then
			-- 	clearPointing(self)
			-- 	startGrab(self, selected)
			-- palm pointing: elseif not self.pointing.enabled and canGrab(self, target) then
			elseif canGrab(self, target) then
				startGrab(self, target)
			else
				self.interacting = true
			end
			self.gripLatched = true
		end
	elseif pressed and carrying then
		-- The grip is already up at release, so remember each frame whether the collect gesture is being made.
		self.atCollect = self.isCollectGesture ~= nil and self.isCollectGesture(state) == true
	elseif not pressed and self.gripWasPressed and carrying and not self.toggleGrip then
		releaseItem(self, self.atCollect, getThrowVelocity(self))
	end
	if not pressed then self.gripLatched, self.atCollect, self.interacting = nil, nil, nil end
	self.gripWasPressed = pressed
	if self.interacting and self.interactButton ~= nil then uevrUtils.pressButton(state, self.interactButton) end
	if self.collectFrames ~= nil then
		uevrUtils.pressButton(state, self.collectButton)
		self.collectFrames = self.collectFrames > 1 and self.collectFrames - 1 or nil
	end
end

local function onTick(self, delta)
	self.clock = self.clock + delta
	if #self.falling > 0 then updateFalling(self, delta) end
	if self.flight ~= nil then
		sampleHand(self)
		updateFlight(self, delta)
	elseif self.held ~= nil then
		sampleHand(self)
		-- The real item can be destroyed while its copy is held (e.g. collected); drop the copy too.
		if uevrUtils.getValid(self.held) == nil or getLiveActor(self.heldActor) == nil then
			-- Gone after a collect release: the game took it.
			local haptic = self.collectHaptic
			if haptic ~= nil and self.collectDeadline ~= nil and getLiveActor(self.heldActor) == nil then
				uevrUtils.triggerHapticVibration(self.hand, 0, haptic.duration, haptic.frequency, haptic.amplitude)
			end
			clearHeld(self, true)
		elseif self.collectDeadline ~= nil and self.clock >= self.collectDeadline then
			-- The collect press went to something else; drop the item instead.
			clearHeld(self, true, true)
		elseif self.dropWhenHandTaken then
			-- The game's grip callback put something else in the hand (e.g. a weapon drawn). What the hand grips is checked
			-- rather than the copy's parent, which is briefly gone while the hands are rebuilt.
			local current = attachments.getCurrentGrippedAttachment(self.hand)
			if current ~= nil and current:get_address() ~= self.held:get_address() then clearHeld(self, true, true) end
		end
	-- palm pointing:
	-- else
	-- 	updatePointing(self)
	end
	updateRay(self)
	-- A hand with an item (flying or held, grip down or not, as with toggleGrip) uses its next press for the item. Said through
	-- libs/grip's event when it changes, here where every way of taking and losing an item ends up, so nothing else offers that
	-- hand's grip meanwhile (e.g. grip.registerInteract leaves the game's own button on its prompt).
	local busy = self.flight ~= nil or self.held ~= nil
	if busy ~= (self.busyReported == true) then
		self.busyReported = busy
		uevrUtils.executeUEVRCallbacks(grip.HAND_BUSY_EVENT, self.hand, self.name, busy)
	end
end

-- Profiling (uevrUtils.profiler; does nothing until profiling is toggled on): the per-frame and per-grab work.
onTick = uevrUtils.profiler:wrap("Grabbable: tick", onTick)
onInput = uevrUtils.profiler:wrap("Grabbable: input", onInput)
getClaimTarget = uevrUtils.profiler:wrap("Grabbable: claim target", getClaimTarget)
findTouchTarget = uevrUtils.profiler:wrap("Grabbable: touch overlap", findTouchTarget)
startFlight = uevrUtils.profiler:wrap("Grabbable: grab start", startFlight)
updateFlight = uevrUtils.profiler:wrap("Grabbable: flight update", updateFlight)
updateFalling = uevrUtils.profiler:wrap("Grabbable: falling update", updateFalling)
clearHeld = uevrUtils.profiler:wrap("Grabbable: release", clearHeld)

local MultiGrabbable = {}
MultiGrabbable.__index = MultiGrabbable

-- A hand the game's grip callback has nothing in, or something the game's isHandFree option says doesn't count.
local function isHandFree(multi, hand)
	local attachment = attachments.getCurrentGrippedAttachment(hand)
	if attachment == nil then return true end
	return multi.isHandFree ~= nil and multi.isHandFree(hand, attachment) == true
end

local function isOtherHandsItem(multi, hand, actor)
	for otherHand, other in pairs(multi.byHand) do
		local held = otherHand ~= hand and other:getHeldActor() or nil
		if held ~= nil and held:get_address() == actor:get_address() then return true end
	end
	return false
end

-- Moves a held item's hold from one hand's grabbable to the other's: the same copy and real item, now released, thrown and
-- collected by the receiving hand. Nothing is destroyed, unhidden or flown; the next grip update attaches the copy to the new hand
-- (grabbable's grip callback returns it for that hand, and nothing for the giving one, which is detached first).
local function transferHold(from, to)
	to.copy, to.held, to.heldActor, to.heldMesh, to.heldCollision, to.heldScale = from.copy, from.held, from.heldActor, from.heldMesh, from.heldCollision, from.heldScale
	to.holdingReal, to.heldRoot, to.heldRootCollision = from.holdingReal, from.heldRoot, from.heldRootCollision
	to.flight, to.collectDeadline, to.atCollect, to.handSamples = nil, nil, nil, {}
	from.flight, from.held, from.copy, from.heldActor, from.heldMesh, from.heldCollision, from.heldScale = nil, nil, nil, nil, nil, nil, nil
	from.holdingReal, from.heldRoot, from.heldRootCollision = nil, nil, nil
	from.collectDeadline, from.atCollect, from.handSamples = nil, nil, {}
	attachments.forceGripUpdate()
	refreshMirroring(to.copy)
	local haptic = to.arriveHaptic
	if haptic then uevrUtils.triggerHapticVibration(to.hand, 0, haptic.duration, haptic.frequency, haptic.amplitude) end
end

local newSingle -- one hand's grabbable, defined with grabbable.new below

-- Hand-to-hand reach (options.handoffDistance), 0 when off.
local function getHandoffDistance(options)
	return options.handoffDistance == false and 0 or default(options.handoffDistance, 15)
end

-- One hand's options for the two-hand wrapper: the game's callbacks given the hand, the other hand's item excluded, and a hand the
-- game's grip callback has something in left alone. Also used to lay changed parameters over a live hand.
local function buildHandOptions(multi, options, hand)
	local handOptions = {}
	for key, value in pairs(options) do handOptions[key] = value end
	handOptions.hands, handOptions.names = nil, nil
	handOptions.hand = hand
	handOptions.name = (options.names or {})[hand] or ((options.name or "grabbable") .. (hand == Handed.Left and "_left" or "_right"))
	if type(options.dropWhenHandTaken) == "table" then handOptions.dropWhenHandTaken = options.dropWhenHandTaken[hand] == true end
	handOptions.isGrabbable = function(actor, component)
		return options.isGrabbable ~= nil and options.isGrabbable(actor, hand, component) == true and not isOtherHandsItem(multi, hand, actor)
	end
	handOptions.canClaim = function(state)
		if not isHandFree(multi, hand) then return false end
		return options.canClaim == nil or options.canClaim(state, hand) ~= false
	end
	-- Hand to hand: a grip that starts with this (empty, free) hand near the item the other hand holds takes it.
	handOptions.getHandoff = function(state)
		local receiver = multi.byHand[hand]
		local handoffDistance = multi.handoffDistance
		if handoffDistance <= 0 or receiver == nil or not receiver.enabled or receiver.flight ~= nil or receiver.held ~= nil then return nil end
		if not handOptions.canClaim(state) then return nil end
		local location = controllers.getControllerLocation(hand)
		if location == nil then return nil end
		for otherHand, other in pairs(multi.byHand) do
			local copy = otherHand ~= hand and other.held ~= nil and other.collectDeadline == nil and uevrUtils.getValid(other.copy) or nil
			if copy ~= nil then
				local at = copy:K2_GetComponentLocation()
				local dx, dy, dz = at.X - location.X, at.Y - location.Y, at.Z - location.Z
				if dx * dx + dy * dy + dz * dz <= handoffDistance * handoffDistance then return other end
			end
		end
		return nil
	end
	handOptions.onHandoff = function(source)
		transferHold(source, multi.byHand[hand])
	end
	if options.getInteractTarget ~= nil then handOptions.getInteractTarget = function(state) return options.getInteractTarget(state, hand) end end
	if options.isCollectGesture ~= nil then handOptions.isCollectGesture = function(state) return options.isCollectGesture(state, hand) end end
	if options.collectCallback ~= nil then handOptions.collectCallback = function(actor) return options.collectCallback(actor, hand) end end
	if options.setPhysics ~= nil then handOptions.setPhysics = function(actor, mesh, velocity) return options.setPhysics(actor, mesh, velocity, hand) end end
	if options.resolveItem ~= nil then handOptions.resolveItem = function(actor, component) return options.resolveItem(actor, component, hand) end end
	-- The ray's values for this hand: the shared ones, replaced by its perHand entry.
	if options.ray ~= nil then
		local ray = {}
		for key, value in pairs(options.ray) do ray[key] = value end
		ray.perHand = nil
		for key, value in pairs(options.ray.perHand ~= nil and options.ray.perHand[hand] or {}) do ray[key] = value end
		-- The game's highlight and custom drawing take the hand too (see options.hands).
		local highlight = ray.highlight ---@type function
		if highlight ~= nil then ray.highlight = function(actor, on) return highlight(actor, on, hand) end end
		local draw = ray.draw ---@type function
		if draw ~= nil then ray.draw = function(origin, finish, actor) return draw(origin, finish, actor, hand) end end
		handOptions.ray = ray
	end
	-- Ray feedback is hidden while the game's grip callback has something in the hand.
	handOptions.isHandAvailable = function() return isHandFree(multi, hand) end
	return handOptions
end

-- One grabbable per hand (the single-hand code, unchanged), each with its hand's options.
local function newMultiHand(options)
	local multi = setmetatable({byHand = {}, list = {}, isGrabbable = options.isGrabbable, isHandFree = options.isHandFree,
		handoffDistance = getHandoffDistance(options)}, MultiGrabbable)
	for _, hand in ipairs(options.hands) do
		local instance = newSingle(buildHandOptions(multi, options, hand))
		multi.byHand[hand] = instance
		multi.list[#multi.list + 1] = instance
	end
	return multi
end

function MultiGrabbable:setEnabled(value)
	for _, instance in ipairs(self.list) do instance:setEnabled(value) end
end

function MultiGrabbable:isEnabled()
	return self.list[1] ~= nil and self.list[1]:isEnabled()
end

function MultiGrabbable:setToggleGrip(value)
	for _, instance in ipairs(self.list) do instance:setToggleGrip(value) end
end

function MultiGrabbable:reset()
	for _, instance in ipairs(self.list) do instance:reset() end
end

-- hand nil: both hands.
function MultiGrabbable:setRayEnabled(value, hand)
	for instanceHand, instance in pairs(self.byHand) do
		if hand == nil or hand == instanceHand then instance:setRayEnabled(value) end
	end
end

-- A hand's value, or with hand nil the first hand that has one.
local function firstOf(multi, hand, method)
	if hand ~= nil then
		local instance = multi.byHand[hand]
		return instance ~= nil and instance[method](instance) or nil
	end
	for _, instance in ipairs(multi.list) do
		local value = instance[method](instance)
		if value then return value end
	end
	return nil
end

function MultiGrabbable:getHeldMesh(hand)
	return firstOf(self, hand, "getHeldMesh")
end

function MultiGrabbable:getHeldActor(hand)
	return firstOf(self, hand, "getHeldActor")
end

function MultiGrabbable:isHolding(hand)
	return firstOf(self, hand, "isHolding") == true
end

function MultiGrabbable:canGrab(actor, hand)
	local instance = self.byHand[hand]
	if instance == nil or actor == nil or not instance:isEnabled() or instance:isHolding() then return false end
	if not isHandFree(self, hand) then return false end
	return self.isGrabbable ~= nil and self.isGrabbable(actor, hand) == true and not isOtherHandsItem(self, hand, actor)
end

------------------- Settings -------------------
-- The tunable values (everything the dev panel can change) are read from the options by readSettings, and set on a grabbable by
-- applySettings: when it is made, and again on a live one when its parameters change. The rest of a grabbable (its callbacks, its
-- name, hand and grip button) is set once by newSingle.

-- The ray's offsets, given as {X, Y, Z} / {Pitch, Yaw, Roll} (or arrays of three), as plain tables.
local function rayVectorOption(value)
	if value == nil then return {X = 0, Y = 0, Z = 0} end
	return {X = value.X or value[1] or 0, Y = value.Y or value[2] or 0, Z = value.Z or value[3] or 0}
end

local function rayRotatorOption(value)
	if value == nil then return {Pitch = 0, Yaw = 0, Roll = 0} end
	return {Pitch = value.Pitch or value[1] or 0, Yaw = value.Yaw or value[2] or 0, Roll = value.Roll or value[3] or 0}
end

-- A per-hand option for one hand: a boolean, or a table by hand where a missing hand is false. nil gives fallback.
local function forHand(value, hand, fallback)
	if type(value) == "table" then return value[hand] == true end
	if value == nil then return fallback end
	return value == true
end

-- A button option for one hand: an XINPUT value, or a table by hand. 0 (the dev panel's None) and nil are none.
local function readButton(value, hand)
	if type(value) == "table" then value = value[hand] end
	if value == nil or value == 0 then return nil end
	return value
end

local DEFAULT_ARRIVE_HAPTIC = {duration = 0.03, amplitude = 0.3}
local DEFAULT_BEAM_COLOR = "#4080FFFF"
local DEFAULT_RETICULE_MESH = "StaticMesh /Engine/BasicShapes/Sphere.Sphere"

-- The ray's values for one hand: its perHand entry (a single-hand grabbable's own hand; the two-hand wrapper has already merged
-- it) over the shared ones.
local function readRaySettings(rayOptions, hand)
	local options = {}
	for key, value in pairs(rayOptions or {}) do options[key] = value end
	local own = options.perHand ~= nil and options.perHand[hand] or nil
	options.perHand = nil
	for key, value in pairs(own or {}) do options[key] = value end
	local beam, reticule = options.beam or {}, options.reticule or {}
	local display = options.display
	if display == nil then display = options.beam ~= nil and "laser" or "none" end
	local material = reticule.material
	if material == "" then material = nil end
	return {
		enabled = options.enabled == true,
		locationOffset = rayVectorOption(options.locationOffset),
		rotationOffset = rayRotatorOption(options.rotationOffset),
		maxDistance = default(options.maxDistance, 500),
		assistRadius = default(options.assistRadius, 0),
		holdTime = default(options.holdTime, 0.15),
		collisionChannel = default(options.collisionChannel, 0),
		traceComplex = options.traceComplex == true,
		highlight = options.highlight,
		haptic = options.haptic,
		display = display,
		beam = {color = default(beam.color, DEFAULT_BEAM_COLOR), targetColor = default(beam.targetColor, default(beam.color, DEFAULT_BEAM_COLOR)),
			useEmissive = beam.useEmissive, onlyOnItem = beam.onlyOnItem == true},
		reticule = {mesh = default(reticule.mesh, DEFAULT_RETICULE_MESH), material = material,
			scale = rayVectorOption(reticule.scale or {0.02, 0.02, 0.02}), targetScale = default(reticule.targetScale, 1.5),
			onlyOnItem = reticule.onlyOnItem == true},
		draw = options.draw,
		hasFeedback = options.highlight ~= nil or options.haptic ~= nil or display ~= "none",
		beamShown = false,
	}
end

local function readSettings(options, hand)
	local touchOptions = options.touch or {}
	local promptOptions = options.prompt or {}
	return {
		claimPriority = default(options.claimPriority, grip.NORMAL),
		heldPriority = default(options.heldPriority, 200),
		handoffPriority = default(options.handoffPriority, default(options.heldPriority, 200)),
		gripHide = options.gripHide,
		gripButton = readButton(options.gripButton, hand) or (hand == Handed.Right and XINPUT_GAMEPAD_RIGHT_SHOULDER or XINPUT_GAMEPAD_LEFT_SHOULDER),
		interactButton = readButton(options.interactButton, hand),
		collectButton = readButton(options.collectButton, hand),
		-- On unless options.prompt.enabled turns it off (a table: per hand).
		promptEnabled = forHand(promptOptions.enabled, hand, true),
		collectFramesTotal = default(options.collectFrames, 6),
		collectTimeout = default(options.collectTimeout, 0.5),
		collectHaptic = options.collectHaptic,
		arriveHaptic = default(options.arriveHaptic, DEFAULT_ARRIVE_HAPTIC),
		toggleGrip = options.toggleGrip == true,
		flightTime = default(options.flightTime, 0.4),
		flightDistance = options.flightDistance,
		minFlightTime = default(options.minFlightTime, 0.03),
		catchFlightTime = options.catchFlightTime ~= false and default(options.catchFlightTime, 0) or nil,
		catchSpeed = default(options.catchSpeed, 100),
		arcHeight = default(options.arcHeight, 15),
		sampleHistory = default(options.sampleHistory, 0.2),
		throwWindow = default(options.throwWindow, 0.06),
		throwScale = default(options.throwScale, 1.3),
		throwMinSpeed = default(options.throwMinSpeed, 100),
		throwMaxSpeed = default(options.throwMaxSpeed, 1500),
		gravity = default(options.gravity, 980),
		maxFallDistance = default(options.maxFallDistance, 1000),
		floorNormalZ = default(options.floorNormalZ, 0.7),
		dropRescaleTime = default(options.dropRescaleTime, 0.5),
		dropRescaleEase = default(options.dropRescaleEase, 1),
		dropRescaleDelay = default(options.dropRescaleDelay, 0),
		keepDropScale = options.keepDropScale == true,
		physics = options.physics ~= nil and {getBody = options.physics.getBody, linearDamping = options.physics.linearDamping,
			angularDamping = options.physics.angularDamping, lockRotation = options.physics.lockRotation,
			settleMinTime = default(options.physics.settleMinTime, 0.5)} or nil,
		dropWhenHandTaken = forHand(options.dropWhenHandTaken, hand, false),
		touch = {
			enabled = forHand(touchOptions.enabled, hand, false),
			getContacts = touchOptions.getContacts,
			distance = default(touchOptions.distance, 15),
			objectTypes = default(touchOptions.objectTypes, ALL_OBJECT_TYPES),
			flightTime = default(touchOptions.flightTime, 0.1),
		},
		ray = readRaySettings(options.ray, hand),
	}
end

-- Every key readSettings gives, so a value that becomes nil (e.g. collectHaptic turned off) is cleared too.
local SETTING_KEYS = {"claimPriority", "heldPriority", "handoffPriority", "gripHide", "gripButton", "interactButton", "collectButton", "promptEnabled", "collectFramesTotal", "collectTimeout",
	"collectHaptic", "arriveHaptic", "toggleGrip", "flightTime", "flightDistance", "minFlightTime", "catchFlightTime", "catchSpeed",
	"arcHeight", "sampleHistory", "throwWindow", "throwScale", "throwMinSpeed", "throwMaxSpeed", "gravity", "maxFallDistance",
	"floorNormalZ", "dropRescaleTime", "dropRescaleEase", "dropRescaleDelay", "keepDropScale", "physics", "dropWhenHandTaken",
	"touch", "ray"}
-- The ray's live state, kept when new settings don't change how it is drawn.
local RAY_STATE_KEYS = {"target", "targetComponent", "targetSeen", "beamLaser", "beamColor", "beamShown", "reticuleComponent",
	"reticuleShown", "reticuleFailed", "customShown"}

local function applySettings(self, settings)
	local old, ray = self.ray, settings.ray
	if old ~= nil then
		-- A changed display, emissive setting, or reticule mesh or material needs the beam or reticule made again. Colors and the
		-- reticule's size are applied as it is drawn.
		if old.display ~= ray.display or old.beam.useEmissive ~= ray.beam.useEmissive or old.reticule.mesh ~= ray.reticule.mesh
			or old.reticule.material ~= ray.reticule.material then
			clearRay(self, true)
		else
			for _, key in ipairs(RAY_STATE_KEYS) do ray[key] = old[key] end
			ray.reticuleOnTarget = nil -- the reticule's size is set again
		end
	end
	for _, key in ipairs(SETTING_KEYS) do self[key] = settings[key] end
end

------------------- Parameters laid over the options -------------------
-- The parameters file follows the options' layout, with hands as "left"/"right" and haptics as {enabled, duration, frequency,
-- amplitude}. applyParameters gives a copy of the options with every parameter set in it; tables the code passed are copied, never
-- changed.
local HAND_NAMES = {left = Handed.Left, right = Handed.Right}

local function copyTable(value)
	local result = {}
	if type(value) == "table" then
		for key, item in pairs(value) do result[key] = item end
	end
	return result
end

-- A per-hand option (a boolean, or a table by hand) with a {left = boolean, right = boolean} parameter laid over it, as a table
-- by hand. fallback: the option's value when the code didn't give it.
local function mergeHanded(value, override, fallback)
	if type(override) ~= "table" then return value end
	local result = {}
	for name, hand in pairs(HAND_NAMES) do
		local own = override[name]
		if own == nil then own = forHand(value, hand, fallback) end
		result[hand] = own == true
	end
	return result
end

-- A haptic option with its parameter laid over it. current: the option with its code default applied; none: the option's value for
-- no vibration (false for arriveHaptic, whose nil means the default; nil for the others).
local function mergeHaptic(current, override, none)
	if type(override) ~= "table" then return current end
	local on = override.enabled
	if on == nil then on = type(current) == "table" end
	if not on then return none end
	local result = copyTable(current)
	for _, key in ipairs({"duration", "frequency", "amplitude"}) do
		if override[key] ~= nil then result[key] = override[key] end
	end
	return result
end

local function mergeRay(rayOptions, params)
	local ray = copyTable(rayOptions)
	for key, value in pairs(params) do
		if key ~= "perHand" and key ~= "haptic" then ray[key] = value end
	end
	if params.haptic ~= nil then ray.haptic = mergeHaptic(ray.haptic, params.haptic, nil) end
	if type(params.perHand) == "table" then
		local perHand = {}
		for hand, entry in pairs(ray.perHand or {}) do perHand[hand] = copyTable(entry) end
		for name, override in pairs(params.perHand) do
			local hand = HAND_NAMES[name]
			if hand ~= nil and type(override) == "table" then
				local entry = perHand[hand] or {}
				for key, value in pairs(override) do
					if (key == "beam" or key == "reticule") and type(value) == "table" then
						-- Laid over this hand's own beam or reticule, or else the shared one.
						local merged = copyTable(entry[key] or ray[key])
						for field, item in pairs(value) do merged[field] = item end
						entry[key] = merged
					else
						entry[key] = value
					end
				end
				perHand[hand] = entry
			end
		end
		ray.perHand = perHand
	end
	return ray
end

-- Parameters that aren't copied into the options as they are.
local MERGED_PARAMETERS = {touch = true, prompt = true, ray = true, physics = true, arriveHaptic = true, collectHaptic = true,
	dropWhenHandTaken = true, realPhysics = true, gripButton = true}

local function applyParameters(options)
	local params = getParameters()
	if next(params) == nil then return options end
	local result = copyTable(options)
	for key, value in pairs(params) do
		if not MERGED_PARAMETERS[key] then result[key] = value end
	end
	-- {left = button, right = button} over the code's button (one for both hands, or a table by hand).
	if type(params.gripButton) == "table" then
		local buttons = {}
		for name, hand in pairs(HAND_NAMES) do
			local button = params.gripButton[name]
			if button == nil then button = type(options.gripButton) == "table" and options.gripButton[hand] or options.gripButton end
			buttons[hand] = button
		end
		result.gripButton = buttons
	end
	if params.dropWhenHandTaken ~= nil then result.dropWhenHandTaken = mergeHanded(options.dropWhenHandTaken, params.dropWhenHandTaken, false) end
	if params.arriveHaptic ~= nil then result.arriveHaptic = mergeHaptic(default(options.arriveHaptic, DEFAULT_ARRIVE_HAPTIC), params.arriveHaptic, false) end
	if params.collectHaptic ~= nil then result.collectHaptic = mergeHaptic(options.collectHaptic, params.collectHaptic, nil) end
	if type(params.touch) == "table" then
		local touch = copyTable(options.touch)
		for key, value in pairs(params.touch) do
			if key == "enabled" then touch.enabled = mergeHanded(touch.enabled, value, false) else touch[key] = value end
		end
		result.touch = touch
	end
	if type(params.prompt) == "table" then
		local prompt = copyTable(options.prompt)
		if params.prompt.enabled ~= nil then prompt.enabled = mergeHanded(prompt.enabled, params.prompt.enabled, true) end
		result.prompt = prompt
	end
	if type(params.ray) == "table" then result.ray = mergeRay(options.ray, params.ray) end
	-- Setting a physics value turns on managed physics (options.physics) for a game that didn't use it.
	if type(params.physics) == "table" then
		local physicsOptions = copyTable(options.physics)
		for key, value in pairs(params.physics) do
			if key == "lockRotation" and type(value) == "table" then
				local lock = copyTable(physicsOptions.lockRotation)
				for axis, locked in pairs(value) do lock[axis] = locked end
				physicsOptions.lockRotation = lock
			else
				physicsOptions[key] = value
			end
		end
		result.physics = physicsOptions
	end
	return result
end

------------------- New -------------------
function newSingle(options)
	local hand = default(options.hand, Handed.Left)
	-- palm pointing: local pointingOptions = options.pointing or {}
	local self = setmetatable({
		name = default(options.name, "grabbable"),
		hand = hand,
		isGrabbable = options.isGrabbable or function() return false end,
		getMesh = options.getMesh,
		holdReal = options.holdReal,
		resolveItem = options.resolveItem,
		canClaim = options.canClaim,
		getInteractTarget = options.getInteractTarget,
		isCollectGesture = options.isCollectGesture,
		collectCallback = options.collectCallback,
		setPhysics = options.setPhysics,
		stopPhysics = options.stopPhysics,
		-- Set by the two-hand wrapper: getHandoff(state) -> the other hand's grabbable to take from, onHandoff(source).
		getHandoff = options.getHandoff,
		onHandoff = options.onHandoff,
		-- Set by the two-hand wrapper: false while the game's grip callback has something in the hand (ray feedback is hidden).
		isHandAvailable = options.isHandAvailable,
		-- palm pointing:
		-- pointing = {
		-- 	enabled = pointingOptions.enabled == true,
		-- 	highlight = pointingOptions.highlight,
		-- 	shouldScan = pointingOptions.shouldScan,
		-- 	objectTypes = default(pointingOptions.objectTypes, {1, 3}),
		-- 	maxDistance = default(pointingOptions.maxDistance, 400),
		-- 	selectCos = math.cos(math.rad(default(pointingOptions.selectAngle, 15))),
		-- 	keepCos = math.cos(math.rad(default(pointingOptions.keepAngle, 20))),
		-- 	switchMargin = default(pointingOptions.switchMargin, 0.02),
		-- 	palmSign = default(pointingOptions.palmSign, 1),
		-- 	candidates = {},
		-- },
		enabled = false,
		falling = {},
		handSamples = {},
		clock = 0,
	}, Grabbable)
	applySettings(self, readSettings(options, hand))
	instances[#instances + 1] = self
	if #instances == 1 then registerGripUpdate() end

	-- Start claim (libs/grip): grip.lua hides an owned press from the game for the whole press.
	grip.registerClaim(self.name, function(claimHand, state, press)
		if claimHand ~= self.hand then return nil end
		if self.flight ~= nil or self.held ~= nil then return self.heldPriority end
		if self.enabled and self.getHandoff ~= nil and self.getHandoff(state) ~= nil then return self.handoffPriority end
		if getClaimTarget(self, state) ~= nil then return self.claimPriority end
		return nil
	end, {hide = function() return self.gripHide end}) -- asked as it claims, so a changed setting applies at once
	-- Only controller 0 carries the player's input (as in grip.lua); games that also poll empty slots would otherwise read every
	-- held grip as released on those calls.
	uevrUtils.registerOnPreInputGetStateCallback(function(retval, userIndex, state)
		if userIndex ~= 0 then return end
		onInput(self, state)
	end, options.inputPriority)
	uevrUtils.registerPostEngineTickCallback(function(engine, delta) onTick(self, delta) end)
	-- palm pointing:
	-- if self.pointing.enabled then
	-- 	uevrUtils.setInterval(default(pointingOptions.scanInterval, 250), function() scanPointing(self) end)
	-- end
	-- Rebuilding the hands hides everything attached to them; show the copy again when it is reattached. A real item (holdReal) keeps
	-- its own visibility (e.g. an invisible physics root with a visible mesh under it).
	attachments.registerAttachmentChangeCallback(function(id, gripHand, attachment)
		if attachment ~= nil and attachment == self.held and not self.holdingReal then attachment:SetVisibility(true, true) end
	end)
	uevrUtils.registerLevelChangeCallback(function() self:reset() end)
	uevr.params.sdk.callbacks.on_script_reset(function() self:reset() end)
	return self
end

-- Each grabbable.new call: the object it returned and the options its code gave, so changed parameters can be laid over them again.
local registered = {}
local showInPanel -- defined with the dev panel code below

function M.new(options)
	options = options or {}
	local effective = applyParameters(options)
	local object = effective.hands ~= nil and newMultiHand(effective) or newSingle(effective)
	registered[#registered + 1] = {object = object, options = options}
	if grabbableConfigDev ~= nil then showInPanel() end
	return object
end

-- Lays the parameters over every grabbable again, after they changed.
local function reapplyParameters()
	for _, entry in ipairs(registered) do
		local effective = applyParameters(entry.options)
		local object = entry.object
		if object.byHand ~= nil then
			object.handoffDistance = getHandoffDistance(effective)
			for hand, instance in pairs(object.byHand) do
				applySettings(instance, readSettings(buildHandOptions(object, effective, hand), hand))
			end
		else
			applySettings(object, readSettings(effective, object.hand))
		end
	end
end

function Grabbable:setEnabled(value)
	self.enabled = value == true
	if self.enabled then return end
	-- palm pointing: clearPointing(self)
	clearRay(self)
	clearHeld(self, true)
	landFalling(self)
	if self.physics ~= nil then settleAllManaged() end
end

function Grabbable:isEnabled()
	return self.enabled
end

function Grabbable:getHeldMesh()
	return uevrUtils.getValid(self.copy)
end

function Grabbable:getHeldActor()
	return getLiveActor(self.heldActor)
end

function Grabbable:setToggleGrip(value)
	self.toggleGrip = value == true
end

function Grabbable:setRayEnabled(value)
	setRayEnabled(self, value)
end

function Grabbable:isHolding()
	return self.held ~= nil or self.gripLatched == true
end

function Grabbable:reset()
	-- palm pointing: clearPointing(self)
	-- Reset also runs on level change and script reset, when the beam's components go with the world.
	clearRay(self, true)
	clearHeld(self, false)
	landFalling(self)
	self.collectFrames, self.gripLatched, self.atCollect, self.interacting, self.claimTarget = nil, nil, nil, nil, nil
	self.claimComponent, self.claimIsTouch, self.claimIsRay = nil, nil, nil
end

------------------- Dev panel (developer mode only) -------------------
-- libs/config/grabbable_config_dev shows the first grabbable's effective values and reports each change; the change is saved to
-- grabbable_parameters.json here and laid over every grabbable. None of this runs in a release build (grabbableConfigDev stays nil).
local function handName(hand)
	return hand == Handed.Right and "right" or "left"
end

-- A haptic setting as the panel shows it; fallback gives the values shown while it is off.
local function hapticView(haptic, fallback)
	local on = type(haptic) == "table"
	local values = on and haptic or fallback
	return {enabled = on, duration = values.duration or 0.05, frequency = values.frequency or 1000, amplitude = values.amplitude or 1}
end

-- The grabbable's effective values (the code's options with the parameters laid over them), read from its live hands, in the
-- parameters file's layout.
local function getSettingsView(object)
	local list = object.list or {object}
	local first = list[1]
	local physicsSettings = first.physics or {}
	local lock = physicsSettings.lockRotation or {}
	local view = {
		toggleGrip = first.toggleGrip,
		claimPriority = first.claimPriority,
		heldPriority = first.heldPriority,
		handoffPriority = first.handoffPriority,
		handoffDistance = object.handoffDistance or 0,
		flightTime = first.flightTime,
		flightDistance = first.flightDistance or 0,
		minFlightTime = first.minFlightTime,
		arcHeight = first.arcHeight,
		catchFlightTime = first.catchFlightTime == nil and false or first.catchFlightTime,
		catchSpeed = first.catchSpeed,
		sampleHistory = first.sampleHistory,
		throwWindow = first.throwWindow,
		throwScale = first.throwScale,
		throwMinSpeed = first.throwMinSpeed,
		throwMaxSpeed = first.throwMaxSpeed,
		realPhysics = isRealPhysics(),
		gravity = first.gravity,
		maxFallDistance = first.maxFallDistance,
		floorNormalZ = first.floorNormalZ,
		physics = {linearDamping = physicsSettings.linearDamping or 0, angularDamping = physicsSettings.angularDamping or 0,
			lockRotation = {roll = lock.roll == true, pitch = lock.pitch == true, yaw = lock.yaw == true},
			settleMinTime = physicsSettings.settleMinTime or 0.5},
		keepDropScale = first.keepDropScale,
		dropRescaleTime = first.dropRescaleTime,
		dropRescaleEase = first.dropRescaleEase,
		dropRescaleDelay = first.dropRescaleDelay,
		collectFrames = first.collectFramesTotal,
		collectTimeout = first.collectTimeout,
		gripHide = first.gripHide or grip.Hide.Game,
		interactButton = first.interactButton or 0,
		collectButton = first.collectButton or 0,
		gripButton = {},
		arriveHaptic = hapticView(first.arriveHaptic, DEFAULT_ARRIVE_HAPTIC),
		collectHaptic = hapticView(first.collectHaptic, {duration = 0.05, amplitude = 1}),
		touch = {enabled = {left = false, right = false}, distance = first.touch.distance, flightTime = first.touch.flightTime},
		prompt = {enabled = {left = false, right = false}},
		dropWhenHandTaken = {left = false, right = false},
		ray = {maxDistance = first.ray.maxDistance, assistRadius = first.ray.assistRadius, holdTime = first.ray.holdTime,
			collisionChannel = first.ray.collisionChannel, traceComplex = first.ray.traceComplex,
			haptic = hapticView(first.ray.haptic, {duration = 0.02, amplitude = 0.2}), perHand = {}},
	}
	for _, instance in ipairs(list) do
		local name = handName(instance.hand)
		local ray = instance.ray
		view.touch.enabled[name] = instance.touch.enabled
		view.prompt.enabled[name] = instance.promptEnabled
		view.dropWhenHandTaken[name] = instance.dropWhenHandTaken
		view.gripButton[name] = instance.gripButton
		view.ray.perHand[name] = {
			enabled = ray.enabled,
			locationOffset = ray.locationOffset,
			rotationOffset = ray.rotationOffset,
			display = ray.display,
			beam = {color = ray.beam.color, targetColor = ray.beam.targetColor, useEmissive = ray.beam.useEmissive == true, onlyOnItem = ray.beam.onlyOnItem},
			reticule = {mesh = ray.reticule.mesh, material = ray.reticule.material or "", scale = ray.reticule.scale,
				targetScale = ray.reticule.targetScale, onlyOnItem = ray.reticule.onlyOnItem},
		}
	end
	return view
end


-- What the game's code supplies (it stays in code), for the panel's information lines.
local function getCodeInfo(entry)
	local options = entry.options
	local touch, ray = options.touch or {}, options.ray or {}
	local physicsMode = "the item mesh simulates"
	if options.setPhysics ~= nil then physicsMode = "the game's setPhysics" elseif options.physics ~= nil then physicsMode = "managed (options.physics)" end
	local collect = "Collect Button below"
	if options.collectCallback ~= nil then collect = "game callback (collectCallback); Collect Button unused" end
	return {
		touchContacts = "Contacts from: " .. (touch.getContacts ~= nil and "the game's hand collider (touch.getContacts)" or "sphere overlap"),
		prompt = "Interaction target: " .. (options.getInteractTarget ~= nil and "supplied by the game" or "none (no getInteractTarget)"),
		rayHighlight = "Item highlight: " .. (ray.highlight ~= nil and "supplied by the game" or "none"),
		rayDraw = "Drawn by the game's code (ray.draw): " .. (ray.draw ~= nil and "supplied" or "none"),
		physics = "Physics: " .. physicsMode,
		collect = "Collect by: " .. collect,
	}
end

function showInPanel()
	local entry = registered[1]
	if grabbableConfigDev == nil or entry == nil then return end
	grabbableConfigDev.setValues(getSettingsView(entry.object), getCodeInfo(entry))
end

local function describeActor(actor)
	actor = uevrUtils.getValid(actor)
	if actor == nil then return "-" end
	return actor:get_fname():to_string()
end

local function getHandStatus(instance)
	if not instance.enabled then return "disabled" end
	if instance.collectDeadline ~= nil then return "collecting: " .. describeActor(instance.heldActor) end
	if instance.flight ~= nil then return "flying in: " .. describeActor(instance.heldActor) end
	if instance.held ~= nil then return "holding: " .. describeActor(instance.heldActor) end
	if instance.ray.target ~= nil then return "ray on: " .. describeActor(instance.ray.target) end
	return "empty"
end

-- Live Status, a few times a second (the panel only changes a label when its text changes).
local STATUS_INTERVAL = 0.2
local statusElapsed = 0
local function updatePanelStatus(delta)
	statusElapsed = statusElapsed + delta
	if statusElapsed < STATUS_INTERVAL then return end
	statusElapsed = 0
	local entry = registered[1]
	if grabbableConfigDev == nil or entry == nil then return end
	for _, instance in ipairs(entry.object.list or {entry.object}) do
		grabbableConfigDev.setStatus(handName(instance.hand), getHandStatus(instance))
	end
	grabbableConfigDev.setEnabled(entry.object:isEnabled())
end

function M.init(isDeveloperMode)
	getParameters()
	if isDeveloperMode == nil and uevrUtils.getDeveloperMode() ~= nil then
		isDeveloperMode = uevrUtils.getDeveloperMode()
	end
	if not isDeveloperMode or grabbableConfigDev ~= nil then return end
	grabbableConfigDev = require("libs/config/grabbable_config_dev")
	grabbableConfigDev.init({
		-- A changed value: saved to grabbable_parameters.json and laid over every grabbable.
		onParameterChanged = function(key, value)
			paramManager:set(key, value, true)
			reapplyParameters()
		end,
		-- Reset To Code Values: the parameters are removed, so the code's options apply again.
		onReset = function()
			for key in pairs(paramManager:getAll()) do paramManager:set(key, nil, true) end
			reapplyParameters()
			showInPanel()
		end,
		-- Live only, not saved: the game's code decides when its grabbable is on.
		onSetEnabled = function(value)
			for _, entry in ipairs(registered) do entry.object:setEnabled(value) end
		end,
	})
	showInPanel()
	uevrUtils.registerPostEngineTickCallback(function(_, delta) updatePanelStatus(delta) end)
end

return M

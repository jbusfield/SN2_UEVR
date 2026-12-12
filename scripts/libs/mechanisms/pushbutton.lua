--[[
PushButton, a type of libs/mechanisms (see its Types section: "pushbutton"). libs/mechanisms loads this module and calls its
register; it is not required on its own.

A hand at a hand spot presses it once, with its User Toggle (pushUserToggle): its System Toggle (pushSystemToggle) is pressed for
the game and its Perform Action (pushAction, the adapter's pushButton.actions) runs. Reach Only lets go as the hand pulls back past
Reach and Pull Back Distance (pushReleaseMargin); Grip, Trigger or a face button let go with that press, which is hidden from the
game while it is the PushButton's. With Snap Hand To Hand Spot (pushSnapHand) off, the spot only measures how near the hand is.

Type (see libs/mechanisms' Types section)
    "pushbutton" (PushButton): one stage, Pressing ("press", the entry's ID), with no game state: its things are the
        entry's nearest within 5 meters of the camera that the adapter's pushButton.isAvailable allows. A hand at a hand spot
        (one for that hand, as for every type) presses it once, with its User Toggle: its System Toggle is pressed for the
        game and its Perform Action runs, and the engage pulse marks it. It is pressed again only after it is let go.
        Settings:
            contactDistance, spotComponent   as Button's (contactDistance default 8)
            pushUserToggle  M.PushUserToggle (labels M.PUSH_USER_TOGGLES): what the player does with the hand at the spot.
                            Reach (default): reaching it presses it, let go as the hand pulls back. Grip: a grip press
                            that starts within reach (as Engage With Grip), let go with the grip (Reach while
                            pushSystemToggle is a grip). Trigger, ButtonAX, ButtonBY: that hand's trigger, or its lower
                            (A on the right hand, X on the left) or upper (B, Y) face button, pressed within reach, let
                            go with the press. A press taken is hidden from the game and the mod's other input callbacks
                            until it is let go of.
            pushReleaseMargin   Reach's: cm past its Reach the hand moves before it counts pulled back, so it
                            can be pressed again (default M.PUSH_RELEASE_MARGIN)
            pushSystemToggle    its System Toggle, what each press tells the game: "none" (M.PUSH_SYSTEM_TOGGLE_NONE,
                            default), a button of M.BUTTONS by its id (tapped for a moment; a trigger fully), or an
                            entry of the adapter's pushButton.systemToggles. Saved by id; an old saved button index is
                            read as its button
            pushAction      an id of the adapter's pushButton.actions, run at each press (default "none")
            pushSnapHand    true: the hand is put on its hand spot while it presses; false (default): it stays where it
                            is, and the spot only measures its reach
            pushRelease     with pushSnapHand, when the hand lets go (M.PUSH_RELEASE_LET_GO, default, or an M.Release
                            value): LET_GO as its User Toggle says (Reach Only: pulled back; the others: the press let go
                            of); AfterTime, releaseAfter seconds after the press; GameFinishes, when the game finishes what
                            it was told (the adapter's isFinished, else the game busy with it and then no longer). With the
                            last two the hand stays on its spot until then; it is pressed again only after the hand leaves
            releaseAfter    AfterTime's seconds (default as Button's)

Game adapter (libs/mechanisms.setGameAdapter's adapter.pushButton)
    pushButton: optional game integration for the PushButton type:
        actions: list of {id, label, perform(actor)} (optional) - for pushAction, run at each press
        isAvailable: function(actor) -> boolean (optional) - it can be pressed now (asked of each of the entry's things
            within 5 meters of the camera, whatever the game shows)
        isAllowed: function() -> boolean (optional) - false keeps every PushButton from being pressed
        gripPriority: number (optional) - the Grip User Toggle's claim priority in libs/grip (default: the adapter's
            engageGripPriority)
        systemToggles: list of {id, label, perform(actor, location)} (optional) - more System Toggle choices, for what the
            game would do by itself (ids distinct from the buttons' and "none"); perform runs at each press, location: where
            the hand pressed it

Put on libs/mechanisms: PushUserToggle, PUSH_USER_TOGGLES, PUSH_SYSTEM_TOGGLE_NONE, PUSH_RELEASE_MARGIN, PUSH_RELEASE_LET_GO,
getPushButtonActions() -> list (the adapter's pushButton.actions, a PushButton's Perform Action choices), and
getPushButtonSystemToggles(userToggle) -> list (its System Toggle choices, {id, label}, for the config UI).
]]

local uevrUtils = require("libs/uevr_utils")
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
local getTypeSettings
---@type function
local getRuntime
---@type function
local findNearestAcceptedActor
---@type function
local adapterCall
---@type function
local getAdapter
---@type function
local isActive
---@type function
local isPaused
---@type function
local getActorState
local instances = {}
local HANDS, pickSetting = common.HANDS, common.pickSetting

local push = {
	-- The press each hand gives for a User Toggle other than Reach Only and Grip (made when first needed: the XInput globals).
	presses = nil,
	-- Each press as last read (before any is hidden), by User Toggle and hand, so a press counts only on its first frame.
	wasDown = {},
	hooked = false,
}
local TRIGGER_PRESSED = 128 -- a trigger at least this far down (of 255) is pressed
local DEFAULT_REACH = 8 -- cm

-- The answer of a function of the adapter's pushButton table, or nil when it has none.
function push.call(name, ...)
	return common.callTable(getAdapter(), "pushButton", name, ...)
end

-- The adapter's PushButton actions ({id, label, perform(actor)}), run at each press (pushAction). Put on libs/mechanisms by register.
function push.getActions()
	local adapter = getAdapter()
	return adapter and adapter.pushButton and adapter.pushButton.actions or {}
end

-- The adapter's PushButton System Toggle entries ({id, label, perform(actor, location)}).
function push.getAdapterToggles()
	local adapter = getAdapter()
	return adapter and adapter.pushButton and adapter.pushButton.systemToggles or {}
end

-- Its System Toggle choices ({id, label}), for the config UI: libs/mechanisms' (None and the buttons; not the bumpers while
-- userToggle is Grip: libs/grip would clear the grip pressed for the game), then the adapter's pushButton.systemToggles. Put on
-- libs/mechanisms by register.
function push.getSystemToggles(userToggle)
	local list = {}
	local grip = tonumber(userToggle) == mechanisms.PushUserToggle.Grip
	for _, entry in ipairs(mechanisms.getSystemToggleBase()) do
		if not grip or not mechanisms.isGripToggle(entry.id) then list[#list + 1] = {id = entry.id, label = entry.label} end
	end
	for _, entry in ipairs(push.getAdapterToggles()) do list[#list + 1] = {id = entry.id, label = entry.label} end
	return list
end

-- The press a hand gives for a User Toggle: {trigger = its XInput field} or {button = its XInput bit}; nil for Reach Only and Grip.
-- The left hand's face buttons are X (lower) and Y (upper), the right's A and B (UEVR's mapping).
function push.getPress(toggle, hand)
	if push.presses == nil then
		push.presses = {
			[mechanisms.PushUserToggle.Trigger] = {[Handed.Left] = {trigger = "bLeftTrigger"}, [Handed.Right] = {trigger = "bRightTrigger"}},
			[mechanisms.PushUserToggle.ButtonAX] = {[Handed.Left] = {button = XINPUT_GAMEPAD_X}, [Handed.Right] = {button = XINPUT_GAMEPAD_A}},
			[mechanisms.PushUserToggle.ButtonBY] = {[Handed.Left] = {button = XINPUT_GAMEPAD_Y}, [Handed.Right] = {button = XINPUT_GAMEPAD_B}},
		}
	end
	local byHand = push.presses[toggle]
	return byHand ~= nil and byHand[hand] or nil
end

function push.isDown(state, press)
	if press.trigger ~= nil then return (tonumber(state.Gamepad[press.trigger]) or 0) >= TRIGGER_PRESSED end
	return uevrUtils.isButtonPressed(state, press.button)
end

function push.hide(state, press)
	if press.trigger ~= nil then
		state.Gamepad[press.trigger] = 0
	else
		uevrUtils.unpressButton(state, press.button)
	end
end

-- Pre-input, so neither the game nor the mod's other input callbacks see a press a PushButton takes. A trigger or face button User
-- Toggle press that starts with the hand within reach of a spot (pressInReach, as the last tick left it) is the PushButton's (one
-- PushButton's) until it is let go of. Every press is read as the player gives it, before any is hidden.
function push.onInput(_, userIndex, state)
	if not isActive() or userIndex ~= 0 or state == nil or state.Gamepad == nil then return end
	local userToggle = mechanisms.PushUserToggle
	local down, started = {}, {}
	for toggle = userToggle.Trigger, userToggle.ButtonBY do
		local was = push.wasDown[toggle] or {}
		push.wasDown[toggle] = was
		down[toggle], started[toggle] = {}, {}
		for _, hand in ipairs(HANDS) do
			local isDown = push.isDown(state, push.getPress(toggle, hand))
			down[toggle][hand], started[toggle][hand] = isDown, isDown and not was[hand]
			was[hand] = isDown
		end
	end
	for _, self in ipairs(instances) do
		if self.typeName == "pushbutton" then
			for _, hand in ipairs(HANDS) do
				local owned = self.pressOwned[hand]
				if owned ~= nil then
					if down[owned][hand] then push.hide(state, push.getPress(owned, hand)) else self.pressOwned[hand] = nil end
				else
					local toggle = self.pressInput
					if toggle ~= nil and self.enabled and self.pressInReach[hand] and started[toggle][hand] then
						started[toggle][hand] = false
						self.pressOwned[hand], self.pressStarted[hand] = toggle, true
						push.hide(state, push.getPress(toggle, hand))
					end
				end
			end
		end
	end
end
push.onInput = uevrUtils.profiler:wrap("MECHANISMS: push.onInput", push.onInput)


-- Registered with the first PushButton, so a project with none registers nothing.
function push.hook()
	if push.hooked then return end
	push.hooked = true
	uevrUtils.registerOnPreInputGetStateCallback(push.onInput)
end

-- A press of the thing: its System Toggle tells the game (a button tapped for TAP_DURATION, or the adapter's entry run with where the
-- hand pressed it) and its Perform Action runs. Neither with Disable Mechanisms on.
function push.press(self, actor)
	if actor == nil or isPaused() then return end
	local toggle = common.toSystemToggleId(getActorSetting(self.entryID, actor, "pushSystemToggle"))
	local button = common.buttonIndexOf(toggle)
	if button ~= nil then
		common.tapButton(self, button)
	elseif toggle ~= "none" then
		for _, entry in ipairs(push.getAdapterToggles()) do
			if entry.id == toggle then
				if type(entry.perform) == "function" then entry.perform(actor, self.engagementPoint) end
				break
			end
		end
	end
	local actionID = getActorSetting(self.entryID, actor, "pushAction")
	for _, action in ipairs(push.getActions()) do
		if action.id == actionID then
			action.perform(actor)
			break
		end
	end
end

-- Pressing's things: the entry's nearest within 5 meters of the camera that the adapter's pushButton.isAvailable allows, whatever
-- the game shows; with more than one, the one whose hand spot a hand reaches (Mechanism:getReachedCandidate).
function push.find(stage, isIncluded)
	return common.findStageActor(findNearestAcceptedActor, stage, function(candidate)
		if isIncluded ~= nil and not isIncluded(candidate) then return false end
		return push.call("isAvailable", candidate) ~= false
	end)
end

-- Pressing: a hand at a hand spot presses it once as it engages (push.press); how it engages and lets go is its User Toggle (see
-- push.runtime). Latched, so contact is measured while engaged too: Reach Only holds on until the hand pulls back.
function push.build(stage)
	push.hook()
	local adapter = getAdapter()
	local facts = adapter ~= nil and adapter.pushButton or nil
	-- Release: When The Game Finishes (pushRelease, with Snap Hand To Hand Spot).
	local finishWatch = common.newFinishWatch(adapterCall, getActorState, mechanisms.State.Busy)
	return {
		kind = "contact",
		driver = {
			onEngage = function(actor)
				finishWatch.reset()
				push.press(stage.mechanism, actor)
			end,
			-- The hand then has to leave before it is pressed again.
			isDone = function(actor)
				if getRuntime(stage.mechanism, actor).release ~= mechanisms.Release.GameFinishes then return false end
				return finishWatch.isDone(actor), true
			end,
		},
		hands = 1,
		keepHands = 1,
		releaseGrace = 0,
		latchContact = true,
		engageGripPriority = type(facts) == "table" and tonumber(facts.gripPriority) or nil,
		isAllowed = function() return adapterCall("isAllowed") ~= false and push.call("isAllowed") ~= false end,
	}
end

-- Its settings as they apply to a thing (def.runtime, see libs/mechanisms' getRuntime): its own Reach default. Reach Only holds on
-- until the hand pulls back (Pull Back Distance past Reach); Grip while the grip press is held; a trigger or face button while that
-- press is held (pressInput: see libs/mechanisms' evaluateHands). Grip is Reach Only while the System Toggle is a grip: libs/grip
-- would clear the grip pressed for the game.
function push.runtime(self, runtime, override, entry)
	local userToggle = mechanisms.PushUserToggle
	local _, defaults = getTypeSettings(self.typeName)
	local mode, engageGrip = nil, false
	runtime.contactDistance = tonumber(pickSetting(override, entry, "contactDistance")) or defaults.contactDistance
	local toggle = tonumber(pickSetting(override, entry, "pushUserToggle")) or userToggle.Reach
	if toggle == userToggle.Grip and mechanisms.isGripToggle(common.toSystemToggleId(pickSetting(override, entry, "pushSystemToggle"))) then
		toggle = userToggle.Reach
	end
	if toggle == userToggle.Grip then
		engageGrip, mode = self.gripName == nil, mechanisms.Release.GripReleased
	elseif toggle == userToggle.Trigger or toggle == userToggle.ButtonAX or toggle == userToggle.ButtonBY then
		runtime.pressInput = toggle
	else
		mode = mechanisms.Release.PullBack
		runtime.holdMargin = tonumber(pickSetting(override, entry, "pushReleaseMargin")) or defaults.pushReleaseMargin
	end
	-- Snap Hand To Hand Spot off: its hand spots only measure reach (push.leavesHands).
	runtime.leaveHands = pickSetting(override, entry, "pushSnapHand") ~= true
	-- Release (with Snap Hand To Hand Spot): a set time or the game finishing holds the hand on its spot until then, whatever its User
	-- Toggle would let go at (latched: the stage's latchContact, and pressLatched for a press).
	local releaseMode = tonumber(pickSetting(override, entry, "pushRelease"))
	if not runtime.leaveHands and (releaseMode == mechanisms.Release.AfterTime or releaseMode == mechanisms.Release.GameFinishes) then
		mode = releaseMode
		runtime.holdMargin = nil
		runtime.pressLatched = runtime.pressInput ~= nil
	end
	return mode, engageGrip
end

-- Snap Hand To Hand Spot off: no hand is put on its hand spots (def.leavesHands).
function push.leavesHands(self)
	local actor = uevrUtils.getValid(self.actor)
	return actor == nil or getRuntime(self, actor).leaveHands == true
end

-- Called once by libs/mechanisms as it loads: keeps its internals, puts PushButton's public values and functions on it, and defines
-- the type.
function M.register(m, ctx)
	mechanisms = m
	defineType, getActorSetting, getTypeSettings, getRuntime = ctx.defineType, ctx.getActorSetting, ctx.getTypeSettings, ctx.getRuntime
	findNearestAcceptedActor, adapterCall = ctx.findNearestAcceptedActor, ctx.adapterCall
	getAdapter, isActive, isPaused, getActorState = ctx.getAdapter, ctx.isActive, ctx.isPaused, ctx.getActorState
	instances = ctx.instances

	-- PushButton's User Toggle (pushUserToggle): what the player does at a hand spot, with the hand that reaches it, to press it. Saved
	-- by index: new ones go at the end. PUSH_USER_TOGGLES are their labels, in the same order.
	m.PushUserToggle = {Reach = 1, Grip = 2, Trigger = 3, ButtonAX = 4, ButtonBY = 5}
	m.PUSH_USER_TOGGLES = {"Reach Only", "Grip", "Trigger", "Button A/X", "Button B/Y"}
	-- PushButton's System Toggle (pushSystemToggle) for none: an id of getPushButtonSystemToggles' entries (saved by id; an old saved
	-- button index is read as its button).
	m.PUSH_SYSTEM_TOGGLE_NONE = "none"
	-- The default of a PushButton's pushReleaseMargin: cm past its Reach the hand may drift before Reach Only counts it pulled back
	-- (Button's: HOLD_NEAR_MARGIN), so it can be pressed again a short move back.
	m.PUSH_RELEASE_MARGIN = 2
	-- PushButton's Release (pushRelease) as its User Toggle lets go: the default; else an M.Release value (AfterTime, GameFinishes).
	m.PUSH_RELEASE_LET_GO = 0
	m.getPushButtonActions = push.getActions
	m.getPushButtonSystemToggles = push.getSystemToggles

	defineType("pushbutton", {
		label = "PushButton",
		runtime = push.runtime,
		leavesHands = push.leavesHands,
		editorTestTarget = true,
		editorSpots = true,
		settingKeys = {"contactDistance", "spotComponent", "pushUserToggle", "pushSystemToggle", "pushAction", "pushSnapHand",
			"pushReleaseMargin", "pushRelease", "releaseAfter"},
		settingDefaults = {contactDistance = DEFAULT_REACH, spotComponent = "", pushUserToggle = m.PushUserToggle.Reach,
			pushSystemToggle = m.PUSH_SYSTEM_TOGGLE_NONE, pushAction = "none", pushSnapHand = false,
			pushReleaseMargin = m.PUSH_RELEASE_MARGIN, pushRelease = m.PUSH_RELEASE_LET_GO, releaseAfter = m.ENTRY_DEFAULTS.releaseAfter},
		stages = {
			{name = "press", label = "Pressing", find = push.find, build = push.build},
		},
	})
end

return M

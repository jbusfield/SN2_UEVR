local uevrUtils = require('libs/uevr_utils')
local controllers = require('libs/controllers')
local configui = require("libs/configui")
local reticule = require("libs/reticule")
local hands = require('libs/hands')
local attachments = require('libs/attachments')
local input = require('libs/input')
local pawnModule = require('libs/pawn')
local animation = require('libs/animation')
local montage = require('libs/montage')
local interaction = require('libs/interaction')
local ui = require('libs/ui')
local remap = require('libs/remap')
local ik = require('libs/ik')
local mathLib = require('libs/core/math_lib')
local gestures = require('libs/gestures')
local collision = require('libs/collision')
local plugin = require('libs/core/plugin')
local grip = require('libs/grip')
local grabbable = require('libs/grabbable')
local mouse = require('libs/mouse')
local interactions = require('helpers/interactions')
local mechanisms = require('libs/mechanisms')
-- Physical Driving 2: the TadPole's yoke as a libs/mechanisms Steering entry (its game side: helpers/tadpole)
local tadpole = require('helpers/tadpole')
local GRIP_PRIORITY = require('helpers/grip_priority')
local vrCursor = require('helpers/vr_cursor')

local tutorial = require('libs/tutorial')
local t = tutorial.new({ imageSize = 1300, openKey = "F4" })
t:forceInteractionAtStartup(true)
t:showOnce()          

--local debugModule = require("libs/uevr_debug")

--uevrUtils.setLogLevel(LogLevel.Debug)
--attachments.setLogLevel(LogLevel.Debug)
--animation.setLogLevel(LogLevel.Debug)

--uevrUtils.setDeveloperMode(true)
-- hands.enableConfigurationTool()
-- uevrUtils.profiler:toggle(true)
-- register_key_bind("F1", function()
--     print("F1 pressed")
--     uevrUtils.profiler:report("alpha")
-- end)

ui.init()
montage.init()
interaction.init()
attachments.init()
attachments.setGripUpdateTimeout(400)
reticule.init()
pawnModule.init()
remap.init()
input.init()
ik.init()
collision.init()
grabbable.init()
hands.setAutoCreateHands(false)
mechanisms.setGameAdapter(tadpole.getGameAdapter())

USN2Statics = uevrUtils.find_default_instance("Class /Script/Subnautica2.SN2Statics")

local status = {}
uevrUtils.setHandedness(Handed.Right)

local HandsType = {
	None = 0,
	Forearms = 1,
	IKArms = 2,
	-- None = 1,
	-- Forearms = 2,
	-- IKArms = 3,
}

-- Fix for hidden arms
local versionTxt = "v1.1.1"
local title = "Subnautica 2, First Person Mod " .. versionTxt
local configDefinition = {
	{
		panelLabel = "Subnautica 2 Config",
		saveFile = "subnautica_2_config",
		layout = spliceableInlineArray
		{
			{ widgetType = "text", id = "title", label = title },
			{ widgetType = "indent", width = 20 }, { widgetType = "text", label = "Control" }, { widgetType = "begin_rect", },
                -- {
                --     widgetType = "combo",
                --     id = "handedness_type",
                --     label = "Handedness",
                --     selections = {"Left", "Right"},
                --     initialValue = 2,
				-- 	isHidden = true,
                -- },
                {
                    widgetType = "combo",
                    id = "hands_type",
                    label = "Hands Type",
                    --selections = {"None", "Forearms", "IK Arms"},
                    selections = {"Forearms", "IK Arms"},
                    initialValue = 1,
                },
				{
					widgetType = "checkbox",
					id = "use_controller_mouse",
					label = "Controller Based Mouse Movement in Menus",
					initialValue = true
				},
                -- {
				-- 	widgetType = "checkbox",
				-- 	id = "enable_fog",
				-- 	label = "Enable Fog",
				-- 	initialValue = true
				-- },
                {
					widgetType = "checkbox",
					id = "physical_interaction",
					label = "Physical Interaction",
					initialValue = false
				},
				{ widgetType = "begin_group", id = "physical_interaction_info_group", isHidden = true },
				{ widgetType = "indent", width = 20 }, { widgetType = "text", label = "How to use" }, { widgetType = "begin_rect", },
                { widgetType = "indent", width = 10 },
				{ widgetType = "text", wrapped = true, label = "Grab objects: Grip left or right while your hand is in contact with the object", },
				{ widgetType = "text", wrapped = true, label = "Put object in inventory: Reach hand up to ear while gripping object and then release grip", },
				{ widgetType = "text", wrapped = true, label = "Open Inventory: Grip with empty hand near ear", },
				{ widgetType = "text", wrapped = true, label = "Swim up/down: Grips do not affect movement up/down in this mode. Use Right Stick forward/back", },
				{ widgetType = "text", wrapped = true, label = "Open Lockers/Storage: Grip with hand on locker/storage", },
				{ widgetType = "text", wrapped = true, label = "Small Storage: Trigger with hand on storage", },
				{ widgetType = "text", wrapped = true, label = "Press Buttons/Interactables: Trigger with hand on button/interactable", },
				{ widgetType = "text", wrapped = true, label = "Break Large Resources: Swing and hit the resource with your MultiTool activated (or with your hand for resources that don't require MultiTool)", },
				{ widgetType = "text", wrapped = true, label = "Frighten Predator: Swing and hit the predator with your MultiTool activated", },
                { widgetType = "unindent", width = 10 },
            	{ widgetType = "end_rect", additionalSize = 12, rounding = 5 }, { widgetType = "unindent", width = 20 },
				{ widgetType = "new_line" },
				{ widgetType = "end_group", },
				{
					widgetType = "checkbox",
					id = "physical_driving_2",
					label = "Physical Driving",
					initialValue = false
				},
				{ widgetType = "indent", width = 20 },
				{
					widgetType = "text",
					id = "physical_driving_2_info",
					wrapped = true,
					hidden = true,
					label = "   In the TadPole, grip a yoke handle to take hold (one hand or both) and hold the grip. Roll the yoke to turn, tilt it to pitch.",
				},
				{ widgetType = "unindent", width = 20 },
 			{ widgetType = "end_rect", additionalSize = 12, rounding = 5 }, { widgetType = "unindent", width = 20 },
			{ widgetType = "new_line" },
			{ widgetType = "indent", width = 20 }, { widgetType = "text", label = "UI" }, { widgetType = "begin_rect", },
				{
					widgetType = "checkbox",
					id = "hide_hover_widget",
					label = "Hide Hover Overlays",
					initialValue = false
				},
				expandArray(ui.getConfigurationWidgets, {{id="uevr_ui_reduceMotionSickness",isHidden=true}}),
			{ widgetType = "end_rect", additionalSize = 12, rounding = 5 }, { widgetType = "unindent", width = 20 },
			{ widgetType = "new_line" },
			-- { widgetType = "indent", width = 20 }, { widgetType = "text", label = "Overlay" }, { widgetType = "begin_rect", },
            --     {
            --         widgetType = "drag_float2",
            --         id = "overlay_scale",
            --         label = "Scale",
            --         speed = .01,
            --         range = {0.01, 2},
            --         initialValue = {1, 1}
            --     },
            -- { widgetType = "end_rect", additionalSize = 12, rounding = 5 }, { widgetType = "unindent", width = 20 },
			-- { widgetType = "new_line" },
			{ widgetType = "indent", width = 20 }, { widgetType = "text", label = "Input" }, { widgetType = "begin_rect", },
				expandArray(input.getConfigurationWidgets, {{id="uevr_input_config_pawnRotationMode",isHidden=true}}),
			{ widgetType = "end_rect", additionalSize = 12, rounding = 5 }, { widgetType = "unindent", width = 20 },
			{ widgetType = "new_line" },
			{ widgetType = "indent", width = 20 }, { widgetType = "text", label = "Reticule" }, { widgetType = "begin_rect", },
				expandArray(reticule.getConfigurationWidgets,{{id="uevr_reticule_eye_dominance",isHidden=true},{id="uevr_reticule_eye_dominance_offset",isHidden=true}}),
			{ widgetType = "end_rect", additionalSize = 12, rounding = 5 }, { widgetType = "unindent", width = 20 },
			{ widgetType = "new_line" },
			{
				widgetType = "tree_node",
				id = "advanced_settings",
				initialOpen = false,
				label = "Advanced"
			},
				-- {
				-- 	widgetType = "checkbox",
				-- 	id = "leviathans_ignore_player",
				-- 	label = "Leviathans Ignore Player",
				-- 	initialValue = false
				-- },
				-- { widgetType = "indent", width = 20 },
				-- {
				-- 	widgetType = "text",
				-- 	id = "leviathans_ignore_player_info",
				-- 	wrapped = true,
				-- 	label = "Collector and Void leviathans will not target you or your TadPole. This uses the game's own Cheat.UnlimitedHealth tag, which other game systems may also respond to.",
				-- },
				-- { widgetType = "unindent", width = 20 },
                {
					widgetType = "checkbox",
					id = "disable_reflections",
					label = "Disable Reflections",
					initialValue = false
				},
				{ widgetType = "indent", width = 20 },
				{
					widgetType = "text",
					id = "disable_reflections_info",
					wrapped = true,
					label = "Disabling reflections can fix small mismatches between the right and left eyes that can annoy some users. Disabling reflections however, can have a small FPS penalty.",
				},
				{ widgetType = "unindent", width = 20 },
                {
					widgetType = "checkbox",
					id = "disable_post_process_materials",
					label = "Disable Post Process Materials",
					initialValue = true
				},
				{ widgetType = "indent", width = 20 },
				{
					widgetType = "text",
					id = "disable_post_process_materials_info",
					wrapped = true,
					label = "Disabling post process materials can boost FPS.",
				},
				{ widgetType = "unindent", width = 20 },
			{ widgetType = "tree_pop" }

		}
	}
}
-- local options = {
-- 	{label = "Default", shape=ui.ShapeEnum.Flat, headLockedUISize = 2.0, headLockedUIPosition = {X=0, Y=0, Z=2.0}},
-- 	{label = "Helmet", shape=ui.ShapeEnum.Cylinder, headLockedUISize = 0.53, headLockedUIPosition = {X=-0.02, Y=-0.07, Z=0.34}}
-- }
-- ui.setHeadLockedUIOptions(options)

-- register_key_bind("F2", function()
-- 	plugin.showDebug = true
-- 	local loc = controllers.getControllerLocation(Handed.Right)
-- 	local dir = controllers.getControllerDirection(Handed.Right)
-- 	local endLoc = loc + (dir * 500)
-- 	if loc ~= nil then
-- 		--plugin.executeFunction(kismet_system_library, "LineTraceSingle", uevrUtils.get_world(), {X=loc.X,Y=loc.Y,Z=loc.Z}, {X=endLoc.X,Y=endLoc.Y,Z=endLoc.Z}, 0, false, {pawn}, 0, {}, true, {R=0,G=0,B=0,A=0}, {R=0,G=0,B=0,A=0}, 0, onLineTraceSingleComplete)
-- 		--plugin.executeFunction(kismet_system_library, "LineTraceMulti", uevrUtils.get_world(), {X=loc.X,Y=loc.Y,Z=loc.Z}, {X=endLoc.X,Y=endLoc.Y,Z=endLoc.Z}, 0, false, {pawn}, 0, {}, true, {R=0,G=0,B=0,A=0}, {R=0,G=0,B=0,A=0}, 0, onLineTraceMultiComplete)
-- 		local result = plugin.executeFunction(kismet_system_library, "LineTraceMulti", uevrUtils.get_world(), loc, endLoc, 19, false, {pawn}, 0, {}, true, zero_color, zero_color, 0)
-- 	end
-- 	plugin.showDebug = false
-- end)

local function cleanup()
    status = {}
end


local function regenerateHands(value)
    hands.setAutoCreateHands(value == HandsType.Forearms)
    ik.setAutoCreateArms(value == HandsType.IKArms)

    hands.destroyHands()
    ik.destroyAll()
end

local function hideScubaMask()
	local scubaMaskComponent = uevrUtils.getValid(pawn, {"ScubaMaskSections"})
	if scubaMaskComponent ~= nil then
		local children = scubaMaskComponent.AttachChildren
		if children ~= nil then
			for i, child in ipairs(children) do
				child:SetHiddenInGame(true)
			end
		end
	end
end

ik.registerOnDestroyCallback(function(ikInstance)
	collision.destroy("right_hand")
	--detach attachments first so they dont get "lost" when hands are destroyed
	attachments.detachGripAttachments(Handed.Right)
	attachments.detachGripAttachments(Handed.Left)
end)

hands.registerOnDestroyCallback(function()
	--detach attachments first so they dont get "lost" when hands are destroyed
	attachments.detachGripAttachments(Handed.Right)
	attachments.detachGripAttachments(Handed.Left)
end)

-- Non-LOD mats fade near the camera; copy the *_LOD slots onto the primary ones.
-- Hands: slot1 is LOD. Body: slots 2/3 are LOD twins of 0/1.
local function useLodMats(component)
	if component:GetNumMaterials() >= 4 then
		component:SetMaterial(0, component:GetMaterial(2))
		component:SetMaterial(1, component:GetMaterial(3))
	else
		component:SetMaterial(0, component:GetMaterial(1))
	end
end

hands.onCreatedCallback(function(hand, component, name)
	useLodMats(component)
end)

ik.registerOnMeshCreatedCallback(function(meshComponentList, ikInstance)
	for _, meshComponent in ipairs(meshComponentList or {}) do
		useLodMats(meshComponent)
	end
end)

function getCustomIKComponent(rigID)
	local path = "Pawn"
	if status.currentVehicle == "TadPole" then
		path = "Pawn.Pilot"
	end
    return {{descriptor = path .. ".Body"}, {descriptor = path .. ".Hands", animation = "Arms", optional = true}}
end

-- Prevents the animation that moves the weapon away from the skeletal root
local function disableCopyPoseDriver(weaponMesh)
	local animInstance = uevrUtils.getValid(weaponMesh, {"AnimScriptInstance"})
	if animInstance == nil then return end
	if animInstance.SetMeshDriver ~= nil then
		animInstance:SetMeshDriver(nil)
	end
	if animInstance.ValidSourceMesh ~= nil then
		animInstance.ValidSourceMesh = false
	end
end

local function getWeaponMesh()
	local weaponMesh = nil

	local equippedItemsComponent = uevrUtils.getValid(pawn, {"EquippedItemsComponent"})
	if equippedItemsComponent ~= nil then
		local equippedWeapon = equippedItemsComponent:GetEquippedTool()
		--print("Equipped weapon:", equippedWeapon:get_full_name())
		if equippedWeapon ~= nil then
			weaponMesh = equippedWeapon.EquippedMesh
			if weaponMesh == nil then
				weaponMesh = equippedWeapon.RootComponent
			end
		-- else
		-- 	equippedWeapon = equippedItemsComponent:GetEquippableInSlot(uevrUtils.tagFromString("RightItemSocket"));
		-- 	print("Equipped weapon in right item socket:", equippedWeapon)
		-- 	if equippedWeapon ~= nil then
		-- 		weaponMesh = equippedWeapon.EquippedMesh
		-- 	end
		end
	end

    return weaponMesh
end

-- IK solvers that end at each wrist (ik_parameters.json)
local IK_RIGHT_ARM_SOLVER = "ef80f4a6-9402-43eb-95f7-006392f0b54d"
local IK_LEFT_ARM_SOLVER = "9a1df719-d1ef-4990-8b4b-ace6269d476a"

-- The Wakemaker is one skeletal mesh (SKM_Wakemaker) with a unit for each forearm: wakemaker_l/forearmGrip_l under lowerarm_l with
-- grip_l (handle, trigger, battery_l and exhaust sockets) under Root, and the same with _r. In the game it copies the body's pose so
-- each half follows its arm. Here that copy is off (disableCopyPoseDriver) and the mesh is a rigid ref pose on the right hand.
-- Following the VR arms' pose instead (SetLeaderPoseComponent on the hand mesh) doesn't work: the hand meshes never pose grip_l and
-- grip_r, so the handles stay at Root (measured 2026-12-11). So, as for two weapons in DI2_UEVR, the left hand gets its own copy of
-- the mesh: the original shows only the right half and the copy only the left half (each hides the other half's bones on attach).
-- The copy is a component of the Wakemaker actor, so it shares the original's attachment ID (BP_Wakemaker_C_SKM_Wakemaker) and its
-- offsets, which reach the left hand through the left-hand offsets. Set that entry's Left Hand Mirror to Symmetric X: the halves
-- mirror across the mesh's X axis, and the hand bones are mirrored the same way, so the left half lands as the mirror image of the
-- right one.
-- The left battery and exhaust effects sit on the original at left sockets. While the copy exists they are moved to it at the same
-- socket, and they are put back before it is destroyed.
local WAKEMAKER_LEFT_BONES = {"wakemaker_l", "forearmGrip_l", "grip_l"}
local WAKEMAKER_RIGHT_BONES = {"wakemaker_r", "forearmGrip_r", "grip_r"}
local WAKEMAKER_LEFT_SOCKETS = {battery_l = true, VFX_ExhaustL = true, VFX_ReverseExhaustL = true}
local WAKEMAKER_BATTERY_SOCKET = "battery_l"
-- source: the original mesh; mesh: its copy; moved: {component, socket} moved from source to the copy; childCount: source's
-- child count at the last move, so the children are only scanned when it changes; failedAddress: source a copy couldn't be made for
local wakemakerLeft = {source = nil, mesh = nil, moved = {}, childCount = nil, failedAddress = nil}

local function hideBones(mesh, boneNames)
	for _, boneName in ipairs(boneNames) do
		mesh:HideBoneByName(uevrUtils.fname_from_string(boneName), 0)
	end
end

local function isWakemakerLeftCopy(component)
	local copy = wakemakerLeft.mesh
	return component ~= nil and copy ~= nil and component:get_address() == copy:get_address()
end

-- Moves left-socket children (battery, and exhaust effects, which the game attaches again when it reuses them) from the original
-- to the copy.
local function moveWakemakerLeftChildren()
	local source, copy = uevrUtils.getValid(wakemakerLeft.source), uevrUtils.getValid(wakemakerLeft.mesh)
	if source == nil or copy == nil then return end
	local childCount = source:GetNumChildrenComponents()
	if childCount == wakemakerLeft.childCount then return end
	local toMove = {}
	for i = 0, (childCount or 0) - 1 do
		local child = source:GetChildComponent(i)
		if child ~= nil and child.AttachSocketName ~= nil and WAKEMAKER_LEFT_SOCKETS[child.AttachSocketName:to_string()] == true then
			table.insert(toMove, child)
		end
	end
	for _, child in ipairs(toMove) do
		local socket = child.AttachSocketName
		child:K2_AttachTo(copy, socket, 0, false)
		-- The original hides its left battery along with its left half (attachment initialized callback)
		if socket:to_string() == WAKEMAKER_BATTERY_SOCKET then child:SetHiddenInGame(false) end
		table.insert(wakemakerLeft.moved, {component = child, socket = socket})
	end
	wakemakerLeft.childCount = source:GetNumChildrenComponents()
end

local function restoreWakemakerLeftChildren()
	local source, copy = uevrUtils.getValid(wakemakerLeft.source), uevrUtils.getValid(wakemakerLeft.mesh)
	if source ~= nil and copy ~= nil then
		for _, moved in ipairs(wakemakerLeft.moved) do
			local child = uevrUtils.getValid(moved.component)
			local parent = child ~= nil and child.AttachParent or nil
			if child ~= nil and parent ~= nil and parent:get_address() == copy:get_address() then
				child:K2_AttachTo(source, moved.socket, 0, false)
				if moved.socket:to_string() == WAKEMAKER_BATTERY_SOCKET then child:SetHiddenInGame(true) end
			end
		end
	end
	wakemakerLeft.moved = {}
end

local function destroyWakemakerLeft()
	restoreWakemakerLeftChildren()
	if uevrUtils.getValid(wakemakerLeft.mesh) ~= nil then
		uevrUtils.destroyComponent(wakemakerLeft.mesh, false, false)
	end
	wakemakerLeft.source, wakemakerLeft.mesh, wakemakerLeft.childCount = nil, nil, nil
end

-- The game can swap the original's materials (e.g. energy state); keep the copy's the same.
local function syncWakemakerLeftMaterials(source, copy)
	for i = 0, source:GetNumMaterials() - 1 do
		local material = source:GetMaterial(i)
		local current = copy:GetMaterial(i)
		if material ~= nil and (current == nil or current:get_address() ~= material:get_address()) then
			copy:SetMaterial(i, material)
		end
	end
end

-- The left-hand copy for the equipped tool's mesh, made when the Wakemaker is drawn and destroyed when it isn't held. nil otherwise.
local function getWakemakerLeft(weaponMesh)
	local isWakemaker = weaponMesh ~= nil and weaponMesh.SkeletalMesh ~= nil and string.find(weaponMesh:get_full_name(), "BP_Wakemaker", 1, true) ~= nil
	if not isWakemaker then
		if wakemakerLeft.source ~= nil then destroyWakemakerLeft() end
		return nil
	end
	local address = weaponMesh:get_address()
	local copy = uevrUtils.getValid(wakemakerLeft.mesh)
	if copy ~= nil and wakemakerLeft.source ~= nil and wakemakerLeft.source:get_address() == address then
		syncWakemakerLeftMaterials(weaponMesh, copy)
		return copy
	end
	destroyWakemakerLeft()
	if wakemakerLeft.failedAddress == address then return nil end
	copy = uevrUtils.createSkeletalMeshComponent(weaponMesh.SkeletalMesh, {parent = weaponMesh:GetOwner()})
	if copy == nil then
		wakemakerLeft.failedAddress = address
		uevr.params.functions.log_warn("[SN2] Could not create the Wakemaker's left-hand mesh")
		return nil
	end
	uevrUtils.copyMaterials(weaponMesh, copy)
	copy:SetCastShadow(weaponMesh.CastShadow)
	wakemakerLeft.source, wakemakerLeft.mesh, wakemakerLeft.failedAddress = weaponMesh, copy, nil
	return copy
end

-- Each tick while the copy exists: follow the original's visibility (the game hides the tool, e.g. on holster) and take its left
-- children when new ones are attached.
uevr.sdk.callbacks.on_pre_engine_tick(function()
	if wakemakerLeft.mesh == nil then return end
	local source, copy = uevrUtils.getValid(wakemakerLeft.source), uevrUtils.getValid(wakemakerLeft.mesh)
	if source == nil or copy == nil then return end
	local visible = source:IsVisible()
	if copy:IsVisible() ~= visible then copy:SetVisibility(visible, false) end
	local hidden = source.bHiddenInGame
	if copy.bHiddenInGame ~= hidden then copy:SetHiddenInGame(hidden, false) end
	moveWakemakerLeftChildren()
end)

local defaultAttachOptions = {
	detachFromOriginOnGrip = false,
	maintainWorldPositionOnDetachFromOrigin = true,
	detachFromParentOnRelease = true,
	maintainWorldPositionOnDetachFromParent = true,
	reattachToOriginOnRelease = true,
	restoreTransformToOriginOnReattach = true,
	useZeroTransformOnReattach = false,
	allowChildVisibilityHandling = false,
	allowChildHiddenInGameHandling = false,
	allowRenderInMainPassHandling = false,
    useCurrentAttachedSocketName = false,
	allowMobiltyChange = true
}

local function getHandComponents()
    local rightHandComponent = nil
   	local leftHandComponent = nil
    if configui.getValue("hands_type") == HandsType.None then
        rightHandComponent = controllers.getController(Handed.Right)
        leftHandComponent = controllers.getController(Handed.Left)
    elseif configui.getValue("hands_type") == HandsType.Forearms then
        rightHandComponent = hands.getHandComponent(Handed.Right)
        leftHandComponent = hands.getHandComponent(Handed.Left)
    elseif configui.getValue("hands_type") == HandsType.IKArms then
        rightHandComponent = ik.getCurrentMesh()
		leftHandComponent = ik.getCurrentMesh()
    end

    return rightHandComponent, leftHandComponent
end

attachments.registerOnGripUpdateCallback(function()
    local weaponMesh = getWeaponMesh()

	if weaponMesh ~= status.currentWeapon then
		status.currentWeapon = weaponMesh

		--unlock wrist if no weapon is equipped
		if weaponMesh == nil then
			ik.lockWristAxis(IK_RIGHT_ARM_SOLVER, false, false, false)
			ik.lockWristAxis(IK_LEFT_ARM_SOLVER, false, false, false)
		end
	end

	local rightHandComponent, leftHandComponent = getHandComponents()
	-- Made or destroyed here, every grip update, as the equipped tool changes
	local wakemakerLeftMesh = getWakemakerLeft(weaponMesh)

   --local weaponAttachSocket =  "hand_r" --"ToolSocket" --"hand_rSocket" --"RightItemSocket" --"middle_03_r"
	-- Held items (helpers/interactions) are attached by libs/grabbable's own grip callback, below this one, on these hand meshes and
	-- sockets. A tool drawn into the right hand takes it, and the item held there is dropped. The left hand holds items, except while
	-- the Wakemaker is drawn: its left half (wakemakerLeftMesh) takes that hand.
	local rightAttachment = rightHandComponent and weaponMesh
	local leftAttachment = rightAttachment ~= nil and leftHandComponent ~= nil and wakemakerLeftMesh or nil
	return rightAttachment, rightHandComponent, "hand_r", leftAttachment, leftHandComponent, "hand_l", defaultAttachOptions, defaultAttachOptions
end)

attachments.registerAttachmentInitializedCallback(function(attachment)
	--print("Attachment initialized callback for attachment", attachment:get_full_name())
	disableCopyPoseDriver(attachment)
	-- The left-hand copy is a component of the Wakemaker actor, so its name matches too
	local isWakemakerLeft = isWakemakerLeftCopy(attachment)
	local isWavemaker = string.find(attachment:get_full_name(), "BP_Wakemaker") ~= nil
	if isWavemaker and uevrUtils.getValid(attachment) ~= nil and attachment.HideBoneByName ~= nil then
		-- Each mesh shows one half: the original the right one, the left-hand copy the left one
		hideBones(attachment, isWakemakerLeft and WAKEMAKER_RIGHT_BONES or WAKEMAKER_LEFT_BONES)
		if not isWakemakerLeft then
			-- Shown again when it is moved to the left-hand copy (moveWakemakerLeftChildren)
			local batteryChild = uevrUtils.getChildComponent(attachment, "ToolBatteryMesh_Left")
			if batteryChild ~= nil then
				batteryChild:SetHiddenInGame(true)
			end
		end
	end
	-- Each half is mounted on a forearm, so both wrists are locked while it is held
	ik.lockWristAxis(IK_RIGHT_ARM_SOLVER, isWavemaker, isWavemaker, false)
	ik.lockWristAxis(IK_LEFT_ARM_SOLVER, isWavemaker, isWavemaker, false)

end)

attachments.registerAttachmentChangeCallback(function(id, gripHand, attachment)

	status.zeroManagedComponent = nil
	if attachment ~= nil and attachment:GetOwner() ~= nil and string.find(attachment:GetOwner():get_full_name(), "BP_WaterSlug_C", 1, true) then
		status.zeroManagedComponent = attachment:GetOwner()
	end

	if attachment ~= nil and string.find(attachment:get_full_name(), "SurvivalMultiTool", 1, true) then
		--print("Enabling right hand tool collision")
		collision.disableCollisionByLabel("Right Hand Tool", false)
		status.isMultiToolHeld = true
	else
		--print("Disabling right hand tool collision")
		collision.disableCollisionByLabel("Right Hand Tool", true)
		status.isMultiToolHeld = false
	end
	if status.currentAttachment == nil then status.currentAttachment = {} end
	status.currentAttachment[gripHand] = attachment
end)

local function setBodyOffsets()
	local equippedItems = uevrUtils.getValid(status.currentPawn, {"EquippedItemsComponent", "EquippedItems"})
	if equippedItems ~= nil then
		for index, equippedItem in ipairs(equippedItems) do
			local blueprintItems = equippedItem.BlueprintCreatedComponents
			if blueprintItems ~= nil then
				local offset = input.getHeadOffset()
				--print("Updating body mesh offset with head offset", offset.X, offset.Y, offset.Z)
				if offset ~= nil then
					offset.X = -offset.X
					offset.Y = -offset.Y
					offset.Z = -offset.Z
					for blueprintIndex, blueprintItem in ipairs(blueprintItems) do
						local className = blueprintItem:get_class()
						-- Not the Wakemaker's left-hand copy: added to the tool at runtime, it can be listed here, and its location is
						-- its grip offset on the hand
						if blueprintItem:is_a(uevrUtils.get_class("Class /Script/Engine.SkeletalMeshComponent")) and not isWakemakerLeftCopy(blueprintItem) then
							--print("Found a skeletal mesh component in equipped items, applying body offset", offset.X, offset.Y, offset.Z)
							blueprintItem.RelativeLocation = offset
						end
					end
				end
			end
		end
	end
end

local function hideLowHealthBackground()
	local foundWidgets = {}
	local widgetClass = uevrUtils.get_class("WidgetBlueprintGeneratedClass /Game/Blueprints/UI/HUD/WBP_PlayerIndicator_LowHealth.WBP_PlayerIndicator_LowHealth_C")
    ---@diagnostic disable-next-line: undefined-field
    WidgetBlueprintLibrary:GetAllWidgetsOfClass(uevrUtils.get_world(), foundWidgets, widgetClass, false)
	if foundWidgets ~= nil and #foundWidgets > 0 then
		for _, widget in ipairs(foundWidgets) do
			widget:SetVisibility(1)
		end
	else
		delay(3000, hideLowHealthBackground)
	end
end


function on_level_change(level)
    cleanup()
    regenerateHands(configui.getValue("hands_type") or 1)
	hideScubaMask()
	uevrUtils.setUEVRParam("VR_AimMethod", 1)
	delay(1000, function()
		uevrUtils.setUEVRParam("VR_AimMethod", 0)
	end)

	hideLowHealthBackground()
	collision.disableCollisionByLabel("Right Hand Tool", true)
	input.setAimRotationOffset({-18,-20,0})

end

--WBP_HoverTargetInfo_C /Engine/Transient.GameEngine_2147482582.SN2GameInstance_2147482520.WBP_MainScreen_C_2147478153.WidgetTree_2147478152.WBP_HUDScreen_C_2147478144.WidgetTree_2147478143.WBP_HoverTargetInfo
local function getTopLevelWidgetsOnScreen(layerNames)
    local result = {}

	local windowManager = USN2Statics:GetWindowManager(uevrUtils.get_world())
    --local windowManager = uevrUtils.find_first_of("Class /Script/UWECommonUI.WindowManager", false)
    local mainScreen = windowManager and windowManager.MainScreen or nil
    if mainScreen == nil then
        return result
    end


    for _, layerName in ipairs(layerNames) do
        local layer = mainScreen[layerName]
        if layer ~= nil then
            local widget = layer.DisplayedWidget
            if widget ~= nil then
                table.insert(result, {
                    layer = layerName,
                    widget = widget,
                    className = widget:get_class():get_full_name(),
                    fullName = widget:get_full_name(),
                })
            end
        end
    end

    return result
end

local function enableFog(enabled)
	uevrUtils.set_cvar_int("r.VolumetricCloud", enabled and 1 or 0)
	uevrUtils.set_cvar_int("r.VolumetricFog", 1)
	--uevrUtils.set_cvar_int("r.Atmosphere ", enabled and 1 or 0)
	uevrUtils.set_cvar_int("ShowFlag.VolumetricCloud", enabled and 1 or 0)
	uevrUtils.set_cvar_int("ShowFlag.VolumetricFog", enabled and 1 or 0)
	uevrUtils.set_cvar_int("ShowFlag.UWEWaterLighting", enabled and 1 or 0)
end

setInterval(5000, setBodyOffsets)
setInterval(5000, hideScubaMask)

-- "Leviathans Ignore Player" option. The Collector and Void leviathan archetypes' target filters (UtilityTargets in
-- DA_CollectorLeviathan*Archetype and DA_VoidLeviathan*Archetype) skip any target carrying the game's Cheat.UnlimitedHealth
-- gameplay tag, so add it as a loose tag to the character and, when piloting, to the TadPole, which the Collector also hunts.
-- Deep Wing and Elusive leviathans have no such filter, but their player targets are follow/flee ones, not attacks.
-- Loose tags are not saved and a respawned pawn has a new ability system component, so the check repeats.
local LEVIATHAN_IGNORE_TAG = "Cheat.UnlimitedHealth"
local leviathanTaggedASCs = {} -- address -> ability system component this script added the tag to

local function addLeviathanIgnoreTag(actor)
	local asc = uevrUtils.getValid(actor, {"UWEAbilitySystemComponent"})
	if asc ~= nil and asc:GetGameplayTagCount(uevrUtils.tagFromString(LEVIATHAN_IGNORE_TAG)) == 0 then
		asc:BP_AddLooseGameplayTag(uevrUtils.tagFromString(LEVIATHAN_IGNORE_TAG), 1)
		leviathanTaggedASCs[asc:get_address()] = asc
	end
end

local function updateLeviathanIgnoreTag()
	if configui.getValue("leviathans_ignore_player") == true then
		if pawn == nil then return end
		if pawn.BPC_PowerCell ~= nil then
			addLeviathanIgnoreTag(pawn.Pilot)
		end
		addLeviathanIgnoreTag(pawn)
	else
		for address, asc in pairs(leviathanTaggedASCs) do
			if uevrUtils.getValid(asc) ~= nil then
				asc:BP_RemoveLooseGameplayTag(uevrUtils.tagFromString(LEVIATHAN_IGNORE_TAG), 1)
			end
			leviathanTaggedASCs[address] = nil
		end
	end
end
setInterval(1000, updateLeviathanIgnoreTag)

local screenWidgets = {}
setInterval(1000, function()
	local layerNames = {
        "HUD",
        "Modal",
        --"AboveModal",
        "PauseScreen",
        --"AbovePauseScreen",
        --"Debug",
    }

	local widgets = getTopLevelWidgetsOnScreen(layerNames)
    local currentWidgets = {}
	for i, widgetInfo in ipairs(widgets) do
		local widget = widgetInfo.widget
		local widgetKey = tostring(widget) --keys look like sol.uevr::API::UObject*: 00000233A4B9FEA8
		local isShown = true --widget:IsShown()
		currentWidgets[widgetKey] = {widget = widget, isShown = isShown}

		-- Check if this is a new widget or state changed
		local previousState = screenWidgets[widgetKey]
		if previousState == nil or previousState.isShown ~= isShown then
			-- State changed - update viewport accordingly
			if isShown then
				ui.addViewportWidget(widget)
			else
				ui.removeViewportWidget(widget)
			end
		end

		--print("Widget class name:", widgetInfo.className)
		--get a reference to the hover widget so it can be hidden or shown on the tick
		if widgetInfo.className == "WidgetBlueprintGeneratedClass /Game/Blueprints/UI/HUD/WBP_HUDScreen.WBP_HUDScreen_C" then
			status.hoverWidget = widget.WBP_HoverTargetInfo
		end
	end

	-- Check for removed widgets and clean up
	for widgetKey, widgetData in pairs(screenWidgets) do
		if currentWidgets[widgetKey] == nil then
			-- Widget was removed - remove from viewport if it was shown
			if widgetData.isShown then
				ui.removeViewportWidget(widgetData.widget)
			end
		end
	end

	-- Update the tracked widgets
	screenWidgets = currentWidgets
end)

local function setOverlayScale()
    local widget = uevrUtils.find_first_instance("WidgetBlueprintGeneratedClass /Game/Blueprints/UI/WBP_MainScreen.WBP_MainScreen_C", false)
    if widget ~= nil then
        --print("Changing main widget layout")
        local customScale = uevrUtils.getNativeValue(configui.getValue("overlay_scale"))
        customScale = {X = customScale[1], Y = customScale[2]}
        uevrUtils.setWidgetLayout(widget, status.isInInteractiveUI and {1.0, 1.0} or {customScale.X, customScale.Y}, status.isInInteractiveUI and {0.0, 0.0} or {1 - customScale.X, 1 - customScale.Y})
    end
end


-- Holster gesture (input callback below): puts the tool in the right hand away with the toolbar's own holster, or, with nothing in
-- hand, draws the tool last put away this way. A light buzz on the right hand confirms it, as in HL_UEVR and SHf_UEVR.
local function toggleHolster()
	local toolbar = uevrUtils.getValid(pawn, {"ToolbarComponent"})
	local equipment = uevrUtils.getValid(pawn, {"EquippedItemsComponent"})
	if toolbar == nil or equipment == nil then return end
	if equipment:GetEquippedTool() ~= nil then
		status.holsteredSlot = toolbar:GetEquippedSlot()
		toolbar:HolsterCurrentSlot()
		uevrUtils.triggerHapticVibration(Handed.Right, 0, 0.05, 1000, 0.3)
	elseif status.holsteredSlot ~= nil and status.holsteredSlot >= 0 and toolbar:HasItemInSlot(status.holsteredSlot) then
		toolbar:EquipFromSlot(status.holsteredSlot)
		uevrUtils.triggerHapticVibration(Handed.Right, 0, 0.05, 1000, 0.3)
		-- Attach the drawn tool now instead of leaving it off the hand until the grip-update timer.
		attachments.forceGripUpdate()
	end
end

-- The vehicle and the pawn, input and IK profiles that go with it. Run from uevr_utils' pre-engine tick, right after it updates
-- `pawn` and before libs/input's own tick: switched any later, libs/input gets a tick with the TadPole as the pawn under the Default
-- profile, and if it picks up its pawn then (after a level load, or its once-a-second pawn check) it writes the Default profile's
-- bUseControllerRotationPitch/Yaw/Roll = false onto the TadPole, which then no longer turns with ControlRotation.
-- The Frog: the TadPole with the Seafrog chassis attached (pawn.CurrentChassis is a BP_Seafrog_TadpoleChassis_C, measured
-- 2026-12-09). It stays the "TadPole" vehicle but uses the "Frog" input and IK profiles; every other chassis, and none, keeps
-- "TadPole".
local FROG_CHASSIS_CLASS = "BP_Seafrog_TadpoleChassis_C"
local function isFrog(vehicle)
	local chassis = uevrUtils.getValid(vehicle, {"CurrentChassis"})
	return chassis ~= nil and chassis:get_class():get_fname():to_string() == FROG_CHASSIS_CLASS
end

-- The Frog's arms follow the look pitch (ControlRotation.Pitch, copied into ABP_Tadpole_Seafrog's CameraPitch), which the
-- camera manager clamps to ViewPitchMin/ViewPitchMax (-89.9/89.9 by default; measured 2026-12-10). In the Frog those limits are
-- set to the Pitch Lower/Upper of the "Frog" Steering entry (Mechanisms Dev Config) so the arms stay within that range, and UEVR's
-- Decoupled Pitch UI Adjust is turned off so the UI doesn't follow the arms' pitch. Both are set on entering the Frog and put back
-- on leaving it (from the vehicle change below), and the limits are set again after a level load, which can bring a new camera
-- manager. UI Adjust is set once on entry (libs/ui sets it too, for menus). Without a "Frog" entry the limits are left alone.
-- The entry's own Pitch Upper/Lower can't limit the arms: Steering compares them with the actor's pitch, and the Frog stays level.
local FROG_ENTRY_LABEL = "Frog"
local frogView = {active = false, managerAddress = nil, pitchMin = nil, pitchMax = nil, uiAdjust = nil}

local function getCameraManager()
	local controller = uevrUtils.getValid(uevr.api:get_player_controller(0))
	return controller ~= nil and uevrUtils.getValid(controller, {"PlayerCameraManager"}) or nil
end

-- The "Frog" entry's Pitch Lower and Upper as they apply to the TadPole's variation, or nil without that entry.
local function getFrogPitchLimits()
	local vehicle = uevrUtils.getValid(pawn)
	local className = vehicle ~= nil and vehicle:get_class():get_full_name() or nil
	for _, mechanism in ipairs(mechanisms.getMechanisms()) do
		if mechanism:getLabel() == FROG_ENTRY_LABEL then
			local settings = mechanism:getSettings(className)
			local lower, upper = tonumber(settings.steerPitchLower), tonumber(settings.steerPitchUpper)
			if lower ~= nil and upper ~= nil then return lower, upper end
			return nil
		end
	end
	return nil
end

-- Narrows the camera manager's pitch limits, keeping its own (once per camera manager) to put back.
local function applyFrogPitchLimits()
	local lower, upper = getFrogPitchLimits()
	if lower == nil then return end
	local manager = getCameraManager()
	if manager == nil then return end
	local address = manager:get_address()
	if address ~= frogView.managerAddress then
		frogView.managerAddress = address
		frogView.pitchMin, frogView.pitchMax = manager.ViewPitchMin, manager.ViewPitchMax
	end
	manager.ViewPitchMin = lower
	manager.ViewPitchMax = upper
end

local function setFrogView(inFrog)
	if inFrog == frogView.active then return end
	frogView.active = inFrog
	if inFrog then
		frogView.uiAdjust = uevrUtils.get_decoupled_pitch_adjust_ui()
		uevrUtils.set_decoupled_pitch_adjust_ui(false)
		applyFrogPitchLimits()
		return
	end
	-- Put back on the same camera manager only (one from before a level load is gone).
	local manager = getCameraManager()
	if manager ~= nil and manager:get_address() == frogView.managerAddress and frogView.pitchMin ~= nil then
		manager.ViewPitchMin = frogView.pitchMin
		manager.ViewPitchMax = frogView.pitchMax
	end
	if frogView.uiAdjust ~= nil then uevrUtils.set_decoupled_pitch_adjust_ui(frogView.uiAdjust) end
	frogView.managerAddress, frogView.pitchMin, frogView.pitchMax, frogView.uiAdjust = nil, nil, nil, nil
end

uevrUtils.registerLevelChangeCallback(function()
	if frogView.active then applyFrogPitchLimits() end
end)

uevrUtils.registerPreEngineTickCallback(function(engine, delta)
	if pawn == nil then return end

	local vehicleProfile = "Default"
	if pawn.BPC_PowerCell ~= nil then
		status.currentPawn = pawn.Pilot
		status.currentVehicle = "TadPole"
		vehicleProfile = isFrog(pawn) and "Frog" or "TadPole"
	else
		status.currentPawn = pawn
		status.currentVehicle = "Default"
	end
	if status.lastVehicle ~= status.currentVehicle or status.lastVehicleProfile ~= vehicleProfile then
		setFrogView(vehicleProfile == "Frog")

		status.lastVehicle = status.currentVehicle
		status.lastVehicleProfile = vehicleProfile
		pawnModule.setCurrentProfileByLabel(status.currentVehicle)
		input.setCurrentProfileByLabel(vehicleProfile)
		ik.setCurrentProfileByLabel(vehicleProfile)
		ik.setPawn(status.currentPawn)
		regenerateHands(configui.getValue("hands_type") or 1)
		hideScubaMask()
		-- if status.currentVehicle == "TadPole" then
		-- 	uevr.params.vr.recenter_view()
		-- end
	end
end)

-- Hide the pawn body while attached to an adaptation node. nil means no opinion, so other callbacks and the
-- profile setting apply the rest of the time. The pawn module polls this every 100 ms.
pawnModule.registerIsPawnBodyHiddenCallback(function()
	if status.isMovementLocked and status.touchingAdaptation then
		return true, 10
	end
	return nil
end)

uevr.sdk.callbacks.on_pre_engine_tick(function(engine, delta)
	if pawn == nil then return end

	if status.holsterToggleRequested then
		status.holsterToggleRequested = nil
		toggleHolster()
	end

	--zero body rotation when in vehicle
	if pawn.BPC_PowerCell ~= nil then
		status.currentPawn.RootComponent.RelativeRotation.Pitch = 0
		status.currentPawn.RootComponent.RelativeRotation.Yaw = 0
		status.currentPawn.RootComponent.RelativeRotation.Roll = 0
	end

	-- Fix for cinematics
	local isMovementLocked = pawn ~= nil and pawn.AttachedToOwner ~= nil
	if status.isMovementLocked ~= isMovementLocked then
		status.isMovementLocked = isMovementLocked
		if status.currentVehicle == "Default" then
			local inBioBed = pawn.AttachedToOwner ~= nil and string.find(pawn.AttachedToOwner:get_full_name(), "BioBed")
			local holdingTadPole = pawn.AttachedToOwner ~= nil and string.find(pawn.AttachedToOwner:get_full_name(), "Tadpole")
			-- Grabbed by a leviathan (seen: the Collector Leviathan holding the player by its RightInnerTentacleSocket before the kill)
			local inLeviathanGrab = pawn.AttachedToOwner ~= nil and string.find(pawn.AttachedToOwner:get_full_name(), "Leviathan")
			-- Adaptation nodes (BP_AngelCombCore_C and its subclasses) hold the reward button as a component property.
			-- Read it from the owning actor; the actor may be named StaticMeshActor_UAID_..., so its name can't be matched.
			local attachmentOwnerActor = pawn.AttachedToOwner ~= nil and pawn.AttachedToOwner:get_outer() or nil
			local touchingAdaptation = attachmentOwnerActor ~= nil and attachmentOwnerActor.BPC_BlightCoreRewardButton ~= nil

			if inBioBed or status.inBioBed then
				input.setRotationModeRotationDisabled(status.isMovementLocked)
				input.setOverridePawnRotationMode(status.isMovementLocked and 1 or nil)
				--input.setOverrideAimMethod(status.isMovementLocked and 1 or nil)

				input.setMeshRelativePositionDisabled(status.isMovementLocked)
				ui.setCustomState("viewLocked", uevrUtils.ternary(status.isMovementLocked, true, nil), 2)
				ui.setCustomState("decouplePitch", uevrUtils.ternary(status.isMovementLocked, false, nil), 2)
				ui.setCustomState("autoAdjustUI", uevrUtils.ternary(status.isMovementLocked, false, nil), 2)
				ui.setCustomState("handsEnabled", uevrUtils.ternary(status.isMovementLocked, false, nil), 2)
				ui.setCustomState("pawnArmBones", uevrUtils.ternary(status.isMovementLocked, true, nil), 2)
				--ui.setCustomState("inputEnabled", uevrUtils.ternary(status.isMovementLocked, false, nil), 2)
				--status.forceHead = status.isMovementLocked
				pawn.Head:SetHiddenInGame(not status.isMovementLocked)
				pawn.Hair:SetHiddenInGame(not status.isMovementLocked)

				uevrUtils.enableCameraLerp(status.isMovementLocked, true, true, true, status.isMovementLocked and 0.02 or 1.0)
			end
			if holdingTadPole or status.holdingTadPole then
				input.setCurrentProfileByLabel(status.isMovementLocked and "Tadpole Rider" or "Default")
				ik.setCurrentProfileByLabel(status.isMovementLocked and "Tadpole Rider" or "Default")
				ui.setCustomState("roomscaleEnabled", uevrUtils.ternary(status.isMovementLocked, false, nil), 2)
				-- While attached, the game applies ControlRotation as a look offset from the seat, so the world rotation left over
				-- from before the grab turns the camera away from the pawn's forward. Zero it so the view starts facing forward.
				if status.isMovementLocked and pawn.Controller ~= nil then
					pawn.Controller:SetControlRotation(uevrUtils.rotator(0, 0, 0))
				end
			end
			if inLeviathanGrab or status.inLeviathanGrab then
				input.setCurrentProfileByLabel(status.isMovementLocked and "Leviathan" or "Default")
			end
			if touchingAdaptation or status.touchingAdaptation then
				input.setRotationModeRotationDisabled(status.isMovementLocked)
				input.setOverridePawnRotationMode(status.isMovementLocked and 1 or nil)
				input.setOverrideAimMethod(status.isMovementLocked and 1 or nil)
				-- The node's attach uses CameraControl = RelativeToAttachmentSocket: the game adds ControlRotation to the socket's
				-- direction. Zero it on attach so the view starts facing the node instead of turning from socket + previous world yaw.
				if status.isMovementLocked and pawn.Controller ~= nil then
					pawn.Controller:SetControlRotation(uevrUtils.rotator(0, 0, 0))
				end
				-- The adaptation montage disables input (montage_parameters.json inputWhenActive). Disabling input normally restores
				-- the pawn's original bUseControllerRotationYaw = true, which snaps the pawn to ControlRotation's yaw (0) and turns
				-- the view 90 degrees away from the node. Keep the VR pawn settings while attached.
				input.preventPawnSettingsResetOnDisable(status.isMovementLocked == true)
				-- The body is hidden by the is-pawn-body-hidden callback; the collar (Neck, SKM_Player_01_Collar) is a separate mesh
				if pawn.Neck ~= nil then
					pawn.Neck:SetVisibility(not status.isMovementLocked, false)
				end

				-- input.setRotationModeRotationDisabled(status.isMovementLocked)
				-- input.setOverridePawnRotationMode(status.isMovementLocked and 1 or nil)
				-- input.setOverrideAimMethod(status.isMovementLocked and 1 or nil)
				-- input.setMeshRelativePositionDisabled(status.isMovementLocked)
				-- Do not disable input here: disabling it restores the pawn's original bUseControllerRotationYaw = true,
				-- and the game zeroes ControlRotation while attached, so the pawn snaps to world yaw 0 (away from the node).
			end

			status.inBioBed = inBioBed
			status.holdingTadPole = holdingTadPole
			status.inLeviathanGrab = inLeviathanGrab
			status.touchingAdaptation = touchingAdaptation
		end
	end

	-- Riding the Tadpole, ControlRotation is the look offset from the seat. The game's own yaw limits are lopsided per seat
	-- (the left handle allows -160 to +45), so clamp the look yaw to +/-45 on either seat.
	if status.isMovementLocked and status.holdingTadPole and pawn.Controller ~= nil then
		local maxLookYaw = 45
		local controlRotation = pawn.Controller.ControlRotation
		if controlRotation ~= nil then
			local yaw = mathLib.normalizeDeg180(controlRotation.Yaw)
			if yaw ~= nil and math.abs(yaw) > maxLookYaw then
				local clampedYaw = yaw > 0 and maxLookYaw or -maxLookYaw
				pawn.Controller:SetControlRotation(uevrUtils.rotator(controlRotation.Pitch, clampedYaw, controlRotation.Roll))
			end
		end
	end

	local isInInteractiveUI = ui.isRemapDisabled()
    if status.isInInteractiveUI ~= isInInteractiveUI then
        status.isInInteractiveUI = isInInteractiveUI
        setOverlayScale()
    end

	-- Water slug offsets at end of animation without this
	if status.zeroManagedComponent ~= nil then
		if status.zeroManagedComponent.UWESkeletalMeshComponentManaged ~= nil and status.zeroManagedComponent.UWESkeletalMeshComponentManaged.RelativeLocation ~= nil then
			status.zeroManagedComponent.UWESkeletalMeshComponentManaged.RelativeLocation.X = 0
			status.zeroManagedComponent.UWESkeletalMeshComponentManaged.RelativeLocation.Y = 0
			status.zeroManagedComponent.UWESkeletalMeshComponentManaged.RelativeLocation.Z = 0
		end
	end
end)

-- libs/input moves only the pawn profile's body mesh (Pawn.Body) by the head-alignment offset. Move the other body layers on
-- CharacterMesh0 with it (head, feet, hands, and equipment such as fins and boots, which attach at no socket or at "Root") so
-- they stay joined to the body. Items on bone sockets (tools, hair attachments) are left alone. Never write the parent Mesh:
-- the game moves it every frame, and a second writer there makes the whole body flicker.
-- The part list is rebuilt from a once-a-second timer, and only when the mesh or its child count changed (equipment added or
-- removed), so the tick only writes the offset. The tick keeps getValid on each part: it is a cheap existence lookup and stops
-- a write to equipment the game freed before the next rebuild.
local bodyLayerCache = {meshAddress = nil, childCount = nil, parts = {}, lastX = nil, lastY = nil}
local function rebuildBodyLayerParts()
	local currentPawn = uevrUtils.getValid(status.currentPawn)
	local mesh = currentPawn ~= nil and uevrUtils.getValid(currentPawn.Mesh) or nil
	if mesh == nil then
		bodyLayerCache.meshAddress, bodyLayerCache.childCount, bodyLayerCache.parts = nil, nil, {}
		return
	end
	local meshAddress = mesh:get_address()
	local childCount = mesh:GetNumChildrenComponents()
	if bodyLayerCache.meshAddress == meshAddress and bodyLayerCache.childCount == childCount then return end

	bodyLayerCache.meshAddress = meshAddress
	bodyLayerCache.childCount = childCount
	bodyLayerCache.parts = {}
	-- Force a write to the new list on the next tick
	bodyLayerCache.lastX, bodyLayerCache.lastY = nil, nil
	local skeletalMeshClass = uevrUtils.get_class("Class /Script/Engine.SkeletalMeshComponent")
	if skeletalMeshClass == nil then return end
	local body = currentPawn.Body
	local bodyAddress = body ~= nil and body:get_address() or nil
	for i = 0, (childCount or 0) - 1 do
		local child = mesh:GetChildComponent(i)
		if child ~= nil and child:get_address() ~= bodyAddress and child:is_a(skeletalMeshClass) then
			local socketName = child.AttachSocketName ~= nil and child.AttachSocketName:to_string() or "None"
			if socketName == "None" or socketName == "Root" then
				table.insert(bodyLayerCache.parts, child)
			end
		end
	end
end
setInterval(1000, rebuildBodyLayerParts)

uevrUtils.registerUEVRCallback("on_input_mesh_relative_position_change", function(x, y)
	if x == bodyLayerCache.lastX and y == bodyLayerCache.lastY then return end
	bodyLayerCache.lastX, bodyLayerCache.lastY = x, y
	for _, part in ipairs(bodyLayerCache.parts) do
		if uevrUtils.getValid(part) ~= nil then
			local relativeLocation = part.RelativeLocation
			if relativeLocation ~= nil then
				relativeLocation.X = x
				relativeLocation.Y = y
			end
		end
	end
end)

-- A tool sits on CharacterMesh0 at "Root" until libs/attachments moves it to a hand, where its RelativeLocation is the
-- configured grip offset. Drop it from the body layers the moment it is attached, or the body offset overwrites that grip
-- offset. On attach and on release, clear the child count so the next timer rebuild reflects what is on the mesh again.
attachments.registerAttachmentChangeCallback(function(id, gripHand, attachment)
	bodyLayerCache.childCount = nil
	if attachment == nil then return end
	local attachmentAddress = attachment:get_address()
	for i = #bodyLayerCache.parts, 1, -1 do
		local part = bodyLayerCache.parts[i]
		if uevrUtils.getValid(part) == nil or part:get_address() == attachmentAddress then
			table.remove(bodyLayerCache.parts, i)
		end
	end
end)

gestures.registerSwipeRightCallback(function(strength, hand)
    if hand == Handed.Right then
    	status["hasSwipeRight"] = true
		delay(600, function() status["hasSwipeRight"] = false end)
    else
        status["hasSwipeLeft"] = true
		delay(600, function() status["hasSwipeLeft"] = false end)
    end
end, true, true)

gestures.registerSwipeLeftCallback(function(strength, hand)
    if hand == Handed.Right then
    	status["hasSwipeRight"] = true
		delay(600, function() status["hasSwipeRight"] = false end)
    else
        status["hasSwipeLeft"] = true
		delay(600, function() status["hasSwipeLeft"] = false end)
    end
end, true, true)

local function checkBreakingNodeTargetNames(parent, targetNames)
	for _, targetName in ipairs(targetNames) do
		--print("checkBreakingNodeTargetNames", targetName, parent:get_full_name())
		if string.find(parent:get_full_name(), targetName, 1, true) then
			status["hasSwipeRight"] = false
			status["hasSwipeLeft"] = false
			return true
		end
	end
	return false
end

-- Things broken by the MultiTool trigger (BP_CG_BulbFlower, BP_AcidAnemone, the Ignis Coil's BP_IngisCoil_Strand_Movable)
-- carry a UWEHealthSetComponent; BP_ResourceNode_* (A press) does not. Checks the touched actor, then its child-actor
-- parent or owner (e.g. fruit -> anemone), and stops at the player so the held tool and the player never count.
local MAX_HEALTH_SET_DEPTH = 3
local function hasHealthSetInChain(actor)
	local healthSetClass = uevrUtils.get_class("Class /Script/UWEAbilitySystem.UWEHealthSetComponent")
	if healthSetClass == nil then return false end
	local playerAddress = pawn ~= nil and pawn:get_address() or nil
	local riderAddress = status.currentPawn ~= nil and status.currentPawn:get_address() or nil
	local current = actor
	for _ = 1, MAX_HEALTH_SET_DEPTH do
		if current == nil then return false end
		local address = current:get_address()
		if address == playerAddress or address == riderAddress then return false end
		if current:GetComponentByClass(healthSetClass) ~= nil then return true end
		local nextActor = current:GetParentActor()
		if nextActor == nil then nextActor = current:GetOwner() end
		current = nextActor
	end
	return false
end

local function checkForBreakingResourceNodeByLabel(label, targetNames_A, targetNames_RT)
	local collisionComponents = collision.getCollisionComponentsByLabel(label)
	--print("Checking for breaking resource node", #collisionComponents)
	if collisionComponents ~= nil and #collisionComponents > 0 then
		for _, component in ipairs(collisionComponents) do
			local parent = component:GetOwner()
			if parent ~= nil then
				if label == "Right Hand Tool" and parent:is_a(uevrUtils.get_class("Class /Script/UWEAI.UWEAIPawn")) then
					status["hasSwipeRight"] = false
					status["hasSwipeLeft"] = false
					status.needsRTPress = true
					--print("Hit the target")
					return true
				else
					--print("checkForBreakingResourceNode", label, parent:get_full_name(), component:get_full_name(), parent:get_full_name())
					if checkBreakingNodeTargetNames(parent, targetNames_A) then
						--print("checkForBreakingResourceNode found", label, parent:get_full_name(), component:get_full_name(), parent:get_full_name())
						status.needsAPress = true
						return true
					end
					if checkBreakingNodeTargetNames(parent, targetNames_RT) then
						status.needsRTPress = true
						return true
					end
					-- The hand overlap also counts while the MultiTool is held: the tool's own query misses e.g. the Ignis Coil
					-- strand's ProximityCapsule, which only the hand overlap picks up.
					if (label == "Right Hand Tool" or (label == "Right Hand Overlap" and status.isMultiToolHeld)) and hasHealthSetInChain(parent) then
						status["hasSwipeRight"] = false
						status["hasSwipeLeft"] = false
						status.needsRTPress = true
						return true
					end
				end
			end
		end
	end
	return false
end

local function checkForBreakingResourceNode()
	-- Each hand's swing checks only what that hand touches; the MultiTool is right-hand only.
	if status["hasSwipeRight"] then
		if not checkForBreakingResourceNodeByLabel("Right Hand Tool", {"BP_ResourceNode"}, {"BP_CG_BulbFlower","BP_AcidAnemoneFruit","BP_CherimoyaRotsac_Cage"}) then
			checkForBreakingResourceNodeByLabel("Right Hand Overlap", {"BP_ResourceNode", "BP_CherimoyaRotsac_Cage"}, {})
		end
	end
	if status["hasSwipeLeft"] then
		checkForBreakingResourceNodeByLabel("Left Hand Overlap", {"BP_ResourceNode", "BP_CherimoyaRotsac_Cage"}, {})
	end
end

uevr.sdk.callbacks.on_post_engine_tick(function(engine, delta)
	-- Prevent the pawn from pitching with arm movements
	local scriptInstance = uevrUtils.getValid(pawn, {"Mesh", "AnimScriptInstance"})
	if scriptInstance ~= nil and scriptInstance.AnimationComponent ~= nil then
		scriptInstance.AnimationComponent.LocalCameraRotation.Pitch = 0
		scriptInstance.AnimationComponent.LocalCameraRotation.Yaw = 0
		scriptInstance.AnimationComponent.LocalCameraRotation.Roll = 0
	end

	local reticuleResource = uevrUtils.getValid(status.hoverWidget,{"CurrentInteractionBrush", "ResourceObject"})
	if reticuleResource ~= nil then
		local name = reticuleResource:get_full_name()
		if configui.getValue("hide_hover_widget") then
			status.hoverWidget:SetVisibility(1)
		else
			status.hoverWidget:SetVisibility(string.find(name, "Reticle") and 1 or 0)
		end
	end

	checkForBreakingResourceNode()

end)


---------------------------------------------------------------------------------
--- Pickup handling
---------------------------------------------------------------------------------
local function isCarryingLocker()
	local anim = status.currentPawn and status.currentPawn.BPC_CharacterAnimationComponent
	return anim and anim.bIsCarrying and anim.CarryableActor and string.find(anim.CarryableActor:get_full_name(), "FloatingLocker", 1, true)
end

local triggerNames = {"Button", "Lever", "Blackbox_Clickable", "Nrtv_QuartzChip", "SupplyCrate", "SupplyLocker", "BioBed", "ScannerStation", "ModificationStation", "ProcessorStation", "Fabricator" , "BatteryTerminal",  "PilotVehicleInteraction","UpgradeInventoryInteraction", "ComputerTextInterface", "BlightCoreRewardButton","ScanningButton"}
local triggerDPadNames = {"LabelWidget"}
local function checkForTriggerCollision(handed)
	local collisionComponents = collision.getCollisionComponentsByLabel(handed == Handed.Right and "Right Hand Overlap" or "Left Hand Overlap")
	if collisionComponents ~= nil and #collisionComponents > 0 then
		for _, component in ipairs(collisionComponents) do
			for _, triggerDPadName in ipairs(triggerDPadNames) do
				if string.find(component:get_full_name(), triggerDPadName, 1, true) then
					status.needDPadDown = true
					return true
				end
			end
			for _, triggerName in ipairs(triggerNames) do
				if string.find(component:get_full_name(), triggerName, 1, true) then
					status.needsAPress = true
					return true
				end
			end
		end
	end
	return false
end

local gripNames = {"Lever", "BP_RecipeGainDataCard_Button", "UWEInventoryInteractionComponent", "Nrtv_QuartzChip", "Blackbox_Clickable", "SupplyLocker", "Ladder","PowerInventoryInteraction", "PilotVehicleInteraction", "UpgradeInventoryInteraction", "BlightCoreRewardButton"}
local function checkForGripCollision(handed)
	local collisionComponents = collision.getCollisionComponentsByLabel(handed == Handed.Right and "Right Hand Overlap" or "Left Hand Overlap")
	if collisionComponents ~= nil and #collisionComponents > 0 then
		for _, component in ipairs(collisionComponents) do
			for _, gripName in ipairs(gripNames) do
				if string.find(component:get_full_name(), gripName, 1, true) then
					status.needsAPress = true
					return true
				end
			end
		end
	end
	return false
end

-- Grabbing, carrying, throwing and collecting items is helpers/interactions' (libs/grabbable). A release at the ear with an empty hand
-- switches tools (right) or opens the inventory (left); a press that had an item ends with grabbable collecting it there instead.
local function onGripReleased(handed)
	local hadItem = status.pressHadItem ~= nil and status.pressHadItem[handed] == true
	if status.pressHadItem ~= nil then status.pressHadItem[handed] = nil end
	if handed == Handed.Right and status.hasRightHandInventory then
		if not hadItem then status.needDPadRight = true end -- empty right hand at the shoulder switches weapons
		status.hasRightHandInventory = false
	end
	if handed == Handed.Left and status.hasLeftHandInventory then
		if not hadItem then status.needsMenuPress = true end
		status.hasLeftHandInventory = false
	end
end

-- inVehicle: no touch presses (a grip near PilotVehicleInteraction would press A and leave the vehicle).
local function onGripChanged(handed, isGripping, inVehicle)
	if isGripping then
		if not inVehicle then checkForGripCollision(handed) end -- non-gripping activation
	else
		onGripReleased(handed)
	end
end

local function onTriggerChanged(handed, isTriggering)
	if isTriggering then
		--print("Triggering", handed)
		if checkForTriggerCollision(handed) then
			--print("Triggered")
		end
	else
	end
end
---------------------------------------------------------------------------------
--- End of Pickup handling
---------------------------------------------------------------------------------
uevrUtils.createDeferral("right_hand_inventory", 200, function()
	--print("Right hand inventory cooldown finished - can reload again")
	status.hasRightHandInventory = false
end)
uevrUtils.createDeferral("left_hand_inventory", 200, function()
	--print("Left hand inventory cooldown finished - can reload again")
	status.hasLeftHandInventory = false
end)

-- Physical Item Grab (helpers/interactions) leaves the grips alone in interactive UI, and in a vehicle unless Physical Driving 2 is on.
interactions.setClaimFilter(function(state, hand)
	if ui.isRemapDisabled() == true then return false end
	if status.currentVehicle ~= nil and status.currentVehicle ~= "Default" then
		-- Physical Driving 2: the yoke's grip claim (helpers/grip_priority YOKE) outranks item grabs, so items stay grabbable.
		return configui.getValue("physical_driving_2") == true
	end
	return true
end)

-- Left ear grip (inventory / PDA): once an empty left hand grips at the ear, it owns the rest of that press, so the yoke and item
-- grabs let go of it and the game never sees LB. checkGrabState still reads the raw button (libs/grip hides it only post-input),
-- so the release still opens the PDA. A press holding an item stays with interactions (an item released at the ear is collected).
local earPress = nil -- the libs/grip press the left ear grip took
grip.registerClaim("ear", function(hand, state, press)
	if hand ~= Handed.Left then return nil end
	if earPress == press then return GRIP_PRIORITY.EAR end
	if not configui.getValue("physical_interaction") or ui.isRemapDisabled() == true or interactions.isHolding(hand) then return nil end
	local _, _, _, isGrabbingEar = gestures.getHeadGestures(state, hand, true)
	if not isGrabbingEar then return nil end
	earPress = press
	return GRIP_PRIORITY.EAR
end, {continuous = true})

local STICK_DEADZONE = 22000
local xInputStatus = {}
-- inVehicle: in a vehicle, only the left ear grip (inventory / PDA) and the queued presses; no
-- tool switching, touch presses or swim remap, so the sticks and grips stay the vehicle's.
local function checkGrabState(state, inVehicle)
	local isEatingRight, isGrabbingGlassesRight, gripHeadRight, isGrabbingEarRight, triggerMouthRight, isScratchingEyesRight, triggerHeadRight, isScratchingEarRight = gestures.getHeadGestures(state, Handed.Right, true)
	local isEatingLeft, isGrabbingGlassesLeft, gripHeadLeft, isGrabbingEarLeft, triggerMouthLeft, isScratchingEyesLeft, triggerHeadLeft, isScratchingEarLeft = gestures.getHeadGestures(state, Handed.Left, true)
	if isGrabbingEarRight and not inVehicle then
		status.hasRightHandInventory = isGrabbingEarRight
		uevrUtils.updateDeferral("right_hand_inventory")
		--print("Grabbing ear")
	end
	if isGrabbingEarLeft then
		status.hasLeftHandInventory = isGrabbingEarLeft
		uevrUtils.updateDeferral("left_hand_inventory")
		--print("Grabbing ear")
	end

	if status.needsAPress then
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_A)
		--print("PRESSING A")
		status.needsAPress = false
	end
	if status.needsMenuPress then
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_BACK)
		ui.setCustomState("viewLocked", true, 20)
		delay(1000, function()
			ui.setCustomState("viewLocked", nil)
		end)
		status.needsMenuPress = false
	end
	if status.needsRTPress then
		state.Gamepad.bRightTrigger = 255
		status.needsRTPress = false
	end
	if status.needDPadDown then
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_DPAD_DOWN)
		status.needDPadDown = false
	end
	if status.needDPadUp then
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_DPAD_UP)
		status.needDPadUp = false
	end
	if status.needDPadLeft then
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_DPAD_LEFT)
		status.needDPadLeft = false
	end
	if status.needDPadRight then
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_DPAD_RIGHT)
		status.needDPadRight = false
	end

	-- Whether each grip press had an item in hand, for the ear gestures on release (onGripReleased). Grabbable reads the grips before
	-- this callback, so on a release frame the item may already be gone; the press is remembered from its earlier frames.
	for _, hand in ipairs({Handed.Left, Handed.Right}) do
		if interactions.isHolding(hand) then
			if status.pressHadItem == nil then status.pressHadItem = {} end
			status.pressHadItem[hand] = true
		end
	end

	local isGrippingLeft = uevrUtils.isButtonPressed(state, XINPUT_GAMEPAD_LEFT_SHOULDER)
	local isGrippingRight = uevrUtils.isButtonPressed(state, XINPUT_GAMEPAD_RIGHT_SHOULDER)
	if xInputStatus.isGrippingLeft ~= isGrippingLeft then
		xInputStatus.isGrippingLeft = isGrippingLeft
		onGripChanged(Handed.Left, isGrippingLeft, inVehicle)
	end
	if xInputStatus.isGrippingRight ~= isGrippingRight then
		xInputStatus.isGrippingRight = isGrippingRight
		onGripChanged(Handed.Right, isGrippingRight, inVehicle)
	end
	if inVehicle then return end

	local isTriggeringLeft = state.Gamepad.bLeftTrigger > 0
	local isTriggeringRight = state.Gamepad.bRightTrigger > 0
	if xInputStatus.isTriggeringLeft ~= isTriggeringLeft then
		xInputStatus.isTriggeringLeft = isTriggeringLeft
		onTriggerChanged(Handed.Left, isTriggeringLeft)
	end
	if xInputStatus.isTriggeringRight ~= isTriggeringRight then
		xInputStatus.isTriggeringRight = isTriggeringRight
		onTriggerChanged(Handed.Right, isTriggeringRight)
	end

	--switch swim up/down from grip to right joystick 
	if state.Gamepad.sThumbRY > STICK_DEADZONE then
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_RIGHT_SHOULDER)
	else
		uevrUtils.unpressButton(state, XINPUT_GAMEPAD_RIGHT_SHOULDER)
	end
	if state.Gamepad.sThumbRY < -STICK_DEADZONE then
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_LEFT_SHOULDER)
	else
		uevrUtils.unpressButton(state, XINPUT_GAMEPAD_LEFT_SHOULDER)
	end
end

-- Holster gesture: right grip with the controller pointing down (toggleHolster runs on the next engine tick). On foot only, not in
-- menus, cutscenes or pause, and not for a press another grip system owns (Physical Item Grab taking an item). Priority 20: after
-- libs/grip (90) decides the press owner, before interactions (10) and checkGrabState (0) rewrite RB from the right stick.
uevrUtils.registerOnPreInputGetStateCallback(function(retval, user_index, state)
	if not uevrUtils.isButtonPressed(state, XINPUT_GAMEPAD_RIGHT_SHOULDER) then
		status.holsterGripLatched = false
	end
	-- Asked every frame so the gesture sees each release; it fires once, at the start of a press.
	local isHolstering = gestures.detectGestureWithState(gestures.Gesture.HOLSTER, state, Handed.Right, false)
	if not isHolstering or status.currentVehicle ~= "Default" or ui.isRemapDisabled() == true
		or uevrUtils.isGamePaused() or uevrUtils.isInCutscene() or grip.getOwner(Handed.Right) ~= nil then
		return
	end
	status.holsterToggleRequested = true
	-- Without Physical Interaction the game sees the right grip (RB, swim up): keep this press from it until release.
	status.holsterGripLatched = not configui.getValue("physical_interaction")
end, 20)

-- Right trigger in front of the eyes (box-zone EYE_ZONE_TRIGGER) opens the main menu: Start once per trigger press. The trigger is
-- taken from every other handler and the game until it is released, so nothing else acts on that pull. Priority 99999: after the
-- tutorial's capture (100000+, which owns input while a tutorial is open), before libs/grip (90) and everything below it.
local eyesTriggerRightHeld = false
uevrUtils.registerOnPreInputGetStateCallback(function(retval, user_index, state)
	if user_index ~= 0 or state == nil or state.Gamepad == nil then return end
	if eyesTriggerRightHeld then
		if state.Gamepad.bRightTrigger > 0 then
			state.Gamepad.bRightTrigger = 0
		else
			eyesTriggerRightHeld = false
		end
		return
	end
	local _, _, _, _, triggerEyes = gestures.getHeadZoneGestures(state, Handed.Right, true)
	if triggerEyes then
		eyesTriggerRightHeld = true
		state.Gamepad.bRightTrigger = 0
		uevrUtils.pressButton(state, XINPUT_GAMEPAD_START)
	end
end, 99999)

uevrUtils.registerOnPostInputGetStateCallback(function(retval, user_index, state)
	if status.holsterGripLatched then
		uevrUtils.unpressButton(state, XINPUT_GAMEPAD_RIGHT_SHOULDER)
	end
end)

uevrUtils.registerOnPreInputGetStateCallback(function(retval, user_index, state)
	if ui.isRemapDisabled() ~= true then
		if configui.getValue("physical_interaction") and status.currentVehicle ~= nil and status.currentVehicle ~= "Default" then
			-- In a vehicle: the left ear grip still opens the PDA.
			checkGrabState(state, true)
		end
		if configui.getValue("physical_interaction")  and status.currentVehicle == "Default" then
			checkGrabState(state)
		end
	end
end)

configui.onCreateOrUpdate("hands_type", function(value)
    regenerateHands(value)
end)

configui.onCreateOrUpdate("enable_fog", function(value)
	enableFog(value)
end)

configui.onCreateOrUpdate("disable_reflections", function(value)
	uevrUtils.set_cvar_int("r.Lumen.Reflections.Allow",  value and 1 or 0)
end)
configui.onCreateOrUpdate("disable_post_process_materials", function(value)
	uevrUtils.set_cvar_int("r.postprocessing.disablematerials",  value and 1 or 0)
end)

configui.onCreateOrUpdate("physical_driving_2", function(value)
	configui.setHidden("physical_driving_2_info", not value)
	tadpole.setEnabled(value)
end)

configui.onCreateOrUpdate("physical_interaction", function(value)
	configui.setHidden("physical_interaction_info_group", not value)
	interactions.setEnabled(value)
end)

configui.onCreateOrUpdate("use_controller_mouse", function(value)
	mouse.setOverrideEnable(value)
	vrCursor.setEnabled(value)
end)

configui.onCreateOrUpdate("overlay_scale", function(value)
    setOverlayScale()
end)

configui.onUpdate("leviathans_ignore_player", function(value)
	updateLeviathanIgnoreTag()
end)

mechanisms.init()
configui.create(configDefinition)


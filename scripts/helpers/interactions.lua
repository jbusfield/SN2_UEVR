local uevrUtils = require('libs/uevr_utils')
local grabbable = require('libs/grabbable')
local collision = require('libs/collision')
local gestures = require('libs/gestures')

local M = {}

------------------- Physical item grab -------------------
-- Subnautica 2 settings for libs/grabbable. A grip with the hand touching a pickup (the hand's "Overlap" collision profile) grabs it at
-- once; otherwise a grip on the item the game's interaction target is on flies it into the hand. Releasing at that hand's ear puts
-- it in the inventory, releasing elsewhere throws or drops it with the game's own physics. A left grip on an interaction target that
-- can't be grabbed holds A for as long as the grip; the right hand only grabs, and only while it has no tool in it.
--
-- World decorations such as copper outcrops (world population actors) can't be picked up themselves: a grab spawns the matching
-- pickup in their place and hides them (resolveItem). Small creatures are grabbed by their sphere collider and held as a copy of their
-- skeletal mesh in its reference pose.

-- Owner names of each hand's grip claims.
M.GRIP_OWNERS = {[Handed.Left] = "item_grab", [Handed.Right] = "item_grab_right"}

local HANDS = {Handed.Left, Handed.Right}
local OVERLAP_LABELS = {[Handed.Left] = "Left Hand Overlap", [Handed.Right] = "Right Hand Overlap"}
local COLLISION_LABELS = {[Handed.Left] = "Left Hand Collision", [Handed.Right] = "Right Hand Collision"}
-- main.lua's own pre-input callback (priority 0) replaces the physical grips with swim up/down from the right stick, so grabbable reads
-- them before it. libs/grip reads them earlier still (90).
local INPUT_PRIORITY = 10
-- After a release the hand's collider ignores physics bodies this long, so the dropped item can get out of the way.
local HAND_COLLISION_PAUSE_MS = 1500
-- Frames A is held for a collect when the pawn has no inventory router to pick the item up directly.
local COLLECT_PRESS_FRAMES = 6
local MEDIGEL_SAC = "BP_AcidAnemone_MedigelSac_C"
-- Largest sphere collider (cm, scaled) a touch grab takes a creature by. A jellyfish's root sphere is 100 cm (Creature_Small); a tar
-- crab's spheres are 380 cm and up (Creature_Large).
local MAX_CREATURE_SPHERE_RADIUS = 150

--should we be able to pick up scannables?
--checkForCollision called forComponent:  StaticMeshComponent /Game/Maps/Main/L_Main/_Generated_/18HIIUCZJ2M7G1J4XJ7JHQPOP.L_Main.PersistentLevel.BP_Rebreather_Scannable_C_UAID_C87F54668C7CE18902_1350195401.BaseMesh

-- World population blueprint suffix -> pickup class spawned in its place, for those whose name doesn't give it (see getProxyPath)
local PROXY_CLASSES = {
	BP_WaterSlugWorldPopProxy_C = "BlueprintGeneratedClass /Game/Blueprints/Items/BP_WaterSlug.BP_WaterSlug_C",
	BP_LuciferRotsac_C = "BlueprintGeneratedClass /Game/Blueprints/Items/Resources/BP_LuciferRotsac.BP_LuciferRotsac_C",
	BP_AcidAnemone_MedigelSac_C = "BlueprintGeneratedClass /Game/Blueprints/Resources/BP_AcidAnemone_MedigelSac_Dropped.BP_AcidAnemone_MedigelSac_Dropped_C",
	BP_Halfmoon_variant02_C = "BlueprintGeneratedClass /Game/Blueprints/AI/Agents/SmallCreature007_Halfmoon/BP_Halfmoon_variant02.BP_Halfmoon_variant02_C",
}
-- Substring fallback when the class name doesn't match a suffix exactly
local PROXY_SUBSTRINGS = {
	WaterSlug = PROXY_CLASSES.BP_WaterSlugWorldPopProxy_C,
	LuciferRotsac = PROXY_CLASSES.BP_LuciferRotsac_C,
	AcidAnemone = PROXY_CLASSES.BP_AcidAnemone_MedigelSac_C,
	Halfmoon = PROXY_CLASSES.BP_Halfmoon_variant02_C,
}
-- A loose resource (BP_WorldPopSpawned<Name>_C or BP_WorldPopSpawned<Name>Loose_C) spawns the resource pickup of that name.
local RESOURCE_PICKUP_PATH = "BlueprintGeneratedClass /Game/Blueprints/Items/Resources/BP_%s.BP_%s_C"
-- Pickup paths that couldn't be loaded; their decorations aren't grabbed.
local missingProxyPaths = {}

-- claimFilter: main.lua's function(state, hand) -> false when grabbing is off for now (menus, the vehicle wheel)
-- collectPresses: frames of A still to press for a collect without an inventory router
local status = {claimFilter = nil, collectPresses = 0}

-- Native script classes, always loaded; looked up once.
local classes = nil
local function getClasses()
	if classes == nil then
		classes = {
			capsule = uevrUtils.get_class("Class /Script/Engine.CapsuleComponent"),
			sphere = uevrUtils.get_class("Class /Script/Engine.SphereComponent"),
			worldPop = uevrUtils.get_class("Class /Script/UWEWorldPopulation2.UWEWorldPopResourceBaseActor"),
			pickupItem = uevrUtils.get_class("Class /Script/Subnautica2.SN2PickupItem"),
			baseItem = uevrUtils.get_class("Class /Script/UWEInventory.UWEBaseItem"),
		}
	end
	return classes
end

local function isA(object, class)
	return object ~= nil and class ~= nil and object:is_a(class)
end

-- The pickup class path spawned in place of actor, or nil. An actor that already is that pickup needs none.
local function getProxyPath(actor)
	local className = actor:get_class():get_full_name()
	local suffix = string.match(className, "([^%.%s]+_C)%s*$") or className
	local path = PROXY_CLASSES[suffix]
	if path == nil then
		local resource = string.match(suffix, "^BP_WorldPopSpawned(%a+)")
		if resource ~= nil then
			resource = string.gsub(resource, "Loose$", "")
			path = string.format(RESOURCE_PICKUP_PATH, resource, resource)
		end
	end
	if path == nil then
		for key, fallback in pairs(PROXY_SUBSTRINGS) do
			if string.find(className, key, 1, true) then
				path = fallback
				break
			end
		end
	end
	if path == nil or path == className or missingProxyPaths[path] then return nil end
	return path
end

-- How a grab takes actor: "proxy" (a pickup is spawned in its place), "direct", or nil when it can't be grabbed. component is the
-- touched component for a touch grab, nil for the game's interaction target.
local function classify(actor, component)
	local c = getClasses()
	local isWorldPop = isA(actor, c.worldPop)
	if isWorldPop or isA(component, c.capsule) then
		if getProxyPath(actor) ~= nil then return "proxy" end
		if isWorldPop then return nil end
	end
	if isA(actor, c.pickupItem) then
		if string.find(actor:get_full_name(), MEDIGEL_SAC, 1, true) ~= nil and getProxyPath(actor) ~= nil then return "proxy" end
		return "direct"
	end
	if isA(actor, c.baseItem) then return "direct" end
	if component ~= nil then
		-- A small creature, touched by its sphere collider. Large creatures have big spheres too (a tar crab: 400 cm root, 380 cm
		-- dome, 1500 cm sensing sphere), so only small spheres count.
		if isA(component, c.sphere) and component:GetScaledSphereRadius() <= MAX_CREATURE_SPHERE_RADIUS
			and uevrUtils.getValid(actor, {"MeshComponent"}) ~= nil then return "direct" end
		return nil
	end
	-- The interaction target can be a world decoration that has a pickup to stand in for it.
	if getProxyPath(actor) ~= nil then return "proxy" end
	return nil
end
classify = uevrUtils.profiler:wrap('INTERACTIONS: classify', classify)

local function isGrabbable(actor, hand, component)
	return classify(actor, component) ~= nil
end

-- The item's mesh: a pickup's Mesh, a creature's MeshComponent, or a world decoration's StaticMesh (when its pickup couldn't be spawned).
local function getMesh(actor)
	for _, name in ipairs({"Mesh", "MeshComponent", "StaticMesh", "RootComponent"}) do
		local mesh = uevrUtils.getValid(actor, {name})
		if mesh ~= nil and (mesh.StaticMesh ~= nil or mesh.SkeletalMesh ~= nil or mesh.SkinnedAsset ~= nil) then return mesh end
	end
	return nil
end

-- The pickup class, from the asset registry (loading it the first time it is needed). Never a find_uobject lookup, which stalls
-- the game while the class isn't loaded.
local function getProxyClass(path)
	local class = uevrUtils.getClassIfLoaded(path)
	if class ~= nil then return class end
	uevrUtils.getLoadedAsset(path)
	return uevrUtils.getClassIfLoaded(path)
end

-- Spawns the pickup that stands in for a world decoration, at the transform of at, and hides the decoration. nil if it can't.
local function spawnProxy(actor, at)
	local path = getProxyPath(actor)
	local class = path ~= nil and getProxyClass(path) or nil
	if class == nil or Statics == nil then
		-- Not tried again: a path from the naming pattern may not exist.
		if path ~= nil and class == nil then missingProxyPaths[path] = true end
		uevr.params.functions.log_warn("[interactions] no pickup class " .. tostring(path) .. " for " .. actor:get_class():get_full_name())
		return nil
	end
	local transform = at:K2_GetComponentToWorld()
	local pickup = Statics:BeginDeferredActorSpawnFromClass(uevrUtils.get_world(), class, transform, 1, nil)
	if pickup == nil then return nil end
	Statics:FinishSpawningActor(pickup, transform)
	local mesh = uevrUtils.getValid(pickup, {"Mesh"}) or uevrUtils.getValid(pickup, {"MeshComponent"})
	if mesh == nil then
		uevrUtils.destroy_actor(pickup)
		return nil
	end
	mesh:SetMobility(EComponentMobility.Movable)
	mesh:SetCollisionEnabled(ECollisionEnabled.QueryAndPhysics)
	mesh:SetCollisionObjectType(ECollisionChannel.ECC_PhysicsBody)
	mesh.BodyInstance.bSimulatePhysics = true
	-- Gravity on: with it off, a released pickup (e.g. a water slug) is carried up to the surface by its buoyancy.
	mesh.BodyInstance.bEnableGravity = true
	mesh:SetEnableGravity(true)
	mesh:WakeAllRigidBodies()
	mesh:SetSimulatePhysics(false)
	mesh:SetCollisionResponseToChannel(ECollisionChannel.ECC_Pawn, ECollisionResponse.Ignore)
	actor:SetActorHiddenInGame(true)
	actor:SetActorEnableCollision(false)
	return pickup
end

-- The actor a grab takes: a spawned pickup in place of a world decoration (the decoration itself if that fails), otherwise actor.
local function resolveItem(actor, component)
	if classify(actor, component) ~= "proxy" then return actor end
	-- A touched capsule is a trigger around the decoration; the decoration's root says where it is.
	local at = component
	if at == nil or isA(component, getClasses().capsule) then at = uevrUtils.getValid(actor, {"RootComponent"}) end
	if at == nil then return actor end
	return spawnProxy(actor, at) or actor
end

local function getContacts(hand)
	return collision.getCollisionComponentsByLabel(OVERLAP_LABELS[hand])
end

-- Creatures (a water slug, small fish) are held as themselves, as the old grab did, so they keep animating: they have the game's
-- managed skeletal mesh.
local function holdReal(actor)
	return uevrUtils.getValid(actor, {"UWESkeletalMeshComponentManaged"}) ~= nil
end

-- What the game's interaction prompt is on: the HUD's hover target view model (what WBP_HoverTargetInfo shows), while the target is in
-- range for its prompt. The player controller's InteractComp doesn't count pickups such as a Lucifer Rotsac as interactable, so it
-- isn't used. The right hand only grabs, so a target it can't grab is left to the left grip.
local function getInteractTarget(state, hand)
	local viewModel = uevrUtils.getValid(pawn, {"Controller", "MyHUD", "HoverTargetViewModel"})
	if viewModel == nil or viewModel.HoveredTargetInRangeForPrompt ~= true then return nil end
	local target = uevrUtils.getValid(viewModel.HoveredActor)
	if target == nil or target.bActorIsBeingDestroyed then return nil end
	if hand == Handed.Right and classify(target, nil) == nil then return nil end
	return target
end

local function getEarGesture(state, hand)
	local _, _, _, gripEar = gestures.getHeadGestures(state, hand, true)
	return gripEar == true
end

-- main.lua's filter (menus, the vehicle wheel), and the ear grip, which main.lua gives the inventory (left) and tool switching (right).
local function canClaim(state, hand)
	if status.claimFilter ~= nil and status.claimFilter(state, hand) == false then return false end
	return not getEarGesture(state, hand)
end

local function pauseHandCollision(hand)
	local label = COLLISION_LABELS[hand]
	if label == nil then return end
	collision.setCollisionResponseToChannelByLabel(label, ECollisionChannel.ECC_PhysicsBody, ECollisionResponse.Ignore)
	delay(HAND_COLLISION_PAUSE_MS, function()
		collision.setCollisionResponseToChannelByLabel(label, ECollisionChannel.ECC_PhysicsBody, ECollisionResponse.Block)
	end)
end

-- A released item goes back to the game's physics (NetMulticast_SetPhysicsEnabled where the item has it; a static mesh otherwise
-- simulates itself, and a creature's skeletal mesh is left to its AI rather than ragdolling), with the throw velocity.
local function setPhysics(actor, mesh, velocity, hand)
	if actor.NetMulticast_SetPhysicsEnabled ~= nil then
		actor:NetMulticast_SetPhysicsEnabled(true, true)
	elseif mesh.StaticMesh ~= nil then
		mesh:SetSimulatePhysics(true)
	end
	if velocity ~= nil and mesh:IsAnySimulatingPhysics() then
		mesh:AddImpulse(uevrUtils.vector(velocity.x, velocity.y, velocity.z), uevrUtils.fname_from_string("None"), true)
	end
	mesh:SetCollisionResponseToChannel(ECollisionChannel.ECC_Pawn, ECollisionResponse.Block)
	pauseHandCollision(hand)
end

local function stopPhysics(actor, mesh)
	if actor.NetMulticast_SetPhysicsEnabled ~= nil then
		actor:NetMulticast_SetPhysicsEnabled(false, true)
	elseif mesh:IsAnySimulatingPhysics() then
		mesh:SetSimulatePhysics(false)
	end
end

-- The game's own pickup, through the pawn's inventory router (which doesn't need the item to be the interaction target; the item in
-- the hand is hidden). Without a router, A is pressed instead.
local function collect(actor, hand)
	local router = uevrUtils.getValid(pawn, {"InventoryRouterComponent"})
	if router ~= nil then
		router:PickupActor(actor, reusable_hit_result)
	else
		status.collectPresses = COLLECT_PRESS_FRAMES
	end
end

-- Only what the game supplies is set here. Every tunable value (buttons, grip hiding, toggle grip, claim priorities, real physics,
-- flight, touch, ray, haptics, dropping when the hand is taken) is in the profile's data\grabbable_parameters.json, set in the
-- Grabbable Config Dev tab. Grip hiding there is "none": main.lua's input callback already decides what the game sees of the grips
-- (swimming is on the right stick).
local itemGrab = grabbable.new({
	hands = HANDS,
	names = M.GRIP_OWNERS,
	inputPriority = INPUT_PRIORITY,
	isGrabbable = isGrabbable,
	getMesh = getMesh,
	holdReal = holdReal,
	resolveItem = resolveItem,
	canClaim = canClaim,
	getInteractTarget = getInteractTarget,
	isCollectGesture = getEarGesture,
	collectCallback = collect,
	touch = {
		getContacts = getContacts,
	},
	setPhysics = setPhysics,
	stopPhysics = stopPhysics,
})

uevrUtils.registerOnPreInputGetStateCallback(function(retval, userIndex, state)
	if userIndex ~= 0 or status.collectPresses <= 0 then return end
	uevrUtils.pressButton(state, XINPUT_GAMEPAD_A)
	status.collectPresses = status.collectPresses - 1
end, INPUT_PRIORITY)

function M.setEnabled(value)
	itemGrab:setEnabled(value == true)
end

-- filter: function(state, hand) -> false while grabbing should leave the grips alone
function M.setClaimFilter(filter)
	status.claimFilter = filter
end

-- True while hand has an item (flying or held), and for the rest of a grip press that grabbed, collected or dropped one.
function M.isHolding(hand)
	return itemGrab:isHolding(hand)
end

-- The copy of the item in hand (attached from the start of a grab), or nil.
function M.getHeldItemMesh(hand)
	return itemGrab:getHeldMesh(hand)
end

return M

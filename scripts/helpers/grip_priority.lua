-- Grip claim priorities (libs/grip) for this mod's systems. Highest wins a press.
local M = {
	ITEM_HELD = 200, -- interactions.lua (Physical Item Grab): a press while an item is already flying or held
	EAR = 150,       -- main.lua: an empty left hand gripping at the ear (inventory / PDA) takes the press from the yoke and item grabs
	YOKE = 100,      -- helpers/tadpole (Physical Driving 2): take hold of the TadPole's yoke with a hand at a handle
	ITEM_GRAB = 50,  -- interactions.lua (Physical Item Grab): grab what the hand touches or what the game's interaction target is on,
	                 -- or hold A on a target it can't grab (left hand)
}

return M

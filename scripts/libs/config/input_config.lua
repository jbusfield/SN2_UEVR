
local uevrUtils = require("libs/uevr_utils")
local configui = require("libs/configui")
local inputEnums = require("libs/enums/input")

local M = {}

local configFileName = "input_config"
local configTabLabel = "Input Config"
local widgetPrefix = "uevr_input_config_"

local configDefaults = {
    useSnapTurn = true,
    snapAngle = 45,
    fixStickDrift = false,
    smoothTurnSpeed = 50,
    pawnRotationMode = 4,
    --movementMethod = 2,
}

local function getConfigWidgets()
    return spliceableInlineArray {
         {
            widgetType = "combo",
            id = widgetPrefix .. "pawnRotationMode",
            label = "Movement Orientation",
            selections = {"Game", "Right Controller", "Left Controller", "Locked Head/HMD", "Follows Head (Simple)", "Follows Head (Advanced)", "Follows Head (While Moving)"},
            initialValue = configDefaults["pawnRotationMode"]
        },
        -- {
        --     widgetType = "slider_int",
        --     id = widgetPrefix .. "whileMovingTurnSpeed",
        --     label = "While Moving Turn Speed (degrees/s)",
        --     speed = 1.0,
        --     range = {10, 360},
        --     initialValue = configDefaults["whileMovingTurnSpeed"] or 90
        -- },
        -- {
        --     widgetType = "slider_int",
        --     id = widgetPrefix .. "maxAngularDeviation",
        --     label = "Max Angular Deviation (degrees, 0 = off)",
        --     speed = 1.0,
        --     range = {0, 180},
        --     initialValue = configDefaults["maxAngularDeviation"] or 0
        -- },
        -- {
        --     widgetType = "checkbox",
        --     id = widgetPrefix .. "maxAngularDeviationFixedSpeed",
        --     label = "Max Angular Deviation: Fixed Speed Turn (off: the head pushes the body)",
        --     initialValue = configDefaults["maxAngularDeviationFixedSpeed"] or false
        -- },
        -- {
        --     widgetType = "slider_int",
        --     id = widgetPrefix .. "maxAngularDeviationTurnSpeed",
        --     label = "Max Angular Deviation: Turn Speed (degrees/s)",
        --     speed = 1.0,
        --     range = {10, 360},
        --     initialValue = configDefaults["maxAngularDeviationTurnSpeed"] or 90
        -- },
        {
            widgetType = "checkbox",
            id = widgetPrefix .. "useSnapTurn",
            label = "Use Snap Turn",
            initialValue = configDefaults["useSnapTurn"]
        },
        {
            widgetType = "slider_int",
            id = widgetPrefix .. "snapAngle",
            label = "Snap Turn Angle",
            speed = 1.0,
            range = {2, 180},
            initialValue = configDefaults["snapAngle"]
        },
        {
            widgetType = "checkbox",
            id = widgetPrefix .. "fixStickDrift",
            label = "Fix Stick Drift",
            initialValue = configDefaults["fixStickDrift"]
        },
        {
            widgetType = "slider_int",
            id = widgetPrefix .. "smoothTurnSpeed",
            label = "Smooth Turn Speed",
            speed = 1.0,
            range = {1, 200},
            initialValue = configDefaults["smoothTurnSpeed"]
        },
        -- {
        --     widgetType = "combo",
        --     id = widgetPrefix .. "movementMethod",
        --     label = "Type",
        --     selections = {"UEVR", "Head/HMD", "Right Controller", "Left Controller"},
        --     initialValue = configDefaults["movementMethod"]
        -- },
    }
end

local function updateSetting(key, value)
    uevrUtils.executeUEVRCallbacks("on_input_config_param_change", key, value, true)
end

local function updateUIState(key)
    local exKey = widgetPrefix .. key
    if key == "useSnapTurn" then
        configui.hideWidget(widgetPrefix .. "snapAngle", not configui.getValue(exKey))
        configui.hideWidget(widgetPrefix .. "fixStickDrift", not configui.getValue(exKey))
        configui.hideWidget(widgetPrefix .. "smoothTurnSpeed", configui.getValue(exKey))
    elseif key == "pawnRotationMode" then
        configui.hideWidget(widgetPrefix .. "whileMovingTurnSpeed", configui.getValue(exKey) ~= inputEnums.PawnRotationMode.WHILE_MOVING)
    elseif key == "maxAngularDeviation" or key == "maxAngularDeviationFixedSpeed" then
        local limitOn = (tonumber(configui.getValue(widgetPrefix .. "maxAngularDeviation")) or 0) > 0
        configui.hideWidget(widgetPrefix .. "maxAngularDeviationFixedSpeed", not limitOn)
        configui.hideWidget(widgetPrefix .. "maxAngularDeviationTurnSpeed", not (limitOn and configui.getValue(widgetPrefix .. "maxAngularDeviationFixedSpeed") == true))
    end
end

configui.onUpdate(widgetPrefix .. "useSnapTurn", function(value)
    updateSetting("useSnapTurn", value)
    updateUIState("useSnapTurn")
end)

configui.onUpdate(widgetPrefix .. "snapAngle", function(value)
    updateSetting("snapAngle", value)
end)

configui.onUpdate(widgetPrefix .. "fixStickDrift", function(value)
    updateSetting("fixStickDrift", value)
end)

configui.onUpdate(widgetPrefix .. "smoothTurnSpeed", function(value)
    updateSetting("smoothTurnSpeed", value)
end)

-- configui.onUpdate(widgetPrefix .. "movementMethod", function(value)
--     updateSetting("movementMethod", value)
-- end)

configui.onUpdate(widgetPrefix .. "pawnRotationMode", function(value)
    updateSetting("pawnRotationMode", value)
    updateUIState("pawnRotationMode")
end)

configui.onUpdate(widgetPrefix .. "whileMovingTurnSpeed", function(value)
    updateSetting("whileMovingTurnSpeed", value)
end)

configui.onUpdate(widgetPrefix .. "maxAngularDeviation", function(value)
    updateSetting("maxAngularDeviation", value)
    updateUIState("maxAngularDeviation")
end)

configui.onUpdate(widgetPrefix .. "maxAngularDeviationFixedSpeed", function(value)
    updateSetting("maxAngularDeviationFixedSpeed", value)
    updateUIState("maxAngularDeviationFixedSpeed")
end)

configui.onUpdate(widgetPrefix .. "maxAngularDeviationTurnSpeed", function(value)
    updateSetting("maxAngularDeviationTurnSpeed", value)
end)

configui.onCreate(widgetPrefix .. "useSnapTurn", function(value)
    --print("Creating useSnapTurn widget")
    configui.setValue(widgetPrefix .. "useSnapTurn", configDefaults["useSnapTurn"], true)
    updateUIState("useSnapTurn")
end)

configui.onCreate(widgetPrefix .. "snapAngle", function(value)
    configui.setValue(widgetPrefix .. "snapAngle", configDefaults["snapAngle"], true)
end)

configui.onCreate(widgetPrefix .. "fixStickDrift", function(value)
    if value == nil then value = configDefaults["fixStickDrift"] or false end
    configui.setValue(widgetPrefix .. "fixStickDrift", value, true)
    updateSetting("fixStickDrift", value)
end)

configui.onCreate(widgetPrefix .. "smoothTurnSpeed", function(value)
    configui.setValue(widgetPrefix .. "smoothTurnSpeed", configDefaults["smoothTurnSpeed"], true)
end)

-- configui.onCreate(widgetPrefix .. "movementMethod", function(value)
--     configui.setValue(widgetPrefix .. "movementMethod", configDefaults["movementMethod"], true)
-- end)

configui.onCreate(widgetPrefix .. "pawnRotationMode", function(value)
    configui.setValue(widgetPrefix .. "pawnRotationMode", configDefaults["pawnRotationMode"], true)
end)

configui.onCreate(widgetPrefix .. "whileMovingTurnSpeed", function(value)
    configui.setValue(widgetPrefix .. "whileMovingTurnSpeed", configDefaults["whileMovingTurnSpeed"] or 90, true)
    updateUIState("pawnRotationMode")
end)

configui.onCreate(widgetPrefix .. "maxAngularDeviation", function(value)
    configui.setValue(widgetPrefix .. "maxAngularDeviation", configDefaults["maxAngularDeviation"] or 0, true)
end)

configui.onCreate(widgetPrefix .. "maxAngularDeviationFixedSpeed", function(value)
    configui.setValue(widgetPrefix .. "maxAngularDeviationFixedSpeed", configDefaults["maxAngularDeviationFixedSpeed"] or false, true)
end)

configui.onCreate(widgetPrefix .. "maxAngularDeviationTurnSpeed", function(value)
    configui.setValue(widgetPrefix .. "maxAngularDeviationTurnSpeed", configDefaults["maxAngularDeviationTurnSpeed"] or 90, true)
    updateUIState("maxAngularDeviationFixedSpeed")
end)


function M.init(m_paramManager)
    configDefaults = m_paramManager and m_paramManager:getAllActiveProfileParams() or {}

	m_paramManager:registerProfileChangeCallback(function(profileParams)
        for key, value in pairs(profileParams) do
            configui.setValue(widgetPrefix .. key, value, true)
            updateUIState(key)
        end
	end)
     -- M.showConfiguration(configFileName)
    -- for key, value in pairs(parameters) do
    --     updateUIState(key)
    --     configui.setValue(widgetPrefix .. key, value, true)
    -- end
end

function M.getConfigurationWidgets(options)
	return configui.applyOptionsToConfigWidgets(getConfigWidgets(), options)
end

function M.showConfiguration(saveFileName, options)
	local configDefinition = {
		{
			panelLabel = configTabLabel,
			saveFile = saveFileName,
			layout = spliceableInlineArray{
				expandArray(M.getConfigurationWidgets, options)
			}
		}
	}
	configui.create(configDefinition)
end

uevrUtils.registerUEVRCallback("on_input_config_param_change", function(key, value)
    configui.setValue(widgetPrefix .. key, value, true)
    updateUIState(key)
end)

return M
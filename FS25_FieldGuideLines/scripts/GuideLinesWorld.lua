-- Field Guide Lines: placing markers while driving or on foot.

GuideLinesWorld = {}
GuideLinesWorld.CLOSE_RADIUS = 4        -- metres from the first marker at which the next marker closes the shape
GuideLinesWorld.MIN_LENGTH = 0.5        -- metres, so a double press doesn't place two markers
GuideLinesWorld.MESSAGE_MS = 2500

GuideLinesWorld.shape = nil             -- the shape being drawn
GuideLinesWorld.events = {}

--- Where the player is: the middle of the vehicle, or the player on foot
function GuideLinesWorld.getPosition()
    if g_localPlayer == nil then
        return nil
    end
    local vehicle = g_localPlayer:getCurrentVehicle()
    if vehicle ~= nil and vehicle.rootNode ~= nil then
        local x, _, z = getWorldTranslation(vehicle.rootNode)
        return x, z
    end
    local x, _, z = g_localPlayer:getPosition()
    return x, z
end

local function showMessage(text)
    g_currentMission:showBlinkingWarning(text, GuideLinesWorld.MESSAGE_MS)
end

function GuideLinesWorld.canClose(x, z)
    local shape = GuideLinesWorld.shape
    return shape ~= nil and #shape.points >= 3
        and GuideGeometry.distance(x, z, shape.points[1].x, shape.points[1].z) <= GuideLinesWorld.CLOSE_RADIUS
end

function GuideLinesWorld.onPlaceMarker()
    local x, z = GuideLinesWorld.getPosition()
    if x == nil then
        return
    end
    GuideLines.visible = true
    local shape = GuideLinesWorld.shape
    if shape == nil then
        GuideLinesWorld.shape = GuideLines.addShape(x, z)
        showMessage(g_i18n:getText("fgl_world_first"))
    elseif GuideLinesWorld.canClose(x, z) then
        GuideLines.closeShape(shape)
        GuideLinesWorld.shape = nil
        showMessage(g_i18n:getText("fgl_world_closed"))
    else
        local last, previous = shape.points[#shape.points], shape.points[#shape.points - 1]
        local length = GuideGeometry.distance(last.x, last.z, x, z)
        if length < GuideLinesWorld.MIN_LENGTH then
            return
        end
        GuideLines.addPoint(shape, x, z)
        if previous ~= nil then
            showMessage(string.format(g_i18n:getText("fgl_world_corner"), #shape.points, length,
                GuideGeometry.cornerDegrees(previous.x, previous.z, last.x, last.z, x, z)))
        else
            showMessage(string.format(g_i18n:getText("fgl_world_line"), #shape.points, length))
        end
    end
    GuideLinesWorld.updateEvents()
end

--- Only ever takes back markers of the line being drawn here, never a finished shape
function GuideLinesWorld.onUndo()
    if GuideLinesWorld.shape == nil then
        return
    end
    GuideLinesWorld.shape = GuideLines.undo()
    showMessage(g_i18n:getText("fgl_world_undo"))
    GuideLinesWorld.updateEvents()
end

function GuideLinesWorld.finish()
    local shape = GuideLinesWorld.shape
    if shape ~= nil and #shape.points < 2 then
        GuideLines.removeShape(shape)
    end
    GuideLinesWorld.shape = nil
    GuideLines.preview = nil
    GuideLines.markDirty()
    GuideLinesWorld.updateEvents()
end

function GuideLinesWorld.onFinish()
    if GuideLinesWorld.shape ~= nil then
        GuideLinesWorld.finish()
        showMessage(g_i18n:getText("fgl_world_finished"))
    end
end

--- The line from the last marker to the player
function GuideLinesWorld.updatePreview()
    GuideLines.preview = nil
    local shape = GuideLinesWorld.shape
    if shape == nil then
        return
    end
    local x, z = GuideLinesWorld.getPosition()
    if x == nil then
        return
    end
    if GuideLinesWorld.canClose(x, z) then
        x, z = shape.points[1].x, shape.points[1].z
    end
    local last = shape.points[#shape.points]
    GuideLines.preview = {last.x, last.z, x, z, withoutMarker = true}
end

function GuideLinesWorld.reset()
    GuideLinesWorld.shape = nil
    GuideLinesWorld.events = {}
end

---------------------------------------------------------------------------------------------------
-- keys
---------------------------------------------------------------------------------------------------
--- The keys only show in the help while a line is being drawn (undo and finish do nothing without one)
function GuideLinesWorld.updateEvents()
    local isDrawing = GuideLinesWorld.shape ~= nil
    for _, action in ipairs({"FGL_PLACE", "FGL_UNDO", "FGL_FINISH"}) do
        local eventId = GuideLinesWorld.events[action]
        if eventId ~= nil then
            g_inputBinding:setActionEventTextVisibility(eventId, isDrawing)
        end
    end
end

-- the game calls this again whenever the player gets in or out of a vehicle, which makes the old event ids void
function GuideLinesWorld.registerActionEvents(playerInput)
    if playerInput.player ~= nil and playerInput.player.isOwner == false then
        return
    end
    GuideLinesWorld.events = {}
    local actions = {
        FGL_PLACE = GuideLinesWorld.onPlaceMarker,
        FGL_UNDO = GuideLinesWorld.onUndo,
        FGL_FINISH = GuideLinesWorld.onFinish,
        FGL_TOGGLE = GuideLines.toggleVisible
    }
    for action, callback in pairs(actions) do
        local _, eventId = g_inputBinding:registerActionEvent(InputAction[action], GuideLinesWorld, callback, false, true, false, true)
        if eventId ~= nil and eventId ~= "" then
            g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_NORMAL)
            g_inputBinding:setActionEventTextVisibility(eventId, false)
            GuideLinesWorld.events[action] = eventId
        end
    end
    GuideLinesWorld.updateEvents()
end

if PlayerInputComponent ~= nil and PlayerInputComponent.registerGlobalPlayerActionEvents ~= nil then
    PlayerInputComponent.registerGlobalPlayerActionEvents = Utils.appendedFunction(
        PlayerInputComponent.registerGlobalPlayerActionEvents, GuideLinesWorld.registerActionEvents)
else
    print("Warning: [FieldGuideLines] markers can only be placed in the construction menu")
end

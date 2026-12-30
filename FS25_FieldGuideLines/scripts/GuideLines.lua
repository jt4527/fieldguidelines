-- Field Guide Lines: holds the drawn shapes and shows them in the construction menu, in vehicles and on foot.
-- The lines are real 3D boxes placed in the world (guideLine.i3d).
-- The tool that edits them is ConstructionBrushGuideLines.lua.

GuideLines = {}

GuideLines.LINE_SCREEN_SIZE = 0.012   -- line thickness as a share of the distance to the camera
GuideLines.LINE_MIN_WIDTH = 0.12       -- metres
GuideLines.LINE_MAX_WIDTH = 6          -- metres
GuideLines.SAMPLE_STEP = 2             -- metres between the points where a line follows the ground
GuideLines.MAX_PIECES = 400            -- longer steps are used when all lines together would need more pieces
GuideLines.HEIGHT_OFFSET = 0.15        -- metres above the ground
GuideLines.WORLD_REFRESH_MS = 5000     -- the same outside the construction menu
GuideLines.WORLD_UPDATE_MS = 100       -- outside the menu the line widths don't need every frame
GuideLines.WORLD_VIEW_DISTANCE = 800   -- metres
GuideLines.REFRESH_MS = 1000           -- how often the ground heights are read again (the terrain can be sculpted)

-- children of guideLine.i3d: one box per line colour, then the dark centre stripe and the land boundary
GuideLines.NUM_COLORS = 5
GuideLines.CENTRE_INDEX = 6
GuideLines.LAND_INDEX = 7
GuideLines.COLOR_VALUES = {{1, 0.05, 0.6}, {0, 0.85, 1}, {1, 0.8, 0}, {1, 0.25, 0}, {1, 1, 1}}    -- fallback lines only
GuideLines.MOD_DIRECTORY = g_currentModDirectory

GuideLines.pools = {}       -- box nodes in the world, by colour index
GuideLines.used = {}        -- how many of each are in use this frame
GuideLines.shapes = {}      -- each: {points = {{x=, z=}, ...}, closed = bool}
GuideLines.preview = nil    -- {x1, z1, x2, z2}: the line from the last marker to the cursor
GuideLines.hover = nil      -- the marker under the cursor
GuideLines.visible = true
GuideLines.colorIndex = 1
GuideLines.lastRefresh = 0
GuideLines.nextWorldUpdate = 0
GuideLines.wasConstructionOpen = false

---------------------------------------------------------------------------------------------------
-- shapes
---------------------------------------------------------------------------------------------------
function GuideLines.markDirty()
    GuideLines.lines = nil
    GuideLines.nextWorldUpdate = 0
end

function GuideLines.addShape(x, z)
    local shape = {points = {{x = x, z = z}}, closed = false}
    table.insert(GuideLines.shapes, shape)
    GuideLines.markDirty()
    return shape
end

function GuideLines.addPoint(shape, x, z)
    table.insert(shape.points, {x = x, z = z})
    GuideLines.markDirty()
end

function GuideLines.closeShape(shape)
    shape.closed = true
    GuideLines.markDirty()
end

function GuideLines.movePoint(point, x, z)
    point.x, point.z = x, z
    GuideLines.markDirty()
end

function GuideLines.removeShape(shape)
    for i = #GuideLines.shapes, 1, -1 do
        if GuideLines.shapes[i] == shape then
            table.remove(GuideLines.shapes, i)
        end
    end
    GuideLines.hover = nil
    GuideLines.markDirty()
end

function GuideLines.hasShape(shape)
    for _, other in ipairs(GuideLines.shapes) do
        if other == shape then
            return true
        end
    end
    return false
end

function GuideLines.deleteAll()
    GuideLines.shapes = {}
    GuideLines.preview = nil
    GuideLines.hover = nil
    GuideLines.markDirty()
end

--- Asks first. The savegame keeps the old lines until the game is saved again.
function GuideLines.askDeleteAll()
    if #GuideLines.shapes == 0 then
        return
    end
    YesNoDialog.show(function(_, yes)
        if yes == true then
            GuideLines.deleteAll()
        end
    end, GuideLines, string.format(g_i18n:getText("fgl_delete_all_question"), #GuideLines.shapes))
end

--- Take back the last step of the newest shape: open it again if it was closed, otherwise drop its last marker.
-- @return the shape, or nil when nothing is left of it
function GuideLines.undo()
    local shape = GuideLines.shapes[#GuideLines.shapes]
    if shape == nil then
        return nil
    end
    GuideLines.hover = nil
    GuideLines.markDirty()
    if shape.closed then
        shape.closed = false
        return shape
    end
    table.remove(shape.points)
    if #shape.points == 0 then
        GuideLines.removeShape(shape)
        return nil
    end
    return shape
end

--- Nearest marker within the radius: shape, index
function GuideLines.findMarker(x, z, radius)
    local bestShape, bestIndex, bestDistance = nil, nil, radius
    for _, shape in ipairs(GuideLines.shapes) do
        for i, point in ipairs(shape.points) do
            local distance = GuideGeometry.distance(x, z, point.x, point.z)
            if distance <= bestDistance then
                bestShape, bestIndex, bestDistance = shape, i, distance
            end
        end
    end
    return bestShape, bestIndex
end

function GuideLines.nextColor()
    GuideLines.colorIndex = GuideLines.colorIndex % GuideLines.NUM_COLORS + 1
    GuideLines.nextWorldUpdate = 0
end

---------------------------------------------------------------------------------------------------
-- drawing
---------------------------------------------------------------------------------------------------
function GuideLines.getHeight(x, z)
    return getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z) + GuideLines.HEIGHT_OFFSET
end

function GuideLines.getCameraPosition()
    return getWorldTranslation(g_cameraManager:getActiveCamera())
end

function GuideLines.getCameraDistance(x, y, z)
    local cx, cy, cz = GuideLines.getCameraPosition()
    return math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2 + (z - cz) ^ 2)
end

--- Thickness that looks about the same on screen at any zoom
function GuideLines.getWidth(distance)
    return math.max(GuideLines.LINE_MIN_WIDTH, math.min(GuideLines.LINE_MAX_WIDTH, distance * GuideLines.LINE_SCREEN_SIZE))
end

local function buildLine(x1, z1, x2, z2, step)
    local samples = GuideGeometry.sampleSegment(x1, z1, x2, z2, step)
    local pieces = {}
    local px, pz = samples[1], samples[2]
    local py = GuideLines.getHeight(px, pz)
    for i = 3, #samples, 2 do
        local x, z = samples[i], samples[i + 1]
        local y = GuideLines.getHeight(x, z)
        local midX, midZ, midY = (px + x) * 0.5, (pz + z) * 0.5, (py + y) * 0.5
        -- a straight piece would cut through a bump between its ends, so it is lifted over it
        midY = math.max(midY, GuideLines.getHeight(midX, midZ))
        local dx, dy, dz = x - px, y - py, z - pz
        pieces[#pieces + 1] = {x = midX, y = midY, z = midZ, dx = dx, dy = dy, dz = dz,
            length = math.sqrt(dx * dx + dy * dy + dz * dz)}
        px, py, pz = x, y, z
    end
    return pieces
end

function GuideLines.buildLines()
    local segments, total = {}, 0
    for _, shape in ipairs(GuideLines.shapes) do
        local count = #shape.points
        for i = 1, shape.closed and count or count - 1 do
            local a, b = shape.points[i], shape.points[i % count + 1]
            segments[#segments + 1] = {a, b}
            total = total + GuideGeometry.distance(a.x, a.z, b.x, b.z)
        end
    end
    local step = math.max(GuideLines.SAMPLE_STEP, total / GuideLines.MAX_PIECES)
    local lines = {}
    for i, segment in ipairs(segments) do
        lines[i] = buildLine(segment[1].x, segment[1].z, segment[2].x, segment[2].z, step)
    end
    return lines
end

--- Loads the box model once. Returns false when it can't be loaded.
function GuideLines.loadModel()
    if GuideLines.modelRoot ~= nil then
        return true
    end
    if GuideLines.modelFailed then
        return false
    end
    local node, requestId, reason = g_i3DManager:loadSharedI3DFile(GuideLines.MOD_DIRECTORY .. "guideLine.i3d", false, false)
    GuideLines.modelRequestId = requestId
    if node == nil or node == 0 then
        GuideLines.modelFailed = true
        print("Warning: [FieldGuideLines] could not load the line model, reason: " .. tostring(reason))
        return false
    end
    local group = node
    if getNumOfChildren(group) == 1 then
        group = getChildAt(group, 0)
    end
    if getNumOfChildren(group) < GuideLines.LAND_INDEX then
        GuideLines.modelFailed = true
        delete(node)
        print("Warning: [FieldGuideLines] the line model has " .. tostring(getNumOfChildren(group)) .. " parts, expected 7")
        return false
    end
    GuideLines.modelRoot = node
    GuideLines.modelGroup = group
    print("Info: [FieldGuideLines] line model loaded")
    return true
end

--- The next free box of a colour, visible in the world
function GuideLines.nextBox(index)
    local pool = GuideLines.pools[index]
    if pool == nil then
        pool = {}
        GuideLines.pools[index] = pool
    end
    local used = (GuideLines.used[index] or 0) + 1
    GuideLines.used[index] = used
    local box = pool[used]
    if box == nil then
        box = {node = clone(getChildAt(GuideLines.modelGroup, index - 1), false, false, false), visible = true}
        link(getRootNode(), box.node)
        setVisibility(box.node, true)
        pool[used] = box
    elseif not box.visible then
        setVisibility(box.node, true)
        box.visible = true
    end
    return box.node
end

--- Hides the boxes that were not used this frame
function GuideLines.hideUnused()
    for index, pool in pairs(GuideLines.pools) do
        for i = (GuideLines.used[index] or 0) + 1, #pool do
            if pool[i].visible then
                setVisibility(pool[i].node, false)
                pool[i].visible = false
            end
        end
    end
end

function GuideLines.hideAll()
    GuideLines.used = {}
    GuideLines.hideUnused()
end

function GuideLines.deleteNodes()
    for _, pool in pairs(GuideLines.pools) do
        for _, box in ipairs(pool) do
            delete(box.node)
        end
    end
    GuideLines.pools, GuideLines.used = {}, {}
    if GuideLines.modelRoot ~= nil then
        delete(GuideLines.modelRoot)
        GuideLines.modelRoot, GuideLines.modelGroup = nil, nil
    end
    if GuideLines.modelRequestId ~= nil then
        g_i3DManager:releaseSharedI3DFile(GuideLines.modelRequestId)
        GuideLines.modelRequestId = nil
    end
    GuideLines.modelFailed = false
end

local function placeBox(index, piece, y, width, height)
    local node = GuideLines.nextBox(index)
    setTranslation(node, piece.x, y, piece.z)
    -- setDirection resets the scale, so the scale comes last
    setDirection(node, piece.dx, piece.dy, piece.dz, 0, 1, 0)
    setScale(node, width, height, piece.length)
end

function GuideLines.showLine(pieces, camX, camY, camZ)
    for _, piece in ipairs(pieces) do
        local distance = math.sqrt((piece.x - camX) ^ 2 + (piece.y - camY) ^ 2 + (piece.z - camZ) ^ 2)
        if piece.length > 0.01 and distance <= GuideLines.viewDistance then
            local width = GuideLines.getWidth(distance)
            -- higher up when seen from far away, where the game draws the ground more coarsely
            local y = piece.y + width * 0.15
            placeBox(GuideLines.colorIndex, piece, y, width, width * 0.2)
            placeBox(GuideLines.CENTRE_INDEX, piece, y, width * 0.2, width * 0.3)
        end
    end
end

--- A square on the ground and a tall post above it
function GuideLines.showMarker(x, z, scale, camX, camY, camZ)
    local y = GuideLines.getHeight(x, z)
    local distance = math.sqrt((x - camX) ^ 2 + (y - camY) ^ 2 + (z - camZ) ^ 2)
    if distance > GuideLines.viewDistance then
        return
    end
    local width = GuideLines.getWidth(distance)
    local base = GuideLines.nextBox(GuideLines.colorIndex)
    setTranslation(base, x, y + width * 0.15, z)
    setDirection(base, 1, 0, 1, 0, 1, 0)
    setScale(base, width * 2.5 * scale, width * 0.4, width * 2.5 * scale)
    local post = GuideLines.nextBox(GuideLines.colorIndex)
    setTranslation(post, x, y, z)
    setDirection(post, 0, 0, 1, 0, 1, 0)    -- the box may have been a sloped line piece before
    setScale(post, width * 0.6, math.max(3, distance * 0.05), width * 0.6)
end

--- Only when the model can't be loaded: thin lines from the game's own debug drawing
local function drawFallback(pieces)
    local c = GuideLines.COLOR_VALUES[GuideLines.colorIndex]
    for _, p in ipairs(pieces) do
        local hx, hy, hz = p.dx * 0.5, p.dy * 0.5, p.dz * 0.5
        drawDebugLine(p.x - hx, p.y - hy, p.z - hz, c[1], c[2], c[3], p.x + hx, p.y + hy, p.z + hz, c[1], c[2], c[3], false)
    end
end

function GuideLines.isConstructionOpen()
    return g_gui ~= nil and g_gui.currentGuiName == "ConstructionScreen"
end

function GuideLines.updateDisplay()
    local now = g_time or 0
    local isConstruction = GuideLines.isConstructionOpen()
    if isConstruction ~= GuideLines.wasConstructionOpen then
        GuideLines.wasConstructionOpen = isConstruction
        GuideLines.hover = nil
        GuideLines.nextWorldUpdate = 0
        if isConstruction then
            -- the construction tool takes over from here
            GuideLinesWorld.finish()
        else
            GuideLines.preview = nil
        end
    end
    if not isConstruction then
        -- other menus cover the world, so everything can stay as it is
        if g_gui:getIsGuiVisible() or now < GuideLines.nextWorldUpdate then
            return
        end
        GuideLines.nextWorldUpdate = now + GuideLines.WORLD_UPDATE_MS
        GuideLinesWorld.updatePreview()
    end
    GuideLines.viewDistance = isConstruction and math.huge or GuideLines.WORLD_VIEW_DISTANCE

    local hasContent = #GuideLines.shapes > 0 or GuideLines.preview ~= nil
    if not (GuideLines.visible and hasContent and g_terrainNode ~= nil) then
        if GuideLines.isShown then
            GuideLines.hideAll()
            GuideLines.isShown = false
        end
        return
    end

    local refresh = isConstruction and GuideLines.REFRESH_MS or GuideLines.WORLD_REFRESH_MS
    if GuideLines.lines == nil or now - GuideLines.lastRefresh > refresh then
        GuideLines.lines = GuideLines.buildLines()
        GuideLines.lastRefresh = now
    end

    local previewLine = nil
    local p = GuideLines.preview
    if p ~= nil then
        local length = GuideGeometry.distance(p[1], p[2], p[3], p[4])
        if length > 0.1 then
            previewLine = buildLine(p[1], p[2], p[3], p[4], math.max(GuideLines.SAMPLE_STEP, length / 100))
        end
    end

    if not GuideLines.loadModel() then
        for _, line in ipairs(GuideLines.lines) do
            drawFallback(line)
        end
        if previewLine ~= nil then
            drawFallback(previewLine)
        end
        return
    end

    GuideLines.used = {}
    GuideLines.isShown = true
    local camX, camY, camZ = GuideLines.getCameraPosition()
    for _, line in ipairs(GuideLines.lines) do
        GuideLines.showLine(line, camX, camY, camZ)
    end
    for _, shape in ipairs(GuideLines.shapes) do
        for _, point in ipairs(shape.points) do
            GuideLines.showMarker(point.x, point.z, point == GuideLines.hover and 1.6 or 1, camX, camY, camZ)
        end
    end
    if p ~= nil then
        if previewLine ~= nil then
            GuideLines.showLine(previewLine, camX, camY, camZ)
        end
        if not p.withoutMarker then
            GuideLines.showMarker(p[3], p[4], 1, camX, camY, camZ)
        end
    end
    GuideLines.hideUnused()
end

---------------------------------------------------------------------------------------------------
-- game hooks
---------------------------------------------------------------------------------------------------
function GuideLines:loadMap()
    GuideLines.reset()
    GuideBoundary.install()
    GuideLinesSavegame.load()
end

function GuideLines:deleteMap()
    LandBoundary.deleteNodes()
    GuideLines.deleteNodes()
    GuideLines.reset()
end

function GuideLines:update(dt)
    GuideLines.updateDisplay()
    LandBoundary.update()
end

function GuideLines.reset()
    GuideLines.shapes = {}
    GuideLines.preview = nil
    GuideLines.hover = nil
    GuideLines.colorIndex = 1
    GuideLines.wasConstructionOpen = false
    GuideLinesWorld.reset()
    GuideBoundary.reset()
    LandBoundary.reset()
    GuideLines.visible = true
    GuideLines.markDirty()
end

function GuideLines.toggleVisible()
    GuideLines.visible = not GuideLines.visible
    GuideLines.nextWorldUpdate = 0
end

local MENU_ACTIONS = {
    {name = "FGL_TOGGLE", callback = GuideLines.toggleVisible},
    {name = "FGL_BOUNDARY", callback = function() GuideBoundary.toggle() end},
    {name = "FGL_LAND", callback = function() LandBoundary.toggle() end},
    {name = "FGL_DELETE_ALL", callback = GuideLines.askDeleteAll}
}

local function removeMenuEvents(screen)
    for _, eventId in ipairs(screen.fieldGuideLinesEvents or {}) do
        g_inputBinding:removeActionEvent(eventId)
    end
    screen.fieldGuideLinesEvents = nil
end

local function addMenuEvents(screen)
    removeMenuEvents(screen)
    screen.fieldGuideLinesEvents = {}
    for _, action in ipairs(MENU_ACTIONS) do
        local _, eventId = g_inputBinding:registerActionEvent(InputAction[action.name], screen, action.callback, false, true, false, true)
        if eventId ~= nil and eventId ~= "" then
            g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_NORMAL)
            g_inputBinding:setActionEventText(eventId, g_i18n:getText("input_" .. action.name))
            g_inputBinding:setActionEventTextVisibility(eventId, true)
            table.insert(screen.fieldGuideLinesEvents, eventId)
        end
    end
end

if ConstructionScreen ~= nil then
    ConstructionScreen.registerMenuActionEvents = Utils.appendedFunction(ConstructionScreen.registerMenuActionEvents, addMenuEvents)
    ConstructionScreen.removeMenuActionEvents = Utils.appendedFunction(ConstructionScreen.removeMenuActionEvents, removeMenuEvents)
end

-- guideLinesTool.xml names this brush type "FS25_FieldGuideLines.guideLines"
if g_constructionBrushTypeManager ~= nil then
    g_constructionBrushTypeManager:addBrushType("guideLines", "ConstructionBrushGuideLines",
        g_currentModDirectory .. "scripts/ConstructionBrushGuideLines.lua")
else
    print("Warning: [FieldGuideLines] construction brush manager not found, the drawing tool is unavailable")
end

addModEventListener(GuideLines)

-- Field Guide Lines: the guide lines act as walls for the ground painting brush.
-- While the mouse button is held, the brush can't cross a line but slides along it. Otherwise it moves freely, and
-- near a line it sits right against it, on the side the mouse is on.

GuideBoundary = {}
GuideBoundary.enabled = true
GuideBoundary.brush = nil       -- the active painting brush
GuideBoundary.x = nil           -- where the brush is held
GuideBoundary.z = nil

function GuideBoundary.reset()
    GuideBoundary.enabled = true
    GuideBoundary.brush = nil
    GuideBoundary.x, GuideBoundary.z = nil, nil
end

function GuideBoundary.toggle()
    GuideBoundary.enabled = not GuideBoundary.enabled
    GuideBoundary.x, GuideBoundary.z = nil, nil
end

function GuideBoundary.getWalls()
    local walls = {}
    for _, shape in ipairs(GuideLines.shapes) do
        local count = #shape.points
        for i = 1, shape.closed and count or count - 1 do
            local a, b = shape.points[i], shape.points[i % count + 1]
            walls[#walls + 1] = {a.x, a.z, b.x, b.z}
        end
    end
    return walls
end

--- Hidden lines are never a boundary: nobody should run into walls they can't see
function GuideBoundary.isActive()
    return GuideBoundary.enabled and GuideBoundary.brush ~= nil and GuideLines.visible and #GuideLines.shapes > 0
end

--- Where the brush may be when the mouse points at x, z. Asking again for the same spot gives the same answer.
function GuideBoundary.constrain(x, z)
    local brush = GuideBoundary.brush
    local radius = brush.brushRadius or 0
    local isSquare = Landscaping ~= nil and Landscaping.BRUSH_SHAPE ~= nil and brush.brushShape == Landscaping.BRUSH_SHAPE.SQUARE
    local walls = GuideBoundary.getWalls()
    if Input.isMouseButtonPressed(Input.MOUSE_BUTTON_LEFT) and GuideBoundary.x ~= nil then
        x, z = GuideGeometry.slide(walls, GuideBoundary.x, GuideBoundary.z, x, z, radius, isSquare)
    else
        x, z = GuideGeometry.pushOffWalls(walls, x, z, radius, isSquare)
    end
    GuideBoundary.x, GuideBoundary.z = x, z
    return x, z
end

local function getConstrainedPosition(cursor, superFunc, ...)
    local x, y, z = superFunc(cursor, ...)
    if x == nil or z == nil or not GuideBoundary.isActive() or GuideBoundary.brush.cursor ~= cursor then
        return x, y, z
    end
    local cx, cz = GuideBoundary.constrain(x, z)
    if cx ~= x or cz ~= z then
        return cx, getTerrainHeightAtWorldPos(g_terrainNode, cx, 0, cz), cz
    end
    return x, y, z
end

--- Shows the brush where it really is
local function updateRaycast(cursor, superFunc, ...)
    superFunc(cursor, ...)
    if not GuideBoundary.isActive() or GuideBoundary.brush.cursor ~= cursor or cursor.rootNode == nil then
        return
    end
    local x, y, z = cursor:getPosition()
    if x == nil then
        return
    end
    setWorldTranslation(cursor.rootNode, x, y, z)
    if cursor.shapeNode ~= nil and cursor.shapeScale ~= nil and cursor.updateCursorHeights ~= nil and getVisibility(cursor.shapeNode) then
        cursor:updateCursorHeights(x, y, z, cursor.shapeScale)
    end
end

--- Called when the map loads, after every mod's scripts: PerfectEdge replaces the same cursor functions without calling
--- the earlier ones, so this has to go on top of it. Its axis lock then keeps working inside the boundary.
function GuideBoundary.install()
    if GuiTopDownCursor == nil or ConstructionBrushPaint == nil or GuiTopDownCursor.updateRaycast == nil
        or GuiTopDownCursor.getPosition == nil or GuiTopDownCursor.getHitTerrainPosition == nil
        or Input.isMouseButtonPressed == nil then
        print("Warning: [FieldGuideLines] the painting brush was not found, guide lines won't act as a boundary")
        return
    end
    if GuiTopDownCursor.fieldGuideLinesInstalled then
        return
    end
    GuiTopDownCursor.fieldGuideLinesInstalled = true
    GuiTopDownCursor.getPosition = Utils.overwrittenFunction(GuiTopDownCursor.getPosition, getConstrainedPosition)
    GuiTopDownCursor.getHitTerrainPosition = Utils.overwrittenFunction(GuiTopDownCursor.getHitTerrainPosition, getConstrainedPosition)
    GuiTopDownCursor.updateRaycast = Utils.overwrittenFunction(GuiTopDownCursor.updateRaycast, updateRaycast)
    ConstructionBrushPaint.activate = Utils.prependedFunction(ConstructionBrushPaint.activate, function(brush)
        GuideBoundary.brush = brush
        GuideBoundary.x, GuideBoundary.z = nil, nil
    end)
    ConstructionBrushPaint.deactivate = Utils.appendedFunction(ConstructionBrushPaint.deactivate, function(brush)
        if GuideBoundary.brush == brush then
            GuideBoundary.brush = nil
        end
    end)
    print("Info: [FieldGuideLines] boundary for the painting brush ready")
end

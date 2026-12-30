-- Field Guide Lines: the drawing tool in the construction menu.
-- Loaded by the game through addBrushType (see GuideLines.lua), so it is not listed in modDesc.xml.

ConstructionBrushGuideLines = {}
local ConstructionBrushGuideLines_mt = Class(ConstructionBrushGuideLines, ConstructionBrush)

ConstructionBrushGuideLines.GRID_STEP = math.rad(22.5)    -- first line: the ground's own clean angles
ConstructionBrushGuideLines.CORNER_STEP = math.rad(45)    -- later lines: relative to the line before
ConstructionBrushGuideLines.LENGTH_STEP = 1               -- metres
ConstructionBrushGuideLines.HOVER_SCREEN_SIZE = 0.02      -- grab radius of a marker, as a share of the camera distance

function ConstructionBrushGuideLines.new(subclass_mt, cursor)
    local self = ConstructionBrush.new(subclass_mt or ConstructionBrushGuideLines_mt, cursor)
    self.supportsPrimaryButton = true
    self.supportsPrimaryDragging = true
    self.supportsSecondaryButton = true
    self.supportsTertiaryButton = true
    self.supportsFourthButton = true
    self.shape = nil        -- the shape being drawn
    self.dragShape = nil    -- the shape and marker being moved
    self.dragIndex = nil
    self.message = nil
    return self
end

function ConstructionBrushGuideLines:activate()
    ConstructionBrushGuideLines:superClass().activate(self)
    self.cursor:setRotationEnabled(false)
    self.cursor:setShape(GuiTopDownCursor.SHAPES.CIRCLE)
    self.cursor:setShapeSize(1)
    self.cursor:setTerrainOnly(true)
    GuideLines.visible = true
    LandBoundary.toolActive = true
    self:setInputTextDirty()
end

function ConstructionBrushGuideLines:deactivate()
    LandBoundary.toolActive = false
    self:finishShape()
    self.dragShape, self.dragIndex = nil, nil
    GuideLines.preview = nil
    GuideLines.hover = nil
    self.cursor:setTerrainOnly(false)
    ConstructionBrushGuideLines:superClass().deactivate(self)
end

--- Stop drawing and keep the open line. A single marker on its own is dropped.
function ConstructionBrushGuideLines:finishShape()
    if self.shape ~= nil and #self.shape.points < 2 then
        GuideLines.removeShape(self.shape)
    end
    self.shape = nil
    GuideLines.preview = nil
    self:setInputTextDirty()
end

-- Esc finishes the line first, and only leaves the tool when nothing is being drawn
function ConstructionBrushGuideLines:canCancel()
    return self.shape ~= nil
end

function ConstructionBrushGuideLines:cancel()
    self:finishShape()
end

function ConstructionBrushGuideLines:isSnapping()
    return Input.isKeyPressed(Input.KEY_lshift)
end

--- Where a new marker would go: x, z, isSquareWithFirst
function ConstructionBrushGuideLines:getTarget(x, z)
    if self.shape == nil or not self:isSnapping() then
        return x, z, false
    end
    local points = self.shape.points
    local last, previous = points[#points], points[#points - 1]
    if previous == nil then
        return GuideGeometry.snapPoint(last.x, last.z, x, z, 0, self.GRID_STEP, self.LENGTH_STEP)
    end
    local base = GuideGeometry.angle(previous.x, previous.z, last.x, last.z)
    local first = points[1]
    return GuideGeometry.snapPoint(last.x, last.z, x, z, base, self.CORNER_STEP, self.LENGTH_STEP, first.x, first.z, math.max(1, self.hoverRadius))
end

--- Where a marker that is being moved goes: snapping measures from the marker before it
function ConstructionBrushGuideLines:getDragTarget(x, z)
    if not self:isSnapping() then
        return x, z
    end
    local points, closed = self.dragShape.points, self.dragShape.closed
    local count = #points
    local function before(index)
        if index > 1 then
            return index - 1
        end
        return closed and count or nil
    end
    local anchorIndex = before(self.dragIndex)
    if anchorIndex == nil then
        -- first marker of an open line: measure from the one after it, on the ground's own angles
        local nextPoint = points[2]
        if nextPoint == nil then
            return x, z
        end
        local sx, sz = GuideGeometry.snapPoint(nextPoint.x, nextPoint.z, x, z, 0, self.GRID_STEP, self.LENGTH_STEP)
        return sx, sz
    end
    local anchor = points[anchorIndex]
    local baseIndex = before(anchorIndex)
    local base, step = 0, self.GRID_STEP
    if baseIndex ~= nil and baseIndex ~= self.dragIndex then
        base = GuideGeometry.angle(points[baseIndex].x, points[baseIndex].z, anchor.x, anchor.z)
        step = self.CORNER_STEP
    end
    local sx, sz = GuideGeometry.snapPoint(anchor.x, anchor.z, x, z, base, step, self.LENGTH_STEP)
    return sx, sz
end

function ConstructionBrushGuideLines:canClose()
    return self.shape ~= nil and #self.shape.points >= 3
        and self.hoverShape == self.shape and self.hoverIndex == 1
end

--- All lines can be deleted while this tool is in the middle of one
function ConstructionBrushGuideLines:forgetDeletedShapes()
    if self.shape ~= nil and not GuideLines.hasShape(self.shape) then
        self.shape = nil
    end
    if self.dragShape ~= nil and not GuideLines.hasShape(self.dragShape) then
        self.dragShape, self.dragIndex = nil, nil
    end
end

function ConstructionBrushGuideLines:update(dt)
    self:forgetDeletedShapes()
    local x, y, z = self.cursor:getPosition()
    self.message = nil
    GuideLines.preview = nil
    GuideLines.hover = nil
    self.hoverShape, self.hoverIndex = nil, nil
    if x == nil then
        return
    end

    self.hoverRadius = math.max(0.75, GuideLines.getCameraDistance(x, y, z) * self.HOVER_SCREEN_SIZE)

    if self.dragShape ~= nil then
        GuideLines.hover = self.dragShape.points[self.dragIndex]
    else
        self.hoverShape, self.hoverIndex = GuideLines.findMarker(x, z, self.hoverRadius)
        if self.hoverShape ~= nil then
            GuideLines.hover = self.hoverShape.points[self.hoverIndex]
        end
        if self.shape ~= nil then
            self:updatePreview(x, z)
        end
    end

    if self.message == nil then
        if self.dragShape ~= nil then
            self.message = g_i18n:getText("fgl_message_move")
        elseif self.hoverShape ~= nil then
            self.message = g_i18n:getText("fgl_message_marker")
        else
            self.message = g_i18n:getText("fgl_message_start")
        end
    end

    -- the button texts depend on what is under the cursor
    local state = string.format("%s|%s|%s|%d", tostring(self.shape), tostring(self.hoverShape), tostring(self:canClose()), #GuideLines.shapes)
    if state ~= self.textState then
        self.textState = state
        self:setInputTextDirty()
    end
end

function ConstructionBrushGuideLines:updatePreview(x, z)
    local points = self.shape.points
    local last, previous = points[#points], points[#points - 1]
    local tx, tz, isSquare = nil, nil, false
    if self:canClose() then
        tx, tz = points[1].x, points[1].z
    else
        tx, tz, isSquare = self:getTarget(x, z)
    end
    GuideLines.preview = {last.x, last.z, tx, tz}

    local length = GuideGeometry.distance(last.x, last.z, tx, tz)
    if previous ~= nil then
        self.message = string.format(g_i18n:getText("fgl_message_corner"), length,
            GuideGeometry.cornerDegrees(previous.x, previous.z, last.x, last.z, tx, tz))
    else
        local degrees = math.deg(GuideGeometry.angle(last.x, last.z, tx, tz)) % 180
        self.message = string.format(g_i18n:getText("fgl_message_line"), length, degrees)
    end
    if self:canClose() then
        self.message = self.message .. " - " .. g_i18n:getText("fgl_message_close")
    elseif isSquare then
        self.message = self.message .. " - " .. g_i18n:getText("fgl_message_square")
    end
end

function ConstructionBrushGuideLines:draw()
    if self.message ~= nil then
        self.cursor:setMessage(self.message)
    end
end

function ConstructionBrushGuideLines:onButtonPrimary(isDown, isDrag, isUp)
    self:forgetDeletedShapes()
    if isUp then
        self.dragShape, self.dragIndex = nil, nil
        return
    end
    local x, y, z = self.cursor:getPosition()
    if x == nil then
        return
    end
    if isDrag then
        if self.dragShape ~= nil then
            -- small hand movements during a click don't move the marker
            if not self.dragMoved and GuideGeometry.distance(x, z, self.dragStartX, self.dragStartZ) < self.hoverRadius * 0.25 then
                return
            end
            self.dragMoved = true
            local tx, tz = self:getDragTarget(x, z)
            GuideLines.movePoint(self.dragShape.points[self.dragIndex], tx, tz)
        end
        return
    end
    if isDown == false then
        return
    end

    self.hoverRadius = math.max(0.75, GuideLines.getCameraDistance(x, y, z) * self.HOVER_SCREEN_SIZE)
    self.hoverShape, self.hoverIndex = GuideLines.findMarker(x, z, self.hoverRadius)

    if self:canClose() then
        GuideLines.closeShape(self.shape)
        self.shape = nil
    elseif self.hoverShape ~= nil then
        self.dragShape, self.dragIndex = self.hoverShape, self.hoverIndex
        self.dragStartX, self.dragStartZ, self.dragMoved = x, z, false
    elseif self.shape == nil then
        self.shape = GuideLines.addShape(x, z)
    else
        local tx, tz = self:getTarget(x, z)
        GuideLines.addPoint(self.shape, tx, tz)
    end
    self:setInputTextDirty()
end

--- Undo. It also picks the newest finished shape up again, so it can be carried on.
function ConstructionBrushGuideLines:onButtonSecondary(isDown)
    if isDown == false or self.dragShape ~= nil then
        return
    end
    self.shape = GuideLines.undo()
    self:setInputTextDirty()
end

function ConstructionBrushGuideLines:onButtonTertiary()
    if self.hoverShape == nil or self.dragShape ~= nil then
        return
    end
    if self.hoverShape == self.shape then
        self.shape = nil
    end
    GuideLines.removeShape(self.hoverShape)
    self.hoverShape, self.hoverIndex = nil, nil
    self:setInputTextDirty()
end

function ConstructionBrushGuideLines:onButtonFourth()
    GuideLines.nextColor()
end

function ConstructionBrushGuideLines:getButtonPrimaryText()
    if self:canClose() then
        return g_i18n:getText("fgl_button_close")
    elseif self.hoverShape ~= nil then
        return g_i18n:getText("fgl_button_move")
    end
    return g_i18n:getText("fgl_button_place")
end

function ConstructionBrushGuideLines:getButtonSecondaryText()
    if #GuideLines.shapes > 0 then
        return g_i18n:getText("fgl_button_undo")
    end
    return nil
end

function ConstructionBrushGuideLines:getButtonTertiaryText()
    if self.hoverShape ~= nil then
        return g_i18n:getText("fgl_button_delete")
    end
    return nil
end

function ConstructionBrushGuideLines:getButtonFourthText()
    return g_i18n:getText("fgl_button_color")
end

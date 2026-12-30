-- Field Guide Lines: traces the outer edge of a set of cells on a grid. No game calls, like GuideGeometry.lua.
-- The grid is read a few rows at a time, because a map can have millions of cells.

LandOutline = {}
local LandOutline_mt = {__index = LandOutline}

LandOutline.TOLERANCE = 0.75    -- cells: turns the staircase of a slanted edge into a straight line

--- @param isInside function(x, y) for cells 0..width-1, 0..height-1
function LandOutline.new(width, height, isInside)
    local self = setmetatable({}, LandOutline_mt)
    self.width, self.height, self.isInside = width, height, isInside
    self.row = 0
    self.previous = {}
    self.nextOf = {}        -- start corner -> end corner of each edge piece, with the land always on the same side
    self.secondOf = {}      -- the other piece, where two areas only touch at a corner
    return self
end

function LandOutline:addEdge(x1, y1, x2, y2)
    local stride = self.width + 1
    local from, to = y1 * stride + x1, y2 * stride + x2
    if self.nextOf[from] == nil then
        self.nextOf[from] = to
    else
        self.secondOf[from] = to
    end
end

--- Reads about maxCells more cells. Returns true when the whole grid has been read.
function LandOutline:scan(maxCells)
    local width, height = self.width, self.height
    local rows = math.max(1, math.floor(maxCells / width))
    while rows > 0 and self.row <= height do
        local y, previous, current = self.row, self.previous, {}
        local left = false
        for x = 0, width do
            local inside = x < width and y < height and self.isInside(x, y)
            if inside then
                current[x] = true
            end
            local above = previous[x] == true
            if inside and not above then
                self:addEdge(x, y, x + 1, y)
            elseif above and not inside then
                self:addEdge(x + 1, y, x, y)
            end
            if left and not inside then
                self:addEdge(x, y, x, y + 1)
            elseif inside and not left then
                self:addEdge(x, y + 1, x, y)
            end
            left = inside
        end
        self.previous = current
        self.row = y + 1
        rows = rows - 1
    end
    return self.row > height
end

local function farthest(points, from, to, ax, ay, bx, by)
    -- distance from the line a-b, or from a when both are the same point
    local dx, dy = bx - ax, by - ay
    local length = math.sqrt(dx * dx + dy * dy)
    local best, bestIndex = -1, nil
    for i = from, to do
        local px, py = points[i][1] - ax, points[i][2] - ay
        local distance
        if length < 0.000001 then
            distance = math.sqrt(px * px + py * py)
        else
            local t = math.max(0, math.min(1, (px * dx + py * dy) / (length * length)))
            distance = math.sqrt((px - dx * t) ^ 2 + (py - dy * t) ^ 2)
        end
        if distance > best then
            best, bestIndex = distance, i
        end
    end
    return bestIndex, best
end

--- A slanted edge is a staircase on the grid, and the real edge runs through the middle of its steps. So corners with a
-- short side are replaced by points on the sides next to them. Corners between two long sides are real and stay.
function LandOutline.smooth(points)
    local count = #points
    local lengths = {}
    for i = 1, count do
        local a, b = points[i], points[i % count + 1]
        lengths[i] = math.abs(b[1] - a[1]) + math.abs(b[2] - a[2])
    end
    local function isReal(i)
        return lengths[i] >= 3 and lengths[(i - 2) % count + 1] >= 3
    end
    local result = {}
    for i = 1, count do
        local j = i % count + 1
        local a, b, length = points[i], points[j], lengths[i]
        local dx, dy = (b[1] - a[1]) / length, (b[2] - a[2]) / length
        local isRealStart, isRealEnd = isReal(i), isReal(j)
        if isRealStart then
            result[#result + 1] = a
        end
        if length > 4 then
            if not isRealStart then
                result[#result + 1] = {a[1] + dx * 2, a[2] + dy * 2}
            end
            if not isRealEnd then
                result[#result + 1] = {b[1] - dx * 2, b[2] - dy * 2}
            end
        elseif not (isRealStart and isRealEnd) then
            result[#result + 1] = {(a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5}
        end
    end
    return result
end

--- Leaves out the corners that are within the tolerance of a straight line (Douglas-Peucker on a closed loop)
function LandOutline.simplify(points, tolerance)
    local count = #points
    if count <= 4 then
        return points
    end
    -- start at a real corner: the point farthest from the point farthest from anywhere
    local first = farthest(points, 1, count, points[1][1], points[1][2], points[1][1], points[1][2])
    local loop = {}
    for i = 0, count do
        loop[i + 1] = points[(first - 1 + i) % count + 1]
    end
    local a = loop[1]
    local opposite = farthest(loop, 2, count, a[1], a[2], a[1], a[2])
    local keep = {[1] = true, [opposite] = true}
    local stack = {{1, opposite}, {opposite, count + 1}}
    while #stack > 0 do
        local range = table.remove(stack)
        local from, to = range[1], range[2]
        if to - from > 1 then
            local p, q = loop[from], loop[to]
            local index, distance = farthest(loop, from + 1, to - 1, p[1], p[2], q[1], q[2])
            if distance > tolerance then
                keep[index] = true
                stack[#stack + 1] = {from, index}
                stack[#stack + 1] = {index, to}
            end
        end
    end
    local result = {}
    for i = 1, count do
        if keep[i] then
            result[#result + 1] = loop[i]
        end
    end
    return result
end

--- After the scan: closed loops of corner points {{x, y}, ...} in grid units
function LandOutline:getLoops()
    local stride = self.width + 1
    local nextOf, secondOf = self.nextOf, self.secondOf
    local loops = {}
    while true do
        local start = next(nextOf)
        if start == nil then
            break
        end
        local points = {}
        local at = start
        local firstDirection, lastDirection = nil, nil
        repeat
            local to = nextOf[at]
            local other = secondOf[at]
            if other ~= nil then
                -- two areas touch here: turn towards the land, so each keeps its own outline
                local turn = lastDirection ~= nil and (lastDirection == 1 and stride or lastDirection == -1 and -stride
                    or lastDirection == stride and -1 or 1) or nil
                if turn ~= nil and other - at == turn then
                    to, other = other, to
                end
                nextOf[at] = other
                secondOf[at] = nil
            else
                nextOf[at] = nil
            end
            local direction = to - at
            if direction ~= lastDirection then
                points[#points + 1] = {at % stride, math.floor(at / stride)}
            end
            firstDirection = firstDirection or direction
            lastDirection = direction
            at = to
        until at == start
        if firstDirection == lastDirection then
            table.remove(points, 1)    -- the start was in the middle of a straight edge
        end
        loops[#loops + 1] = LandOutline.TOLERANCE > 0 and #points > 4
            and LandOutline.simplify(LandOutline.smooth(points), LandOutline.TOLERANCE) or points
    end
    return loops
end

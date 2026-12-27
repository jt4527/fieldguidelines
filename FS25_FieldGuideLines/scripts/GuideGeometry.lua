-- Field Guide Lines: pure geometry, no game calls (so it can be tested outside the game).
-- Angles are in radians on the ground plane: 0 points along +X, a quarter turn points along +Z.

GuideGeometry = {}

function GuideGeometry.distance(x1, z1, x2, z2)
    local dx, dz = x2 - x1, z2 - z1
    return math.sqrt(dx * dx + dz * dz)
end

function GuideGeometry.angle(x1, z1, x2, z2)
    return math.atan2(z2 - z1, x2 - x1)
end

--- Nearest angle to 'angle' that is a whole number of steps away from 'base'
function GuideGeometry.snapAngle(angle, base, step)
    return base + math.floor((angle - base) / step + 0.5) * step
end

--- Inside angle of the corner at p between a and b, in degrees (0..180)
function GuideGeometry.cornerDegrees(ax, az, px, pz, bx, bz)
    local ux, uz, vx, vz = ax - px, az - pz, bx - px, bz - pz
    local lengths = math.sqrt(ux * ux + uz * uz) * math.sqrt(vx * vx + vz * vz)
    if lengths < 0.000001 then
        return 0
    end
    local c = (ux * vx + uz * vz) / lengths
    return math.deg(math.acos(math.max(-1, math.min(1, c))))
end

--- Snap the cursor to a clean angle seen from p, at a whole number of lengthSteps.
-- With a first marker given, the length instead locks to the spot where the closing line back to that marker makes a
-- square corner, when the cursor is within closeTolerance of it. That is what makes the last corner of a field exact.
-- @return x, z, isSquareWithFirst
function GuideGeometry.snapPoint(px, pz, cx, cz, base, step, lengthStep, firstX, firstZ, closeTolerance)
    local angle = GuideGeometry.snapAngle(GuideGeometry.angle(px, pz, cx, cz), base, step)
    local dx, dz = math.cos(angle), math.sin(angle)
    local length = math.max(0, (cx - px) * dx + (cz - pz) * dz)

    if firstX ~= nil then
        local square = (firstX - px) * dx + (firstZ - pz) * dz
        if square > 0.5 and math.abs(square - length) <= closeTolerance then
            return px + dx * square, pz + dz * square, true
        end
    end

    length = math.max(lengthStep, math.floor(length / lengthStep + 0.5) * lengthStep)
    return px + dx * length, pz + dz * length, false
end

--- Points along a line at most maxStep apart, both ends included: {x1, z1, x2, z2, ...}
function GuideGeometry.sampleSegment(x1, z1, x2, z2, maxStep)
    local count = math.max(1, math.ceil(GuideGeometry.distance(x1, z1, x2, z2) / maxStep))
    local points = {}
    for i = 0, count do
        local t = i / count
        points[#points + 1] = x1 + (x2 - x1) * t
        points[#points + 1] = z1 + (z2 - z1) * t
    end
    return points
end

---------------------------------------------------------------------------------------------------
-- walls: a brush that can't cross the guide lines
-- wall = {x1, z1, x2, z2}. A square brush lies along the map axes.
---------------------------------------------------------------------------------------------------
--- How far the brush would be from touching the wall (negative: it overlaps), and the direction away from the wall
function GuideGeometry.wallGap(wall, x, z, radius, isSquare)
    local wx, wz = wall[3] - wall[1], wall[4] - wall[2]
    local lengthSq = wx * wx + wz * wz
    local t = 0
    if lengthSq > 0 then
        t = math.max(0, math.min(1, ((x - wall[1]) * wx + (z - wall[2]) * wz) / lengthSq))
    end
    local nx, nz = x - (wall[1] + wx * t), z - (wall[2] + wz * t)
    local distance = math.sqrt(nx * nx + nz * nz)
    if distance > 0.000001 then
        nx, nz = nx / distance, nz / distance
    else
        -- exactly on the line: either side is fine
        local length = math.max(0.000001, math.sqrt(lengthSq))
        nx, nz = -wz / length, wx / length
    end
    local reach = isSquare and radius * (math.abs(nx) + math.abs(nz)) or radius
    return distance - reach, nx, nz
end

--- Moves a brush that overlaps walls off them, to the side its middle is on
function GuideGeometry.pushOffWalls(walls, x, z, radius, isSquare)
    for _ = 1, 12 do
        local moved = false
        for _, wall in ipairs(walls) do
            local gap, nx, nz = GuideGeometry.wallGap(wall, x, z, radius, isSquare)
            if gap < -0.0005 then
                x, z = x - nx * gap, z - nz * gap
                moved = true
            end
        end
        if not moved then
            break
        end
    end
    return x, z
end

--- Moves the brush from x, z towards tx, tz. It never crosses a wall but slides along it.
function GuideGeometry.slide(walls, x, z, tx, tz, radius, isSquare)
    x, z = GuideGeometry.pushOffWalls(walls, x, z, radius, isSquare)
    for _ = 1, 200 do
        local dx, dz = tx - x, tz - z
        local contacts, freeGap = {}, math.huge
        for _, wall in ipairs(walls) do
            local gap, nx, nz = GuideGeometry.wallGap(wall, x, z, radius, isSquare)
            if gap < 0.005 then
                contacts[#contacts + 1] = {nx, nz}
            else
                freeGap = math.min(freeGap, gap)
            end
        end
        -- take out the part of the movement that goes into the walls being touched
        for _, n in ipairs(contacts) do
            local into = dx * n[1] + dz * n[2]
            if into < 0 then
                dx, dz = dx - n[1] * into, dz - n[2] * into
            end
        end
        for _, n in ipairs(contacts) do
            if dx * n[1] + dz * n[2] < -0.0001 then
                return x, z    -- wedged in a corner
            end
        end
        local length = math.sqrt(dx * dx + dz * dz)
        if length < 0.001 then
            return x, z
        end
        -- no step is longer than the free space, so a wall can't be jumped over
        local step = math.min(length, math.max(freeGap, math.min(0.05, radius * 0.5)))
        if #contacts > 0 then
            step = math.min(step, math.max(radius, 0.25) * 4)
        end
        x, z = GuideGeometry.pushOffWalls(walls, x + dx / length * step, z + dz / length * step, radius, isSquare)
    end
    return x, z
end

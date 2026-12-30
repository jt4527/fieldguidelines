-- Field Guide Lines: a red dashed line around the land the farm owns.
-- It shows while the guide line tool or a ground painting brush is in use, and only marks the edge: it blocks nothing.

LandBoundary = {}
LandBoundary.CELLS_PER_FRAME = 20000    -- map cells read per frame while the outline is worked out
LandBoundary.CHECK_MS = 1000            -- how often to look for bought or sold land
LandBoundary.UPDATE_MS = 100            -- how often the line widths follow the camera
LandBoundary.REFRESH_MS = 5000          -- how often the ground heights are read again
LandBoundary.DASH_SPACING = 8           -- metres from one dash to the next
LandBoundary.DASH_SHARE = 0.65          -- how much of that is dash
LandBoundary.MAX_DASHES = 1200          -- the dashes get longer when there is more land than that

LandBoundary.enabled = true
LandBoundary.toolActive = false         -- the guide line tool is in use
LandBoundary.dashes = {}
LandBoundary.nodes = {}

function LandBoundary.reset()
    LandBoundary.enabled = true
    LandBoundary.toolActive = false
    LandBoundary.dashes = {}
    LandBoundary.outline = nil
    LandBoundary.signature = nil
    LandBoundary.nextCheck, LandBoundary.nextUpdate, LandBoundary.nextRefresh = 0, 0, 0
    LandBoundary.isShown = false
end

function LandBoundary.toggle()
    LandBoundary.enabled = not LandBoundary.enabled
end

function LandBoundary.deleteNodes()
    for _, node in ipairs(LandBoundary.nodes) do
        delete(node)
    end
    LandBoundary.nodes = {}
    LandBoundary.isShown = false
end

local function setShown(isShown)
    if LandBoundary.isShown ~= isShown then
        LandBoundary.isShown = isShown
        for i, node in ipairs(LandBoundary.nodes) do
            setVisibility(node, isShown and i <= #LandBoundary.dashes)
        end
    end
end

--- Starts over when the owned land changed
local function checkLand()
    local farmId = g_currentMission:getFarmId()
    local ids = {}
    if farmId ~= nil and farmId ~= FarmlandManager.NO_OWNER_FARM_ID then
        ids = g_farmlandManager:getOwnedFarmlandIdsByFarmId(farmId)
    end
    table.sort(ids)
    local signature = table.concat(ids, ",")
    if signature == LandBoundary.signature then
        return
    end
    LandBoundary.signature = signature
    setShown(false)
    LandBoundary.dashes = {}
    LandBoundary.outline = nil
    local map = g_farmlandManager:getLocalMap()
    if #ids == 0 or map == nil then
        return
    end
    local owned = {}
    for _, id in ipairs(ids) do
        owned[id] = true
    end
    local bits = g_farmlandManager.numberOfBits
    LandBoundary.outline = LandOutline.new(g_farmlandManager.localMapWidth, g_farmlandManager.localMapHeight, function(x, y)
        return owned[getBitVectorMapPoint(map, x, y, 0, bits)] == true
    end)
end

--- Splits the outline into dashes: {x1, z1, x2, z2}
function LandBoundary.buildDashes(loops, width, height, terrainSize)
    local segments, total = {}, 0
    for _, loop in ipairs(loops) do
        for i = 1, #loop do
            local a, b = loop[i], loop[i % #loop + 1]
            local x1, z1 = (a[1] / width - 0.5) * terrainSize, (a[2] / height - 0.5) * terrainSize
            local x2, z2 = (b[1] / width - 0.5) * terrainSize, (b[2] / height - 0.5) * terrainSize
            local length = GuideGeometry.distance(x1, z1, x2, z2)
            segments[#segments + 1] = {x1, z1, x2, z2, length}
            total = total + length
        end
    end
    local spacing = math.max(LandBoundary.DASH_SPACING, total / LandBoundary.MAX_DASHES)
    local dashes = {}
    for _, s in ipairs(segments) do
        local count = math.max(1, math.floor(s[5] / spacing + 0.5))
        local gap = s[5] > spacing * 0.5 and (1 - LandBoundary.DASH_SHARE) * 0.5 or 0
        for i = 0, count - 1 do
            local t1, t2 = (i + gap) / count, (i + 1 - gap) / count
            dashes[#dashes + 1] = {s[1] + (s[3] - s[1]) * t1, s[2] + (s[4] - s[2]) * t1,
                s[1] + (s[3] - s[1]) * t2, s[2] + (s[4] - s[2]) * t2}
        end
    end
    return dashes, total
end

--- Puts the dashes on the ground
local function placeDashes()
    for i, dash in ipairs(LandBoundary.dashes) do
        local node = LandBoundary.nodes[i]
        if node == nil then
            node = clone(getChildAt(GuideLines.modelGroup, GuideLines.LAND_INDEX - 1), false, false, false)
            link(getRootNode(), node)
            LandBoundary.nodes[i] = node
        end
        local x, z = (dash[1] + dash[3]) * 0.5, (dash[2] + dash[4]) * 0.5
        local y1, y2 = GuideLines.getHeight(dash[1], dash[2]), GuideLines.getHeight(dash[3], dash[4])
        local dx, dy, dz = dash[3] - dash[1], y2 - y1, dash[4] - dash[2]
        dash.x, dash.y, dash.z = x, math.max((y1 + y2) * 0.5, GuideLines.getHeight(x, z)), z
        dash.length = math.max(0.01, math.sqrt(dx * dx + dy * dy + dz * dz))
        setDirection(node, dx, dy, dz, 0, 1, 0)
        setVisibility(node, true)
    end
    for i = #LandBoundary.dashes + 1, #LandBoundary.nodes do
        setVisibility(LandBoundary.nodes[i], false)
    end
    LandBoundary.isShown = true
end

local function scaleDashes()
    local camX, camY, camZ = GuideLines.getCameraPosition()
    for i, dash in ipairs(LandBoundary.dashes) do
        local node = LandBoundary.nodes[i]
        local distance = math.sqrt((dash.x - camX) ^ 2 + (dash.y - camY) ^ 2 + (dash.z - camZ) ^ 2)
        local width = GuideLines.getWidth(distance)
        setTranslation(node, dash.x, dash.y + width * 0.1, dash.z)
        setScale(node, width, width * 0.15, dash.length)
    end
end

function LandBoundary.isWanted()
    return LandBoundary.enabled and GuideLines.isConstructionOpen()
        and (LandBoundary.toolActive or GuideBoundary.brush ~= nil)
        and g_terrainNode ~= nil and g_farmlandManager ~= nil
end

function LandBoundary.update()
    if not LandBoundary.isWanted() or not GuideLines.loadModel() then
        setShown(false)
        return
    end
    local now = g_time or 0
    if now >= LandBoundary.nextCheck then
        LandBoundary.nextCheck = now + LandBoundary.CHECK_MS
        checkLand()
    end
    local outline = LandBoundary.outline
    if outline ~= nil then
        if not outline:scan(LandBoundary.CELLS_PER_FRAME) then
            return
        end
        LandBoundary.outline = nil
        local loops = outline:getLoops()
        local total
        LandBoundary.dashes, total = LandBoundary.buildDashes(loops, outline.width, outline.height, g_currentMission.terrainSize)
        print(string.format("Info: [FieldGuideLines] owned land: %d outline(s), %.0f m, one map cell is %.2f m", #loops, total,
            g_currentMission.terrainSize / outline.width))
    end
    if #LandBoundary.dashes == 0 then
        return
    end
    if not LandBoundary.isShown or now >= LandBoundary.nextRefresh then
        LandBoundary.nextRefresh = now + LandBoundary.REFRESH_MS
        LandBoundary.nextUpdate = 0
        placeDashes()
    end
    if now >= LandBoundary.nextUpdate then
        LandBoundary.nextUpdate = now + LandBoundary.UPDATE_MS
        scaleDashes()
    end
end

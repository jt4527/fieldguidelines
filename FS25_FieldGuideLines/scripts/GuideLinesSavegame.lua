-- Field Guide Lines: keeps the shapes with the savegame, in fieldGuideLines.xml next to the game's own files.
-- Only the computer that runs the savegame does this: someone who joined another player's game has no savegame folder.

GuideLinesSavegame = {}
GuideLinesSavegame.FILENAME = "/fieldGuideLines.xml"

function GuideLinesSavegame.save(missionInfo)
    if not missionInfo.isValid or missionInfo.savegameDirectory == nil then
        return
    end
    local xmlFile = createXMLFile("fieldGuideLines", missionInfo.savegameDirectory .. GuideLinesSavegame.FILENAME, "fieldGuideLines")
    if xmlFile == nil or xmlFile == 0 then
        print("Warning: [FieldGuideLines] could not save the guide lines")
        return
    end
    setXMLString(xmlFile, "fieldGuideLines#color", tostring(GuideLines.colorIndex))
    setXMLString(xmlFile, "fieldGuideLines#boundary", GuideBoundary.enabled and "true" or "false")
    setXMLString(xmlFile, "fieldGuideLines#land", LandBoundary.enabled and "true" or "false")
    local count = 0
    for _, shape in ipairs(GuideLines.shapes) do
        -- a single marker is a line that was only just started
        if #shape.points >= 2 then
            local shapeKey = string.format("fieldGuideLines.shape(%d)", count)
            setXMLString(xmlFile, shapeKey .. "#closed", shape.closed and "true" or "false")
            for i, point in ipairs(shape.points) do
                local pointKey = string.format("%s.point(%d)", shapeKey, i - 1)
                -- as text, so no digits get lost
                setXMLString(xmlFile, pointKey .. "#x", string.format("%.4f", point.x))
                setXMLString(xmlFile, pointKey .. "#z", string.format("%.4f", point.z))
            end
            count = count + 1
        end
    end
    saveXMLFile(xmlFile)
    delete(xmlFile)
    print(string.format("Info: [FieldGuideLines] saved %d shape(s) with the savegame", count))
end

function GuideLinesSavegame.load()
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    if g_server == nil or missionInfo == nil or missionInfo.savegameDirectory == nil then
        return
    end
    local filename = missionInfo.savegameDirectory .. GuideLinesSavegame.FILENAME
    if not fileExists(filename) then
        return
    end
    local xmlFile = loadXMLFile("fieldGuideLines", filename)
    if xmlFile == nil or xmlFile == 0 then
        print("Warning: [FieldGuideLines] could not read " .. filename)
        return
    end

    local color = tonumber(getXMLString(xmlFile, "fieldGuideLines#color") or "")
    if color ~= nil and color >= 1 and color <= GuideLines.NUM_COLORS then
        GuideLines.colorIndex = math.floor(color)
    end
    GuideBoundary.enabled = getXMLString(xmlFile, "fieldGuideLines#boundary") ~= "false"
    LandBoundary.enabled = getXMLString(xmlFile, "fieldGuideLines#land") ~= "false"
    local shapeIndex = 0
    while hasXMLProperty(xmlFile, string.format("fieldGuideLines.shape(%d)", shapeIndex)) do
        local shapeKey = string.format("fieldGuideLines.shape(%d)", shapeIndex)
        local points = {}
        local pointIndex = 0
        while hasXMLProperty(xmlFile, string.format("%s.point(%d)", shapeKey, pointIndex)) do
            local pointKey = string.format("%s.point(%d)", shapeKey, pointIndex)
            local x = tonumber(getXMLString(xmlFile, pointKey .. "#x") or "")
            local z = tonumber(getXMLString(xmlFile, pointKey .. "#z") or "")
            if x ~= nil and z ~= nil then
                points[#points + 1] = {x = x, z = z}
            end
            pointIndex = pointIndex + 1
        end
        if #points >= 2 then
            local closed = getXMLString(xmlFile, shapeKey .. "#closed") == "true" and #points >= 3
            table.insert(GuideLines.shapes, {points = points, closed = closed})
        end
        shapeIndex = shapeIndex + 1
    end
    delete(xmlFile)
    GuideLines.markDirty()
    print(string.format("Info: [FieldGuideLines] loaded %d shape(s) from the savegame", #GuideLines.shapes))
end

if FSCareerMissionInfo ~= nil then
    FSCareerMissionInfo.saveToXMLFile = Utils.prependedFunction(FSCareerMissionInfo.saveToXMLFile, GuideLinesSavegame.save)
end

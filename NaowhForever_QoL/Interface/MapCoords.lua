-- MapCoords.lua: Map Coordinates and Minimap Coordinates, where you stand and where the cursor points, in map coordinates.
local ns = _G.NaowhForever

local S = ns.QoLSettings
local OpenMap = ns.Shared.OpenMap

local MAP_ORDER, MINIMAP_ORDER = 15, 16
local TEXT_SIZE = 13
local MAP_GAP, MINIMAP_GAP = 6, 4
local UPDATE_EVERY = 0.1
local PERCENT = ns.QoLConstants.PERCENT
local PLAYER = "player"
local TEXT_COORDS = "%.1f, %.1f"
local TEXT_NONE = "-"
local TEXT_JOIN = "     "
local TEXT_PLAYER = ns.L("Player: %s")
local TEXT_CURSOR = ns.L("Cursor: %s")

local mapLine, minimapLine

local function MapOn()
    return S.Get("enabled") and S.Get("mapCoords")
end

local function MinimapOn()
    return S.Get("enabled") and S.Get("minimapCoords")
end

local function PlayerCoords()
    local map = C_Map.GetBestMapForUnit(PLAYER)
    local pos = map and C_Map.GetPlayerMapPosition(map, PLAYER)
    if not pos or pos.x == 0 and pos.y == 0 then return TEXT_NONE end
    return TEXT_COORDS:format(pos.x * PERCENT, pos.y * PERCENT)
end

local function Due(line, elapsed)
    line.elapsed = line.elapsed + elapsed
    if line.elapsed < UPDATE_EVERY then return false end
    line.elapsed = 0
    return true
end

local function UpdateMap(line, elapsed)
    if not Due(line, elapsed) then return end
    local text = TEXT_PLAYER:format(PlayerCoords())
    if WorldMapFrame:IsCanvasMouseFocus() and not OpenMap.On() then
        local x, y = WorldMapFrame:GetNormalizedCursorPosition()
        text = text .. TEXT_JOIN .. TEXT_CURSOR:format(TEXT_COORDS:format(x * PERCENT, y * PERCENT))
    end
    line.text:SetText(text)
end

local function UpdateMinimap(line, elapsed)
    if Due(line, elapsed) then line.text:SetText(PlayerCoords()) end
end

local function NewLine(parent, point, update)
    local line = CreateFrame("Frame", nil, parent)
    line:SetSize(1, 1)
    line:SetFrameStrata("HIGH")
    line.text = ns.Font(line, TEXT_SIZE, "OUTLINE")
    line.text:SetPoint(point)
    line.elapsed = UPDATE_EVERY
    line:SetScript("OnUpdate", update)
    return line
end

local function Apply()
    if MapOn() and not mapLine then
        mapLine = NewLine(WorldMapFrame:GetCanvasContainer(), "BOTTOM", UpdateMap)
        mapLine:SetPoint("BOTTOM", 0, MAP_GAP)
    end
    if mapLine then mapLine:SetShown(MapOn()) end
    if MinimapOn() and not minimapLine then
        minimapLine = NewLine(Minimap, "TOP", UpdateMinimap)
        minimapLine:SetPoint("TOP", Minimap, "BOTTOM", 0, -MINIMAP_GAP)
    end
    if minimapLine then minimapLine:SetShown(MinimapOn()) end
end

hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or key == "mapCoords" or key == "minimapCoords" then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)

table.insert(ns.Shared.MapPins, {
    map = true,
    order = MAP_ORDER, store = S, switch = "mapCoords",
    rows = {
        { key = "mapCoords", label = "Map Coordinates", toggle = true, store = S,
          help = "Shows your coordinates and the cursor's along the bottom of the world map." },
    },
})

table.insert(ns.Shared.MapPins, {
    map = true,
    order = MINIMAP_ORDER, store = S, switch = "minimapCoords",
    rows = {
        { key = "minimapCoords", label = "Minimap Coordinates", toggle = true, store = S,
          help = "Shows your coordinates under the minimap." },
    },
})

-- Run with Lua 5.1 from the repository root: on OpenMap's seamless world map, a pin module places the
-- zones beside the map underneath too, each spot where OpenMap draws it, and keeps each map's own pins
-- as they are without OpenMap. Checks Shared/UI/OpenMap.lua against a stub of OpenMapAPI, then the
-- quest giver pins through it.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end
local function Near(a, b) return a and b and math.abs(a - b) < 1e-9 end

-- On OpenMap's world, 0 to 1 across and down, all one continent: zone 10, zone 11 beside it, zone 12 far
-- off, capital 13 sticking out past zone 10's top edge (as Stormwind and Orgrimmar do past their zones'),
-- and zone 14 inside zone 11's box (as Mulgore is inside the Barrens').
local ZONE, BESIDE, FAR, CAPITAL, INNER = 10, 11, 12, 13, 14
local RECTS = {
    [ZONE] = { 0.4, 0.4, 0.5, 0.5 },
    [BESIDE] = { 0.5, 0.4, 0.6, 0.5 },
    [FAR] = { 0.8, 0.8, 0.9, 0.9 },
    [CAPITAL] = { 0.44, 0.38, 0.47, 0.42 },
    [INNER] = { 0.52, 0.42, 0.55, 0.45 },
}
local OpenMap, globals, Stitch = dofile("Tools/regression/shared_openmap.lua")
local optimize, onOptionChanged, addonLoaded, onApply
globals._G.NaowhForever.QoLSettings = {
    Get = function(key) return key == OpenMap.OPTION and optimize end,
    OnChange = function(callback) onOptionChanged = callback end,
    Set = function(key, value) optimize = value; onOptionChanged(key) end,
}
globals.C_AddOns = { IsAddOnLoaded = function(name) return name == "OpenMap" and addonLoaded end }
globals._G.NaowhForever.OnApply = function(callback) onApply = callback end
OpenMap.BindPinSettings(globals._G.NaowhForever.QoLSettings)
optimize = true
onApply()
Check(optimize == true, "profile apply keeps the saved setting when OpenMap is not loaded")
optimize = false

local host = ZONE
local map = { GetMapID = function() return host end }
local function List(t)
    local out = {}
    for i, id in ipairs(t) do out[i] = tostring(id) end
    return table.concat(out, " ")
end

-- Without OpenMap: every map only its own pins, nothing converted.
Check(List(OpenMap.Maps(map)) == "10", "no OpenMap: only the map underneath")
local x, y = OpenMap.Spot(map, ZONE, 0.3, 0.7)
Check(x == 0.3 and y == 0.7, "no OpenMap: a spot on the map is where it was")
Check(OpenMap.Spot(map, BESIDE, 0.5, 0.5) == nil, "no OpenMap: another map's spot is left off")
Check(not OpenMap.On() and OpenMap.MapAtCursor() == nil, "no OpenMap: not stitched, no zone under the cursor")

globals.OpenMapAPI = { major = 2, IsStitched = function() return true end }
Check(List(OpenMap.Maps(map)) == "10" and not OpenMap.On(), "an OpenMap API of another major version is not used")

local api = Stitch(RECTS, { [CAPITAL] = true, [FAR] = true })
local CONTINENT = api.continent
api.stitched = false
Check(List(OpenMap.Maps(map)) == "10" and not OpenMap.On(), "OpenMap showing Blizzard's own map: as without it")
Check(OpenMap.Spot(map, BESIDE, 0.5, 0.5) == nil, "and another map's spot is still left off")

-- Stitched, a zone underneath.
api.stitched = true
Check(OpenMap.On(), "stitched")
Check(List(OpenMap.Maps(map)) == "10 11 14",
    "the zones beside it come, the one inside a neighbour's box too; the far zone and the capital do not")
Check(List(OpenMap.Maps(map, true)) == "10 11 14 13", "Town Pins get the nearby capital and leave the distant one out")
Check(OpenMap.Maps(map, true) == OpenMap.Maps(map, true), "the capitals list is cached separately")
Check(List(OpenMap.Maps(map)) == "10 11 14", "adding capitals for Town Pins leaves the shared zone list alone")
Check(OpenMap.Maps(map) == OpenMap.Maps(map), "one list kept for the map underneath")
x, y = OpenMap.Spot(map, BESIDE, 0.1, 0.5)
Check(Near(x, 1.1) and Near(y, 0.5), "a spot in the zone beside it, on the map underneath where OpenMap draws it")
x, y = OpenMap.Spot(map, ZONE, 0.25, 0.75)
Check(x == 0.25 and y == 0.75, "a spot on the map underneath is where it was")
Check(OpenMap.Spot(map, FAR, 0.5, 0.5) == nil, "a spot too far off the map underneath is left off")
Check(OpenMap.Spot(map, CONTINENT, 0.1, 0.45) == nil, "and one too far off its other side")
Check(OpenMap.Spot(map, 99, 0.5, 0.5) == nil, "a map OpenMap does not have is left off")
local asked = api.childAsks
OpenMap.Maps(map)
Check(api.childAsks == asked, "a continent's zones are read once")

host = BESIDE
Check(List(OpenMap.Maps(map)) == "11 10 14", "beside the next zone the capital still waits")
host = CAPITAL
Check(List(OpenMap.Maps(map)) == "13 10", "zoomed into the capital: the zone round it comes too")
host = CONTINENT
Check(List(OpenMap.Maps(map)) == tostring(CONTINENT), "a continent underneath: only its own pins, as without OpenMap")
Check(List(OpenMap.Maps(map, true)) == tostring(CONTINENT), "missing viewport geometry falls back to the continent alone")
local canvasScale = 1
map.ScrollContainer = { GetWidth = function() return 100 end, GetHeight = function() return 100 end,
    GetEffectiveScale = function() return 1 end }
local canvas = { GetWidth = map.ScrollContainer.GetWidth, GetHeight = map.ScrollContainer.GetHeight,
    GetEffectiveScale = function() return canvasScale end }
map.GetCanvas = function() return canvas end
api.viewU, api.viewV = 0.32, 0.4
canvasScale = 1.25
Check(List(OpenMap.Maps(map, true)) == "9000 10 11 13 14",
    "a wide continent view still includes visible zones and leaves out the distant one")
api.viewU, api.viewV = 0.5, 0.5
canvasScale = 1
Check(List(OpenMap.Maps(map, true)) == "9000 10 11 12 13 14", "the full continent includes all visible zones")
local getView = api.GetView
api.GetView = function() return 0.5, 0.5, 1 end
globals.C_Map.GetMapArtLayers = function(id)
    Check(id == 947, "read the stitched world's art dimensions")
    return { { layerWidth = 1000, layerHeight = 600 } }
end
canvasScale = 5
Check(List(OpenMap.Maps(map, true)) == "9000 10 11 12 13 14",
    "a wide OpenMap view includes southern zones even while Blizzard reports a narrow canvas scale")
api.GetView = function() return 0.5, 0.5, 5 end
Check(List(OpenMap.Maps(map, true)) == "9000 10 11 13 14",
    "the OpenMap zoom still leaves distant zones out of the narrower view")
api.GetView, globals.C_Map.GetMapArtLayers = getView, nil
api.viewU, api.viewV = 0.46, 0.43
canvasScale = 5
local selected = OpenMap.Maps(map, true)
Check(List(selected) == "9000 10 11 13 14", "zoomed into a continent: visible zones and a capital are included")
Check(List(OpenMap.Maps(map)) == tostring(CONTINENT), "setting off: still just the continent at this zoom")
api.viewU = 0.47
Check(OpenMap.Maps(map, true) == selected, "panning with the same zones reuses the list")
api.viewU, api.viewV = 0.85, 0.85
Check(List(OpenMap.Maps(map, true)) == "9000 12", "panning with the same host changes the visible zones")
api.viewU, api.viewV = 0.59, 0.43
local edge = OpenMap.Maps(map, true)
Check(List(edge) == "9000 10 11 14", "a zone enters at the visible edge")
api.viewU = 0.605
Check(OpenMap.Maps(map, true) == edge, "the zone stays loaded just past the visible edge")
api.viewU = 0.62
local outside = OpenMap.Maps(map, true)
Check(List(outside) == "9000 11 14", "the zone leaves after crossing the retention margin")
api.viewU = 0.605
Check(OpenMap.Maps(map, true) == outside, "the retention margin does not load a zone early")
api.continentRect = { 0.3, 0.3, 0.7, 0.7 }
x, y = OpenMap.Spot(map, ZONE, 0.5, 0.5)
Check(Near(x, 0.375) and Near(y, 0.375), "a zone's spot on the continent underneath, where OpenMap draws it")
Check(OpenMap.Spot(map, FAR, 0.5, 0.5) == nil, "a spot past the continent's edge is left off there, as without OpenMap")
api.continentRect = nil
host = ZONE

api.cursorU, api.cursorV = 0.58, 0.47
Check(OpenMap.MapAtCursor() == BESIDE, "the zone under the cursor, though the map underneath is another")
api.cursorU, api.cursorV = 0.455, 0.39
Check(OpenMap.MapAtCursor() == CAPITAL, "the capital under the cursor, past its zone's edge")
api.cursorU, api.cursorV = 0.7, 0.2
Check(OpenMap.MapAtCursor() == CONTINENT, "over open water: the continent")
api.cursorU, api.cursorV = nil, nil
Check(OpenMap.MapAtCursor() == nil, "nothing when the cursor is off the map")
api.version = 2
api.cursorU, api.cursorV = 0.58, 0.47
Check(OpenMap.MapAtCursor() == nil, "an OpenMap without the cursor's position: nothing")
api.version = 4

-- The quest giver pins through it.
local settings = { enabled = true, mapPins = true, mapPinSize = 20 }
local S = { Get = function(key) return settings[key] end, Set = function() end }
local GIVERS = {
    [ZONE] = { { x = 50, y = 50, quests = { 1 } } },
    [BESIDE] = { { x = 10, y = 50, quests = { 2 } } },
    [FAR] = { { x = 50, y = 50, quests = { 3 } } },
}
local askedFor = {}
local ns = { L = dofile("Tools/regression/locale_stub.lua").L, Upper = string.upper, Lower = string.lower,
    CompletoSettings = S, Apply = function() end, ThemeTint = function() end,
    Completo = { Settings = S, Style = {}, C = { PERCENT = 100 },
        Quests = { Refresh = function() end, Update = function() end, Stale = function() end, Givers = function(mapID)
            askedFor[#askedFor + 1] = mapID
            return GIVERS[mapID] or {}
        end, HasGivers = function(mapID) return GIVERS[mapID] ~= nil end } } }
function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end
local acquired = {}
local provider
local hooks, callbacks = {}, {}
map.IsShown = function() return true end
map.HookScript = function(_, event, fn) hooks[event] = fn end
map.AddDataProvider = function(_, p) provider = p end
map.RemoveAllPinsByTemplate = function() for i = #acquired, 1, -1 do acquired[i] = nil end end
map.AcquirePin = function(_, _, giver, px, py)
    local pin = { giver.quests[1], px, py, quests = { unpack(giver.quests) },
        grey = giver.grey, repeatable = giver.repeatable, dungeon = giver.dungeon }
    function pin:Paint(data)
        self.quests = { unpack(data.quests) }
        self[1] = self.quests[1]
        self.repainted = (self.repainted or 0) + 1
    end
    acquired[#acquired + 1] = pin
    return pin
end
map.RemovePin = function(_, pin)
    for i, current in ipairs(acquired) do
        if current == pin then table.remove(acquired, i); return end
    end
    error("pin removed twice")
end
local boot
local env = setmetatable({
    _G = { NaowhForever = ns },
    CreateFromMixins = function()
        return { GetMap = function() return map end, OnCanvasPanChanged = function() end }
    end,
    MapCanvasPinMixin = {}, MapCanvasDataProviderMixin = {},
    CreateFrame = function()
        local f = {}
        function f:RegisterEvent() end
        function f:UnregisterAllEvents() end
        function f:SetScript(name, fn) self[name] = fn end
        boot = boot or f
        return f
    end,
    hooksecurefunc = function() end,
    GameTooltip = { IsOwned = function() return false end },
    WorldMapFrame = map,
}, { __index = _G })
ns.Shared = { OpenMap = OpenMap }
local chunk = assert(loadstring(Read("NaowhForever_Discovery/QuestList/UI/QuestPins.lua")))
setfenv(chunk, env)
chunk()
boot.OnEvent(boot)
Check(provider ~= nil, "the quest giver pins' provider is on the map")

provider.GetMap = function() return map end
askedFor = {}
provider:RefreshAllData()
Check(List(askedFor) == "10 11 14", "stitched: the givers of the map underneath and of the zones beside it")
Check(#acquired == 2 and acquired[1][1] == 1 and Near(acquired[1][2], 0.5) and Near(acquired[1][3], 0.5),
    "the map underneath's giver where it was")
Check(acquired[2][1] == 2 and Near(acquired[2][2], 1.1) and Near(acquired[2][3], 0.5),
    "the giver beside it, past the map underneath's edge where OpenMap draws it")

api.stitched = false
askedFor = {}
provider:RefreshAllData()
Check(List(askedFor) == "10" and #acquired == 1 and Near(acquired[1][2], 0.5),
    "OpenMap off: only the map's own givers, where they were")
Check(List(OpenMap.Maps(map, true)) == "10", "with stitching off, Town Pins use only the selected map")

local refreshOther, otherEnabled = 0, true
map.AddDataProvider = function() end
OpenMap.AddPinProvider(map, {}, function() return otherEnabled end, function() refreshOther = refreshOther + 1 end)
api.RegisterCallback = function(_, name, callback) callbacks[name] = callback end
api.UnregisterAllCallbacks = function() for event in pairs(callbacks) do callbacks[event] = nil end end
api.stitched, host = true, CONTINENT
api.viewU, api.viewV = 0.46, 0.43
local catalog = { GetMap = function() return map end }
Check(not OpenMap.FilteredPinMaps(catalog) and next(callbacks) == nil, "disabled: no viewport filtering or subscriptions")
optimize = true
onOptionChanged(OpenMap.OPTION)
Check(optimize == true and next(callbacks) == nil, "a saved enabled value stays inert when OpenMap is not loaded")
addonLoaded, refreshOther = true, 0
optimize = true
onOptionChanged(OpenMap.OPTION)
Check(#acquired == 2 and refreshOther == 1, "enabling repaints both providers using the visible map selection")
local filter = OpenMap.FilteredPinMaps(catalog)
Check(filter[CAPITAL] and not filter[FAR],
    "providers with their own catalogs get only the visible maps")
callbacks.OpenMap_ViewChanged()
Check(refreshOther == 1, "unchanged viewport selection does not repaint either provider")
local retained = acquired[2]
api.viewU = 0.64
otherEnabled = false
askedFor = {}
callbacks.OpenMap_ViewChanged()
Check(#acquired == 1 and acquired[1] == retained and acquired[1][1] == 2,
    "panning into an overlapping view keeps the existing quest pin frame")
Check(#askedFor == 0, "a removal-only update skips quest-giver lookups")
api.viewU, api.viewV = 0.85, 0.85
callbacks.OpenMap_ViewChanged()
Check(#acquired == 1 and acquired[1][1] == 3 and refreshOther == 1,
    "moving the view repaints enabled providers only")
api.viewU, api.viewV = nil, nil
local placements = 0
globals.debugprofilestop = function() placements = placements + 1 end
Check(not OpenMap.FilteredPinMaps(catalog) and placements == 0,
    "an unavailable catalog filter does not start pin tracking")
globals.debugprofilestop = nil
api.viewU, api.viewV = 0.85, 0.85
GIVERS[FAR][2] = { x = 70, y = 60, quests = { 4 } }
provider:RefreshAllData()
local changed, unchanged = acquired[1], acquired[2]
GIVERS[FAR][1].quests = { 33 }
Check(OpenMap.UpdatePinData(provider), "a quest event can reconcile existing pins")
Check(acquired[1] == changed and changed[1] == 33 and changed.repainted == 1
    and acquired[2] == unchanged and not unchanged.repainted,
    "quest changes paint only the affected pin and keep both frames")
GIVERS[FAR][2] = nil
Check(OpenMap.UpdatePinData(provider) and #acquired == 1 and acquired[1] == changed,
    "quest changes release a marker that is no longer needed")

local timers = {}
globals.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local readView, originalView = 0, api.GetView
api.GetView = function() readView = readView + 1; return originalView() end
OpenMap.AddPinProvider(map, {}, function() return true end, function() OpenMap.Maps(map) end)
host = ZONE
provider:OnMapChanged()
host, api.viewU, api.viewV = CONTINENT, 0.46, 0.43
provider:OnMapChanged()
callbacks.OpenMap_ViewChanged()
Check(#timers == 1 and #acquired == 1 and acquired[1] == changed,
    "host changes wait for the final view and share one scheduled refresh")
readView = 0
table.remove(timers, 1)()
Check(readView == 1 and #acquired == 2, "one final viewport lookup supplies both providers")

api.viewU, api.viewV = nil, nil
provider:RefreshAllData() -- a native refresh can run between OpenMap's throttled callbacks
Check(#acquired == 0, "a native refresh without viewport geometry can only paint the continent's own pins")
api.viewU, api.viewV = 0.46, 0.43
callbacks.OpenMap_ViewChanged()
Check(#acquired == 2 and acquired[1][1] == 1 and acquired[2][1] == 2,
    "returning to the previous view restores pins from zones missed by the native refresh")

local canvasWidth = canvas.GetWidth
canvas.GetWidth = function() return 25 end -- both ends fit across the window, only the vertical scroll changes
api.viewV = 0.85
provider:OnCanvasPanChanged()
provider:OnCanvasPanChanged()
Check(#timers == 1 and #acquired == 2, "native pans share one check when OpenMap sends no view callback")
table.remove(timers, 1)()
Check(host == CONTINENT and #acquired == 1 and acquired[1][1] == 33,
    "panning south under the same continent host draws the southern zone")
api.viewV = 0.43
provider:OnCanvasPanChanged()
callbacks.OpenMap_ViewChanged()
Check(host == CONTINENT and #acquired == 2 and acquired[1][1] == 1 and acquired[2][1] == 2,
    "panning north under the same continent host restores both northern markers")
readView = 0
table.remove(timers, 1)()
Check(readView == 0 and #timers == 0, "an OpenMap view callback makes the pending native check unnecessary")
canvas.GetWidth = canvasWidth

local tick = 0
globals.debugprofilestop = function() tick = tick + 10; return tick end
GIVERS[ZONE] = { { x = 10, y = 50, quests = { 11 } }, { x = 90, y = 50, quests = { 19 } } }
api.viewU, api.viewV = 0.57, 0.45
provider:RefreshAllData()
Check(#acquired == 2 and acquired[1][1] == 19 and acquired[2][1] == 2 and #timers == 1,
    "the visible pins place immediately even if the first offscreen pin is deferred")
GIVERS[ZONE][1].quests[1] = 111
table.remove(timers, 1)()
Check(acquired[3] and acquired[3][1] == 11, "deferred pins snapshot recyclable quest data")
provider:RefreshAllData()
Check(#timers == 1 and #acquired == 2, "an offscreen pin is queued again on a full draw")
hooks.OnHide()
table.remove(timers, 1)()
Check(#acquired == 2, "closing the map cancels deferred pin placement")
Check(next(callbacks) == nil, "closing the world map stops watching the viewport")
hooks.OnShow()
table.remove(timers, 1)()
while #timers > 0 do table.remove(timers, 1)() end
local standard = GIVERS[ZONE]
GIVERS[ZONE] = {}
for i = 1, 150 do GIVERS[ZONE][i] = { x = 1 + i / 10, y = 50, quests = { i } } end
tick = 0
-- Force the budget during pin generation, then let each timer do a full 64-pin slice.
globals.debugprofilestop = function() tick = tick + 10; return tick end
provider:RefreshAllData()
Check(#acquired == 1 and #timers == 1, "a dense draw queues every offscreen marker and places the visible one")
globals.debugprofilestop = function() tick = tick + 0.01; return tick end
for i = 1, 3 do
    table.remove(timers, 1)()
    Check(#acquired == 1 + math.min(i * 64, 150), "a dense draw resumes at the right pin on the next frame")
end
Check(#timers == 0 and acquired[151][1] == 150, "the queue drains completely past the per-frame limit")
GIVERS[ZONE] = standard
hooks.OnHide()
globals.debugprofilestop = nil
api.viewU, api.viewV = 0.85, 0.85
provider:RefreshAllData()
Check(#acquired == 1 and acquired[1][1] == 33, "the opening refresh uses the earlier viewport")
api.viewU, api.viewV = 0.46, 0.43
hooks.OnShow()
Check(callbacks.OpenMap_ViewChanged, "opening the world map resumes watching")
Check(#timers == 1, "opening a stitched map schedules one viewport reconciliation")
table.remove(timers, 1)()
Check(#acquired == 3 and acquired[1][1] == 111 and acquired[2][1] == 19 and acquired[3][1] == 2,
    "the first open fills all visible zones without waiting for another movement")
provider:OnCanvasPanChanged()
hooks.OnHide()
readView = 0
table.remove(timers, 1)()
Check(readView == 0 and next(callbacks) == nil, "closing the map cancels a pending native viewport check")
optimize = false
onOptionChanged(OpenMap.OPTION)
Check(#acquired == 0 and not OpenMap.FilteredPinMaps(catalog) and next(callbacks) == nil,
    "disabling clears the expanded pins and restores vanilla")
provider:OnCanvasPanChanged()
Check(#timers == 0, "native pan schedules no work while the option is off")

optimize, api.viewU, api.viewV = true, 0.46, 0.43
onOptionChanged(OpenMap.OPTION)
local function TrackProvider()
    local tracked = { GetMap = function() return map end, leaving = {} }
    function tracked:RefreshAllData(_, entering)
        OpenMap.PinMaps(self, entering)
        self.entering = entering
    end
    function tracked:RemoveOpenMapZone(id) self.leaving[id] = true end
    OpenMap.AddPinProvider(map, tracked, function() return true end)
    tracked:RefreshAllData()
    return tracked
end
local firstProvider, secondProvider, independentlyRedrawn = TrackProvider(), TrackProvider(), TrackProvider()
api.viewU = 0.64
independentlyRedrawn:RefreshAllData()
api.viewU, api.viewV = 0.85, 0.85
callbacks.OpenMap_ViewChanged()
Check(List(firstProvider.entering) == tostring(FAR) and firstProvider.entering == secondProvider.entering,
    "providers that drew the same maps share their entering zones")
Check(firstProvider.leaving[ZONE] and secondProvider.leaving[ZONE] and not independentlyRedrawn.leaving[ZONE]
    and independentlyRedrawn.leaving[BESIDE], "an independently redrawn provider only removes its own departing zones")

local aliasMap, aliasGlobals, AliasStitch = dofile("Tools/regression/shared_openmap.lua")
local OLD_CITY, NEW_CITY = 2521, 2665
aliasGlobals._G.NaowhForever.Shared.SameMaps[NEW_CITY] = OLD_CITY
AliasStitch({ [OLD_CITY] = RECTS[CAPITAL], [NEW_CITY] = RECTS[CAPITAL] }, { [OLD_CITY] = true })
Check(List(aliasMap.Maps({ GetMapID = function() return NEW_CITY end }, true)) == tostring(NEW_CITY),
    "a capital already shown under another map ID is not added twice")

print(("test-openmap-pins: %d checks passed"):format(checks))

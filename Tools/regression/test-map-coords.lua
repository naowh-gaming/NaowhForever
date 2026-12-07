-- Run with Lua 5.1 from the repository root: Map Coordinates and Minimap Coordinates. Off, nothing is
-- built; on, the world map's line shows where you stand and, over the map, where the cursor points, and
-- the minimap's shows where you stand; off again hides them, which stops their updates.
local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local frames, settings = {}, {}
local position = { x = 0.4125, y = 0.655 }
local cursor, overMap, stitched = { 0.1, 0.2 }, false, false

local function Frame(parent)
    local f = { parent = parent, shown = true, events = {}, scripts = {}, points = {} }
    function f:SetSize() end
    function f:SetFrameStrata() end
    function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function f:SetScript(k, fn) self.scripts[k] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetShown(v) self.shown = v and true or false end
    frames[#frames + 1] = f
    return f
end

local S = { listeners = {} }
local DEFAULTS = { enabled = true }
function S.Get(k)
    if settings[k] ~= nil then return settings[k] end
    return DEFAULTS[k]
end
function S.Set(k, v) settings[k] = v end

local canvas = Frame()
local ns = {
    QoLSettings = S,
    QoLConstants = { PERCENT = 100 },
    L = dofile("Tools/regression/locale_stub.lua").L,
    Shared = { OpenMap = { On = function() return stitched end }, MapPins = {} },
    Font = function()
        local fs = {}
        function fs:SetPoint() end
        function fs:SetText(t) self.text = t end
        return fs
    end,
    Apply = function() end,
}
function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end

local env = setmetatable({
    _G = { NaowhForever = ns },
    CreateFrame = function(_, _, parent) return Frame(parent) end,
    hooksecurefunc = function(t, k, fn)
        local old = t[k]
        t[k] = function(...) local r = old(...); fn(...); return r end
    end,
    Minimap = Frame(),
    WorldMapFrame = {
        GetCanvasContainer = function() return canvas end,
        IsCanvasMouseFocus = function() return overMap end,
        GetNormalizedCursorPosition = function() return cursor[1], cursor[2] end,
    },
    C_Map = {
        GetBestMapForUnit = function() return 1429 end,
        GetPlayerMapPosition = function() return position end,
    },
}, { __index = _G })

local chunk = assert(loadfile("NaowhForever_QoL/Interface/MapCoords.lua"))
setfenv(chunk, env)
chunk()

local boot = frames[#frames]
local built = #frames
boot.scripts.OnEvent(boot, "PLAYER_LOGIN")
Check(#frames == built, "off by default: nothing is built")
Check(#ns.Shared.MapPins == 2 and ns.Shared.MapPins[1].switch == "mapCoords" and ns.Shared.MapPins[2].switch == "minimapCoords",
    "both are Map Options rows")

S.Set("mapCoords", true)
local line = frames[#frames]
Check(line.parent == canvas and line.shown, "turned on, the line is built on the world map")
line.scripts.OnUpdate(line, 0.2)
Check(line.text.text == "Player: 41.3, 65.5", "it shows where you stand: " .. tostring(line.text.text))
overMap = true
line.scripts.OnUpdate(line, 0.2)
Check(line.text.text:find("Cursor: 10.0, 20.0", 1, true), "and where the cursor points over the map")
line.scripts.OnUpdate(line, 0.01)
cursor = { 0.5, 0.5 }
line.scripts.OnUpdate(line, 0.01)
Check(line.text.text:find("Cursor: 10.0, 20.0", 1, true), "updated ten times a second, not every frame")
stitched = true
line.scripts.OnUpdate(line, 0.2)
Check(not line.text.text:find("Cursor", 1, true), "a stitched map's cursor has no zone coordinates")
position = nil
line.scripts.OnUpdate(line, 0.2)
Check(line.text.text == "Player: -", "nowhere to stand on a map (an instance) shows a dash")
position = { x = 0.4125, y = 0.655 }

S.Set("mapCoords", false)
Check(not line.shown, "off again, the line hides, which stops its updates")

S.Set("minimapCoords", true)
local mini = frames[#frames]
Check(mini.parent == env.Minimap and mini.shown and mini ~= line, "the minimap's line is its own")
mini.scripts.OnUpdate(mini, 0.2)
Check(mini.text.text == "41.3, 65.5", "and shows where you stand")
S.Set("enabled", false)
Check(not mini.shown and not line.shown, "QoL off hides both")

print(("map coords: %d checks passed"):format(checks))

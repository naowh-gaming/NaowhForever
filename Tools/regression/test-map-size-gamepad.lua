local file = assert(io.open("NaowhForever_QoL/Interface/MapSize.lua", "rb"))
local source = file:read("*a"):gsub("\r\n", "\n"); file:close()
local owns, standDown, moved, openMap = false, false, 0, false
local function noop() end
local function Widget()
 local w = { shown = true }
 for _, name in ipairs({ "SetSize", "SetPoint", "SetFrameStrata", "SetNormalTexture", "SetHighlightTexture",
  "SetPushedTexture", "RegisterForClicks", "RegisterEvent", "SetScript", "SetHeight", "SetFrameLevel", "EnableMouse" }) do
  w[name] = noop
 end
 function w:Hide() self.shown = false end
 function w:SetShown(on) self.shown = on end
 return w
end
local function Move() moved = moved + 1 end
local built = {}
local map = { scale = 1, ClearAllPoints = Move, SetPoint = Move, HookScript = noop }
function map:GetScale() return self.scale end
function map:SetScale(scale) self.scale = scale Move() end
local point = { "TOPLEFT", {}, "TOPLEFT", 10, -10 }
map.GetPoint = function() return unpack(point) end
map.GetNumPoints = function() return 1 end
map.IsShown = function() return true end
map.IsMaximized = function() return false end
map.GetFrameLevel = function() return 1 end
local settings = { enabled = true, mapSizePercent = 120, mapSizePos = { x = 100, y = 500 } }
local S = { Get = function(key) return settings[key] end, Set = noop }
local ns = { QoLSettings = S, QoLConstants = { PERCENT = 100, ROUND = 0.5 }, L = function(text) return text end,
 Tooltip = noop, Apply = noop, GamepadOwnsPanels = function() return owns end,
 GamepadStandDown = function() return standDown end }
local globalHooks = {}
local env = setmetatable({
 NaowhForever = ns,
 WorldMapFrame = map,
 CreateFrame = function() local w = Widget() built[#built + 1] = w return w end,
 hooksecurefunc = function(t, name) if type(t) == "string" then globalHooks[t] = name end end,
 UpdateUIPanelPositions = noop,
 C_AddOns = { IsAddOnLoaded = function(name) return openMap and name == "OpenMap" end },
}, { __index = _G })
env._G = env
local chunk = assert(loadstring((source:gsub("ns%.OnApply%(Setup%)", "_G.Setup = Setup"):gsub(
 "local function NoteHome%(%)", "_G.Home = function() return home end\nlocal function NoteHome()"))))
setfenv(chunk, env)
chunk()
local Setup = env.Setup
standDown = true
local before = #built
Setup()
assert(moved == 0 and #built == before, "a session in the Gamepad interface style builds and moves nothing")
standDown = false
owns = true
Setup()
assert(moved == 0, "the map must not be scaled or anchored while the gamepad owns Blizzard's panels")
assert(not built[2].shown and not built[3].shown, "the grip and handle must be hidden under the gamepad")
owns = false
Setup()
assert(moved > 0, "the map is scaled and placed again once the mouse is back")
assert(built[2].shown and built[3].shown, "the grip and handle come back with the mouse")
point = { "TOP", {}, "TOP", 0, 0 }
globalHooks.UpdateUIPanelPositions(map)
local home = env.Home()
assert(home and home[1] == "TOPLEFT" and home[4] == 10 and home[5] == -10, "the full screen map's TOP anchor, still on as Minimize lays panels out, is not kept as home")
point = { "TOPLEFT", {}, "TOPLEFT", 16, -116 }
globalHooks.UpdateUIPanelPositions(map)
home = env.Home()
assert(home and home[1] == "TOPLEFT" and home[4] == 16 and home[5] == -116, "the game's own spot for the windowed map is home")
point = { "TOPLEFT", {}, "TOPLEFT", 20, -100 }
Setup()
home = env.Home()
assert(home and home[4] == 20 and home[5] == -100, "the map put back in the game's slot without a panel layout (Minimize's RestoreUIPanelArea) is noted as home too")
openMap = true
Setup()
assert(map.scale == 1, "with OpenMap loaded the map is handed back at its own scale")
assert(not built[2].shown and not built[3].shown, "the grip and handle stay off the map with OpenMap loaded")
print("9 map window checks passed")

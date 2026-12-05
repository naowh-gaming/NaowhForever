-- Run with Lua 5.1 from the repository root: the town map's Vendors & Trainers Only in Cities.
-- With it on, a questing map keeps its flight masters, innkeepers and stable masters but not its
-- vendors and trainers; a capital keeps everything; with it off every map keeps everything.
-- Stable masters are for hunters only.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local settings = { enabled = true, townMap = true, townCapitalsOnly = true, townFlight = true, townInn = true,
    townStable = true, townVendors = true, townRepair = true, townClass = true, townProfession = true,
    townBank = true, townReagents = true, townAmmo = true, townFood = true, townPinSize = 20 }
local onSetting
local S = { Get = function(key) return settings[key] end, Raw = function() end }
function S.Set(key, value)
    settings[key] = value
    if onSetting then onSetting(key) end
end
function S.OnChange(fn) onSetting = fn end
local function Town()
    return {
        { 10, 10, "flight", "Flyer", "Flight Master", nil, "AH" },
        { 11, 11, "inn", "Host", "Innkeeper", nil, "AH" },
        { 12, 12, "stable", "Keeper", "Stable Master", nil, "AH" },
        { 13, 13, "vendor", "Seller", "General Goods", nil, "AH" },
        { 14, 14, "repair", "Smith", "Armorer", nil, "AH" },
        { 15, 15, "profession", "Teacher", "Trainer", nil, "AH" },
        { 16, 16, "bank", "Banker", "Banker", nil, "AH" },
    }
end
local OpenMap, openMapGlobals, Stitch = dofile("Tools/regression/shared_openmap.lua")
openMapGlobals._G.NaowhForever.QoLSettings = S
local ns = { L = dofile("Tools/regression/locale_stub.lua").L, Upper = string.upper, Lower = string.lower,
    QoLConstants = dofile("Tools/regression/qol_constants.lua"),
    QoLSettings = S, Apply = function() end, ThemeTint = function() end,
    TownCapitals = { [2] = true }, TownName = function(npc) return npc[4] end, TownTitle = function(npc) return npc[5] end, TownNPCs = { [1] = Town(), [2] = Town() },
    TownMailboxes = {}, TownSpiritHealers = {}, ZoneExits = {}, TownTravel = {},
    Shared = { Style = dofile("Tools/regression/shared_style.lua"), Places = dofile("Tools/regression/shared_places.lua"),
        OpenMap = OpenMap,
        Settings = { Group = function() end, Page = function() return { Card = function() end } end } },
}
function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end

local playerClass = "HUNTER"
local openMapLoaded = true
local worldShown = false
local frames = {}
local function NewFrame()
    local f = { events = {}, scripts = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    frames[#frames + 1] = f
    return f
end

local provider, shownMap
local pins, placed, callbacks, mapHooks = {}, {}, {}, {}
local redraws = 0
local map = {
    GetMapID = function() return shownMap end,
    AcquirePin = function(_, _, npc, x, y, mapID)
        pins[#pins + 1] = npc[3]
        local pin = { kind = npc[3], x = x, y = y, mapID = mapID }
        placed[#placed + 1] = pin
        return pin
    end,
    RemovePin = function(_, pin)
        for i, current in ipairs(placed) do
            if current == pin then table.remove(placed, i); table.remove(pins, i); return end
        end
        error("pin removed twice")
    end,
    RemoveAllPinsByTemplate = function(_, template)
        if template ~= "NaowhForeverTownPinTemplate" then return end
        redraws = redraws + 1
        for i = #pins, 1, -1 do pins[i], placed[i] = nil, nil end
    end,
    IsShown = function() return worldShown end,
    AddDataProvider = function(_, p) provider = p end,
    HookScript = function(_, key, fn) mapHooks[key] = fn end,
}
local env = setmetatable({
    _G = { NaowhForever = ns },
    CreateFromMixins = function() return {} end,
    MapCanvasPinMixin = {}, MapCanvasDataProviderMixin = {},
    CreateFrame = function() return NewFrame() end,
    hooksecurefunc = function() end,
    WorldMapFrame = map,
    C_AddOns = { IsAddOnLoaded = function(name) return name == "OpenMap" and openMapLoaded end },
    UnitFactionGroup = function() return "Alliance" end,
    UnitClass = function() return playerClass, playerClass end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G })
openMapGlobals.C_AddOns = env.C_AddOns
OpenMap.BindPinSettings(S)
local chunk = assert(loadstring(Read("NaowhForever_QoL/Interface/TownMap.lua")))
setfenv(chunk, env)
chunk()
for _, f in ipairs(frames) do
    if f.events.PLAYER_LOGIN then f.scripts.OnEvent() end
end
Check(provider, "the world map's data provider")
provider.GetMap = function() return map end

local function Shown(mapID)
    shownMap = mapID
    provider:RefreshAllData()
    table.sort(pins)
    return table.concat(pins, " ")
end

Check(Shown(1) == "flight inn stable", "a questing map keeps its flight master, innkeeper and stable master")
Check(Shown(2) == "bank flight inn profession repair stable vendor", "a capital keeps everything")
settings.townCapitalsOnly = false
Check(Shown(1) == "bank flight inn profession repair stable vendor", "switched off, every map keeps everything")
settings.townCapitalsOnly, settings.townFlight = true, false
Check(Shown(1) == "inn stable", "a category switched off stays off")

playerClass = "WARRIOR"
settings.townCapitalsOnly, settings.townFlight = false, true
Check(Shown(1) == "bank flight inn profession repair vendor", "stable masters are left off for a warrior")
Check(Shown(2) == "bank flight inn profession repair vendor", "in a capital too")
playerClass = "HUNTER"
Check(Shown(1) == "bank flight inn profession repair stable vendor", "and shown for a hunter")



local tooltipLines, requestedMap, requestedNPC = {}, nil, nil
local hoverMap = { GetMapID = function() return 1 end }
local flightNPC = Town()[1]
env.GameTooltip = {
    SetOwner = function() end, SetText = function() end, Show = function() end,
    AddLine = function(_, text) tooltipLines[#tooltipLines + 1] = text end,
}
ns.FlightPointReminderForPin = function(mapID, npc)
    requestedMap, requestedNPC = mapID, npc
    return "Learn the Flyer's Town flight point"
end
env.NaowhForeverTownPinMixin.OnMouseEnter({ npc = flightNPC, mapID = 1, GetMap = function() return hoverMap end })
Check(requestedMap == 1 and requestedNPC == flightNPC and tooltipLines[2] == "Learn the Flyer's Town flight point",
    "the existing flight-master pin tooltip uses the reminder's known-node check")
ns.FlightPointReminderForPin = function() return nil end
tooltipLines = {}
env.NaowhForeverTownPinMixin.OnMouseEnter({ npc = flightNPC, mapID = 1, GetMap = function() return hoverMap end })
Check(#tooltipLines == 1, "a known flight-master pin keeps its ordinary tooltip")
ns.FlightPointReminderForPin = function() error("not a flight master") end
env.NaowhForeverTownPinMixin.OnMouseEnter({ npc = Town()[2] })
Check(#tooltipLines == 2, "other town pins never query flight knowledge")

-- On OpenMap's seamless map, zooming out from a capital to its surrounding zone keeps both sets of pins.
ns.FlightPointReminderForPin = nil
ns.TownNPCs[3] = Town()
local api = Stitch({ [1] = { 0.4, 0.4, 0.5, 0.5 }, [2] = { 0.41, 0.38, 0.44, 0.42 },
    [3] = { 0.5, 0.4, 0.6, 0.5 } }, { [2] = true })
env._G.OpenMapAPI = api
function api.RegisterCallback(_, event, method) callbacks[event] = method end
function api.UnregisterAllCallbacks() for event in pairs(callbacks) do callbacks[event] = nil end end
settings.townCapitalsOnly, settings.townFlight, playerClass = true, true, "HUNTER"
Check(Shown(1) == "flight flight inn inn stable stable",
    "setting off: the original zone lookup omits the capital")
worldShown = true
mapHooks.OnShow()
Check(next(callbacks) == nil, "setting off: no OpenMap callbacks")
S.Set("townMinimapCull", true)
Check(callbacks.OpenMap_ViewChanged and callbacks.OpenMap_StitchedChanged, "setting on: watch the open map")
Check(Shown(2) == "bank flight flight inn inn profession repair stable stable vendor",
    "zoomed into the capital: everything of its own, and the zone round it its own")
Check(Shown(1) == "bank flight flight flight inn inn inn profession repair stable stable stable vendor",
    "zoomed out: the capital keeps its services and both zones keep their travel pins")
local beside
for _, pin in ipairs(placed) do
    if pin.kind == "flight" and pin.mapID == 3 then beside = pin end
end
Check(beside and math.abs(beside.x - 1.1) < 1e-9 and math.abs(beside.y - 0.1) < 1e-9,
    "its flight master where OpenMap draws it, past the map underneath's edge, with its own map")
local bank
for _, pin in ipairs(placed) do
    if pin.kind == "bank" then bank = pin end
end
Check(bank and bank.mapID == 2 and math.abs(bank.x - 0.148) < 1e-9 and math.abs(bank.y + 0.136) < 1e-9,
    "the capital's bank is still on the city art outside the underlying zone")

local scale = 1
map.ScrollContainer = { GetWidth = function() return 100 end, GetHeight = function() return 100 end,
    GetEffectiveScale = function() return 1 end }
local canvas = { GetWidth = map.ScrollContainer.GetWidth, GetHeight = map.ScrollContainer.GetHeight,
    GetEffectiveScale = function() return scale end }
map.GetCanvas = function() return canvas end
api.viewU, api.viewV = 0.46, 0.43
Check(Shown(api.continent) == "bank flight flight flight inn inn inn profession repair stable stable stable vendor",
    "town pins show across the visible continent while the setting is on")
callbacks.OpenMap_ViewChanged()
scale = 5
local before = redraws
callbacks.OpenMap_ViewChanged()
Check(#pins == 13 and redraws == before, "zooming on the same continent keeps pins in common zones")
callbacks.OpenMap_ViewChanged()
Check(redraws == before, "the same visible zones do not rebuild their pins")
api.viewU, api.viewV = 0.8, 0.8
callbacks.OpenMap_ViewChanged()
Check(#pins == 0 and redraws == before, "panning on the same continent releases only the towns left behind")
mapHooks.OnHide()
Check(next(callbacks) == nil, "closing the map stops watching OpenMap")
mapHooks.OnShow()
Check(callbacks.OpenMap_ViewChanged, "reopening the map resumes watching")
api.viewU, api.viewV = 0.46, 0.43
S.Set("townMinimapCull", false)
Check(#pins == 0 and next(callbacks) == nil, "turning it off restores the original map pins and stops watching")

local saved = { townSupplies = false, townFood = true }
S.Raw = function(key) return saved[key] end
S.Set = function(key, value) saved[key] = value end
ns.Apply()
Check(saved.townReagents == false and saved.townAmmo == false and saved.townFood == true,
    "a saved Reagents, Ammo & Food switch carries to the three it split into, unless one is already saved")

print(("test-town-capitals: %d checks passed"):format(checks))

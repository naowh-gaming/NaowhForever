-- Run from the repository root with Lua 5.1:
-- lua Tools/regression/bench-openmap-world-pins.lua absent|off|on <path to installed OpenMap API.lua>
-- Pass a staged addon directory as the third argument to benchmark that build.
-- For a core-only stage, pass the sibling addons directory as the fourth argument.
-- The optional fifth argument sets the number of mocked quest givers per zone (maximum 180).
-- Run this same script from main with absent or off to measure the unmodified addon.
-- Real Naowh Forever Town and Quest Giver providers. The client, geometry, and quest entries are mocked.
local mode = assert(arg[1], "choose absent, off or on")
assert(mode == "absent" or mode == "off" or mode == "on", "choose absent, off or on")
local stage, siblingStage = arg[3], arg[4] or arg[3]
local giverCount = tonumber(arg[5]) or 18
assert(giverCount >= 1 and giverCount <= 180 and giverCount % 1 == 0, "use 1 to 180 quest givers per zone")
local loaded = mode ~= "absent"
local KALIMDOR, TANARIS = 1414, 1446
local TOWN, QUEST = "NaowhForeverTownPinTemplate", "NaowhForeverQuestGiverPinTemplate"
local rectangles = {
    [KALIMDOR] = { 0, 0, 1, 1 },
    [1444] = { 0.19, 0.37, 0.35, 0.54 },
    [1445] = { 0.50, 0.34, 0.66, 0.48 },
    [TANARIS] = { 0.55, 0.48, 0.75, 0.70 },
    [1449] = { 0.40, 0.46, 0.55, 0.64 },
    [1451] = { 0.23, 0.50, 0.39, 0.68 },
    [1454] = { 0.59, 0.18, 0.64, 0.24 },
}
local children, givers = {}, {}
for id in pairs(rectangles) do
    if id ~= KALIMDOR then children[#children + 1] = { mapID = id } end
    local pins = {}
    givers[id] = pins
    if id ~= KALIMDOR then
        for i = 1, giverCount do
            pins[i] = { x = 20 + ((i - 1) % 15) * 4, y = 25 + math.floor((i - 1) / 15) * 4 }
        end
    end
end
table.sort(children, function(a, b) return a.mapID < b.mapID end)

local function Load(path, env, ...)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    return chunk(...)
end

local function Wipe(t) for k in pairs(t) do t[k] = nil end end
local function MakeFrame()
    return { RegisterEvent = function() end, UnregisterEvent = function() end, UnregisterAllEvents = function() end,
        SetScript = function(self, key, fn) self[key] = fn end }
end

local settings = {
    enabled = true, townMap = true, townCapitalsOnly = true, townInn = true, townFlight = true,
    townMail = true, townSpiritHealers = true, townBank = true, townRepair = true, townProfession = true,
    townPinSize = 20, mapPins = true, townMinimapCull = mode == "on",
}
local settingChanged
local function Get(key) return settings[key] end
local function Set(key, value)
    settings[key] = value
    if settingChanged then settingChanged(key) end
end
local S = { Get = Get, Set = Set, Raw = Get, OnChange = function(fn) settingChanged = fn end }

local host, u, v, now = KALIMDOR, 0.26, 0.55, 1
local timers, providers, hooks = {}, {}, {}
local acquired, released, redraws, callbacks, first = 0, 0, 0, 0, nil
local counts = { [TOWN] = 0, [QUEST] = 0 }
local active = { [TOWN] = {}, [QUEST] = {} }
local pool = {}
local target = 7733
local canvas = { GetWidth = function() return 100 end, GetHeight = function() return 100 end,
    GetEffectiveScale = function() return 3 end }
local map = {
    ScrollContainer = { GetWidth = canvas.GetWidth, GetHeight = canvas.GetHeight,
        GetEffectiveScale = function() return 1 end },
    IsShown = function() return true end,
    GetMapID = function() return host end,
    GetCanvas = function() return canvas end,
    HookScript = function(_, event, fn) hooks[event] = fn end,
    AddDataProvider = function(_, provider) providers[#providers + 1] = provider end,
    RemoveAllPinsByTemplate = function(_, template)
        if not active[template] then return end
        redraws = redraws + 1
        for i, pin in ipairs(active[template]) do
            pool[#pool + 1] = pin
            active[template][i] = nil
        end
        counts[template] = 0
    end,
    RemovePin = function(_, pin)
        local list = active[pin.template]
        assert(list[pin.index] == pin, "attempt to release an inactive pin")
        local last = list[#list]
        list[pin.index], last.index = last, pin.index
        list[#list] = nil
        counts[pin.template] = #list
        pool[#pool + 1] = pin
        released = released + 1
    end,
    AcquirePin = function(_, template, data)
        counts[template] = counts[template] + 1
        acquired = acquired + 1
        if template == TOWN and data[8] == target and not first then first = now end
        local pin = table.remove(pool) or {}
        pin.template, pin.index = template, counts[template]
        active[template][pin.index] = pin
        return pin
    end,
}
local boot = {}
local ns = {
    L = dofile("Tools/regression/locale_stub.lua").L, Upper = string.upper, Lower = string.lower,
    QoLConstants = dofile("Tools/regression/qol_constants.lua"), QoLSettings = S,
    OnApply = function(fn) boot[#boot + 1] = fn end, ThemeTint = function() end,
    Shared = { Style = dofile("Tools/regression/shared_style.lua"), Places = dofile("Tools/regression/shared_places.lua"),
        Settings = { Page = function() return { Card = function() end } end } },
    Completo = { Settings = S, Style = {}, C = { PERCENT = 100 },
        Quests = { Update = function() end, HasGivers = function(id) return #givers[id] > 0 end,
            Givers = function(id) return givers[id] end } },
}
local env = setmetatable({
    _G = { NaowhForever = ns, WorldMapFrame = map }, WorldMapFrame = map, CreateFrame = MakeFrame,
    CreateFromMixins = function() return { GetMap = function() return map end } end,
    MapCanvasDataProviderMixin = {}, MapCanvasPinMixin = {}, hooksecurefunc = function() end,
    UnitFactionGroup = function() return "Horde" end, UnitClass = function() return "Warrior", "WARRIOR" end,
    wipe = Wipe, C_AddOns = { IsAddOnLoaded = function(name) return loaded and name == "OpenMap" end },
    Enum = { UIMapType = { Zone = 3, Continent = 2 } },
    C_Map = { GetMapInfo = function(id) return { mapType = id == KALIMDOR and 2 or 3, parentMapID = KALIMDOR } end,
        GetMapArtLayers = function() return { { layerWidth = 100, layerHeight = 100 } } end,
        GetMapChildrenInfo = function() return children end },
}, { __index = _G })
for _, path in ipairs({ "Shared/Game/Towns.lua", "NaowhForever_QoL/Interface/TownMailboxes.lua",
    "NaowhForever_QoL/Interface/TownSpiritHealers.lua", "Shared/UI/OpenMap.lua",
    "NaowhForever_QoL/Interface/TownMap.lua", "NaowhForever_Discovery/QuestList/UI/QuestPins.lua" }) do
    if stage then
        if path:find("^Shared/") then
            path = stage .. "/NaowhForever/" .. path
        else
            path = siblingStage .. "/" .. path
        end
    end
    Load(path, env)
end

local mod = {
    IsStitched = function() return loaded end,
    ViewNow = function() return u, v, 3 end,
    ToWorld = function(id, x, y)
        local r = rectangles[id]
        return r[1] + x * (r[3] - r[1]), r[2] + y * (r[4] - r[2])
    end,
    FromWorld = function(id, x, y)
        local r = rectangles[id]
        return (x - r[1]) / (r[3] - r[1]), (y - r[2]) / (r[4] - r[2])
    end,
}
if loaded then
    local handlers = {}
    env.LibStub = function()
        return { New = function(_, api)
            api.RegisterCallback = function(_, event, fn) handlers[event] = fn end
            api.UnregisterAllCallbacks = function() Wipe(handlers) end
            return { Fire = function(_, event)
                if handlers[event] then callbacks = callbacks + 1; handlers[event]() end
            end }
        end }
    end
    env.GetTime = function() return now end
    env.C_Timer = { After = function(wait, fn)
        local at, i = now + wait, #timers + 1
        while i > 1 and timers[i - 1][1] > at do i = i - 1 end
        table.insert(timers, i, { at, fn })
    end }
    Load(assert(arg[2], "path to installed OpenMap API.lua"), env, "OpenMap", {
        MapStitch = { Rect = function(id) return rectangles[id] end }, GetModule = function() return mod end,
    })
end
if ns.Shared.OpenMap.BindPinSettings then ns.Shared.OpenMap.BindPinSettings(S) end
for _, apply in ipairs(boot) do apply() end
assert(#providers == 2, "expected the Town and Quest Giver providers")

local function Refresh()
    for _, provider in ipairs(providers) do provider:RefreshAllData() end
end
local function Advance(seconds)
    now = now + seconds
    while timers[1] and timers[1][1] <= now + 1e-10 do
        table.remove(timers, 1)[2]()
    end
end
local function View(x)
    u = x
    for _, provider in ipairs(providers) do
        if provider.OnCanvasPanChanged then provider:OnCanvasPanChanged() end
    end
    if loaded then mod.OnViewMoved() end
end
local function ResetView()
    if hooks.OnHide then hooks.OnHide() end
    Advance(1)
    host, u = KALIMDOR, 0.26
    if hooks.OnShow then hooks.OnShow() end
    Refresh()
end
local function Median(t)
    table.sort(t)
    return t[math.floor(#t / 2) + 1]
end
local function RenderTime(id, x)
    host, u = id, x
    local timings = {}
    for trial = 1, 5 do
        collectgarbage("collect")
        local start = os.clock()
        for _ = 1, 1000 do Refresh() end
        timings[trial] = (os.clock() - start) * 1000 / 1000
    end
    return Median(timings), counts[TOWN] + counts[QUEST]
end

local wideTime, widePins = RenderTime(KALIMDOR, 0.64)
local localTime, localPins = RenderTime(TANARIS, 0.64)
local times, growth, heaps = {}, {}, {}
local frames = 2400
local panPins, panReleases, panRedraws, panCallbacks
for trial = 1, 5 do
    ResetView()
    acquired, released, redraws, callbacks = 0, 0, 0, 0
    collectgarbage("collect")
    heaps[trial] = collectgarbage("count")
    collectgarbage("stop")
    local start = os.clock()
    for i = 1, frames do
        Advance(1 / 60)
        View(0.26 + math.abs(i % 120 - 60) * 0.0065)
    end
    Advance(0.2)
    times[trial] = (os.clock() - start) * 1000
    growth[trial] = collectgarbage("count") - heaps[trial]
    collectgarbage("restart")
    panPins, panReleases, panRedraws, panCallbacks = acquired, released, redraws, callbacks
end

-- Pan to Gadgetzan with the host still Kalimdor; vary the phase relative to OpenMap's callback timer.
local latencies = {}
for offset = 0, 8 do
    ResetView()
    View(0.26)
    Advance(offset / 60)
    first = nil
    local entered = now
    View(0.64)
    for _ = 1, 60 do
        if first then break end
        Advance(1 / 60)
    end
    if first then latencies[#latencies + 1] = (first - entered) * 1000 end
end

print(("mode=%s; continent_draw_ms=%.4f (%d pins); zone_draw_ms=%.4f (%d pins)")
    :format(mode, wideTime, widePins, localTime, localPins))
print(("pan_%d_frames_ms=%.2f; pin_acquisitions=%d; individual_releases=%d; template_clears=%d; callbacks=%d; warm_heap_KiB=%.2f; allocations_KiB=%.2f")
    :format(frames, Median(times), panPins, panReleases, panRedraws, panCallbacks, Median(heaps), Median(growth)))
if #latencies == 0 then
    print("Gadgetzan acquisition latency with unchanged continent host: no pin within 1 simulated second")
else
    local median = Median(latencies)
    print(("Gadgetzan acquisition latency with unchanged continent host: %.1f/%.1f/%.1f ms min/median/max (%d phases)")
        :format(latencies[1], median, latencies[#latencies], #latencies))
end

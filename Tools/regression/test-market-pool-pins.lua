-- Run with Lua 5.1 from the repository root: the fishing pools you have fished from, as pins on the world map and the
-- minimap: each behind its own switch, faded just after you fish one, and left to farm mode while it loops them.
local World = dofile("Tools/regression/market_world.lua")
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end

local SCHOOL, NOW = 180582, 100000
local t = World.Setup()
local ns, env, S = t.ns, t.env, t.ns.MarketSettings
t.now, t.playerMap, t.sameMap = NOW, 99, { [99] = 1 }
t.playerAt = { GetXY = function() return 0.8, 0.8 end }
t.account.marketPools = { [1] = { { id = SCHOOL, x = 0.3, y = 0.4, last = NOW - 60 },
    { id = SCHOOL, x = 0.6, y = 0.4, last = NOW - 7200 } }, [2] = { { id = SCHOOL, x = 0.5, y = 0.5, last = 0 } } }

local changed, Set = {}, S.Set
S.OnChange = function(fn) changed[#changed + 1] = fn end
S.Set = function(k, v)
    Set(k, v)
    for _, fn in ipairs(changed) do fn(k, v) end
end
local routes, loop = {}, nil
ns.OnWaypointRouteChange = function(fn) routes[#routes + 1] = fn end
t.M.FarmMode = { Loop = function() return loop end }
ns.THEME = { muted = { r = 0, g = 0, b = 0 }, accentSoft = { r = 0, g = 0, b = 0 } }
t.M.Style = { BORDER_RGB = {}, ICON_CROP = 0, ICON_CROP_HIGH = 1 }

local layer
ns.Shared.Parts = { MinimapLayer = function(opts)
    layer = { opts = opts, Set = function(self, map, spots, count) self.map, self.spots, self.count = map, spots, map and count or 0 end }
    return layer
end }
ns.Shared.ScalePin, ns.Shared.PinClicks = function() end, function() end
ns.Shared.Ago = function(when) return tostring(t.now - when) end
local provider, providers, pins, shownMaps = nil, 0, {}, { 99 }
local mapFrame = { IsShown = function() return true end, RemoveAllPinsByTemplate = function() pins = {} end }
ns.Shared.OpenMap = {
    AddPinProvider = function(_, p)
        provider, providers = p, providers + 1
        p.GetMap = function() return mapFrame end
    end,
    ForgetPins = function() end,
    PinMaps = function() return shownMaps end,
    Spot = function(_, _, x, y) return x, y end,
    PlacePin = function(_, _, _, _, _, _, ...)
        local pin = setmetatable({}, { __index = env.NaowhForeverPoolPinMixin })
        pin:OnAcquired(...)
        pins[#pins + 1] = pin
    end,
}
env.MapCanvasDataProviderMixin = {}
env.MapCanvasPinMixin = { SetSize = function(self, w) self.w = w end, SetAlpha = function(self, a) self.a = a end,
    SetPosition = function(self, x, y) self.x, self.y = x, y end }
env.CreateFromMixins = function(mixin)
    local out = {}
    for k, v in pairs(mixin) do out[k] = v end
    return out
end
env.WorldMapFrame = mapFrame
local wakes, tip = {}, {}
env.C_Timer.NewTimer = function(seconds, fn)
    wakes[#wakes + 1] = { seconds = seconds, fn = fn, Cancel = function(self) self.cancelled = true end }
    return wakes[#wakes]
end
env.GameTooltip = { SetOwner = function() tip = {} end, SetText = function(_, text) tip[1] = text end,
    AddLine = function(_, text) tip[#tip + 1] = text end, Show = function() end }
local waypoint
ns.ToggleWaypoint = function(...) waypoint = { ... } end

S.Set("enabled", true)
Load({ "NaowhForever_Market/UI/PoolPins.lua" }, env)
t.Fire("PLAYER_LOGIN")
Check("both off: no provider, no minimap layer, no events", providers == 0 and layer == nil
    and not t.Listening("ZONE_CHANGED") and #wakes == 0)

S.Set("poolPins", true)
Check("on the map, every pool of the zone, on a map that is the zone's under another ID", #pins == 2 and pins[1].x == 0.3
    and layer == nil and not t.Listening("ZONE_CHANGED"))
Check("the one just fished faded", pins[1].a < 1 and pins[2].a == 1)
pins[1]:OnMouseEnter()
Check("hover says when you last fished there", tip[1] == "Fishing pool" and tip[2] == "Last fished 60.")
pins[2]:OnClick("RightButton")
Check("a right click does nothing", waypoint == nil)
pins[2]:OnClick("LeftButton")
Check("a click toggles a waypoint in percent on the map's own ID", waypoint[1] == "Fishing pool" and waypoint[2] == 99
    and math.abs(waypoint[3] - 60) < 1e-9 and math.abs(waypoint[4] - 40) < 1e-9)
S.Set("poolPinSize", 30)
Check("the size applies at once", pins[1].w == 30 and providers == 1)
shownMaps = { 99, 2 }
provider:RefreshAllData()
Check("the zones shown beside it have theirs", #pins == 3)

S.Set("poolMinimap", true)
Check("on the minimap, the zone's pools", layer.map == 1 and layer.count == 2 and t.Listening("ZONE_CHANGED"))
local mini = { SetAlpha = function(self, a) self.a = a end }
layer.opts.paint(mini, layer.spots, 1)
Check("faded the same", mini.a < 1)
local wake = wakes[#wakes]
Check("until ten minutes after you fished it", wake.seconds == t.M.C.PICKED_FADE - 60 + 1)
t.now = t.now + wake.seconds
wake.fn()
layer.opts.paint(mini, layer.spots, 1)
Check("then full again, with no timer left", mini.a == 1 and wakes[#wakes] == wake)

loop = { kind = "fish", map = 1 }
routes[1]()
Check("farm mode looping this zone's pools draws them instead", layer.count == 0)
loop = { kind = "gather", map = 1 }
routes[1]()
Check("a herb loop leaves them", layer.count == 2)
loop = nil
t.playerMap = 2
t.Fire("ZONE_CHANGED_NEW_AREA")
Check("another zone has its own", layer.map == 2 and layer.count == 1)
t.playerMap = nil
t.Fire("ZONE_CHANGED_NEW_AREA")
Check("and a place with no map none", layer.count == 0)

t.playerMap = 99
ns.Glimmer = { C = { GUID_OBJECT = "^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-" }, NODES = {} }
t.M.FISH_POOLS = { [SCHOOL] = true }
ns.WaypointRoute = function() end
ns.Apply()
t.fishing, t.loot = true, { { source = "GameObject-0-1-2-3-" .. SCHOOL .. "-A", item = 6291, qty = 1 } }
t.Fire("LOOT_OPENED")
Check("a pool you fish for the first time shows at once on both", layer.count == 3 and #pins == 4)

S.Set("enabled", false)
Check("with The Market off, neither", #pins == 0 and layer.count == 0 and not t.Listening("ZONE_CHANGED"))
S.Set("enabled", true)
S.Set("poolPins", false)
S.Set("poolMinimap", false)
Check("each switch takes its own away", #pins == 0 and layer.count == 0 and not t.Listening("ZONE_CHANGED"))

print("market pool pins: " .. checks .. " checks passed")

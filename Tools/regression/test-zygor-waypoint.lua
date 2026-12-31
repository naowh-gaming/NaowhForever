-- test-zygor-waypoint.lua: Follow Zygor against an optional viewer and the real guide settings rows.
local checks = 0
local function Check(value, label) assert(value, label); checks = checks + 1 end

local function Noop() end
local function Identity(value) return value end
local settings = { enabled = true, waypoints = true, waypointZygor = false }
local S = { Get = function(key) return settings[key] end, Set = function(key, on) settings[key] = on end }
local frames, timers = {}, {}
local current, writes, clears, refreshes = nil, 0, 0, 0
local apply
local hiddenValue = {}
local ns = {
    QoLSettings = S, L = Identity, PlainText = Identity, Print = Noop,
    OnApply = function(fn) apply = fn end,
    WaypointPinOn = function() return settings.enabled and settings.waypoints end,
    ClearGuideWaypoint = function(details)
        if current and current.details == details then current, clears = nil, clears + 1 end
    end,
    RefreshWaypointPin = function() refreshes = refreshes + 1 end,
}

function ns.SetGuideWaypoint(title, map, x, y, details)
    if map == 999 then return false end
    current = { title = title, map = map, x = x, y = y, details = details }
    ns.placedWaypoint = current
    writes = writes + 1
    return true
end

local env = setmetatable({
    NaowhForever = ns,
    canaccessvalue = function(value) return value ~= hiddenValue end,
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    CreateFrame = function()
        local frame = { events = {} }
        function frame:SetScript(_, handler) self.handler = handler end
        function frame:RegisterEvent(event) self.events[event] = true end
        function frame:UnregisterEvent(event) self.events[event] = nil end
        function frame:UnregisterAllEvents() wipe(self.events) end
        frames[#frames + 1] = frame
        return frame
    end,
    hooksecurefunc = function(object, method, fn)
        local old = assert(object[method])
        object[method] = function(...) old(...); fn(...) end
    end,
}, { __index = _G })
env._G = env
local function Load(path) setfenv(assert(loadfile(path)), env)() end
local function RunTimers()
    local pending = timers
    timers = {}
    for _, fn in ipairs(pending) do fn() end
end
local function Arrow()
    local arrow = { shown = true, scripts = {} }
    function arrow:IsShown() return self.shown end
    function arrow:HookScript(event, fn)
        assert(not self.scripts[event], "arrow hooks should not stack")
        self.scripts[event] = fn
    end
    function arrow:SetShown(shown)
        self.shown = shown
        local fn = self.scripts[shown and "OnShow" or "OnHide"]
        if fn then fn() end
    end
    return arrow
end

Load("Core/Integrations/Zygor/Waypoint.lua")
apply()
Check(#frames == 0 and #timers == 0 and not ns.ZygorFollowable(), "disabled feed performs no guide work")
S.Set("waypointZygor", true)
Check(frames[1].events.ADDON_LOADED and #timers == 0, "enabled feed waits for the optional addon")

local pointer = { ArrowFrame = Arrow() }
function pointer:ShowArrow(waypoint) self.ArrowFrame.waypoint = waypoint end
function pointer:HideArrow() self.ArrowFrame.waypoint = nil end
function pointer:SetupArrow(arrow) self.ArrowFrame = arrow end
local viewer = { Pointer = pointer, CurrentStep = {} }
local show = pointer.ShowArrow
local target = { m = 1429, x = "0.25", y = 0.75, title = "Fallback" }
function target:GetArrowTitle() return "|cffffffff|Hquest:1|hGoldshire|h|r |Ttexture:0|t" end
pointer:ShowArrow(target)
env.ZygorGuidesViewer = viewer
frames[1]:handler("ADDON_LOADED", "Unrelated")
Check(pointer.ShowArrow == show and ns.ZygorFollowable(), "unrelated loads leave Zygor alone")
frames[1]:handler("ADDON_LOADED", "ZygorGuidesViewerForever")
Check(pointer.ShowArrow ~= show and not frames[1].events.ADDON_LOADED, "Zygor initializes after its addon loads")
RunTimers()
Check(writes == 1 and current.details.guide and current.title == "Goldshire"
    and current.map == 1429 and current.x == 25 and current.y == 75, "guide details and percentage coordinates reach the pin")

target.GetArrowTitle = function() error("unavailable title") end
pointer:HideArrow()
pointer:ShowArrow(target)
Check(#timers == 1, "hide and show in one frame share one refresh")
RunTimers()
Check(writes == 1 and clears == 0 and refreshes == 1 and current.title == "Fallback",
    "same destination updates its title without replacing or clearing the waypoint")

current = { title = "Manual pin" }
pointer:ShowArrow({ m = 1429, x = 0.25, y = 0.75 })
RunTimers()
Check(writes == 1 and current.title == "Manual pin", "same step and position leave a manual pin alone")
viewer.CurrentStep = {}
pointer:ShowArrow(target)
RunTimers()
Check(writes == 2, "a new guide step can claim the pin at the same coordinates")

local oldArrow = pointer.ArrowFrame
pointer:SetupArrow(Arrow())
pointer:ShowArrow(target)
RunTimers()
Check(writes == 2, "rebuilding the arrow keeps the current destination")
pointer:SetupArrow(oldArrow)
oldArrow:SetShown(false)
RunTimers()
Check(clears == 1 and not current, "hiding the arrow removes only its pin")
oldArrow:SetShown(true)
RunTimers()
Check(writes == 3, "showing the arrow restores its destination")

pointer:ShowArrow({ m = 1429, x = hiddenValue, y = 0.75 })
RunTimers()
Check(clears == 2 and not current, "unreadable coordinates clear the owned pin")
pointer:ShowArrow(target)
RunTimers()
pointer:ShowArrow({ m = 999, x = 1, y = 0 })
RunTimers()
Check(clears == 3 and not current and writes == 4, "unsupported maps leave no stale guide pin")

pointer:ShowArrow(target)
S.Set("waypointZygor", false)
RunTimers()
Check(writes == 4 and not current, "queued work is inert after disabling")
local hookedShow = pointer.ShowArrow
pointer:ShowArrow(target)
Check(#timers == 0, "disabled guide hooks are idle")
S.Set("waypointZygor", true)
RunTimers()
Check(writes == 5 and pointer.ShowArrow == hookedShow, "re-enabling follows once without stacking hooks")
current = { title = "Manual pin" }
pointer:HideArrow()
RunTimers()
Check(clears == 3 and current.title == "Manual pin", "losing the target preserves a manual pin")
S.Set("waypointZygor", false)

ns.MEDIA, ns.ShowUnlockMode, ns.HideUnlockMode = "", Noop, Noop
ns.PolestarFollowable = function() return true end
ns.Shared = { Places = {} }
Load("Shared/Style.lua")
Load("NaowhForever_QoL/Constants.lua")
Load("Shared/Settings/Settings.lua")
local guideRows = {}
Load("NaowhForever_QoL/Interface/Waypoints.lua")
local card = ns.Shared.Settings.Page("QoL/Interface").cards.waypoints
for _, row in ipairs(ns.Shared.Settings.Rows(card)) do
    if type(row) == "table" and row.key then guideRows[row.key] = row end
end
local zygor, polestar, rested = guideRows.waypointZygor, guideRows.waypointPolestar, guideRows.waypointRestedXP
env.ZygorGuidesViewer = nil
Check(not zygor.needs() and zygor.why() == "Zygor is not loaded", "missing Zygor is explained")
settings.waypointZygor = true
Check(zygor.needs() and zygor.note() == "Zygor is not loaded" and polestar.needs(),
    "a saved selection can be turned off and a missing guide does not block switching")
polestar.set(true)
Check(not zygor.get() and polestar.get(), "another guide clears an unavailable Zygor selection")
env.ZygorGuidesViewer = viewer
Check(not zygor.needs() and zygor.why() == "Follow Polestar is on", "loaded Polestar blocks the Zygor row")
polestar.set(false)
settings.waypointRestedXP = true
Check(zygor.needs(), "unloaded RestedXP does not block Zygor")
zygor.set(true)
env.RXP = {}
Check(zygor.get() and not rested.get() and not polestar.get() and rested.why() == "Follow Zygor is on"
    and polestar.why() == "Follow Zygor is on", "only Zygor follows after a switch")
print("Zygor waypoint: " .. checks .. " checks passed")

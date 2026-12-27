-- Run with Lua 5.1 from the repository root: a waypoint becomes a journey. With Journeys off, or in a
-- spot the game gives no position for, the plain waypoint is placed. With it on, the game's waypoint
-- goes on the first thing to do, named for it; arriving plans again from where you stand; combat
-- waits; another waypoint, or clearing it, ends the journey, which is kept to resume, over a reload too;
-- and the pin hears it is on a route. A tracked quest goes to its own marker, and a flight point learned
-- on the way plans again.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local SCALE = 1000
local WORLD_MAP = 9000
local IRONFORGE, DARNASSUS = 1455, 1457
local CROSSING, DUSKWOOD = 1426, 1431
local EASTERN_KINGDOMS, KALIMDOR = 1415, 1414
local MAPS = {
    [IRONFORGE] = { c = 0, x = -4821.8, y = -1155.4 },
    [DARNASSUS] = { c = 1, x = 9945.0, y = 2490.0 },
    [CROSSING] = { c = 0, x = -5500.0, y = -1500.0 },
    [DUSKWOOD] = { c = 0, x = -10560.0, y = -1170.0 },
}

local frames, timers, printed, tickers = {}, {}, {}, {}
local tracking, handedBack = 0, nil
local pinTracked = false
local QUESTS = { [101] = { 1457, 0.5, 0.5 }, [102] = { 1455, 0.5, 0.5 }, [106] = { CROSSING, 0.5, 0.5 } }
QUESTS[116] = { DARNASSUS, 0.5, 0.5 }
local here = { x = -4821.8, y = -1155.4, c = 0 }
local current, placedAtSet
local combat = false
local runSpeed = 7
local SECRET = {}
local now = 0
local account = {}
local store = {}

local function Fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] then f.scripts.OnEvent(f, event, ...) end
    end
end

local function RunTimers()
    local run = timers
    timers = {}
    for _, fn in ipairs(run) do fn() end
end

local rxpPin = false
local arriveYards = 5
local ns = {
    RestedXPPin = function() return rxpPin end,
    JourneyQuestSpots = {
        [104] = { { IRONFORGE, 50, 50 }, { { DARNASSUS, 50, 50 }, { IRONFORGE, 50, 50 } } },
        [105] = { { DARNASSUS, 50, 50 }, { { IRONFORGE, 50, 50 } } },
        [107] = { false, {}, { { DARNASSUS, 50, 50 } } },
        [108] = { false, {}, { { DARNASSUS, 50, 50 } } },
        [109] = { false, { { DUSKWOOD, 50, 50 } }, { { DARNASSUS, 50, 50 } } },
        [110] = { false, { { IRONFORGE, 50, 50 } }, {},
            { { IRONFORGE, 50, 50, "H" }, { DARNASSUS, 50, 50, "A" } } },
        [111] = { false, { { DUSKWOOD, 50, 50 } }, {}, { { DARNASSUS, 50, 50, "A" } } },
        [112] = { false, {}, {}, { { DARNASSUS, 50, 50, "H" } } },
        [113] = { false, {}, {}, { { IRONFORGE, 50, 50, "A" }, { DARNASSUS, 50, 50, "H" } } },
        [114] = { false, { { DARNASSUS, 50, 50 } } },
        [115] = { false, { { DARNASSUS, 50, 50 } }, {}, { { DUSKWOOD, 50, 50, "H" } } },
        [116] = { false, { { DUSKWOOD, 50, 50 } } },
    },
    L = dofile("Tools/regression/locale_stub.lua").L,
    Print = function(msg) printed[#printed + 1] = msg end,
    WaypointPinOn = function() return true end,
    QoLSettings = { Get = function(key) return key == "waypointArrive" and arriveYards or nil end },
    AccountSettings = function() return account end,
    CharKey = function() return "Glyadin-Forever" end,
    FEATURES = { journeys = { enabled = false, card = true } },
    Apply = function() end,
}
function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end
ns.UI = {
    ModuleSettings = function(_, defaults)
        local S, listeners = {}, {}
        function S.Get(k)
            if store[k] == nil then return defaults[k] end
            return store[k]
        end
        function S.Set(k, v)
            store[k] = v
            for _, fn in ipairs(listeners) do fn(k, v) end
        end
        function S.OnChange(fn) listeners[#listeners + 1] = fn end
        return S
    end,
}

local env = setmetatable({
    NaowhForever = ns,
    CreateFrame = function()
        local f = { events = {}, scripts = {} }
        function f:SetScript(k, fn) self.scripts[k] = fn end
        function f:RegisterEvent(e) self.events[e] = true end
        function f:RegisterUnitEvent(e) self.events[e] = true end
        function f:UnregisterAllEvents() self.events = {} end
        frames[#frames + 1] = f
        return f
    end,
    hooksecurefunc = function(t, k, fn)
        local old = t[k]
        t[k] = function(...) local r = old(...); fn(...); return r end
    end,
    C_Timer = {
        After = function(_, fn) timers[#timers + 1] = fn end,
        NewTicker = function(_, fn)
            local t = { fn = fn }
            function t:Cancel() self.cancelled = true end
            tickers[#tickers + 1] = t
            return t
        end,
    },
    UnitPosition = function()
        if not here then return nil end
        return here.x, here.y, 0, here.c
    end,
    UnitName = function() return "Glyadin" end,
    UnitOnTaxi = function() return false end,
    GetUnitSpeed = function() return 0, runSpeed end,
    GetRealmName = function() return "Forever" end,
    UnitFactionGroup = function() return "Alliance" end,
    GetServerTime = function() return 0 end,
    GetTime = function() return now end,
    InCombatLockdown = function() return combat end,
    issecretvalue = function(v) return v == SECRET end,
    GetBindLocation = function() return "Ironforge" end,
    CreateVector2D = function(x, y) return { x = x, y = y } end,
    Enum = { UIMapType = { Continent = 2, Zone = 3 }, FlightPathState = { Unreachable = 2 } },
    C_Item = { GetItemCount = function() return 0 end },
    C_AddOns = { IsAddOnLoaded = function() return false end, LoadAddOn = function() end,
        DoesAddOnExist = function() return false end, GetAddOnEnableState = function() return 0 end },
    debugprofilestop = function() return 0 end,
    geterrorhandler = function() return error end,
    C_SpellBook = { IsSpellKnown = function() return false end },
    C_Map = {
        GetBestMapForUnit = function() return IRONFORGE end,
        GetMapChildrenInfo = function(continent)
            if continent == KALIMDOR then return { { mapID = DARNASSUS } } end
            return { { mapID = IRONFORGE } }
        end,
        CanSetUserWaypointOnMap = function() return true end,
        SetUserWaypoint = function(point)
            placedAtSet = ns.placedWaypoint
            current = { uiMapID = point.map, position = { x = point.x, y = point.y } }
            Fire("USER_WAYPOINT_UPDATED")
        end,
        ClearUserWaypoint = function()
            current = nil
            Fire("USER_WAYPOINT_UPDATED")
        end,
        GetUserWaypoint = function() return current end,
        GetMapInfo = function(map)
            if map == KALIMDOR or map == EASTERN_KINGDOMS then return { mapID = map, mapType = 2 } end
            return { name = "Somewhere", mapType = 3, parentMapID = map == DARNASSUS and KALIMDOR or EASTERN_KINGDOMS }
        end,
        GetWorldPosFromMapPos = function(map)
            local spot = MAPS[map]
            if not spot then return nil end
            return spot.c, { x = spot.x, y = spot.y }
        end,
        GetMapPosFromWorldPos = function(c, pos)
            return WORLD_MAP + c, { x = pos.x / SCALE, y = pos.y / SCALE }
        end,
    },
    C_SuperTrack = {
        SetSuperTrackedUserWaypoint = function() tracking, pinTracked = 0, true end,
        ClearAllSuperTracked = function() tracking, pinTracked = 0, false end,
        IsSuperTrackingAnything = function() return tracking ~= 0 or pinTracked end,
        GetSuperTrackedQuestID = function() return tracking end,
        SetSuperTrackedQuestID = function(id) tracking = id; handedBack = id end,
    },
    C_QuestLog = {
        GetNextWaypoint = function(id) local q = QUESTS[id]; if q then return q[1], q[2], q[3] end end,
        GetTitleForQuestID = function(id) return "Quest " .. id end,
        IsComplete = function(id) return id == 105 or id == 108 or id == 110 or id == 114 or id == 115 or id == 116 end,
        GetQuestsOnMap = function(map)
            if map == DARNASSUS then return { { questID = 103, x = 0.5, y = 0.5 }, { questID = 106, x = 0.5, y = 0.5 } } end
            return {}
        end,
    },
    CreateFromMixins = function(...)
        local t = {}
        for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do t[k] = v end end
        return t
    end,
    MapCanvasPinMixin = {},
    MapCanvasDataProviderMixin = {},
    UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end },
}, { __index = _G })
env._G = env
env.WorldMapFrame = nil

for _, path in ipairs({ "Core/Waypoint.lua", "NaowhForever_Utilities/Journeys/Journeys.lua", "NaowhForever_Utilities/Journeys/Constants.lua",
        "NaowhForever_Utilities/Journeys/Data/Network.lua", "NaowhForever_Utilities/Journeys/Data/Teleports.lua",
        "NaowhForever_Utilities/Journeys/Planner.lua", "NaowhForever_Utilities/Journeys/World.lua", "NaowhForever_Utilities/Journeys/Walk.lua",
        "NaowhForever_Utilities/Journeys/Guide.lua", "NaowhForever_Utilities/Journeys/Quests.lua", "NaowhForever_Utilities/Journeys/Pins.lua" }) do
    local chunk = assert(loadstring(Read(path), path))
    setfenv(chunk, env)
    chunk()
end
local Jy = ns.Journeys
local function Tick()
    for _, t in ipairs(tickers) do
        if not t.cancelled then t.fn() end
    end
end
local DESTINATION = { "Mathrengyl Bearwalker", DARNASSUS, 50, 50, " (Druid Trainer)" }

local function Title()
    return ns.placedWaypoint and ns.placedWaypoint.title
end

Check(ns.PlaceWaypoint(unpack(DESTINATION)), "placed with Journeys off")
Check(Title() == "Mathrengyl Bearwalker" and not Jy.Guide.Current(), "off: the plain waypoint, no journey")

Jy.Settings.Set("enabled", true)
account.journeyFlights = { ["Glyadin-Forever"] = { [2] = true, [6] = true, [7] = true, [26] = true, [27] = true } }

here = nil
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and not Jy.Guide.Current(), "no position (an instance): the plain waypoint")
here = { x = -4821.8, y = -1155.4, c = 0 }
Check(Jy.World.Player().z == nil, "UnitPosition's placeholder height of 0 is no height at all")

Check(ns.PlaceWaypoint(unpack(DESTINATION)), "placed with Journeys on")
local journey = Jy.Guide.Current()
Check(journey and journey.title == "Mathrengyl Bearwalker", "a journey to the trainer")
Check(placedAtSet and placedAtSet.title == Title(), "the pin is known as ours before the game hears of it")
Check(Title() == "Deeprun Tram to Stormwind", "the waypoint names the first thing to do: " .. tostring(Title()))
local route, at, n, nextTitle = ns.WaypointRoute()
Check(route == "Mathrengyl Bearwalker" and at == 1 and n > 3 and nextTitle, "the pin hears it is on a route")

local tram = journey.plan.legs[1]
here = { x = tram.x, y = tram.y, c = tram.c }
Fire("NAVIGATION_DESTINATION_REACHED", false)
RunTimers()
Check(Title() == "Deeprun Tram to Stormwind" and Jy.Guide.Current().plan.legs[1].mode == "tram",
    "at the tram: ride it, the waypoint now at the far end")

local before = Title()
local ride = Jy.Guide.Current().plan.legs[1]
combat = true
here = { x = ride.x, y = ride.y, c = ride.c }
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(Title() == before and Jy.Guide.Current().waiting, "in combat the plan waits")
combat = false
Fire("PLAYER_REGEN_ENABLED")
RunTimers()
Check(Title() == "Boat to Auberdine" and not Jy.Guide.Current().waiting,
    "and is made again when combat ends, from Stormwind: " .. tostring(Title()))
Check(Jy.Guide.Current().done > 0, "the steps behind you count as done")

env.C_Map.SetUserWaypoint({ map = 1, x = 0.1, y = 0.1 })
Check(not Jy.Guide.Current() and ns.WaypointRoute() == nil, "another waypoint ends the journey")

Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Jy.Guide.Current(), "a new journey")
ns.ClearWaypoint()
Check(not Jy.Guide.Current(), "clearing the waypoint ends it")
local resumable = Jy.Guide.Stopped()
Check(resumable and resumable.title == "Mathrengyl Bearwalker", "and keeps it to resume")
Check(Jy.Guide.Resume() and Jy.Guide.Current() == resumable and not Jy.Guide.Stopped() and current ~= nil,
    "resuming follows it again, the waypoint back up")
env.UnitIsDeadOrGhost = function() return false end
Check(ns.JourneyNavigator().at == 1, "navigator follows the resumed journey")
Fire("PLAYER_DEAD")
Check(not current and not Jy.Guide.Current() and Jy.Guide.Stopped(), "death pauses and releases our pin")
Fire("PLAYER_UNGHOST")
RunTimers()
Check(current and Jy.Guide.Current(), "resurrection restores an uninterrupted journey")
Fire("PLAYER_DEAD")
env.C_Map.SetUserWaypoint({ map = 1, x = 0.23, y = 0.34 })
Fire("PLAYER_ALIVE")
RunTimers()
Check(not Jy.Guide.Current() and current.position.x == 0.23, "a replacement pin wins over recovery")
ns.ClearWaypoint()
Jy.Guide.Forget()
Check(not Jy.Guide.Stopped() and not Jy.Guide.Resume(), "forgotten, there is nothing to resume")
ns.ClearWaypoint()
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and not Jy.Guide.Stopped(), "a new journey forgets the stopped one")
Jy.Settings.Set("enabled", false)
Check(not Jy.Guide.Current() and not Jy.Guide.Stopped(), "turning Journeys off ends it and hides it")
Jy.Settings.Set("enabled", true)
Check(Jy.Guide.Stopped() and Jy.Guide.Stopped().title == "Mathrengyl Bearwalker", "and on again it is back to resume")
Jy.Guide.Forget()

here = { x = 0, y = 0, c = 0 }
ns.PlaceWaypointRoute("Training run", { { "A", IRONFORGE, 50, 50 }, { "B", DARNASSUS, 50, 50 }, { "C", IRONFORGE, 50, 50 } })
ns.WaypointRouteSkip()
Fire("PLAYER_LOGOUT")
local saved = account.journeyStopped["Glyadin-Forever"].journey
Check(saved and saved.title == "Training run" and saved.at == 2 and #saved.stops == 3 and saved.stops[1].spot == nil,
    "logging out saves the journey you are on, as plain data")
Jy.Guide.Cancel(true)
ns.placedWaypoint = nil
Fire("USER_WAYPOINT_UPDATED")
RunTimers()
Check(saved.step and not Jy.Guide.Current() and Jy.Guide.Stopped() == saved,
    "the step's waypoint the game keeps over a reload is not taken for a new map pin")
Fire("PLAYER_ENTERING_WORLD")
Check(Jy.Guide.Current() and Jy.Guide.Current().title == "Training run" and Jy.Guide.Current().at == 2,
    "after the loading screen it carries on by itself from the stop it was on")
Check(account.journeyStopped["Glyadin-Forever"].journey == nil, "no longer kept once it is followed again")
Jy.Guide.Cancel()
Fire("PLAYER_ENTERING_WORLD")
Check(not Jy.Guide.Current() and Jy.Guide.Stopped(), "a journey you stopped yourself waits for the resume button")
Jy.Guide.Forget()

here = { x = 9945.0, y = 2490.0, c = 1 }
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and not Jy.Guide.Current(), "already there: no journey left")

local stops = { { "A", IRONFORGE, 50, 50 }, { "B", DARNASSUS, 50, 50 } }
Check(ns.PlaceWaypointRoute("Training run", stops) and #stops[1] == 4 and stops[1].spot == nil,
    "a route becomes one journey, and its stops are not written to")
Jy.Guide.Cancel()
here = { x = 0, y = 0, c = 0 }
ns.PlaceWaypointRoute("Training run", { { "A", IRONFORGE, 50, 50 }, { "B", DARNASSUS, 50, 50 }, { "C", IRONFORGE, 50, 50 } })
Check(ns.WaypointRouteCanSkip() and ns.WaypointRouteSkip() and Jy.Guide.Current().at == 2,
    "a skip moves the journey on to its next stop")
ns.WaypointRouteSkip()
Check(not ns.WaypointRouteCanSkip() and not ns.WaypointRouteSkip() and Jy.Guide.Current().at == 3,
    "and on its last stop there is nothing to skip to")
Jy.Guide.Cancel()
here = { x = 0, y = 0, c = 0 }
ns.PlaceWaypointRoute("Durotar loop", { { "A", IRONFORGE, 50, 50 }, { "B", DARNASSUS, 50, 50 } }, 15, true)
ns.WaypointRouteSkip()
Check(ns.WaypointRouteCanSkip() and Jy.Guide.Current().at == 2, "a journey that goes round can skip on its last stop")
local last = Jy.Guide.Current().stops[2].spot
here = { x = last.x, y = last.y, c = last.c }
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(Jy.Guide.Current() and Jy.Guide.Current().at == 1, "and reaching its last stop starts it over")
Check(Jy.Guide.Current().done == 0, "counting its steps from the start again")
here = { x = 0, y = 0, c = 0 }
ns.WaypointRouteSkip()
Check(Jy.Guide.Current().at == 2, "skipping goes on round")
ns.WaypointRouteSkip()
Check(Jy.Guide.Current().at == 1 and Jy.Guide.Current().done == 0, "from the last back to the first, counting from the start")
ns.PlaceWaypointRoute("Durotar loop", { { "A", IRONFORGE, 50, 50 }, { "B", DARNASSUS, 50, 50 }, { "C", IRONFORGE, 50, 50 } }, 15, true)
ns.WaypointRouteSkip(2)
Check(Jy.Guide.Current().at == 3, "a skip of two goes past a stop")
Jy.Guide.Current().done = 4
ns.WaypointRouteSkip(2)
Check(Jy.Guide.Current().at == 2 and Jy.Guide.Current().done == 0, "and round the end, counting from the start")
Jy.Guide.Skip({})
Check(Jy.Guide.Current().at == 3, "the button a click passes is one stop")
ns.PlaceWaypointRoute("Durotar loop", { { "A", IRONFORGE, 50, 50 }, { "B", DARNASSUS, 50, 50 } }, 15, true)
combat = true
local loopStart = Jy.Guide.Current().stops[1].spot
here = { x = loopStart.x, y = loopStart.y, c = loopStart.c }
Tick()
Check(Jy.Guide.Current().at == 2 and Title() == "B" and Jy.Guide.Current().waiting and not Jy.Guide.Current().plan,
    "in combat, reaching a stop puts the next one up, the plan waiting: " .. tostring(Title()))
Check(ns.WaypointRoute() == "Durotar loop" and ns.WaypointRouteCanSkip(), "and the card still shows the route, with its skip")
combat = false
Fire("PLAYER_REGEN_ENABLED")
RunTimers()
Check(Jy.Guide.Current().at == 2 and not Jy.Guide.Current().waiting, "and planned once combat ends")
Jy.Guide.Cancel()
here = { x = 0, y = 0, c = 0 }
ns.PlaceWaypointRoute("Durotar loop", { { "A", IRONFORGE, 50, 50 } }, 15, true)
Check(Jy.Guide.Current() and not Jy.Guide.Current().again and not ns.WaypointRouteCanSkip(),
    "a loop of one stop does not go round, so reaching it ends it")

Jy.Guide.Cancel()

-- A route listener hears a journey's stops, not its steps or each new plan.
do
    local heard = {}
    ns.OnWaypointRouteChange(function(name, stop, count)
        heard[#heard + 1] = name and ("%s %d/%d"):format(name, stop, count) or "end"
    end)
    local function Heard()
        local all = table.concat(heard, ", ")
        heard = {}
        return all
    end
    ns.PlaceWaypointRoute("Durotar loop", { { "A", IRONFORGE, 50, 50 }, { "B", DARNASSUS, 50, 50 } }, 15, true)
    Check(Heard() == "Durotar loop 1/2", "a journey starting is heard once")
    Fire("PLAYER_ENTERING_WORLD")
    RunTimers()
    Check(Heard() == "", "planning again is not a change")
    combat = true
    ns.WaypointRouteSkip()
    Check(Heard() == "Durotar loop 2/2", "a skip in combat is heard")
    local far = Jy.Guide.Current().stops[2].spot
    here = { x = far.x, y = far.y, c = far.c }
    Tick()
    Check(Heard() == "Durotar loop 1/2", "so is reaching the last stop, going round")
    combat = false
    Jy.Guide.Cancel()
    Check(Heard() == "end", "and its end")
    Check(Jy.Guide.Resume() and Heard() == "Durotar loop 1/2", "and resuming it")
    Jy.Guide.Cancel()
end
here = { x = -4821.8, y = -1155.4, c = 0 }
tracking = 102
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "a tracked quest close by stays with the game's own arrow")
tracking = 101
Fire("SUPER_TRACKING_CHANGED")
local quest = Jy.Guide.Current()
Check(quest and quest.quest == 101 and quest.title == "Quest 101", "a far tracked quest becomes a journey")
here = { x = 9945.0, y = 2490.0, c = 1 }
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(not Jy.Guide.Current() and handedBack == 101 and tracking == 101, "arriving tracks the quest again")
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "and the quest, now close, does not start another")

Jy.Guide.Cancel()
here = { x = -4821.8, y = -1155.4, c = 0 }
tracking = 103
Fire("SUPER_TRACKING_CHANGED")
local found = Jy.Guide.Current()
Check(found and found.quest == 103 and found.stops[1][2] == DARNASSUS,
    "a quest with no next point is found on its zone map, on another continent")
Jy.Guide.Cancel()
tracking = 106
Fire("SUPER_TRACKING_CHANGED")
local marked = Jy.Guide.Current()
Check(marked and marked.quest == 106 and marked.stops[1][2] == DARNASSUS,
    "a quest the game routes through a zone crossing goes to its own marker, not the crossing")
Jy.Guide.Cancel()

tracking = 101
Fire("SUPER_TRACKING_CHANGED")
Check(Jy.Guide.Current() and Jy.Guide.Current().quest == 101, "a far quest's journey again")
ns.ClearWaypoint()
Check(not Jy.Guide.Current(), "clearing the waypoint ends it")
tracking = 101
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "and the game tracking that quest again does not bring it back")
Check(Jy.Guide.Resume() and Jy.Guide.Current().quest == 101 and not Jy.Guide.Dismissed(),
    "resuming it brings the quest's journey back")
Jy.Guide.Cancel()
tracking = 103
Fire("SUPER_TRACKING_CHANGED")
Check(Jy.Guide.Current() and Jy.Guide.Current().quest == 103, "tracking another quest starts its journey")
Jy.Guide.Cancel()

here = { x = 9945.0, y = 2490.0, c = 1 }
tracking = 104
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "a quest the game has no point for goes to its nearest camp, here")
here = { x = -4821.8, y = -1155.4, c = 0 }
tracking = 105
Fire("SUPER_TRACKING_CHANGED")
local done = Jy.Guide.Current()
Check(done and done.quest == 105 and done.stops[1][2] == DARNASSUS, "a finished quest goes to its turn-in")
Jy.Guide.Cancel()

tracking = 107
Fire("SUPER_TRACKING_CHANGED")
local dungeon = Jy.Guide.Current()
Check(dungeon and dungeon.stops[1][2] == DARNASSUS, "an unmapped dungeon quest uses its recorded entrance")
Jy.Guide.Cancel()
tracking = 108
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "a completed quest never uses an entrance as its turn-in")
tracking = 109
Fire("SUPER_TRACKING_CHANGED")
local objective = Jy.Guide.Current()
Check(objective and objective.stops[1][2] == DUSKWOOD, "an exact objective takes priority over entrance guidance")
Jy.Guide.Cancel()

tracking = 110
Fire("SUPER_TRACKING_CHANGED")
local alternative = Jy.Guide.Current()
Check(alternative and alternative.stops[1][2] == DARNASSUS,
    "a completed quest chooses its faction's turn-in over the closer enemy and objective")
Jy.Guide.Cancel()
tracking = 111
Fire("SUPER_TRACKING_CHANGED")
local unfinished = Jy.Guide.Current()
Check(unfinished and unfinished.stops[1][2] == DUSKWOOD, "an unfinished quest follows its objective before alternative turn-ins")
Jy.Guide.Cancel()
tracking = 112
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "an alternative for the opposite faction never becomes a destination")
env.UnitFactionGroup = function() return "Horde" end
tracking = 113
Fire("SUPER_TRACKING_CHANGED")
local horde = Jy.Guide.Current()
Check(horde and horde.stops[1][2] == DARNASSUS, "Horde chooses its own alternative turn-in")
Jy.Guide.Cancel()
env.UnitFactionGroup = function() return "Alliance" end

tracking = 114
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "a completed quest without a turn-in never returns to its objective or vendor")
tracking = 115
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "a completed quest with only an enemy turn-in never falls back to its objective")
tracking = 116
Fire("SUPER_TRACKING_CHANGED")
local liveEnd = Jy.Guide.Current()
Check(liveEnd and liveEnd.stops[1][2] == DARNASSUS, "a completed quest still uses the game's waypoint when its static turn-in is unknown")
Jy.Guide.Cancel()

-- A pin you put on the map yourself becomes a journey; our own pins do not start another.
Jy.Guide.Cancel()
here = { x = -4821.8, y = -1155.4, c = 0 }
env.C_Map.SetUserWaypoint({ map = DARNASSUS, x = 0.5, y = 0.5 })
RunTimers()
Check(Jy.Guide.Current() and Jy.Guide.Current().title == "Map Pin", "a pin set on the map starts a journey to it")
local pinJourney = Jy.Guide.Current()
RunTimers()
Check(Jy.Guide.Current() == pinJourney, "and the pin the journey puts up does not start another")
Jy.Settings.Set("mapPins", false)
Jy.Guide.Cancel()
env.C_Map.SetUserWaypoint({ map = DARNASSUS, x = 0.5, y = 0.5 })
RunTimers()
Check(not Jy.Guide.Current(), "with Journeys to Map Pins off, a pin is left alone")
Jy.Settings.Set("mapPins", true)
env.C_Map.ClearUserWaypoint()
RunTimers()
rxpPin = true
env.C_Map.SetUserWaypoint({ map = DARNASSUS, x = 0.5, y = 0.5 })
RunTimers()
Check(not Jy.Guide.Current(), "a pin RestedXP's guide puts down is not a journey")
rxpPin = false
env.C_Map.ClearUserWaypoint()

-- Removing the pin yourself ends its journey; the game clearing it as you arrive does not.
local function PinJourney()
    now = now + 1
    env.C_Map.SetUserWaypoint({ map = DARNASSUS, x = 0.5, y = 0.5 })
    RunTimers()
    now = now + 1
    return Jy.Guide.Current() ~= nil and current ~= nil
end
Check(PinJourney(), "a pin journey for the removal test")
env.C_Map.ClearUserWaypoint()
RunTimers()
Check(not Jy.Guide.Current() and current == nil, "removing its pin ends it, and the pin stays gone")
Check(PinJourney(), "a pin journey for the arrival test")
Fire("NAVIGATION_DESTINATION_REACHED", true)
env.C_Map.ClearUserWaypoint()
RunTimers()
RunTimers()
Check(Jy.Guide.Current() and current ~= nil, "a pin cleared as the game arrives: the journey goes on")
Jy.Guide.Cancel()
Check(PinJourney(), "a pin journey for the arrival heard after the clear")
env.C_Map.ClearUserWaypoint()
Fire("NAVIGATION_DESTINATION_REACHED", false)
RunTimers()
RunTimers()
Check(Jy.Guide.Current() ~= nil, "the arrival heard after the clear, in the same frame, still counts")
Jy.Guide.Cancel()
Check(PinJourney(), "a pin journey for the tram test")
here = { x = 20, y = 30, c = 369 }
env.C_Map.ClearUserWaypoint()
RunTimers()
Check(Jy.Guide.Current() ~= nil, "a pin cleared off the continents leaves the journey to hold")
Jy.Guide.Cancel()
env.C_Map.ClearUserWaypoint()
here = { x = -4821.8, y = -1155.4, c = 0 }

-- Inside the tram (an instance, outside the continents) the journey holds, and picks up on the way out.
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Jy.Guide.Current(), "a journey for the tram test")
local legs = #Jy.Guide.Current().plan.legs
here = { x = 20, y = 30, c = 369 }
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(Jy.Guide.Current() and #Jy.Guide.Current().plan.legs == legs and Jy.Guide.Current().waiting,
    "in an instance the journey is kept, not given up")
Tick()
Check(Jy.Guide.Current() and Jy.Guide.Current().waiting, "and the ticker leaves it alone")
here = { x = -8346.5, y = 514.0, c = 0 }
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(Jy.Guide.Current() and not Jy.Guide.Current().waiting, "out of the instance it plans again")

-- The ticker plans again as you move, and a plain waypoint is cleared on arrival.
local planned = Jy.Guide.Current().plan
for _ = 1, 3 do Tick() end
Check(Jy.Guide.Current().plan == planned, "standing still, it is not planned again")
here = { x = here.x + 20, y = here.y, c = here.c }
for _ = 1, 3 do Tick() end
Check(Jy.Guide.Current().plan ~= planned, "every few seconds on the move it is planned again from where you stand")
local onFoot = Jy.Guide.Current().plan
runSpeed = 14
Tick()
local mounted = Jy.Guide.Current().plan
Check(mounted ~= onFoot and mounted.speed == 14 and mounted.seconds < onFoot.seconds,
    "mounting up, standing still, plans again at the faster speed: " .. onFoot.seconds .. " to " .. mounted.seconds)
runSpeed = 7
Tick()
Check(Jy.Guide.Current().plan.speed == 7 and Jy.Guide.Current().plan.seconds > mounted.seconds,
    "and getting down plans again at running speed")
runSpeed = 14
Tick()
runSpeed = SECRET
Tick()
Check(Jy.Guide.Current().plan.speed == 7, "a secret run speed in combat plans at running speed, with no error")
runSpeed = 7
Tick()
local kept = Jy.Guide.Current().plan
local realPlan = Jy.Planner.Plan
Jy.Planner.Plan = function() return nil end
here = { x = here.x + 20, y = here.y, c = here.c }
for _ = 1, 3 do Tick() end
Jy.Planner.Plan = realPlan
Check(Jy.Guide.Current() and Jy.Guide.Current().plan == kept, "a plan that finds no way keeps the journey and its last plan")
Jy.Guide.Cancel()
here = { x = -4821.8, y = -1155.4, c = 0 }
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Jy.Guide.Current() and current, "a journey with its pin up")
here = { x = 9945.0, y = 2490.0, c = 1 }
Tick()
Check(not Jy.Guide.Current() and current == nil, "arriving, found by the ticker, ends it and clears the pin")
arriveYards = 100
here = { x = -4821.8, y = -1155.4, c = 0 }
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Jy.Guide.Current(), "a journey with an Arrival Distance of 100 yards")
here = { x = 9945.0 + 60, y = 2490.0, c = 1 }
Tick()
Check(not Jy.Guide.Current() and current == nil, "60 yards out counts as there: the journey ends and the pin clears")
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Jy.Guide.Current(), "a journey put down 60 yards from its spot")
Tick()
Check(Jy.Guide.Current() and current, "is not over before it starts")
here = { x = 9945.0 + 101, y = 2490.0, c = 1 }
Tick()
here = { x = 9945.0 + 60, y = 2490.0, c = 1 }
Tick()
Check(Jy.Guide.Current() and current, "a step past 100 yards, within the 2 yard margin, is not far enough to count")
here = { x = 9945.0 + 10, y = 2490.0, c = 1 }
Tick()
Check(not Jy.Guide.Current() and current == nil, "and ends once you are on top of it")
ns.WaypointPinOn = function() return false end
here = { x = -4821.8, y = -1155.4, c = 0 }
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Jy.Guide.Current(), "with the Waypoint Pin off")
here = { x = 9945.0 + 60, y = 2490.0, c = 1 }
Tick()
Check(Jy.Guide.Current() ~= nil, "its Arrival Distance does not apply")
Jy.Guide.Cancel()
ns.WaypointPinOn = function() return true end
arriveYards = 5
here = { x = -4821.8, y = -1155.4, c = 0 }
Tick()

Jy.Settings.Set("quests", false)
here = { x = -4821.8, y = -1155.4, c = 0 }
Fire("SUPER_TRACKING_CHANGED")
Check(not Jy.Guide.Current(), "with Journeys to Tracked Quests off, tracking a quest is left alone")

local function Driver()
    for _, f in ipairs(frames) do
        if f.scripts.OnUpdate then return f end
    end
end
local realFrom, slow = Jy.Walk.From, true
Jy.Walk.From = function()
    if slow then coroutine.yield() end
    return nil
end
Jy.Settings.Set("quests", true)
here = { x = -4821.8, y = -1155.4, c = 0 }
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Jy.Guide.Current(), "a journey whose search takes frames")
Check(Driver() ~= nil and not Jy.Guide.Current().plan, "its search runs from an update, and has no plan yet")
slow = false
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(Jy.Guide.Current().plan ~= nil and Driver() == nil, "a replan that finishes at once leaves the slow one's update gone")
Jy.Guide.Cancel()
slow = true
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Driver() ~= nil, "a slow search again")
Jy.Guide.Cancel()
Check(Driver() == nil, "cancelling the journey stops its search")
slow = false

ns.placedWaypoint = nil
combat = true
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and ns.placedWaypoint and ns.placedWaypoint.title == "Mathrengyl Bearwalker"
    and Jy.Guide.Current().waiting, "a click in combat puts the plain waypoint up at once")
combat = false
Fire("PLAYER_REGEN_ENABLED")
RunTimers()
Check(Jy.Guide.Current().plan ~= nil and ns.placedWaypoint.title ~= "Mathrengyl Bearwalker",
    "and the journey takes over when combat ends")
Jy.Guide.Cancel()

here = { x = -8832.8, y = 478.6, c = 0 }
local two = { { "Ironforge", IRONFORGE, 50, 50 }, { "Darnassus", DARNASSUS, 50, 50 } }
Check(ns.PlaceWaypointRoute("Training run", two), "a two-stop route")
local first = #Jy.Guide.Current().plan.legs
Check(Jy.Guide.Current().done == 0, "no step done yet")
here = { x = -4821.8, y = -1155.4, c = 0 }
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(Jy.Guide.Current().at == 2 and Jy.Guide.Current().done == first,
    "reaching the first stop counts all its steps, whatever the next plan's length: " .. Jy.Guide.Current().done)
Jy.Guide.Cancel()

env.C_Map.CanSetUserWaypointOnMap = function() return false end
here = { x = -4821.8, y = -1155.4, c = 0 }
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and not Jy.Guide.Current(),
    "a journey whose steps no map takes a waypoint for ends, and says so")
env.C_Map.CanSetUserWaypointOnMap = function() return true end
Jy.Walk.From = realFrom

local realPath, realCost = Jy.Walk.Path, Jy.Walk.Cost
local WALK_START_X, WALK_START_Y = -4821.8, -1155.4
local WALK_MID_X, WALK_MID_Y = WALK_START_X - 30, WALK_START_Y
local WALK_END_X, WALK_END_Y = WALK_START_X - 60, WALK_START_Y
local reachesFor = {}
Jy.Walk.From = function(spot)
    local key = spot.x .. "," .. spot.y
    reachesFor[key] = (reachesFor[key] or 0) + 1
    return { c = spot.c, x = spot.x, y = spot.y }
end
Jy.Walk.Path = function(a, b) return { a.x, a.y, WALK_MID_X, WALK_MID_Y, b.x, b.y } end
Jy.Walk.Cost = function(_, a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return nil end
    local dx, dy = a.x - b.x, a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end
MAPS[IRONFORGE] = { c = 0, x = WALK_END_X, y = WALK_END_Y }
here = { x = WALK_START_X, y = WALK_START_Y, c = 0 }
Check(ns.PlaceWaypoint("Nearby Spot", IRONFORGE, 50, 50), "a short walk-only journey")
Check(Jy.Guide.Current() ~= nil, "it starts a journey")
Check(current and math.abs(current.position.x - WALK_END_X / SCALE) < 1e-6, "the waypoint goes where the walk ends, not on its bends")
here = { x = WALK_MID_X, y = WALK_MID_Y, c = 0 }
Fire("NAVIGATION_DESTINATION_REACHED", false)
RunTimers()
Check(Jy.Guide.Current() ~= nil, "not there yet, at the walk's middle corner")
Check(reachesFor[WALK_END_X .. "," .. WALK_END_Y] == 1 and reachesFor[WALK_MID_X .. "," .. WALK_MID_Y] == 1,
    "planning again walks out from where you stand, keeping the journey's own reach for where it ends")
here = { x = WALK_END_X, y = WALK_END_Y, c = 0 }
Fire("NAVIGATION_DESTINATION_REACHED", false)
RunTimers()
Check(not Jy.Guide.Current(), "arriving at the walk's last corner ends the journey")
Check(current == nil, "and clears the game's waypoint, instead of leaving the pin where you now stand")
Jy.Settings.Set("stepEnds", false)
here = { x = WALK_START_X, y = WALK_START_Y, c = 0 }
Check(ns.PlaceWaypoint("Nearby Spot", IRONFORGE, 50, 50) and current and math.abs(current.position.x - WALK_MID_X / SCALE) < 1e-6,
    "with Waypoint Only Where Steps End off, it goes on each bend")
Jy.Guide.Cancel()
Jy.Settings.Set("stepEnds", true)

local island = { c = 0, x = WALK_END_X, y = WALK_END_Y }
local walkCost = Jy.Walk.Cost
Jy.Walk.Cost = function(map, a, b)
    if type(b) == "table" and b.x == island.x and b.y == island.y then return false end
    return walkCost(map, a, b)
end
here = { x = WALK_START_X, y = WALK_START_Y, c = 0 }
local ridgePrinted = #printed
Check(ns.PlaceWaypoint("Ridge Herb", IRONFORGE, 50, 50) and Jy.Guide.Current() and Jy.Guide.Current().plan
    and #printed == ridgePrinted, "a spot on ground the walking maps join to nothing is walked to straight, not left")
Jy.Guide.Cancel()
Jy.Walk.Cost = walkCost

here = { x = -8835.6, y = 489.3, c = 0 }
local flights = account.journeyFlights["Glyadin-Forever"]
account.journeyFlights["Glyadin-Forever"] = {}
local hintBefore = #printed
Check(ns.SetGuideWaypoint("Far Spot", IRONFORGE, 50, 50, { guide = true, title = "Far Spot" }) and Jy.Guide.Current()
    and #printed == hintBefore, "a guide journey never prints the flight point hint")
ns.ClearGuideWaypoint()
Check(ns.PlaceWaypoint("Far Spot", IRONFORGE, 50, 50), "a journey by the tram")
Check(printed[#printed] and printed[#printed]:find("flight points", 1, true), "with no flight points known, it says how to learn them")
local tramLegs = Jy.Guide.Current().plan.legs
Check(tramLegs[2].mode == "tram" and tramLegs[3].mode == "walk" and tramLegs[3].corners, "the walk after the tram has its own path")
local points = Jy.Guide.Points()
Check(points[#points].walk and points[#points - 1].x == WALK_MID_X, "the route draws that walk's bends")
local rides = 0
for _, p in ipairs(points) do
    if p.mode == "tram" then rides = rides + 1 end
end
Check(rides == 1, "and the tram as a ride")
Jy.Guide.Cancel()
account.journeyFlights["Glyadin-Forever"] = flights

local function OverLink(onLink, toLink)
    return function()
        local steps = {
            { mode = "walk", seconds = toLink or 5, kind = "link", key = "l9.1", name = "Road", c = 0, x = WALK_MID_X, y = WALK_MID_Y },
            { mode = "walk", seconds = 5, straight = true, kind = "link", key = "l9.2", name = "Floor", c = 0, x = WALK_MID_X,
                y = WALK_MID_Y - 20 },
            { mode = "walk", seconds = 10, kind = "goal", key = "goal", name = "Nearby Spot", c = 0, x = WALK_END_X, y = WALK_END_Y },
        }
        if onLink then table.remove(steps, 1) end
        return { seconds = 20, legs = steps }
    end
end
MAPS[IRONFORGE] = { c = 0, x = WALK_END_X, y = WALK_END_Y }
here = { x = WALK_START_X, y = WALK_START_Y, c = 0 }
Jy.Planner.Plan = OverLink(false)
Check(ns.PlaceWaypoint("Nearby Spot", IRONFORGE, 50, 50), "a journey over a Walk link")
local linkPlan = Jy.Guide.Current().plan
Check(linkPlan.corners and not linkPlan.legs[2].corners and linkPlan.legs[3].corners,
    "the walk across a Walk link is drawn straight, the walks either side of it on their paths")
Jy.Guide.Cancel()
Jy.Planner.Plan = OverLink(true)
Check(ns.PlaceWaypoint("Nearby Spot", IRONFORGE, 50, 50) and not Jy.Guide.Current().plan.corners,
    "and starting on the link, the first walk is drawn straight too")
Jy.Guide.Cancel()
Jy.Planner.Plan = OverLink(false, 1)
Check(ns.PlaceWaypoint("Nearby Spot", IRONFORGE, 50, 50) and current
    and math.abs(current.position.y - (WALK_MID_Y - 20) / SCALE) < 1e-6,
    "a step from the link's top, as on its ramp, puts the waypoint on its foot, not back at the top")
Jy.Guide.Cancel()
Jy.Planner.Plan = realPlan
Jy.Walk.Path, Jy.Walk.Cost = realPath, realCost

Check(Jy.Guide.LegText({ mode = "lift", name = "The Rise" }) == "Lift to The Rise", "a lift step reads as one")

-- On the boat the plan holds: out on the water it is not made again, and reaching the far dock makes it again.
Jy.Walk.From = realFrom
here = { x = -8654.5, y = 1344.4, c = 0 }
Check(ns.PlaceWaypoint(unpack(DESTINATION)) and Title() == "Boat to Auberdine" and Jy.Guide.Current().ride,
    "at the Stormwind dock the boat is the next thing to do: " .. tostring(Title()))
local aboard = Jy.Guide.Current().plan
local realAshore = Jy.Walk.Ashore
Jy.Walk.Ashore = function() return false end
here = { x = -8700.0, y = 1700.0, c = 0 }
for _ = 1, 3 do Tick() end
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(Jy.Guide.Current().plan == aboard and Title() == "Boat to Auberdine", "out on the water the boat stays the plan")
here = { x = 6548.3, y = 942.2, c = 1 }
Fire("NAVIGATION_DESTINATION_REACHED", false)
RunTimers()
Check(Jy.Guide.Current().plan ~= aboard and not Jy.Guide.Current().ride, "reaching the far dock plans again: " .. tostring(Title()))
Jy.Walk.Ashore = realAshore
Jy.Guide.Cancel()

-- A flight point learned at a flight master plans the journey again, and a flight is drawn through its stops.
local MENETHIL, DARKSHIRE_FLIGHT = { c = 0, x = -3793.4, y = -782.4 }, 12
local nodes = {}
env.GetTaxiMapID = function() return EASTERN_KINGDOMS end
env.C_TaxiMap = { GetAllTaxiNodes = function() return nodes end }
here = { x = MENETHIL.x, y = MENETHIL.y, c = MENETHIL.c }
Check(ns.PlaceWaypoint("Darkshire", DUSKWOOD, 50, 50) and Jy.Guide.Current(), "a journey to Duskwood")
local unlearned = Jy.Guide.Current().plan
Check(unlearned.legs[#unlearned.legs - 1].name ~= "Darkshire, Duskwood", "with Darkshire's flight point unknown, it does not fly there")
nodes = { { nodeID = 6, state = 1 } }
Fire("TAXIMAP_OPENED")
RunTimers()
Fire("TAXIMAP_CLOSED")
Check(Jy.Guide.Current().plan == unlearned, "a flight master's map with nothing new leaves the plan alone")
nodes = { { nodeID = DARKSHIRE_FLIGHT, state = 1 } }
Fire("TAXIMAP_OPENED")
RunTimers()
Fire("TAXIMAP_CLOSED")
local learnedPlan = Jy.Guide.Current().plan
local flight = learnedPlan.legs[1]
Check(learnedPlan ~= unlearned and flight.mode == "fly" and flight.name == "Darkshire, Duskwood",
    "learning Darkshire's flight point plans again, flying there")
local stopsAt = {}
for _, p in ipairs(Jy.Guide.Points()) do
    if p.mode == "fly" then stopsAt[#stopsAt + 1] = p.x end
end
Check(#stopsAt == 3 and stopsAt[1] == ns.JourneyNetwork.flights[6][3] and stopsAt[2] == ns.JourneyNetwork.flights[2][3],
    "and the flight is drawn through Ironforge and Stormwind, where it stops: " .. #stopsAt)
Jy.Guide.Cancel()
account.journeyFlights["Glyadin-Forever"][DARKSHIRE_FLIGHT] = nil

-- A guide destination is a journey too, and every step it shows carries the guide's details.
here = { x = -4821.8, y = -1155.4, c = 0 }
local guide = { guide = true, quest = 7, objectives = "0/10 Bandits", title = "Mathrengyl Bearwalker" }
tracking = 101
Fire("SUPER_TRACKING_CHANGED")
ns.ClearWaypoint()
Check(Jy.Guide.Dismissed() == 101, "a quest journey dismissed before the guide takes over")
Check(ns.SetGuideWaypoint("Mathrengyl Bearwalker", DARNASSUS, 50, 50, guide), "a guide destination is placed")
local guided = Jy.Guide.Current()
Check(guided and guided.details == guide and Title() == "Deeprun Tram to Stormwind",
    "with Journeys on, the guide destination becomes a journey: " .. tostring(Title()))
Check(ns.placedWaypoint.details == guide and ns.GuideWaypointIsCurrent(), "its first step is the guide's waypoint")
ns.ClearGuideWaypoint()
Check(not Jy.Guide.Current() and current == nil, "clearing the guide waypoint ends its journey")
Fire("SUPER_TRACKING_CHANGED")
Check(Jy.Guide.Dismissed() == 101 and not Jy.Guide.Current(), "and the dismissed quest stays dismissed")
tracking = 0
Check(ns.SetGuideWaypoint("Mathrengyl Bearwalker", DARNASSUS, 50, 50, guide) and Jy.Guide.Current(), "a guide journey again")
ns.ClearGuideWaypoint({ guide = true, title = "Another guide's" })
Check(Jy.Guide.Current() and Jy.Guide.Current().details == guide, "another guide feed's clear leaves this journey alone")
current = nil
ns.ClearGuideWaypoint()
Check(not Jy.Guide.Current(), "a guide journey with nothing placed yet still ends when the guide lets go")
Check(ns.SetGuideWaypoint("Mathrengyl Bearwalker", DARNASSUS, 50, 50, guide) and Jy.Guide.Current(), "and again")
here = { x = 9945.0, y = 2490.0, c = 1 }
Fire("PLAYER_ENTERING_WORLD")
RunTimers()
Check(not Jy.Guide.Current() and current and current.uiMapID == DARNASSUS and ns.placedWaypoint.details == guide
    and ns.GuideWaypointIsCurrent(), "arriving keeps the guide destination up until the guide moves on")
here = { x = -4821.8, y = -1155.4, c = 0 }
ns.ClearGuideWaypoint()
local printedBefore = #printed
Jy.Planner.Plan = function() return nil end
Check(ns.SetGuideWaypoint("Mathrengyl Bearwalker", DARNASSUS, 50, 50, guide) and not Jy.Guide.Current()
    and ns.placedWaypoint.details == guide and ns.placedWaypoint.x == 50, "no way found: the plain guide waypoint")
Check(#printed == printedBefore, "and the guide feed says nothing in chat about it")
ns.ClearGuideWaypoint({ guide = true, title = "Another guide's" })
Check(current and ns.placedWaypoint.details == guide, "another guide feed's clear leaves this destination alone")
ns.ClearGuideWaypoint(guide)
Check(current == nil, "its own feed's clear takes it")
Jy.Planner.Plan = realPlan
ns.ClearGuideWaypoint()

local onHide = {}
-- Follow RestedXP over a journey: a quest you click wins until you clear it, and so does your corpse.
do
    local QUEST, WAYPOINT, CORPSE = 0, 1, 2
    local corpse, dead = false, false
    local qol = { enabled = true, waypoints = true, waypointRestedXP = true, waypointArrive = arriveYards }
    env.C_Map.HasUserWaypoint = function() return current ~= nil end
    env.C_SuperTrack.GetHighestPrioritySuperTrackingType = function()
        if corpse then return CORPSE end
        if tracking ~= 0 then return QUEST end
        if current then return WAYPOINT end
    end
    env.UnitIsDeadOrGhost = function() return dead end
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    local realQoL, realPin, realDead = ns.QoLSettings, ns.RestedXPPin, env.UnitIsDeadOrGhost
    ns.QoLSettings = { Get = function(k) return qol[k] end, Set = function(k, v) qol[k] = v end }
    local OWN, OTHER, NEAR = 107, 103, 102
    local step = { active = true, elements = { { questId = OWN } } }
    local element = { zone = DARNASSUS, x = 50, y = 50, title = "Guide stop", step = step }
    local arrow = { element = element }
    local rxp = { currentGuide = {}, arrowFrame = arrow, activeWaypoints = { element }, RXPFrame = { activeSteps = { step } },
        settings = { profile = { showEnabled = true } }, UpdateMap = function() end, UpdateGotoSteps = function() end,
        SetStep = function(id) tracking, pinTracked = id, false end }
    env.RXP = rxp
    ns.ClearWaypoint()
    Jy.Guide.Forget()
    Jy.Settings.Set("enabled", true)
    combat, tracking, here = false, 0, { x = -4821.8, y = -1155.4, c = 0 }
    local feed = assert(loadstring(Read("Core/Integrations/RestedXP/Waypoint.lua"), "Core/Integrations/RestedXP/Waypoint.lua"))
    setfenv(feed, env)
    feed()
    ns.Apply()
    local function Following()
        local j = Jy.Guide.Current()
        return j ~= nil and j.details ~= nil and j.title == "Guide stop"
    end
    local function Track(id)
        tracking, pinTracked = id, false
        Fire("SUPER_TRACKING_CHANGED")
    end
    Check(Following(), "RestedXP's destination is a journey")
    Track(OWN)
    Check(Following(), "RestedXP tracking its own step's quest leaves the guide's route alone")
    Track(OTHER)
    Check(Jy.Guide.Current() and Jy.Guide.Current().quest == OTHER, "a quest you click takes over from the guide")
    rxp.UpdateGotoSteps()
    Check(Jy.Guide.Current().quest == OTHER, "and the guide's next refresh leaves it")
    ns.ClearWaypoint()
    Check(not Jy.Guide.Current(), "cleared, its journey ends")
    rxp.UpdateGotoSteps()
    Check(Following(), "and the guide's route is back")
    Track(NEAR)
    Check(not Jy.Guide.Current() and current == nil and tracking == NEAR, "a clicked quest close by gets the game's own arrow")
    rxp.UpdateGotoSteps()
    Check(not Jy.Guide.Current(), "while it is tracked")
    Track(0)
    rxp.UpdateGotoSteps()
    Check(Following(), "and untracking it brings the guide back")

    -- RestedXP tracks its step's quest again as it reloads a step, and moves its arrow inside one.
    local function Retrack(id)
        Fire("SUPER_TRACKING_CHANGED")
        rxp.SetStep(id)
        Fire("SUPER_TRACKING_CHANGED")
    end
    Retrack(OWN)
    Check(Following() and tracking == 0 and pinTracked, "RestedXP reloading its step leaves the arrow on the guide's pin")
    Track(OTHER)
    Retrack(OWN)
    rxp.UpdateGotoSteps()
    Check(Jy.Guide.Current().quest == OTHER and tracking == 0 and pinTracked, "nor does it take the way from a quest you clicked")
    element.x = 52
    rxp.UpdateGotoSteps()
    Check(Jy.Guide.Current().quest == OTHER, "nor does the step's next point")
    ns.ClearWaypoint()
    rxp.UpdateGotoSteps()
    Check(Following(), "cleared, the guide goes on from there")
    Track(NEAR)
    Retrack(OWN)
    element.x = 50
    rxp.UpdateGotoSteps()
    Check(not Jy.Guide.Current() and tracking == NEAR, "a clicked quest close by keeps the game's arrow through both")
    local nextStep = { active = true, elements = { { questId = OWN } } }
    element.step, rxp.RXPFrame.activeSteps[1] = nextStep, nextStep
    rxp.UpdateGotoSteps()
    Check(Following(), "the guide's next step takes over")
    Track(OWN)
    Check(Following() and tracking == OWN, "the guide's own quest, clicked, leaves its route alone")
    Track(0)
    Check(Following() and pinTracked, "and unselected gives the arrow back to the guide's pin")
    rxp.activeWaypoints = {}
    rxp.UpdateGotoSteps()
    Check(not Jy.Guide.Current(), "a step without a place has no route")
    Retrack(OTHER)
    Check(not Jy.Guide.Current() or Jy.Guide.Current().quest == OTHER, "a quest not the step's is not taken for the guide's")
    ns.ClearWaypoint()
    QUESTS[OWN] = QUESTS[OWN] or QUESTS[OTHER]
    Retrack(OWN)
    Check(Jy.Guide.Current() and Jy.Guide.Current().quest == OWN, "its quest gets a journey instead")
    nextStep.track = tostring(OTHER)
    Retrack(OTHER)
    Check(Jy.Guide.Current().quest == OTHER, "which the guide's next quest replaces")
    nextStep.track = nil
    ns.ClearWaypoint()
    rxp.activeWaypoints = { element }
    rxp.UpdateGotoSteps()
    Check(Following(), "and with a place again the guide has its route")
    Jy.Guide.Undismiss()
    local guideDetails = Jy.Guide.Details()
    guideDetails.ownsQuest = nil
    Track(OTHER)
    Check(Following(), "a guide that cannot tell its own quests apart keeps its route")
    guideDetails.ownsQuest = function() return false end
    tracking = 0

    -- With the world map open the game's waypoint waits for it to close, so the quest stays selected until then.
    local mapOpen = true
    local canvas = { GetMapID = function() return DARNASSUS end, RemoveAllPinsByTemplate = function() end }
    local realShared = ns.Shared
    ns.Shared = { OpenMap = { On = function() return true end, Spot = function() end } }
    env.MapCanvasDataProviderMixin.GetMap = function() return canvas end
    env.WorldMapFrame = { IsVisible = function() return mapOpen end, AddDataProvider = function() end,
        HookScript = function(_, _, fn) onHide[#onHide + 1] = fn end }
    local function CloseMap()
        mapOpen = false
        for _, fn in ipairs(onHide) do fn() end
        RunTimers()
        Fire("SUPER_TRACKING_CHANGED")
    end
    Track(OTHER)
    Check(Jy.Guide.Current().quest == OTHER and tracking == OTHER, "map open: the quest you click has its journey")
    Track(0)
    Check(not Jy.Guide.Current() and not Jy.Guide.Dismissed(), "unselected on the map, the journey ends")
    CloseMap()
    rxp.UpdateGotoSteps()
    Check(Following() and pinTracked, "and with the map closed the guide's route is back")
    mapOpen = true
    Track(OWN)
    Track(0)
    CloseMap()
    Check(Following() and pinTracked, "so is the arrow on its pin after its own quest was selected and unselected")
    mapOpen = true
    Track(OTHER)
    Track(0)
    Track(NEAR)
    CloseMap()
    rxp.UpdateGotoSteps()
    Check(not Jy.Guide.Current() and current == nil and tracking == NEAR, "a quest close by picked after it outlives the map closing")
    Track(0)
    rxp.UpdateGotoSteps()
    mapOpen = true
    Track(OTHER)
    Check(Jy.Guide.Current().quest == OTHER, "selected again, it is the quest's once more")
    CloseMap()
    Check(Jy.Guide.Current().quest == OTHER and tracking == 0 and pinTracked,
        "closing the map puts the journey's waypoint up, which is not letting the quest go")
    pinTracked = false
    Fire("SUPER_TRACKING_CHANGED")
    Check(Jy.Guide.Current().quest == OTHER, "nor is the waypoint losing the game's arrow on the way")
    mapOpen = true
    Track(OTHER)
    Fire("NAVIGATION_DESTINATION_REACHED", true)
    Track(0)
    Check(Jy.Guide.Current() and Jy.Guide.Current().quest == OTHER, "nor the game untracking it as it is reached")
    Track(OTHER)
    tracking, pinTracked = 0, true
    Fire("SUPER_TRACKING_CHANGED")
    Check(Jy.Guide.Current().quest == OTHER, "nor something else tracked in its place")
    Track(OTHER)
    combat = true
    Track(0)
    combat = false
    Check(not Jy.Guide.Current(), "unselecting it in combat ends it too")
    CloseMap()
    env.WorldMapFrame, ns.Shared = nil, realShared
    rxp.UpdateGotoSteps()
    Check(Following(), "the guide once more")

    dead = true
    Fire("PLAYER_DEAD")
    rxp.UpdateGotoSteps()
    Check(current == nil and not Jy.Guide.Current(), "dead: the guide's pin and route make way for the corpse")
    corpse, arrow.element = true, { title = "Corpse", generated = 1 }
    Fire("PLAYER_ALIVE")
    RunTimers()
    rxp.UpdateGotoSteps()
    Check(current == nil and not Jy.Guide.Current(), "and stay away as a ghost")
    Retrack(OWN)
    Check(current == nil and not Jy.Guide.Current(), "even as RestedXP loads a step")
    dead, corpse, arrow.element = false, false, element
    Fire("PLAYER_UNGHOST")
    rxp.UpdateGotoSteps()
    RunTimers()
    Check(Following() and current ~= nil, "alive again, the guide's route is back")

    Track(OTHER)
    dead = true
    Fire("PLAYER_DEAD")
    rxp.UpdateGotoSteps()
    Check(current == nil and not Jy.Guide.Current(), "a clicked quest's journey makes way for the corpse too, with no guide in its place")
    dead, element.x = false, 54
    Fire("PLAYER_UNGHOST")
    rxp.UpdateGotoSteps()
    Check(not Jy.Guide.Current(), "alive, the guide waits for the quest's journey to come back")
    RunTimers()
    Check(Jy.Guide.Current() and Jy.Guide.Current().quest == OTHER, "which it does")
    ns.ClearWaypoint()
    rxp.UpdateGotoSteps()
    Check(Following(), "and clearing it gives the guide its route again")
    ns.QoLSettings.Set("waypointRestedXP", false)
    Check(not Jy.Guide.Current() and current == nil, "turned off, the guide's route goes")
    ns.QoLSettings, ns.RestedXPPin, env.UnitIsDeadOrGhost, env.RXP = realQoL, realPin, realDead, nil
    tracking = 0
    Jy.Guide.Undismiss()
    Jy.Guide.Forget()
end

-- Follow Polestar over a journey: the same, though it calls back only for changes of its own.
do
    local QUEST, WAYPOINT = 0, 1
    local OWN, OTHER, NEAR = 107, 103, 102
    local dead, target, tell = false, nil, nil
    local qol = { enabled = true, waypoints = true, waypointPolestar = true, waypointPolestarStops = true, waypointNav = true,
        waypointArrive = arriveYards }
    local realQoL, realDead, realEnum = ns.QoLSettings, env.UnitIsDeadOrGhost, env.Enum.SuperTrackingType
    ns.QoLSettings = { Get = function(k) return qol[k] end, Set = function(k, v) qol[k] = v end }
    env.Enum.SuperTrackingType = { Quest = QUEST, UserWaypoint = WAYPOINT, Corpse = 2 }
    env.C_SuperTrack.GetHighestPrioritySuperTrackingType = function()
        if tracking ~= 0 then return QUEST end
        if pinTracked and current then return WAYPOINT end
    end
    env.UnitIsDeadOrGhost = function() return dead end
    env.IsLoggedIn = function() return true end
    env.Polestar = { Nav = { API = { version = 1, minor = 1, Target = function() return target end,
        Follow = function(_, fn) tell = fn return true end, Unfollow = function() tell = nil return true end,
        Dismiss = function() target = nil return true end } } }
    ns.ClearWaypoint()
    Jy.Guide.Forget()
    combat, tracking, here = false, 0, { x = -4821.8, y = -1155.4, c = 0 }
    target = { map = DARNASSUS, x = 0.5, y = 0.5, title = "Slay wolves", kind = "kill", quest = OWN }
    local feed = assert(loadstring(Read("Core/Integrations/Polestar/Waypoint.lua"), "Core/Integrations/Polestar/Waypoint.lua"))
    setfenv(feed, env)
    feed()
    ns.Apply()
    RunTimers()
    local function Following()
        local j = Jy.Guide.Current()
        return j ~= nil and j.details ~= nil and j.details.ownsQuest ~= nil
    end
    local function Track(id)
        Fire("SUPER_TRACKING_CHANGED")
        RunTimers()
        tracking, pinTracked = id, false
        Fire("SUPER_TRACKING_CHANGED")
        RunTimers()
    end
    local function Replan(title)
        target.next = { map = DARNASSUS, x = 0.5, y = 0.5, kind = "walk", title = title }
        tell()
        RunTimers()
    end
    Check(Following(), "Polestar's target is a journey")
    Track(OWN)
    Check(Following(), "tracking the target's own quest leaves it")
    Track(OTHER)
    Check(Jy.Guide.Current() and Jy.Guide.Current().quest == OTHER, "a quest you click takes over from Polestar")
    Replan("Walk to the boat")
    Check(Jy.Guide.Current().quest == OTHER, "and keeps the way as Polestar plans again")
    ns.ClearWaypoint()
    RunTimers()
    Check(Following(), "cleared, Polestar's route is back without a change of its own")
    Track(NEAR)
    Check(not Jy.Guide.Current() and current == nil and tracking == NEAR, "a clicked quest close by gets the game's own arrow")
    Replan("Walk to the flight master")
    Check(not Jy.Guide.Current(), "which planning again leaves")
    Track(0)
    Check(Following(), "untracked, Polestar is back")
    Track(OTHER)
    target = { map = DARNASSUS, x = 0.5, y = 0.5, title = "Hand it in", kind = "turnin", quest = OWN }
    tell()
    RunTimers()
    Check(Following(), "Polestar's next goal takes over")

    dead = true
    Fire("PLAYER_DEAD")
    RunTimers()
    Check(current == nil and not Jy.Guide.Current(), "dead: Polestar's pin and route make way for the corpse")
    target = { map = DARNASSUS, x = 0.5, y = 0.5, title = "Slay wolves", kind = "kill", quest = OWN }
    tell()
    RunTimers()
    Check(current == nil and not Jy.Guide.Current(), "a new goal while dead starts no route")
    dead = false
    Fire("PLAYER_UNGHOST")
    RunTimers()
    RunTimers()
    Check(Following(), "and are back once alive")
    Track(OTHER)
    dead = true
    Fire("PLAYER_DEAD")
    RunTimers()
    dead = false
    Fire("PLAYER_UNGHOST")
    RunTimers()
    RunTimers()
    Check(Jy.Guide.Current() and Jy.Guide.Current().quest == OTHER, "dead on a quest of yours, its journey is the one back")
    ns.ClearWaypoint()
    RunTimers()
    Check(Following(), "and clearing that hands back to Polestar")

    local plan = Jy.Planner.Plan
    Jy.Planner.Plan = function(...)
        coroutine.yield()
        return plan(...)
    end
    Track(OTHER)
    RunTimers()
    Check(Jy.Guide.Current().quest == OTHER and not Jy.Guide.Current().plan and current,
        "a quest's route still being planned keeps the way, Polestar's pin up until its first step")
    for _, frame in ipairs(frames) do if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame) end end
    RunTimers()
    Jy.Planner.Plan = plan
    Check(Jy.Guide.Current() and Jy.Guide.Current().plan and ns.placedWaypoint.details == nil, "which then replaces it")
    ns.ClearWaypoint()
    RunTimers()
    Check(Following(), "and clearing it hands back again")

    local mapOpen, realShared = true, ns.Shared
    ns.Shared = { OpenMap = { On = function() return true end, Spot = function() end } }
    env.WorldMapFrame = { IsVisible = function() return mapOpen end, AddDataProvider = function() end,
        HookScript = function(_, _, fn) onHide[#onHide + 1] = fn end }
    Track(NEAR)
    Track(0)
    mapOpen = false
    for _, fn in ipairs(onHide) do fn() end
    RunTimers()
    Fire("SUPER_TRACKING_CHANGED")
    RunTimers()
    Check(Following() and pinTracked, "a quest close by selected and unselected on the map: Polestar's route is back as it closes")
    env.WorldMapFrame, ns.Shared = nil, realShared

    qol.waypointPolestar = false
    ns.Apply()
    Check(not Jy.Guide.Current() and current == nil and tell == nil, "turned off, its route goes")
    ns.QoLSettings, env.UnitIsDeadOrGhost, env.Enum.SuperTrackingType, env.Polestar = realQoL, realDead, realEnum, nil
    tracking = 0
    Jy.Guide.Undismiss()
    Jy.Guide.Forget()
end

Jy.Settings.Set("enabled", false)
Check(not Jy.Guide.Current(), "turning Journeys off ends the journey")
Check(ns.SetGuideWaypoint("Mathrengyl Bearwalker", DARNASSUS, 50, 50, guide) and not Jy.Guide.Current()
    and ns.placedWaypoint.details == guide and ns.placedWaypoint.x == 50, "with Journeys off, the plain guide waypoint")
ns.ClearGuideWaypoint()

env.C_Item = { GetItemCount = function() return 1 end, GetItemCooldown = function() return SECRET, SECRET end }
env.C_SpellBook = { IsSpellKnown = function() return true end }
env.C_Spell = { GetSpellCooldown = function() return { startTime = SECRET, duration = SECRET } end }
Jy.CharStore("journeyLandings").hearth = { name = "Ironforge", c = 0, x = -4821.8, y = -1155.4 }
Check(#Jy.World.Jumps("A") == 0, "cooldowns secret in combat: no hearth or teleport, and no error")
env.C_Item.GetItemCooldown = function() return 0, 0 end
env.C_Spell.GetSpellCooldown = function() return { startTime = 0, duration = 0 } end
local jumps = Jy.World.Jumps("A")
Check(#jumps > 1 and jumps[1].mode == "hearth" and jumps[2].mode == "teleport", "readable cooldowns: hearth and teleports again")

-- A ship's wait comes from its timer when it is timed: each Journeys dock is the timer's stop named for
-- the next dock, and a ship still at sea waits out its stay at the dock too.
ns.QoLConstants = { SECONDS_PER_DAY = 86400 }
for _, path in ipairs({ "NaowhForever_QoL/Travel/TransportRoutes.lua", "NaowhForever_QoL/Travel/TransportTimes.lua" }) do
    local chunk = assert(loadstring(Read(path), path))
    setfenv(chunk, env)
    chunk()
end
Check(Jy.Guide.ShipWait(1, 1, 0) == nil, "with the transport timers not loaded, no ship is timed")
local asked, answer = {}, { 40, nil, "departure" }
ns.TransportTimer = function(key, when)
    asked[#asked + 1] = { key = key, at = when }
    return answer[1], answer[2], answer[3]
end
for s, ship in ipairs(ns.JourneyNetwork.ships) do
    for d = 1, #ship - 2 do
        Jy.Guide.ShipWait(s, d, 0)
        local key = asked[#asked].key
        Check(ns.TransportTimes.RouteAt(key), "ship " .. s .. " dock " .. d .. " is a timed stop: " .. key)
    end
end
Check(Jy.Guide.ShipWait(1, 1, 500) == 40 and asked[#asked].at == 500 and asked[#asked].key == "1413:Boat to Booty Bay",
    "docked, it waits until the ship leaves, timed from when you reach the dock")
answer = { 100, nil, "arrival" }
Check(Jy.Guide.ShipWait(1, 1, 0) == 100 + ns.JourneyNetwork.ships[1][3][6],
    "at sea, it waits for the ship and its stay at the dock")
answer = { false, nil, "new" }
Check(Jy.Guide.ShipWait(1, 1, 0) == nil, "an untimed ship has no wait of its own")
ns.TransportTimer = nil

-- The Flight Timer's learned flight times reach the planner, with the version that says when they change.
local learnedFn = function() end
local seen
Jy.Planner.Plan = function(ctx) seen = ctx; return realPlan(ctx) end
Jy.Settings.Set("enabled", true)
here = { x = -4821.8, y = -1155.4, c = 0 }
ns.PlaceWaypoint(unpack(DESTINATION))
Check(seen and seen.flightTime == nil, "without the Flight Timer, flights are timed by their length")
Jy.Guide.Cancel()
ns.FlightLearnedTimes = function() return learnedFn, 4 end
ns.PlaceWaypoint(unpack(DESTINATION))
Check(seen.flightTime == learnedFn and seen.flightVersion == 4, "with it, the planner asks it for learned times")
Jy.Guide.Cancel()
ns.FlightLearnedTimes = nil
Jy.Planner.Plan = realPlan

do
    ns.ClearWaypoint()
    Jy.Guide.Forget()
    RunTimers()
    Jy.Settings.Set("teleports", false)
    Jy.Settings.Set("hearth", false)
    local function Load(path)
        setfenv(assert(loadfile(path)), env)()
    end
    ns.Shared = { Places = { SameMap = function(map) return map end } }
    Load("NaowhForever_JourneysData/QuestSpots.lua")
    Load("NaowhForever_Utilities/Journeys/History.lua")
    Load("NaowhForever_Utilities/Journeys/Goals.lua")
    Load("NaowhForever_Utilities/Journeys/QuestPlan.lua")
    Load("NaowhForever_Utilities/Journeys/QuestRun.lua")
    local plan = Jy.QuestPlan
    local log, finished = {}, {}
    local api = env.C_QuestLog
    api.GetNumQuestLogEntries = function() return 2 end
    api.GetQuestObjectives = function(id) return log[id] end
    api.IsOnQuest = function(id) return log[id] ~= nil end
    api.IsFailed = function() return false end
    api.IsComplete = function(id) return finished[id] end
    api.IsQuestFlaggedCompleted = function() return false end
    env.C_Map.GetWorldPosFromMapPos = function(_, pos) return 0, { x = pos.x * 5000, y = pos.y * 5000 } end
    here = { c = 0, x = 1930, y = 4100 }
    log[47] = { { type = "item", text = "Dust 0/10" } }
    log[60] = { { type = "item", text = "Candles 0/8" } }
    local map, x, y = plan.Fallback(47)
    Check(map == 1429 and x == 0.39 and y == 0.82, "unmarked Gold Dust goes to kobolds before Remy")
    local spec = plan.New({ 47, 60 })
    local preview = plan.Build(spec, true)
    local firstCamp = preview.groups[1]
    Check(preview.seconds and #preview.groups == 1 and #firstCamp.tasks == 2, "one timed stop for both mining quests")
    Check(firstCamp.spot.source == 475 and firstCamp.spot.chance > 0, "source ID and estimated chance")
    local estimator = Jy.Guide.Estimator
    local calls = 0
    Jy.Guide.Estimator = function()
        return function(point)
            calls = calls + 1
            return math.abs(point.x - 2030) < 0.1 and 5 or 500
        end
    end
    local quicker = plan.Build(spec, true)
    Check(quicker.groups[1].spot.x == 40.6 and quicker.seconds == 5 and calls <= 4,
        "travel time can beat a closer camp within the shortlist")
    Jy.Guide.Estimator = estimator
    local manual = plan.Copy(spec)
    manual.choices["47/1"] = firstCamp.tasks[1].spots[1].key
    manual.order = { "47/1" }
    Check(plan.Build(manual).groups[1].spot.key == manual.choices["47/1"], "manual camp choice and order")
    manual.zone = 1436
    Check(#plan.Build(manual).groups == 0, "current zone excludes other maps")
    Check(plan.Start(preview), "start the preview")
    here.x = 1950
    Fire("PLAYER_ENTERING_WORLD")
    RunTimers()
    Check(Jy.Guide.Current().atCamp and not finished[47], "arrival does not finish an objective")
    local hud = ns.JourneyNavigator()
    Check(hud.batch and hud.camp and hud.quest == 47 and hud.count == 1 and hud.at == 1 and hud.objectives:find("Candles"),
        "multiple objectives at one camp count as a single stop")
    log[47][1].text = "Dust 1/10"
    Fire("QUEST_LOG_UPDATE")
    RunTimers()
    Check(Jy.Guide.Current().batch.group.tasks[1].text == "Dust 1/10", "progress without moving")
    finished[47] = true
    Fire("QUEST_LOG_UPDATE")
    RunTimers()
    Check(Jy.Guide.Current().batch.group.tasks[1].id == 60, "finish the other quest before going home")
    combat = true
    finished[60] = true
    Fire("QUEST_LOG_UPDATE")
    RunTimers()
    Check(not Jy.Guide.Current().batch.group.tasks[1].hand, "combat defers objective changes")
    combat = false
    Fire("PLAYER_REGEN_ENABLED")
    RunTimers()
    Check(Jy.Guide.Current().batch.group.tasks[1].hand, "combat end routes to the hand-in")
    Fire("PLAYER_LOGOUT")
    local savedPlan = Jy.CharStore("journeyStopped").journey
    Check(savedPlan.spec and #savedPlan.spec.ids == 2 and savedPlan.running, "only persist selections for resume")
    Jy.Guide.Cancel(true)
    Jy.Guide.Forget()
    Jy.CharStore("journeyStopped").journey = savedPlan
    api.GetNumQuestLogEntries = function() return 0 end
    Fire("PLAYER_ENTERING_WORLD")
    Check(not Jy.Guide.Current() and Jy.Guide.Stopped(), "do not forget the trip before the log loads")
    api.GetNumQuestLogEntries = function() return 2 end
    Fire("QUEST_LOG_UPDATE")
    Check(Jy.Guide.Current() and Jy.Guide.Current().batch, "loaded quest log resumes the saved trip")
    local old = Jy.Guide.Current().batch.group.tasks[1].id
    Check(Jy.Guide.Skip() and Jy.Guide.Current().batch.group.tasks[1].id ~= old, "skip a turn-in")
    ns.ClearWaypoint()
    RunTimers()
    Check(not Jy.Guide.Current() and Jy.Guide.Resume(), "resume recomputes the remaining work")
    log[47], log[60] = nil, nil
    Fire("QUEST_LOG_UPDATE")
    RunTimers()
    Check(not Jy.Guide.Current() and not Jy.Guide.Stopped(), "abandoned or turned in quests leave the route")
    log[14] = { { type = "monster", finished = true }, { type = "monster" }, { type = "monster", finished = true } }
    local militia = plan.Build(plan.New({ 14 }))
    Check(#militia.groups == 1 and militia.groups[1].spot.source == 121, "only Pathstalkers remain")
    log[92553] = { { type = "item", finished = true }, { type = "item" } }
    local larder = plan.Build(plan.New({ 92553 }))
    Check(larder.groups[1].tasks[1].index == 2, "Forever objective index")
    log[93062] = { { type = "monster" }, { type = "monster" } }
    Check(#plan.Build(plan.New({ 93062 })).missing == 1, "no guess for an ambiguous order")
    log[62], log[863] = {}, {}
    Check(plan.Fallback(62) == 1429 and plan.Fallback(863) == 1413, "reviewed outdoor approaches")
    log[111111] = {}
    ns.JourneyQuestSpots[111111] = { false, {}, { { 1436, 30, 20 } }, { { 1414, 35, 35, "H" }, { 1436, 15, 10, "A" } } }
    Check(plan.Build(plan.New({ 111111 })).groups[1].spot.x == 30, "entrance before completion")
    finished[111111] = true
    Check(plan.Build(plan.New({ 111111 })).groups[1].spot.x == 15, "faction hand-in after completion")
    env.UnitFactionGroup = function() return "Horde" end
    Check(plan.Build(plan.New({ 111111 })).groups[1].spot.x == 35, "Horde hand-in excludes Alliance")
    env.UnitFactionGroup = function() return "Alliance" end
    log[76] = {}
    Check(plan.Fallback(76) == 1429 and ns.JourneyHints[76].previous[1] == 62, "second mine uses its own approach")
    local function Drive()
        for _, frame in ipairs(frames) do
            if frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame) end
        end
    end
    local completed
    plan.Preview(plan.New({ 14 }), function() error("cancelled preview completed") end)
    plan.CancelPreview()
    Drive()
    plan.Preview(plan.New({ 14 }), function(value) completed = value end)
    combat = true
    Drive()
    Check(not completed, "preview paused")
    combat = false
    Fire("PLAYER_REGEN_ENABLED")
    Drive()
    Check(completed and #completed.groups == 1, "preview resumed")
    finished[14] = true
    Check(not plan.Start(completed), "stale preview cannot start")
    Jy.Settings.Set("followObjectives", true)
    tracking = 14
    Fire("SUPER_TRACKING_CHANGED")
    Check(Jy.Guide.Current().quest == 14 and Jy.Guide.Current().batch.group.tasks[1].hand, "automatic quest progress")
    Jy.Settings.Set("followObjectives", false)
    Check(not Jy.Guide.Current(), "disabling automatic guidance stops it")

    local actions, links, notes, choices, visible = {}, {}, {}, {}, false
    local panel, view = {}, {}
    function panel:HookScript(_, fn) self.hide = fn end
    function panel:Hide() visible = false; self.hide() end
    function panel:Update() if visible then self.draw(view) end end
    function panel:Present() visible = true; self:Update() end
    function view:Clear() links, notes = {}, {} end
    function view:Fit(events) assert(type(events) == "table") end
    function view:Section(title) notes[title] = true end
    function view:Note(text) notes[text] = true end
    function view:SectionLink(_, name, callback, arg)
        if name then links[name] = function() callback(arg, {}) end end
    end
    function view:Add(_, _, _, _, _, name, fn, arg, _, _, name2, fn2, name3, fn3)
        self:SectionLink(nil, name, fn, arg)
        self:SectionLink(nil, name2, fn2, arg)
        self:SectionLink(nil, name3, fn3, arg)
    end
    ns.Shared = { View = { Report = function(_, _, _, _, draw, buttons)
        panel.draw = draw
        for _, action in ipairs(buttons) do
            actions[action[1]] = action[2]
            action.button = { SetAlpha = function() end, SetEnabled = function(self, value) self.enabled = value end }
        end
        return panel
    end } }
    ns.DropdownMenu = function(_, draw)
        choices = {}
        local menu = {}
        function menu:CreateTitle() end
        function menu:CreateRadio(label, _, click) choices[label] = click end
        function menu:CreateButton(label, click) choices[label] = click end
        menu.CreateCheckbox = menu.CreateRadio
        draw(menu)
    end
    api.GetQuestIDForLogIndex = function(i) return i == 1 and 14 or 92553 end
    api.GetQuestWatchType = function(id) return id == 92553 end
    tracking = 0
    Load("NaowhForever_Utilities/Journeys/UI/QuestPlanner.lua")
    ns.PlanMyQuests()
    Drive()
    Check(visible and notes["Tracked quests"] and links["Other spots"], "planner opens on watched quests")
    local copied
    ns.ShowCopyLine = function(_, value) copied = value end
    links["Report Incorrect Location"]()
    choices[next(choices)]()
    Check(copied:find("quest=92553") and copied:find("target=") and not copied:find("Glyadin"), "location report omits player identity")
    links["Other spots"]()
    local chooseSpot = next(choices)
    Check(chooseSpot ~= nil, "alternate source menu")
    choices[chooseSpot]()
    Drive()
    actions["Choose quests"]({})
    choices["Quest 14"]()
    Drive()
    Check(links.Move and notes["Selected quests"], "select an additional quest")
    links.Move()
    choices[next(choices)]()
    Drive()
    links.Skip()
    Drive()
    Check(links.Restore ~= nil, "skips can be restored")
    links.Restore()
    Drive()
    actions.Filter({})
    choices["Ready turn-ins"]()
    Drive()
    Check(notes["Ready turn-ins"] and not links.Move, "ready turn-ins filter")
    actions["Start journey"]()
    Check(not visible and Jy.Guide.Current().batch.group.tasks[1].id == 14, "start the selected trip")
    Jy.Guide.Cancel(true)
    Load("NaowhForever_Utilities/Journeys/UI/Goals.lua")
    local G, H = Jy.Goals, Jy.History
    env.UnitLevel = function() return 10 end
    env.IsLoggedIn = function() return true end
    env.time, env.date = os.time, os.date
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
    local xp = 100
    env.UnitXP = function() return xp end
    env.UnitXPMax = function() return 500 end
    local function Yes() return true end
    local function No() return false end
    local zone = { name = "Elwynn", quests = { 47, 60, 166, 999 } }
    local state = { [47] = "open", [60] = "later", [166] = "open", [999] = "low" }
    local q = {
        ZoneProgress = function() return 1, 4 end,
        Refresh = No, CurrentZone = function() return zone end, Zones = function() return { zone } end,
        State = function(id) return state[id] end, Listed = Yes, Mine = Yes, Done = function(id) return state[id] == "done" end,
        Hidden = No, Battleground = No, Dungeon = function(id) return id == 166 end,
        Available = function(id) return state[id] == "open" end, Chain = No,
        Spot = function() return 1429, 39, 82 end, Giver = function() return "Remy" end,
        Blocking = function() return { 47 } end, Title = function(id) return "Title " .. id end,
        Level = function() return 10 end, Gains = function(id) return { id * 10, 0, 72, 50 } end,
        XPAtLevel = function(value) return value end,
    }
    local peer = { [47] = { { numFulfilled = 1, numRequired = 10, type = "item" } } }
    ns.Completo = { Quests = q, Party = { Visit = function(fn) fn("Friend", peer) end } }
    ns.TownNPCs = { [1429] = { { 39, 82, "inn", "Hostile", nil, nil, "H" }, { 41, 82, "inn", "Home", nil, nil, "A" } } }
    log[47], log[60], finished[47] = nil, nil, nil
    local goals = G.Recommend("xp", 30, nil, nil, true)
    Check(#goals.rows == 1 and goals.xp == 470 and goals.inn[1] == "Home", "eligible XP and friendly inn")
    Check(#G.Recommend("xp", 1).selected == 0, "time budget does not force a stop")
    Check(#G.Recommend("solo").rows == 1, "exclude dungeon, level and blocked quests")
    Check(#G.Recommend("rep", nil, nil, 72).rows == 3, "reputation filter")
    Check(#G.Recommend("rep", nil, nil, 90).rows == 0, "other reputation excluded")
    local chainSpec = G.Spec({ { id = 60 } })
    Check(chainSpec.ids[1] == 47, "follow prerequisite first")
    local pickup = plan.Build(chainSpec)
    Check(pickup.groups[1].tasks[1].pickup and plan.Start(pickup), "route to unaccepted quest")
    Fire("PLAYER_EQUIPMENT_CHANGED", 16)
    Check(Jy.Guide.Current().batch.suggestion ~= nil, "gear suggests review without replacing route")
    log[47], state[47] = { { type = "item", numFulfilled = 1, numRequired = 10 } }, "log"
    Fire("QUEST_LOG_UPDATE")
    RunTimers()
    Check(Jy.Guide.Current().batch.group.tasks[1].item == 773, "pickup advances to objective")
    finished[47], log[47][1].finished = true, true
    local partySpec = G.Spec({ { id = 47 } }, true)
    local help = plan.Build(partySpec)
    Check(help.groups[1].tasks[1].waiting, "hold while a party member needs drops")
    Check(plan.Start(help), "start waiting for another player")
    local currentBatch = Jy.Guide.Current().batch
    peer[47][1].numFulfilled = 3
    Fire("QUEST_LOG_UPDATE")
    RunTimers()
    Check(Jy.Guide.Current().batch == currentBatch and currentBatch.group.tasks[1].text:find("3/10"),
        "partial party progress updates without route restart")
    peer[47][1].finished, peer[47][1].numFulfilled = true, 10
    Check(plan.Build(partySpec).groups[1].tasks[1].hand, "hand in when party ready")
    Check(G.Recommend("party").selected[1].id == 47, "select shared quest first")
    Check(plan.Start(plan.Build(chainSpec)), "restore prerequisite trip")
    state[47], state[60], log[47] = "done", "open", nil
    Fire("QUEST_LOG_UPDATE")
    RunTimers()
    Check(Jy.Guide.Current().batch.group.tasks[1].id == 60, "unlock next pickup")
    Jy.Guide.Cancel(true)
    ns.Shared.Items = { SlotsFor = function(id)
        if id ~= 1434 and id ~= 1191 then return { 16 } end
    end }
    env.GetInventoryItemID = function() return 2 end
    env.C_Item.GetItemInfo = function() return "Sword", "link" end
    env.C_Secrets = { ShouldUnitStatsBeSecret = No }
    ns.StatWeights = { Planned = No, ActiveSpec = Yes, For = Yes, Power = function() return 100 end,
        BestGain = function() return 12 end }
    ns.IsBisItem = function(item) return item == 6087 end
    Check(G.Recommend("weapon").rows[1].reward.gain == 12, "weapon gain from active profile")
    Check(G.Recommend("bis").rows[1].reward.item == 6087, "BiS choice")
    Check(#G.Recommend("fixed").rows == 0, "choice is not a fixed reward")
    local testDungeon = { name = "Test", quests = { quests = { { 166, steps = { { 47, 60 } } } } },
        wings = { { bosses = { { name = "Test boss", loot = { 123 } } } } } }
    local prep = G.Recommend("dungeon", nil, testDungeon)
    Check(#prep.rows == 2 and prep.drops[1].boss == "Test boss", "dungeon steps and relevant boss loot")
    Check(#H.Sessions() == 0, "history off by default")
    Jy.Settings.Set("journal", true)
    local session = H.Sessions()[1]
    xp = 160
    Fire("PLAYER_XP_UPDATE", "player")
    Fire("QUEST_TURNED_IN", 60)
    Fire("PLAYER_LEVEL_UP", 11)
    Check(session.xp == 60 and session.quests == 1 and session.last == 11, "session XP, quests and level")
    Jy.Settings.Set("journal", false)
    Fire("QUEST_TURNED_IN", 166)
    Check(session.quests == 1, "stop history immediately")
    state[47] = "open"
    ns.PlanMyQuests()
    actions.Goals()
    Check(links["Preview selection"], "goals toolbar opens a selection")
    Check(#G.Recommend("next").selected == 1, "Recommended Next picks one eligible quest")
    local reason
    for text in pairs(notes) do if text:find("Recommended for ") and text:find("quest XP in about") then reason = text end end
    Check(reason, "reason shown for recommended quest")
    actions["Play time"]({})
    choices["15 min"]()
    Check(links["Preview selection"], "time picker redraws")
    local pause = Jy.Walk.Pause
    Jy.Walk.Pause = function() coroutine.yield() end
    actions.Refresh()
    Check(notes["Checking eligible quests and rewards..."], "large scans can yield")
    actions.History()
    RunTimers()
    Jy.Walk.Pause = pause
    Check(links.Timeline, "session timeline in history")
    actions.Goal({})
    choices.Solo()
    Check(links.Preview, "solo recommendations")
    ns.StatWeights, ns.IsBisItem = nil, nil
    Check(#G.Recommend("gear").rows == 0, "no gear comparison without BiS")
    ns.Completo = nil
    Check(G.Recommend("xp") == nil and #G.Peers() == 0, "optional Discovery disabled")
    panel:Hide()
end

print(("journeys guide: %d checks passed"):format(checks))

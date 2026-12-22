-- Run with Lua 5.1 from the repository root: The Market's route round a plan. One stop a taker, crates all at your
-- side's collector, a writ with no known customer left out; nearest first from where you stand, each continent done
-- before the next, a crossing stretch turned round when that is shorter; the flight paths of your side near a stop you
-- do not know are named once, never the druid flights or towers nobody learns; a hand-in routes again from where
-- you stand and the plan's end clears the waypoint.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local placed, printed, cleared, following, userPoint
local known = { [4] = true }
local player = { x = 0, y = 0, c = 1 }
local current
local onChange

local ns = {
    L = function(text) return text end,
    Print = function(text) printed = text end,
    PlaceWaypointRoute = function(title, stops) placed = { title = title, stops = stops } following = title return true end,
    WaypointRoute = function() return following end,
    ClearWaypoint = function() cleared = true following = nil end,
    JourneyNetwork = { flights = {
        [1] = { "Near Horde", 1, 300, 0, 0, "H" },
        [2] = { "Near Alliance", 1, 300, 0, 0, "A" },
        [3] = { "Far Horde", 1, 5000, 5000, 0, "H" },
        [4] = { "Known Horde", 1, 100, 0, 0, "H" },
        [63] = { "Druid Horde", 1, 300, 0, 0, "H" },
        [84] = { "Tower", 1, 300, 0, 0, "AH" },
    } },
    JourneyKnownFlights = function() return known end,
    Market = {
        ORDER_NPCS = {
            [11] = { 101, 1, 0, "A1" }, [12] = { 101, 3, 0, "A3" }, [13] = { 101, 2, 0, "A2" },
            [14] = { 202, 1, 0, "Other" }, [900] = { 101, 50, 50, "Dokimi" },
        },
        Plan = {
            Collector = function() return 900 end,
            Current = function() return current end,
            OnChange = function(fn) onChange = fn end,
        },
    },
}

local env = setmetatable({
    _G = { NaowhForever = ns },
    C_Map = { GetUserWaypoint = function() return userPoint end, GetWorldPosFromMapPos = function(map, v)
        return map == 202 and 2 or 1, { x = v.x * 100 * 100, y = v.y * 100 }
    end },
    CreateVector2D = function(x, y) return { x = x, y = y } end,
    UnitPosition = function() return player.x, player.y, 0, player.c end,
    UnitFactionGroup = function() return "Horde" end,
}, { __index = _G })
local fn = assert(loadfile("NaowhForever_Market/Route.lua"))
setfenv(fn, env)
fn()
local Route = ns.Market.Route

local function Names(stops)
    local names = {}
    for i, stop in ipairs(stops) do names[i] = stop[1] end
    return table.concat(names, ",")
end

current = { kind = "writs", orders = { { who = 12 }, { who = 14 }, { who = 11 }, { who = nil }, { who = 13 } } }
check("one stop a customer, none for an unknown one", #Route.Stops(current) == 4)
check("a route starts", Route.Start(current))
check("nearest first, the other continent last", Names(placed.stops) == "A1,A2,A3,Other")
check("under its own title", placed.title == "Crates & Writs" and Route.Following())
check("naming your side's unlearned flight paths near a stop", printed
    == "Flight paths worth learning on the way: Near Horde")

local stops = { { "p1", spot = { c = 1, x = 0, y = 1 } }, { "m2", spot = { c = 1, x = 0, y = -2 } },
    { "p4", spot = { c = 1, x = 0, y = 4 } }, { "m8", spot = { c = 1, x = 0, y = -8 } } }
check("a stretch nearest first got wrong is turned round", Names(Route.Order({ c = 1, x = 0, y = 0 }, stops))
    :find(",m2,m8$"))

printed = nil
table.remove(current.orders, 1)
player.x = 30000
onChange()
check("a hand-in routes again from where you stand, quietly", Names(placed.stops) == "A2,A1,Other"
    and printed == nil)
placed = nil
onChange()
check("other changes leave the route alone", placed == nil)
current = { kind = "writs", orders = { { who = 13 }, { who = 14 } } }
onChange()
check("a new plan of the same size routes again", Names(placed.stops) == "A2,Other")
following = "Something else"
placed = nil
table.remove(current.orders, 1)
onChange()
check("nor touch another route", placed == nil and not cleared)

current.orders[2] = { who = nil }
Route.Start(current)
table.remove(current.orders, 1)
onChange()
check("a route left with nowhere to go is cleared", cleared)

cleared, printed = nil, nil
known = {}
current = { kind = "crates", orders = { {}, {}, {} } }
Route.Start(current)
check("crates all go to your collector", #placed.stops == 1 and placed.stops[1][1] == "Dokimi")
check("no flight paths named before any are known", printed == nil)
following = nil
userPoint = { uiMapID = 101, position = { x = 0.5, y = 0.5 } }
current = nil
onChange()
check("a one-stop route is a plain waypoint, and the plan's end clears it", cleared)

cleared = nil
Route.Start({ kind = "writs", orders = { { who = 13 }, { who = 14 } } })
onChange()
check("a route round writs carried with no plan is left alone by plan changes", not cleared)

player.x = nil
check("nowhere to stand, no route, and it says so", not Route.Start({ kind = "crates", orders = { {} } })
    and printed == "No route from here: it needs your position and a known taker for the plan.")

print(("test-market-route: %d checks passed"):format(checks))

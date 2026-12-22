-- Route.lua: the way round a plan's hand-ins, nearest first and each continent finished before the next, followed as a waypoint route, and the flight paths worth learning on it (Market.Route).
local ns = _G.NaowhForever

local Market = ns.Market

local PERCENT = 100
local OTHER_CONTINENT = 100000
local LEARN_NEAR = 500
local SAME_SPOT = 0.1
local NEVER_LEARNED = { [62] = true, [63] = true, [84] = true, [85] = true, [86] = true, [87] = true }
local TEXT_TITLE = ns.L("Crates & Writs")
local TEXT_NO_ROUTE = ns.L("No route from here: it needs your position and a known taker for the plan.")
local TEXT_LEARN = ns.L("Flight paths worth learning on the way: %s")
local LIST_JOIN = "; "

local Route = { TITLE = TEXT_TITLE }
local routed, placed
Market.Route = Route

local function Where(map, x, y)
    local c, pos = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x / PERCENT, y / PERCENT))
    if c then return { c = c, x = pos.x, y = pos.y } end
end

local function Apart(a, b)
    if a.c ~= b.c then return OTHER_CONTINENT end
    local dx, dy = a.x - b.x, a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
end

local function Length(from, path)
    local total, at = 0, from
    for _, stop in ipairs(path) do
        total = total + Apart(at, stop.spot)
        at = stop.spot
    end
    return total
end

local function Reverse(path, i, k)
    while i < k do
        path[i], path[k] = path[k], path[i]
        i, k = i + 1, k - 1
    end
end

-- Nearest neighbour, then 2-opt.
function Route.Order(from, stops)
    local left, path, at = {}, {}, from
    for i, stop in ipairs(stops) do left[i] = stop end
    while #left > 0 do
        local best, bestApart
        for i, stop in ipairs(left) do
            local apart = Apart(at, stop.spot)
            if not bestApart or apart < bestApart then best, bestApart = i, apart end
        end
        at = left[best].spot
        path[#path + 1] = table.remove(left, best)
    end
    local better = true
    while better do
        better = false
        for i = 1, #path - 1 do
            for k = i + 1, #path do
                local before = Length(from, path)
                Reverse(path, i, k)
                if Length(from, path) < before - 1 then better = true else Reverse(path, i, k) end
            end
        end
    end
    return path
end

function Route.Stops(plan)
    local stops, seen = {}, {}
    for _, order in ipairs(plan.orders) do
        local who = plan.kind == "crates" and Market.Plan.Collector() or order.who
        local spot = who and not seen[who] and Market.ORDER_NPCS[who]
        if spot then
            seen[who] = true
            local where = Where(spot[1], spot[2], spot[3])
            if where then stops[#stops + 1] = { spot[4], spot[1], spot[2], spot[3], who = who, spot = where } end
        end
    end
    return stops
end

local function Player()
    local x, y, _, c = UnitPosition("player")
    if x and not (issecretvalue and issecretvalue(x)) then return { c = c, x = x, y = y } end
end

local function ToLearn(stops)
    local network = ns.JourneyNetwork
    if not network then return end
    local known = ns.JourneyKnownFlights and ns.JourneyKnownFlights()
    if not known or next(known) == nil then return end
    local side, names, seen = UnitFactionGroup("player") == "Horde" and "H" or "A", {}, {}
    for _, stop in ipairs(stops) do
        for id, point in pairs(network.flights) do
            local near = point[2] == stop.spot.c and point[6]:find(side, 1, true)
                and Apart(stop.spot, { c = point[2], x = point[3], y = point[4] }) <= LEARN_NEAR
            if near and not known[id] and not seen[id] and not NEVER_LEARNED[id] then
                seen[id] = true
                names[#names + 1] = point[1]
            end
        end
    end
    table.sort(names)
    return names
end

local function Here(map, x, y)
    return map == placed[2] and math.abs(x - placed[3]) < SAME_SPOT and math.abs(y - placed[4]) < SAME_SPOT
end

function Route.Path(plan)
    local stops = Route.Stops(plan)
    if #stops == 0 then return stops end
    return Route.Order(Player() or stops[1].spot, stops)
end

-- A one-stop route is a plain waypoint, and a journey between plans has no step, so neither carries the title.
function Route.Following()
    if not placed then return false end
    if ns.WaypointRoute() == TEXT_TITLE then return true end
    local destination = ns.JourneyDestination
    local map, x, y
    if destination then map, x, y = destination() end
    if map then return Here(map, x, y) end
    local point = C_Map.GetUserWaypoint()
    return point ~= nil and Here(point.uiMapID, point.position.x * PERCENT, point.position.y * PERCENT)
end

function Route.Start(plan, quiet)
    local from = Player()
    local stops = Route.Stops(plan)
    if not from or #stops == 0 then
        if not quiet then ns.Print(TEXT_NO_ROUTE) end
        return false
    end
    local path = Route.Order(from, stops)
    if not ns.PlaceWaypointRoute(TEXT_TITLE, path) then return false end
    routed, placed = { plan = plan, left = #plan.orders, kept = plan == Market.Plan.Current() }, path[#path]
    if not quiet then
        local names = ToLearn(path)
        if names and #names > 0 then ns.Print(TEXT_LEARN:format(table.concat(names, LIST_JOIN))) end
    end
    return true
end

Market.Plan.OnChange(function()
    local plan = Market.Plan.Current()
    if not routed or not routed.kept or plan == routed.plan and #plan.orders == routed.left then return end
    local following = Route.Following()
    routed, placed = nil, nil
    if following and not (plan and Route.Start(plan, true)) then ns.ClearWaypoint() end
end)

-- Navigation.lua: a bounded waypoint list, saved trips, portable coordinates and route selection.
local ns = _G.NaowhForever
local N = { limit = 60, account = false }
ns.Navigation = N
local MAX_ROUTES, MAX_RECENT, MAX_NAME, MAX_TEXT = 30, 20, 96, 12000
local TEXT_BAD = ns.L("Check the map, coordinates and name.")
local TEXT_EMPTY = ns.L("Add a waypoint first.")
local TEXT_FULL = ns.L("Waypoint limit reached.")
local TEXT_NAME = ns.L("My route")
local TEXT_UNAVAILABLE = ns.L("No reachable waypoint found.")
local function Store()
    local db = ns.AccountSettings()
    db.navigation = db.navigation or {}
    local key = ns.CharKey(db.navigation)
    db.navigation[key] = db.navigation[key] or { stops = {}, recent = {}, routes = {} }
    return db.navigation[key], db.navigation
end

function N.Library()
    local mine, db = Store()
    if not N.account then return mine end
    db.shared = db.shared or { stops = {}, routes = {} }
    return db.shared
end

function N.Current()
    return Store()
end

local function ValidName(name)
    return type(name) == "string" and #name <= MAX_NAME and name:find("%S")
        and not name:find("[|%c]") and not name:lower():find("/t?way%s") and not name:lower():find("/nf%s+way%s")
end

local function Valid(stop)
    if type(stop) ~= "table" or not ValidName(stop[1]) then return false end
    local map, x, y = stop[2], stop[3], stop[4]
    return type(map) == "number" and map > 0 and map < 100000 and map == math.floor(map)
        and type(x) == "number" and x >= 0 and x <= 100 and type(y) == "number" and y >= 0 and y <= 100
        and C_Map.GetMapInfo(map) and ns.CanPlaceWaypoint(map)
end

local function Key(stop)
    return ("%d/%.3f/%.3f"):format(stop[2], stop[3], stop[4])
end

local function Copy(stop)
    return { stop[1], stop[2], stop[3], stop[4], favorite = stop.favorite, hidden = stop.hidden, category = stop.category }
end

local function Check(stops)
    if type(stops) ~= "table" or #stops == 0 then return nil, TEXT_EMPTY end
    if #stops > N.limit then return nil, TEXT_FULL end
    local list = {}
    for _, stop in ipairs(stops) do
        if not Valid(stop) then return nil, TEXT_BAD end
        list[#list + 1] = Copy(stop)
    end
    return list
end

function N.Parse(text)
    if type(text) ~= "string" or #text > MAX_TEXT then return nil, TEXT_BAD end
    local list, seen, duplicates = {}, {}, 0
    text = text:gsub("\r", "\n"):gsub("/[Nn][Ff]%s+[Ww][Aa][Yy]%s+", "\n")
        :gsub("/[Ww][Aa][Yy]%s+", "\n"):gsub("/[Tt][Ww][Aa][Yy]%s+", "\n")
    for raw in text:gmatch("[^\n]+") do
        local line = strtrim(raw)
        if line ~= "" then
            if line:find("|", 1, true) or line:find("#%d%d%d%d%d%d") then return nil, TEXT_BAD end
            local stop, why = ns.ParseWaypoint(line)
            if not stop or not Valid(stop) then return nil, why or TEXT_BAD end
            local key = Key(stop)
            if seen[key] then
                duplicates = duplicates + 1
            else
                if #list >= N.limit then return nil, TEXT_FULL end
                list[#list + 1], seen[key] = stop, true
            end
        end
    end
    if #list == 0 then return nil, TEXT_EMPTY end
    return list, nil, duplicates
end

function N.Line(stop)
    return ("/way #%d %.3f %.3f %s"):format(stop[2], stop[3], stop[4], stop[1])
end

function N.Export(stops)
    local lines = {}
    for i, stop in ipairs(stops) do lines[i] = N.Line(stop) end
    return table.concat(lines, "\n")
end

function N.Visible()
    local list = {}
    for _, stop in ipairs(Store().stops) do
        if not stop.hidden then list[#list + 1] = stop end
    end
    return list
end

function N.CancelSearch()
    N.search = nil
end

function N.Set(stops)
    local list, why = Check(stops)
    if not list then return false, why end
    N.CancelSearch()
    Store().stops = list
    return true
end

function N.Add(stop, favorite)
    if not Valid(stop) then return false, TEXT_BAD end
    if favorite then N.account = Store().account == true end
    local list = favorite and N.Library().stops or Store().stops
    for _, existing in ipairs(list) do
        if Key(existing) == Key(stop) then return false, ns.L("Waypoint already saved.") end
    end
    if #list >= N.limit then return false, TEXT_FULL end
    N.CancelSearch()
    list[#list + 1] = Copy(stop)
    return true
end

function N.Save(name)
    local routes = N.Library().routes
    if not ValidName(name) then return false, TEXT_BAD end
    if #routes >= MAX_ROUTES then return false, TEXT_FULL end
    local stops, why = Check(N.Visible())
    if not stops then return false, why end
    for _, row in ipairs(routes) do
        if row.name == name then return false, ns.L("Choose a different route name.") end
    end
    routes[#routes + 1] = { name = name, stops = stops, loop = Store().loop }
    return true
end

function N.Visit(stop)
    if not Valid(stop) then return end
    local recent = Store().recent
    for i, entry in ipairs(recent) do
        if Key(stop) == Key(entry) then table.remove(recent, i); break end
    end
    table.insert(recent, 1, Copy(stop))
    if #recent > MAX_RECENT then table.remove(recent) end
end

function N.Go(stops, single, loop, title)
    if InCombatLockdown() then return false end
    local list, why = Check(stops)
    if not list then ns.Print(why); return false end
    N.CancelSearch()
    local point = #list == 1
    local ok
    if point then
        ok = ns.PlaceWaypoint(unpack(list[1], 1, 4))
    else
        ok = ns.PlaceWaypointRoute(title or TEXT_NAME, list, nil, loop)
    end
    if ok and not single and point then
        N.Add(list[1])
    elseif ok and not single then
        local current = Store()
        current.stops, current.loop, current.title = list, loop, title
    end
    return ok
end

function N.Here()
    local map = C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition(map, "player")
    if not pos or issecretvalue(pos.x) or issecretvalue(pos.y) then return end
    return { ns.L("My location"), map, pos.x * 100, pos.y * 100 }
end

function N.Share(stop)
    if not stop then return ns.Print(TEXT_EMPTY) end
    if not Valid(stop) then return ns.Print(TEXT_BAD) end
    local current = Store()
    current.copied = current.copied or {}
    local copied = current.copied
    for i, entry in ipairs(copied) do
        if Key(entry) == Key(stop) then table.remove(copied, i); break end
    end
    table.insert(copied, 1, Copy(stop))
    if #copied > 10 then table.remove(copied) end
    ns.ShowCopyLine(ns.L("Copy waypoint"), N.Line(stop))
end

local function Player()
    local x, y, _, c = UnitPosition("player")
    if issecretvalue(x) or issecretvalue(y) or issecretvalue(c) or not x or not y or not c then return end
    return { c = c, x = x, y = y }
end

local function World(stop)
    local c, point = C_Map.GetWorldPosFromMapPos(stop[2], CreateVector2D(stop[3] / 100, stop[4] / 100))
    if c and point then return { c = c, x = point.x, y = point.y } end
end

local function Compare(list, mode, engine)
    local from = Player()
    if not from then return end
    local ranked, pending, elapsed = {}, {}, 0
    for _, stop in ipairs(list) do
        local point = World(stop)
        if point then pending[#pending + 1] = { stop = stop, point = point } end
    end
    while #pending > 0 do
        local estimate = engine and engine.Guide.Estimator(from, #ranked == 0, elapsed)
        local best, cost
        for i, entry in ipairs(pending) do
            local to, seconds = entry.point
            if estimate then
                seconds = estimate(to)
            elseif from.c == to.c then
                seconds = math.sqrt((to.x - from.x)^2 + (to.y - from.y)^2)
            end
            if seconds and (not cost or seconds < cost) then best, cost = i, seconds end
        end
        if not best then break end
        local pick = table.remove(pending, best)
        ranked[#ranked + 1] = pick.stop
        from, elapsed = pick.point, elapsed + cost
        if mode ~= "optimize" then return ranked, cost end
    end
    if #ranked == #list then return ranked, elapsed end
end

function N.Search(mode, done)
    if InCombatLockdown() then return end
    N.CancelSearch()
    local list, why = Check(N.Visible())
    if not list then return ns.Print(why) end
    local engine
    if mode ~= "closest" and ns.Journeys then engine = ns.Journeys end
    if mode ~= "closest" and not (engine and engine.On()) then return ns.Print(ns.L("Turn on Journeys")) end
    if engine then engine.Walk.Ready() end
    local job = coroutine.create(function() return Compare(list, mode, engine) end)
    N.search = job
    local function Advance()
        if N.search ~= job then return end
        if InCombatLockdown() or engine and not engine.On() then N.CancelSearch(); return end
        if engine then engine.Walk.StartBudget() end
        local ok, result, cost = coroutine.resume(job)
        if not ok then N.CancelSearch(); return geterrorhandler()(result) end
        if coroutine.status(job) ~= "dead" then return C_Timer.After(0, Advance) end
        N.CancelSearch()
        if not result then return ns.Print(TEXT_UNAVAILABLE) end
        if mode == "optimize" then
            local index = 1
            local stops = Store().stops
            for i, stop in ipairs(stops) do
                if not stop.hidden then stops[i], index = result[index], index + 1 end
            end
            ns.Print(ns.L("Estimated travel time - %d min"):format(math.ceil(cost / 60)))
        else
            N.Go(result, true)
        end
        if done then done() end
    end
    Advance()
end

function N.Pause()
    if InCombatLockdown() then return end
    local engine = ns.Journeys
    local active = engine and engine.Guide.Current()
    local route = ns.ActiveWaypointRoute()
    if active and not active.details then
        ns.ClearWaypoint()
    elseif route then
        local saved = { stops = {}, again = route.again, title = route.title }
        for i = route.at, #route.stops do saved.stops[#saved.stops + 1] = Copy(route.stops[i]) end
        if route.again then
            for i = 1, route.at - 1 do saved.stops[#saved.stops + 1] = Copy(route.stops[i]) end
        end
        Store().paused = saved
        ns.ClearWaypoint()
    end
end

function N.Resume()
    if InCombatLockdown() then return end
    local engine = ns.Journeys
    if engine and engine.Guide.Stopped() and engine.Guide.Resume() then return true end
    local current = Store()
    local saved = current.paused
    if saved and N.Go(saved.stops, true, saved.again, saved.title) then current.paused = nil; return true end
end

function N.Back()
    local here = N.Here()
    local point = C_Map.GetUserWaypoint()
    for _, stop in ipairs(Store().recent) do
        local target = World(stop)
        local from = here and World(here)
        local near = target and from and target.c == from.c and (target.x - from.x)^2 + (target.y - from.y)^2 < 225
        if not near and not (point and point.uiMapID == stop[2] and
            math.abs(point.position.x * 100 - stop[3]) < 0.01 and math.abs(point.position.y * 100 - stop[4]) < 0.01) then
            return N.Go({ stop }, true)
        end
    end
    ns.Print(TEXT_EMPTY)
end

local function Active()
    local pin = C_Map.GetUserWaypoint()
    if not pin then return N.Here() end
    local placed = ns.placedWaypoint
    local x, y = pin.position.x * 100, pin.position.y * 100
    local label = placed and placed.map == pin.uiMapID and math.abs(placed.x - x) < 0.01 and math.abs(placed.y - y) < 0.01
        and placed.title or ns.L("Map Pin")
    return { label, pin.uiMapID, x, y }
end

function N.Command(text)
    local key = strtrim(text):lower()
    if key == "list" then N.Open()
    elseif key == "paste" then N.Open(); N.Paste()
    elseif key == "reset" then
        N.CancelSearch()
        local current = Store()
        current.stops, current.paused, current.loop, current.title = {}, nil, nil, nil
        ns.ClearWaypoint()
        if ns.Journeys then ns.Journeys.Guide.Forget() end
    elseif key == "back" then N.Back()
    elseif key == "pause" then N.Pause()
    elseif key == "resume" then N.Resume()
    elseif key == "share" then N.Share(Active())
    elseif key == "favorite" then
        local ok, why = N.Add(Active(), true)
        ns.Print(ok and ns.L("Waypoint saved.") or why)
    elseif key == "closest" or key == "fastest" or key == "optimize" then
        N.Search(key, key == "optimize" and N.Open or nil)
    else return false end
    if N.Refresh then N.Refresh() end
    return true
end

-- Public bridge uses normalized map coordinates. No other addon's global or commands are replaced.
ns.WaypointAPI = {}
function ns.WaypointAPI.AddWaypoint(map, x, y, options)
    if type(x) ~= "number" or type(y) ~= "number" or type(options or {}) ~= "table" then return false end
    local stop = { options and options.title or ns.L("Waypoint"), map, x * 100, y * 100 }
    if not Valid(stop) then return false, TEXT_BAD end
    if options and options.queue then return N.Add(stop) end
    return N.Go({ stop }, true)
end

function ns.WaypointAPI.PreviewRoute(text)
    if InCombatLockdown() then return false end
    local list, why, count = N.Parse(text)
    if not list then return false, why end
    N.Open(list, count)
    return true
end

-- Run with Lua 5.1 from the repository root: The Market's farm mode: its minimap spots, the stop you are on, what you
-- gathered lately and the Loot Session's clock, from Start Loop to each way a loop ends, and the Farm page's button.
local World = dofile("Tools/regression/market_world.lua")
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function Check(label, value) assert(value, label); checks = checks + 1 end

local SILVERLEAF, PEACEBLOOM, COPPER, TIN, SCHOOL = 1617, 1618, 1731, 1732, 180582
local START = 100000

-- A login: the account's saved data carried over, the route and the Loot Session as they are then.
local function Session(opts)
    local t = World.Setup({ scan = { [765] = 10, [2447] = 20, [2770] = 100, [2771] = 200, [6291] = 30 } })
    t.account, t.char = opts.account or t.account, opts.char or t.char
    t.now, t.playerMap = opts.now or START, 1
    t.playerAt = { GetXY = function() return t.x, t.y end }
    t.x, t.y = 0.5, 0.5
    local ns, env = t.ns, t.env

    ns.Glimmer = {
        C = { SPOT_SCALE = 1000 },
        NODES = { [SILVERLEAF] = { "herb", 1, "Silverleaf" }, [PEACEBLOOM] = { "herb", 1, "Peacebloom" },
            [COPPER] = { "ore", 1, "Copper Vein" }, [TIN] = { "ore", 65, "Tin Vein" } },
        Spots = { Load = function() return not t.combat end, Gathered = function() end },
        Target = { Skill = function() return 50 end },
        YieldNodes = function(on) t.yielded = on end,
    }
    ns.GlimmerSpots = { [1] = { SILVERLEAF, 100, 100, SILVERLEAF, 120, 100, SILVERLEAF, 900, 900, PEACEBLOOM, 200, 100,
        COPPER, 300, 300, TIN, 400, 400 }, [2] = { COPPER, 500, 500 } }
    ns.Professions = { GatherNodes = { Silverleaf = { "herb", 1, 765 }, Peacebloom = { "herb", 1, 2447 },
        ["Copper Vein"] = { "ore", 1, 2770 }, ["Tin Vein"] = { "ore", 65, 2771 } } }

    local listeners, route = {}, nil
    ns.OnWaypointRouteChange = function(fn) listeners[#listeners + 1] = fn end
    function t.Route(title, at, count)
        route, t.at, t.stops = title, at, count
        local mine = t.char.marketFarmLoop
        t.list = title and (t.lists and t.lists[title] or mine and mine.loop.stops) or nil
        for _, fn in ipairs(listeners) do fn(title, at, count) end
    end
    ns.WaypointRoute = function() return route end
    ns.WaypointRouteStops = function() return t.list end
    ns.WaypointRouteNear = function() end
    t.skips = {}
    ns.WaypointRouteSkip = function(count)
        t.skips[#t.skips + 1] = count
        t.Route(route, (t.at + count - 1) % t.stops + 1, t.stops)
    end
    ns.PlaceWaypointRoute = function(title, stops)
        if route then t.Route() end
        t.Route(title, 1, #stops)
        return true
    end
    ns.ClearWaypoint = function() t.cleared = true t.Route() end

    t.feedOn, t.counting, t.clicks = true, opts.counting or false, 0
    ns.LootFeed = {
        On = function() return t.feedOn end,
        Session = function() return {}, 0, 0, t.counting, { paused = t.paused } end,
        StartStop = function() t.counting, t.clicks, t.paused = not t.counting, t.clicks + 1, t.counting or nil end,
    }

    local S, changed = ns.MarketSettings, {}
    local Set = S.Set
    S.OnChange = function(fn) changed[#changed + 1] = fn end
    S.Set = function(k, v)
        Set(k, v)
        for _, fn in ipairs(changed) do fn(k, v) end
    end
    S.Set("enabled", true)
    S.Set("farmMode", opts.mode ~= false)

    t.wakes = {}
    env.C_Timer.NewTimer = function(seconds, fn)
        local timer = { seconds = seconds, fn = fn, Cancel = function(self) self.cancelled = true end }
        t.wakes[#t.wakes + 1] = timer
        return timer
    end
    t.tickers = {}
    env.C_Timer.NewTicker = function(_, fn)
        local ticker = { fn = fn, Cancel = function(self) self.cancelled = true end }
        t.tickers[#t.tickers + 1] = ticker
        return ticker
    end
    env.issecretvalue = function() return false end
    env.Ambiguate = function(name) return name end
    env.IsInGroup = function() return true end
    env.IsInRaid = function() return false end
    t.outbox = {}
    env.UnitGUID = function(unit) return unit == "player" and (opts.guid or "Player-1-0A") or nil end
    env.C_ChatInfo = { RegisterAddonMessagePrefix = function() end, InChatMessagingLockdown = function() return false end,
        SendAddonMessage = function(_, text) t.outbox[#t.outbox + 1] = text end }
    ns.SenderIs = function() return true end
    function t.Hear(id, x, y, ago)
        t.Fire("CHAT_MSG_ADDON", "NaowhFarm", ("1 G Player-1-0B 1 %d %d %d %d"):format(id, x * 10000, y * 10000,
            t.now - ago), "PARTY", "Pal Taps")
    end
    env.InCombatLockdown = function() return t.combat or false end
    env.UnitIsDeadOrGhost = function() return t.dead or false end
    env.UnitOnTaxi = function() return t.taxi or false end
    env.Minimap = {}
    t.M.Style = { ROUND = "round", GOLD_RGB = { r = 1, g = 0.82, b = 0 }, BORDER_RGB = { r = 0, g = 0, b = 0 },
        HERB_RGB = { r = 0, g = 1, b = 0 }, ORE_RGB = { r = 1, g = 0.5, b = 0 }, SKIN_RGB = {}, FISH_RGB = { r = 0, g = 0, b = 1 } }
    ns.Shared.Parts = { MinimapLayer = function(layer)
        t.layer = layer
        function layer:Set(map, spots, count, always)
            t.map, t.spots, t.count, t.always = map, spots, map and count or 0, always
        end
        return layer
    end }
    Load({ "NaowhForever_Market/FarmShare.lua", "NaowhForever_Market/FarmMode.lua", "NaowhForever_Market/UI/FarmPins.lua" }, env)
    t.Fire("PLAYER_LOGIN")
    t.F, t.Mode = t.M.Farm, t.M.FarmMode
    function t.Start(map, items, kind)
        t.F.Zone(map or 1, kind or "gather", items)
        t.F.StartLoop("Map " .. (map or 1) .. " loop")
        t.RunTimers()
    end
    function t.Spot(id, x)
        for _, spot in ipairs(t.Mode.spots) do
            if spot.id == id and (not x or math.abs(spot.x - x) < 1e-9) then return spot end
        end
    end
    return t
end

local off = Session({ mode = false })
off.Start()
Check("off, a loop shows no pins, listens to nothing and leaves the clock and Glimmer alone", off.layer == nil
    and not off.Listening("PLAYER_REGEN_ENABLED") and off.clicks == 0 and not off.yielded and #off.wakes == 0)
off.ns.MarketSettings.Set("farmMode", true)
off.RunTimers()
Check("turned on mid-loop, it starts with the loop that runs", off.count == 5 and off.counting and off.yielded)
off.ns.MarketSettings.Set("farmMode", false)
off.RunTimers()
Check("turned off mid-loop, all of it ends", off.count == 0 and not off.counting and not off.yielded
    and not off.Listening("PLAYER_REGEN_ENABLED"))

local t = Session({})
Check("on with no loop, it waits without pins or events", t.layer == nil and not t.Listening("PLAYER_ENTERING_WORLD"))
t.M.C.LOOP_STOPS = 1
t.Start(1, { [765] = true })
Check("every spot of what the loop gathers has a pin, past the loop's own stops", t.map == 1 and t.count == 3
    and #t.F.Running().stops == 1)
Check("and nothing else has", t.Spot(PEACEBLOOM) == nil and t.Spot(COPPER) == nil)
t.M.C.LOOP_STOPS = 25
t.Start(1)
Check("a node you cannot gather is left out", t.count == 5 and t.Spot(TIN) == nil)
Check("the stop you are on is picked out", t.Mode.next ~= nil
    and math.abs(t.Mode.next.x * 100 - t.F.Running().stops[1][3]) < 1e-9)
t.Route("Map 1 loop", 2, 5)
Check("and is the one spot with an arrow at any distance", t.spots[t.always] == t.Mode.next)
Check("and follows the route", math.abs(t.Mode.next.x * 100 - t.F.Running().stops[2][3]) < 1e-9)
t.F.Zone(2, "gather")
t.Route("Map 1 loop", 3, 5)
Check("looking at another zone changes no pin", t.map == 1 and t.count == 5 and t.Mode.next ~= nil)
Check("the clock was started once", t.counting and t.clicks == 1)

t.F.SetArea(1, { 0, 0, 0.25, 0.25 })
t.Start(1)
Check("an area keeps the pins inside it", t.count == 3 and t.Spot(SILVERLEAF, 0.9) == nil)
Check("starting again leaves the clock running", t.counting and t.clicks == 1)
t.F.SetArea(1, nil)
t.F.Zone(1, "gather")
t.Route("Map 1 loop", 1, 3)
Check("clearing the area mid-loop leaves the running loop's own", t.count == 3)
t.Start(1)

-- Gathers.
t.x, t.y = 0.121, 0.1
t.M.Runs.Record(SILVERLEAF, "herb", "a", { [765] = 1 })
local near, other = t.Spot(SILVERLEAF, 0.12), t.Spot(SILVERLEAF, 0.1)
Check("a gather fades the nearest spot of that node", t.Mode.Faded(near) and not t.Mode.Faded(other))
t.x = 0.5
t.M.Runs.Record(SILVERLEAF, "herb", "b", { [765] = 1 })
Check("one far from every spot fades nothing more", not t.Mode.Faded(other) and not t.Mode.Faded(t.Spot(SILVERLEAF, 0.9)))
local wake = t.wakes[#t.wakes]
Check("a timer waits for it to come back", not wake.cancelled and wake.seconds == t.M.C.PICKED_FADE + 1)
t.now = t.now + wake.seconds
wake.fn()
Check("ten minutes on it is back, with no timer left", not t.Mode.Faded(near) and t.wakes[#t.wakes] == wake)

-- Pins.
local pin = { level = 3, ring = {}, dot = {}, SetSize = function(self, w) self.w = w end,
    SetFrameLevel = function(self, l) self.l = l end, SetAlpha = function(self, a) self.a = a end }
pin.ring.SetVertexColor = function(_, r) pin.ringRed = r end
pin.dot.SetVertexColor = function() end
local function Painted(spot)
    for i, each in ipairs(t.spots) do
        if each == spot then t.layer.paint(pin, t.spots, i) end
    end
end
near.picked = t.now
t.Mode.next = other
Painted(near)
Check("a gathered spot's pin is faded", pin.a < 1 and pin.ringRed == 0)
Painted(other)
Check("the next stop's is ringed in gold, larger and on top", pin.a == 1 and pin.ringRed == 1 and pin.l == 4
    and pin.w == 15)

local arrow = { level = 3, rim = { SetSize = function() end }, SetSize = pin.SetSize, SetFrameLevel = pin.SetFrameLevel }
arrow.head = { SetVertexColor = function(_, r, g) arrow.red, arrow.green = r, g end }
for i, spot in ipairs(t.spots) do
    if spot == other then
        t.layer.edge.paint(arrow, t.spots, i)
        Check("the next stop's arrow is gold and larger", arrow.red == 1 and arrow.green == 0.82 and arrow.w == 18)
    elseif spot == near then
        t.layer.edge.paint(arrow, t.spots, i)
        Check("another's is its kind's color, and none points to a gathered spot", arrow.red == 0 and arrow.green == 1
            and arrow.w == 12 and t.layer.edge.skip(t.spots, i))
    end
end

-- Each way a loop ends.
t.Route()
t.RunTimers()
Check("clearing the waypoint ends it: no pins, Glimmer's icons back, the clock paused", t.count == 0 and not t.yielded
    and not t.counting and #t.Mode.spots == 0 and t.Mode.next == nil)
t.Route("Map 1 loop", 1, 5)
t.RunTimers()
Check("a loop Journeys takes up again after a death brings it back", t.count == 5 and t.counting and t.yielded)
t.Route("Training run", 1, 2)
t.RunTimers()
Check("another route ends it", t.count == 0 and not t.counting)

t.counting, t.clicks = true, 0
t.Start(1)
t.Route()
t.RunTimers()
Check("a session already running is neither started nor paused", t.counting and t.clicks == 0)
t.counting = false
t.Start(1)
t.counting = false
t.Route()
t.RunTimers()
Check("one you paused yourself stays paused", not t.counting)
t.feedOn, t.clicks = false, 0
t.Start(1)
Check("with the Loot Feed off its clock is left alone", t.clicks == 0 and t.count == 5)
t.feedOn = true
t.ns.LootFeed = nil
t.Start(1)
t.Route()
t.RunTimers()
Check("and without Quality of Life's Loot Feed nothing breaks", t.count == 0)

-- A reload.
local before = Session({})
before.x, before.y = 0.1, 0.1
before.M.Runs.Record(SILVERLEAF, "herb", "a", { [765] = 1 })
before.Start(1)
Check("what you gathered before the loop is faded from the start", before.Mode.Faded(before.Spot(SILVERLEAF, 0.1)))
local function Reload(counting)
    return Session({ account = before.account, char = before.char, now = START + 60, counting = counting })
end
local after = Reload(true)
Check("after a reload nothing shows until the route is back", after.layer == nil)
after.Route("Map 1 loop", 2, 5)
after.RunTimers()
Check("once Journeys resumes it, pins, stop and fades are back", after.count == 5 and after.Mode.next
    and after.Mode.Faded(after.Spot(SILVERLEAF, 0.1)) and after.counting and after.clicks == 0)
after.Route()
after.RunTimers()
Check("and the clock farm mode started before it is still paused at the end", not after.counting)

before.Start(1)
before.char.marketFarmMode.session = true
after = Reload(true)
after.RunTimers()
Check("a plain route is gone after a reload, so its clock is paused", not after.counting and after.layer == nil)

after = Reload(false)
after.combat = true
after.Route("Map 1 loop", 1, 5)
Check("reloaded in a fight the spots cannot load yet", after.count == 0)
after.combat = false
after.Fire("PLAYER_REGEN_ENABLED")
Check("and do when it ends", after.count == 5)

-- Coming back to a spot you gathered.
local back = Session({})
back.Start(1)
Check("with nothing gathered no ticker runs", #back.tickers == 0)
back.x, back.y = 0.3, 0.3
back.M.Runs.Record(COPPER, "ore", "a", { [2770] = 1 })
local watch = back.tickers[1]
Check("a gather starts one", #back.tickers == 1)
local function Counts(id)
    local node = back.account.marketRespawns and back.account.marketRespawns[id]
    return node and node.up[1] or 0, node and node.empty[1] or 0
end
local function Go(x)
    back.x, back.now = x, back.now + 10
    watch.fn()
end
back.M.Runs.Record(COPPER, "ore", "a", { [2770] = 1 })
Go(0.31)
Go(0.3)
Check("a vein mined again before you leave it counts nothing", Counts(COPPER) == 0 and select(2, Counts(COPPER)) == 0)
Go(0.4)
Go(0.3)
Check("you are at it, which says nothing yet", select(2, Counts(COPPER)) == 0)
Go(0.4)
Check("leaving it with nothing gathered is an empty visit", select(2, Counts(COPPER)) == 1)
Go(0.32)
Go(0.4)
Check("a pass farther than a stop's reach is no visit", select(2, Counts(COPPER)) == 1)
for _, state in ipairs({ "combat", "dead", "taxi" }) do
    Go(0.3)
    back[state] = true
    Go(0.31)
    back[state] = false
    Go(0.4)
end
Check("nor is one cut into by a fight, a death or a flight", select(2, Counts(COPPER)) == 1)
Go(0.3)
back.M.Runs.Record(COPPER, "ore", "b", { [2770] = 1 })
Go(0.4)
Check("a gather when you come back is an up visit, and no empty one", Counts(COPPER) == 1 and select(2, Counts(COPPER)) == 1)
back.Route()
watch.fn()
Check("the ticker stops with the loop", watch.cancelled)
back.Start(1)
Check("and starts with the next, for what you gathered before it", #back.tickers == 2 and not back.tickers[2].cancelled)
back.now = back.now + 3600
back.tickers[2].fn()
Check("until an hour after your last gather", back.tickers[2].cancelled)

-- Pools.
local fish = Session({})
fish.M.FISH_CATCHES = { [1] = { 6291, 100 } }
fish.ns.FishingLevels = { [1] = { 1, 25 } }
fish.account.marketPools = { [1] = { { id = SCHOOL, x = 0.3, y = 0.4, last = START - 30 },
    { id = SCHOOL, x = 0.6, y = 0.4, last = START - 7200 } } }
fish.Start(1, nil, "fish")
Check("a fishing loop shows its pools, the one just fished faded", fish.count == 2 and fish.Mode.Faded(fish.Spot(SCHOOL, 0.3))
    and not fish.Mode.Faded(fish.Spot(SCHOOL, 0.6)))
table.insert(fish.account.marketPools[1], { id = SCHOOL, x = 0.8, y = 0.8, last = START })
fish.F.Gathered()
Check("pools are not watched", #fish.tickers == 0)
Check("a pool found on the way joins them", fish.count == 3 and fish.Mode.Faded(fish.Spot(SCHOOL, 0.8)))

-- Camps.
local skin = Session({})
skin.M.SKIN_CREATURES = { [113] = { 5, 7, 100, "Stonetusk Boar" } }
skin.M.SKIN_LOOT = { [100] = { 765, 100, 1, 1 } }
skin.F.camps = { [1] = { 113, 300, 300, 4 } }
skin.Start(1)
Check("camps on the loop have pins too", skin.Spot(113) and skin.Spot(113).kind == "skin" and skin.count == 6)

-- Skipping stops that are likely still empty.
local function Skipper(learned)
    local s = Session({})
    if learned then
        s.account.marketRespawns = { [SILVERLEAF] = { kind = "herb", up = { [5] = 10 }, empty = { 10, 10, 10 } } }
    end
    s.ns.MarketSettings.Set("farmSkip", true)
    s.Start(1)
    s.loop = s.F.Running().stops
    function s.Pick(first, last, ago)
        for i = first, last do
            for _, spot in ipairs(s.Mode.spots) do
                if math.abs(spot.x * 100 - s.loop[i][3]) < 1e-6 and math.abs(spot.y * 100 - s.loop[i][4]) < 1e-6 then
                    spot.id, spot.ids, spot.kind, spot.picked = SILVERLEAF, { SILVERLEAF }, "herb", s.now - (ago or 0)
                end
            end
        end
    end
    function s.Go(at)
        s.skips = {}
        s.Route("Map 1 loop", at, #s.loop)
        s.RunTimers()
        return s.at, #s.skips
    end
    return s
end

local skip = Skipper(true)
local FADE = skip.M.Respawn.Fade(SILVERLEAF, "herb")
Check("the loop has five stops and the herb a learned wait", #skip.loop == 5 and FADE == 900)
local at, jumps = skip.Go(2)
Check("nothing gathered, no stop is skipped", at == 2 and jumps == 0)
skip.Pick(3, 4)
at, jumps = skip.Go(3)
Check("two empty stops are passed in one jump", at == 5 and jumps == 1 and skip.skips[1] == 2)
skip.Pick(5, 5)
at = skip.Go(5)
Check("half the loop skipped, the next empty stop of the lap is visited", at == 5)
at = skip.Go(1)
Check("the lap starts over at the first stop", at == 1)
skip.Pick(5, 5, FADE + 1)
at = skip.Go(3)
Check("with skips of its own", at == 5)
skip.Pick(3, 5, FADE + 1)
skip.Go(1)
skip.Pick(4, 4)
at = skip.Go(4)
Check("one skip", at == 5)
skip.Pick(1, 1)
at, jumps = skip.Go(1)
Check("and another after the wrap", at == 2 and jumps == 1)
skip.ns.MarketSettings.Set("farmSkip", false)
skip.Pick(1, 1)
Check("off, an empty stop is visited", skip.Go(1) == 1)
skip.ns.MarketSettings.Set("farmSkip", true)
Check("turned on at an empty stop, it moves on", skip.at == 2)

skip = Skipper(true)
skip.Pick(1, 5)
at, jumps = skip.Go(2)
Check("with every stop empty it stays where it is", at == 2 and jumps == 0)

skip = Skipper(true)
skip.Pick(5, 5)
at = skip.Go(5)
Check("a skip from the last stop goes to the first", at == 1)

skip = Skipper(true)
skip.x, skip.y = skip.loop[2][3] / 100, skip.loop[2][4] / 100
skip.Pick(2, 2, FADE - 5)
Check("five seconds short where you stand is still empty", skip.Go(2) == 3)
skip = Skipper(true)
skip.x, skip.y = 0.5, 0.5
skip.Pick(2, 2, FADE - 5)
Check("but back by the time you have ridden there", skip.Go(2) == 2)

skip = Skipper(false)
skip.Pick(2, 2)
Check("a node nobody has learned is never skipped", skip.Go(2) == 2)

skip = Skipper(true)
skip.Pick(2, 2)
skip.skips = {}
skip.Route("Map 1 loop", 2, 5)
skip.Route("Training run", 1, 3)
skip.RunTimers()
Check("a route placed before the skip is left alone", #skip.skips == 0 and skip.at == 1)
skip.Route()
skip.RunTimers()
Check("and so is no route", #skip.skips == 0)

-- Two nodes on one spawn, and a herb beside a vein.
local SILVER = 1733
local twin = Session({})
twin.ns.Glimmer.NODES[SILVER] = { "ore", 1, "Silver Vein" }
twin.ns.Professions.GatherNodes["Silver Vein"] = { "ore", 1, 2775 }
twin.ns.GlimmerSpots = { [1] = { SILVERLEAF, 300, 300, COPPER, 300, 300, SILVER, 300, 300, COPPER, 600, 600 } }
twin.Start(1)
Check("two veins on one spawn are one spot, a herb there another", twin.count == 3)
local both = twin.Spot(COPPER, 0.3)
Check("named for both", twin.F.SpotNames(both) == "Copper Vein, Silver Vein")
for i, stop in ipairs(twin.F.Running().stops) do
    twin.Route("Map 1 loop", i, #twin.F.Running().stops)
    Check("a stop finds its own node", twin.F.SpotNames(twin.Mode.next):find(stop[1], 1, true))
end
twin.x, twin.y = 0.3, 0.3
twin.M.Runs.Record(SILVER, "ore", "a", { [2775] = 1 })
Check("gathering either fades the spawn and not the herb", twin.Mode.Faded(both) and both.id == SILVER
    and not twin.Mode.Faded(twin.Spot(SILVERLEAF)))
twin.now, twin.x = twin.now + 10, 0.4
twin.tickers[1].fn()
twin.now, twin.x = twin.now + 10, 0.3
twin.tickers[1].fn()
twin.M.Runs.Record(COPPER, "ore", "b", { [2770] = 1 })
twin.now, twin.x = twin.now + 10, 0.4
twin.tickers[1].fn()
local counts = twin.account.marketRespawns
Check("coming back to the other one is an up visit, and no empty one", counts[SILVER].up[1] == 1
    and not next(counts[SILVER].empty) and not counts[COPPER])

-- A route that is not in the loop's own order, or not the loop at all.
local turned = Session({})
turned.Start(1)
local order = turned.F.Running().stops
turned.Route()
turned.lists = { ["Map 1 loop"] = { order[3], order[4], order[5], order[1], order[2] } }
turned.Route("Map 1 loop", 1, 5)
Check("resumed from a pause, farm mode follows the route's order", turned.count == 5
    and math.abs(turned.Mode.next.x * 100 - order[3][3]) < 1e-9)
turned.Route()
turned.lists = { ["Map 1 loop"] = { order[1], order[2], order[3], order[4], order[5], order[1], order[2] } }
turned.Route("Map 1 loop", 7, 7)
turned.RunTimers()
Check("an older loop of the zone is not the one you started", turned.count == 0 and not turned.F.Running())

-- A session you paused yourself.
local quiet = Session({})
quiet.Start(1)
quiet.ns.LootFeed.StartStop()
local kept = Session({ account = quiet.account, char = quiet.char })
kept.paused = true
kept.Route("Map 1 loop", 2, 5)
kept.RunTimers()
Check("paused by you, it stays paused over a reload", kept.count == 5 and not kept.counting)
kept.Route()
kept.RunTimers()
kept.Route("Map 1 loop", 2, 5)
kept.RunTimers()
Check("and over a death", not kept.counting)
kept.Start(1)
Check("and starts with your next loop", kept.counting)

-- What your party gathered.
local pal = Session({})
pal.ns.MarketSettings.Set("farmShare", true)
pal.Hear(COPPER, 0.301, 0.3, 120)
pal.Start(1)
local vein = pal.Spot(COPPER)
Check("a vein a party member mined before the loop is faded", pal.Mode.Faded(vein) and vein.by == "Pal Taps")
local herb = pal.Spot(SILVERLEAF, 0.9)
pal.Hear(SILVERLEAF, 0.9, 0.9, 5)
Check("and a herb they pick while it runs", pal.Mode.Faded(herb) and herb.picked == pal.now - 5)
pal.Hear(SILVERLEAF, 0.9, 0.9, 60)
Check("an older one does not turn it back", herb.picked == pal.now - 5)
Check("nor is it one of your runs", #pal.M.Runs.List() == 0)
pal.now, pal.x, pal.y = pal.now + 10, 0.9, 0.9
pal.M.Runs.Record(SILVERLEAF, "herb", "a", { [765] = 1 })
Check("gathered by you, it is yours", herb.picked == pal.now and herb.by == nil)
local ticker = pal.tickers[1]
pal.now, pal.x = pal.now + 10, 0.8
ticker.fn()
pal.now, pal.x = pal.now + 10, 0.9
ticker.fn()
pal.Hear(SILVERLEAF, 0.9, 0.9, 0)
pal.now, pal.x = pal.now + 10, 0.8
ticker.fn()
Check("one taken from under you is no empty visit", not pal.account.marketRespawns)
pal.now, pal.x = pal.now + 10, 0.9
ticker.fn()
pal.now, pal.x = pal.now + 10, 0.8
ticker.fn()
Check("coming back to it empty is, from when they took it",
    pal.account.marketRespawns[SILVERLEAF].empty[1] == 1)
pal.Hear(TIN, 0.4, 0.4, 5)
pal.Route()
pal.Hear(COPPER, 0.3, 0.3, 5)
Check("with no loop a message only waits for the next", #pal.Mode.spots == 0)

skip = Skipper(true)
skip.ns.MarketSettings.Set("farmShare", true)
skip.Pick(2, 2, FADE + 60)
skip.Pick(5, 5, FADE + 60)
skip.Go(2)
Check("your stop is up", skip.at == 2)
skip.Hear(SILVERLEAF, skip.loop[2][3] / 100, skip.loop[2][4] / 100, 1)
Check("until a party member takes it", skip.at == 3)
skip.Hear(SILVERLEAF, skip.loop[5][3] / 100, skip.loop[5][4] / 100, 1)
Check("one they take elsewhere leaves you where you are", skip.at == 3)

-- Two on one loop, each told what the other says.
local function Pair(share)
    local a, b = Session({}), Session({ guid = "Player-1-0B" })
    local function Tell(from, to)
        local said = from.outbox
        from.outbox = {}
        for _, text in ipairs(said) do to.Fire("CHAT_MSG_ADDON", "NaowhFarm", text, "PARTY", "Pal Taps") end
        return #said
    end
    local function Talk()
        for round = 1, 20 do
            local said = Tell(a, b) + Tell(b, a)
            a.RunTimers()
            b.RunTimers()
            if said == 0 and #a.outbox + #b.outbox == 0 then return round end
        end
    end
    for _, each in ipairs({ a, b }) do
        each.ns.MarketSettings.Set("farmShare", share)
        each.ns.GlimmerSpots = { [1] = { SILVERLEAF, 300, 300, SILVERLEAF, 500, 300, SILVERLEAF, 700, 300, SILVERLEAF, 700, 600,
            SILVERLEAF, 500, 600, SILVERLEAF, 300, 600 } }
    end
    return a, b, Talk
end

local a, b, Talk = Pair(false)
a.Start(1)
b.Start(1)
Talk()
Check("not sharing, both ride to the same stop", a.at == 1 and b.at == 1)

a, b, Talk = Pair(true)
a.Start(1)
b.Start(1)
Check("starting in the same second, they settle", Talk())
Check("on different stops, the lower GUID on the first", a.at == 1 and b.at == 2)
a.now, b.now = a.now + 30, b.now + 30
a.Route("Map 1 loop", 2, 6)
a.RunTimers()
Talk()
Check("done with it, that one goes past the other's stop", a.at == 3 and b.at == 2)
b.now = b.now + 30
b.Route("Map 1 loop", 3, 6)
b.RunTimers()
Talk()
Check("and the other past theirs", a.at == 3 and b.at == 4)
local apart = 0
for turn = 1, 40 do
    local each = turn % 2 == 1 and a or b
    a.now, b.now = a.now + 20, b.now + 20
    each.Route("Map 1 loop", each.at % 6 + 1, 6)
    each.RunTimers()
    Check("lap after lap they settle", Talk())
    if a.at ~= b.at then apart = apart + 1 end
end
Check("always apart", apart == 40)
a.Route()
a.RunTimers()
Talk()
b.Route("Map 1 loop", 1, 6)
b.RunTimers()
Check("one stopping leaves every stop to the other", b.at == 1)

local solo = Session({})
solo.ns.MarketSettings.Set("farmShare", true)
solo.Start(1)
local stops = solo.F.Running().stops
local function Taken(i)
    solo.Fire("CHAT_MSG_ADDON", "NaowhFarm", ("1 N Player-1-0B 1 %d %d %d"):format(stops[i][3] * 100, stops[i][4] * 100,
        solo.now - 1), "PARTY", "Pal Taps")
end
solo.skips = {}
Taken(3)
Check("a claim elsewhere moves nobody", #solo.skips == 0)
Taken(1)
Check("one made before yours on your stop does", #solo.skips == 1 and solo.at ~= 1)

-- The Farm page's button, on frames that take any call.
local page = Session({})
local function Widget()
    local w = { scripts = {} }
    return setmetatable(w, { __index = function(_, key)
        if key == "SetScript" then return function(_, name, fn) w.scripts[name] = fn end end
        if key == "GetWidth" or key == "GetHeight" then return function() return 700 end end
        if key == "GetSize" then return function() return 700, 500 end end
        if key == "GetFrameLevel" then return function() return 1 end end
        if key == "IsShown" then return function() return false end end
        if key:match("^Create") then return Widget end
        if key:match("^%u") then return function() end end
    end })
end
local made, ticks = {}, {}
local env, ns = page.env, page.ns
env.CreateFrame = function() return Widget() end
env.C_Map.GetMapArtLayers = function()
    return { { layerWidth = 1000, layerHeight = 600, tileWidth = 256, tileHeight = 256 } }
end
env.C_Map.GetMapArtLayerTextures = function() return {} end
local colour = { r = 1, g = 1, b = 1 }
ns.THEME = { fg = colour, muted = colour, accent = colour }
ns.Solid, ns.Border, ns.PrimaryButton = Widget, function() end, function() end
ns.Font = Widget
ns.Button = function(_, text, _, _, click)
    local button = Widget()
    button.text, button.click = text, click
    made[text] = button
    return button
end
ns.SetButtonText = function(button, text) button.text = text end
ns.Tooltip = function(frame)
    if frame.key then ticks[frame.key] = frame end
end
ns.UI.SlimScroll = Widget
local St = page.M.Style
for key, value in pairs({ TEXT_SIZE = 12, SMALL_SIZE = 10, TITLE_SIZE = 14, BUTTON_H = 20, SCROLLBAR = 4, WINDOW_PAD = 10,
    PANEL_FILL = 0.1, PICKED_FILL = 0.1, RED_RGB = colour, TICK = "tick" }) do St[key] = value end
St.Enable = function(button, on) button.enabled = on end
ns.Shared.Parts.ItemIcon = function()
    local icon = Widget()
    icon.texture = Widget()
    return icon
end
ns.Shared.Parts.RowBands = function(row) row.stripe, row.hover = Widget(), Widget() end
ns.Shared.Parts.Coins = tostring
page.M.Pages, page.M.Dock = {}, { AtAuction = function() return false end }
page.M.Spark = { New = function()
    local spark = Widget()
    spark.label = Widget()
    return spark
end }
Load({ "NaowhForever_Market/UI/Farm.lua" }, env)
local Farm = page.M.Pages.farm
Farm.Build(Widget())
Farm.Show()
local button = made["Start Loop"]
Check("the button starts a loop", button.text == "Start Loop" and button.enabled)
button.click()
page.RunTimers()
Check("then stops it", button.text == "Stop Loop" and page.F.Running() and page.count == 5)
button.click()
page.RunTimers()
Check("clearing the waypoint, and starts one again", page.cleared and button.text == "Start Loop" and page.count == 0)
button.click()
page.Route("Map 2 loop", 1, 1)
Check("a route from elsewhere gives Start Loop back", button.text == "Start Loop")
local tick = ticks.farmMode
tick.tick, tick.label = Widget(), Widget()
page.Route("Map 1 loop", 1, 5)
tick.scripts.OnClick(tick)
page.RunTimers()
ticks.farmSkip.tick, ticks.farmSkip.label = Widget(), Widget()
ticks.farmSkip.scripts.OnClick(ticks.farmSkip)
Check("and the one under it turns skipping on", ns.MarketSettings.Get("farmSkip"))
Check("the tick turns farm mode off under a running loop, which goes on", page.count == 0 and button.text == "Stop Loop")

print("market farm mode: " .. checks .. " checks passed")

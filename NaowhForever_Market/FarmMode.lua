-- FarmMode.lua: while Start Loop's loop runs, every spot of what it gathers, the stop you are on, what you gathered lately and the Loot Session's clock (Market.FarmMode).
local ns = _G.NaowhForever

local Market = ns.Market
local C = Market.C
local S = Market.Settings
local Farm, Runs, Respawn, Share = Market.Farm, Market.Runs, Market.Respawn, Market.FarmShare

local STORE = "marketFarmMode"
local PERCENT = 100
local SAME_SPOT = 0.01
local LOGIN_SETTLE = 5
local LOOK_EVERY = 1
local SKIP_SHARE = 0.5
local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }

local loop, stops, at, wake, events, looking
local skipped = 0

local Mode = { spots = {} }
Market.FarmMode = Mode

function Mode.Loop()
    return loop
end

function Mode.Faded(spot)
    return spot.picked ~= nil and time() - spot.picked < Respawn.Fade(spot.id, spot.kind)
end

local function Watching()
    if not loop or loop.kind == "fish" then return false end
    local now = time()
    for _, spot in ipairs(Mode.spots) do
        if Respawn.Watched(spot, now) then return true end
    end
    return false
end

local function Look()
    if not Watching() then
        looking:Cancel()
        looking = nil
        return
    end
    if InCombatLockdown() or UnitIsDeadOrGhost("player") or UnitOnTaxi("player") then
        return Respawn.Forget(Mode.spots)
    end
    local here = Farm.Here(loop.map)
    if not here then return end
    local width, height = C_Map.GetMapWorldSize(loop.map)
    Respawn.Look(Mode.spots, here.x, here.y, width, height, time())
end

local function Redraw()
    if wake then wake:Cancel() end
    wake = nil
    local first
    for _, spot in ipairs(Mode.spots) do
        if Mode.Faded(spot) then
            local back = spot.picked + Respawn.Fade(spot.id, spot.kind)
            first = math.min(first or back, back)
        end
    end
    if first then wake = C_Timer.NewTimer(first - time() + 1, Redraw) end
    if not looking and Watching() then looking = C_Timer.NewTicker(LOOK_EVERY, Look) end
    if Mode.OnChange then Mode.OnChange() end
end

local function SpotAt(i)
    local stop = stops and stops[i]
    local here
    for _, spot in ipairs(stop and Mode.spots or {}) do
        if math.abs(spot.x * PERCENT - stop[3]) < SAME_SPOT and math.abs(spot.y * PERCENT - stop[4]) < SAME_SPOT then
            if Farm.SpotNames(spot):find(stop[1], 1, true) then return spot end
            here = here or spot
        end
    end
    return here
end

local function Aim()
    Mode.next = SpotAt(at)
end

local function LikelyEmpty(spot, here, width, height)
    if not spot or not Mode.Faded(spot) or not Respawn.Learned(spot.id, spot.kind) then return false end
    local ride = 0
    if here then
        local dx, dy = (spot.x - here.x) * width, (spot.y - here.y) * height
        ride = math.sqrt(dx * dx + dy * dy) / C.TRAVEL_SPEED
    end
    return spot.picked + Respawn.Fade(spot.id, spot.kind) - time() > ride
end

local function Claimed(i)
    local stop = stops[i]
    return Share.Claimed(loop.map, stop[3] / PERCENT, stop[4] / PERCENT)
end

local function Settle()
    if not loop then return Share.Release() end
    if not at then return end
    local skipping = S.Get("farmSkip")
    local here, count = Farm.Here(loop.map), #stops
    local width, height = C_Map.GetMapWorldSize(loop.map)
    for ahead = 0, math.floor(count * SKIP_SHARE) - skipped do
        local i = (at + ahead - 1) % count + 1
        if not Claimed(i) and not (skipping and LikelyEmpty(SpotAt(i), here, width, height)) then
            if ahead > 0 then
                skipped = skipped + ahead
                return ns.WaypointRouteSkip(ahead)
            end
            break
        end
    end
    local stop = stops[at]
    Share.Claim(loop.map, stop[3] / PERCENT, stop[4] / PERCENT)
end

local function Nearest(id, x, y)
    local width, height = C_Map.GetMapWorldSize(loop.map)
    local best, pick = C.LOOP_GATHER_NEAR * C.LOOP_GATHER_NEAR, nil
    for _, spot in ipairs(Mode.spots) do
        if tContains(spot.ids, id) then
            local dx, dy = (spot.x - x) * width, (spot.y - y) * height
            local d = dx * dx + dy * dy
            if d <= best then best, pick = d, spot end
        end
    end
    return pick
end

local function Heard(gather)
    local spot = gather.map == loop.map and Nearest(gather.id, gather.x, gather.y)
    if not spot or gather.when <= (spot.picked or 0) then return end
    spot.id, spot.picked, spot.by, spot.left, spot.near = gather.id, gather.when, gather.by, nil, nil
    return spot
end

local function Fill()
    wipe(Mode.spots)
    if loop then
        Farm.RunningSpots(loop, Mode.spots)
        local since = time() - Respawn.SPAN
        for _, run in ipairs(Runs.List()) do
            if run.last < since then break end
            for _, event in ipairs(run.events) do
                local when = run.start + event.t
                local spot = when > since and event.x and event.map == loop.map and Nearest(event.id, event.x, event.y)
                if spot and when > (spot.picked or 0) then spot.id, spot.picked = event.id, when end
            end
        end
        for _, gather in ipairs(Share.List()) do
            if gather.when > since then Heard(gather) end
        end
    end
    Aim()
end

local function SyncSession()
    local kept = ns.Shared.CharacterData(STORE, loop ~= nil)
    local Feed = ns.LootFeed
    if not kept or not loop and not kept.session then return end
    if not (Feed and Feed.On()) then
        if not loop then kept.session = nil end
        return
    end
    local _, _, _, counting, session = Feed.Session()
    if not loop then
        kept.session = nil
        if counting then
            Feed.StartStop()
            kept.paused = true
        end
        return
    end
    if not counting and not (session.paused and loop.clocked and not kept.paused) then
        kept.session = true
        Feed.StartStop()
    end
    loop.clocked, kept.paused = true, nil
end

local function OnEvent(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if #Mode.spots > 0 then return end
        Fill()
    end
    Redraw()
end

local function Listen()
    if loop and not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    if not events then return end
    events:UnregisterAllEvents()
    for _, event in ipairs(loop and EVENTS or {}) do events:RegisterEvent(event) end
end

local function Update()
    local run = Market.On() and S.Get("farmMode") and Farm.Running() or nil
    if run ~= loop then
        loop, stops = run, run and ns.WaypointRouteStops()
        skipped = 0
        Listen()
        Fill()
        C_Timer.After(0, SyncSession)
    elseif not run then
        return
    else
        stops = ns.WaypointRouteStops()
        Aim()
    end
    Redraw()
end

function Farm.OnGathered(id)
    if not loop then return end
    local here = id and Farm.Here(loop.map)
    if here then
        local spot = Nearest(id, here.x, here.y)
        if spot then
            Respawn.Picked(spot, time())
            spot.id, spot.by = id, nil
        end
    elseif loop.kind == "fish" then
        Fill()
    end
    Redraw()
end

function Share.OnGathered(gather)
    local spot = loop and Heard(gather)
    if not spot then return end
    Redraw()
    if spot == Mode.next then Settle() end
end

function Share.OnClaimed()
    if loop and at and Claimed(at) then Settle() end
end

ns.OnWaypointRouteChange(function(_, stop)
    if stop and at and stop < at then skipped = stop - 1 end
    at = stop
    local was = loop
    Update()
    if loop or was then C_Timer.After(0, Settle) end
end)
S.OnChange(function(key)
    if key == "farmMode" or key == "enabled" then Update() end
    if key == "farmMode" or key == "farmSkip" or key == "farmShare" then Settle() end
end)
ns.OnApply(Update)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function() C_Timer.After(LOGIN_SETTLE, SyncSession) end)

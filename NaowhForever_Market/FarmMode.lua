-- FarmMode.lua: while Start Loop's loop runs, every spot of what it gathers, the stop you are on, what you gathered lately and the Loot Session's clock (Market.FarmMode).
local ns = _G.NaowhForever

local Market = ns.Market
local C = Market.C
local S = Market.Settings
local Farm, Runs = Market.Farm, Market.Runs

local STORE = "marketFarmMode"
local PERCENT = 100
local SAME_SPOT = 0.01
local LOGIN_SETTLE = 5
local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }

local loop, at, wake, events

local Mode = { spots = {} }
Market.FarmMode = Mode

function Mode.Loop()
    return loop
end

function Mode.Faded(spot)
    return spot.picked ~= nil and time() - spot.picked < C.PICKED_FADE
end

local function Redraw()
    if wake then wake:Cancel() end
    wake = nil
    local first
    for _, spot in ipairs(Mode.spots) do
        if Mode.Faded(spot) then first = math.min(first or spot.picked, spot.picked) end
    end
    if first then wake = C_Timer.NewTimer(first + C.PICKED_FADE - time() + 1, Redraw) end
    if Mode.OnChange then Mode.OnChange() end
end

local function Aim()
    Mode.next = nil
    local stop = loop and loop.stops[at]
    for _, spot in ipairs(stop and Mode.spots or {}) do
        if math.abs(spot.x * PERCENT - stop[3]) < SAME_SPOT and math.abs(spot.y * PERCENT - stop[4]) < SAME_SPOT then
            Mode.next = spot
            return
        end
    end
end

local function Mark(id, x, y, when)
    local width, height = C_Map.GetMapWorldSize(loop.map)
    local best, pick = C.LOOP_GATHER_NEAR * C.LOOP_GATHER_NEAR, nil
    for _, spot in ipairs(Mode.spots) do
        if spot.id == id then
            local dx, dy = (spot.x - x) * width, (spot.y - y) * height
            local d = dx * dx + dy * dy
            if d <= best then best, pick = d, spot end
        end
    end
    if pick then pick.picked = math.max(pick.picked or 0, when) end
end

local function Fill()
    wipe(Mode.spots)
    if loop then
        Farm.RunningSpots(loop, Mode.spots)
        local since = time() - C.PICKED_FADE
        for _, run in ipairs(Runs.List()) do
            if run.last < since then break end
            for _, event in ipairs(run.events) do
                local when = run.start + event.t
                if when > since and event.x and event.map == loop.map then Mark(event.id, event.x, event.y, when) end
            end
        end
    end
    Aim()
end

local function SyncSession()
    local kept = ns.Shared.CharacterData(STORE, loop ~= nil)
    local Feed = ns.LootFeed
    if not kept or not loop and not kept.session then return end
    local counting = Feed and Feed.On() and select(4, Feed.Session())
    if not loop then
        kept.session = nil
        if counting then Feed.StartStop() end
    elseif Feed and Feed.On() and not counting then
        kept.session = true
        Feed.StartStop()
    end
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
        loop = run
        Listen()
        Fill()
        C_Timer.After(0, SyncSession)
    elseif not run then
        return
    else
        Aim()
    end
    Redraw()
end

function Farm.OnGathered(id)
    if not loop then return end
    local here = id and Farm.Here(loop.map)
    if here then
        Mark(id, here.x, here.y, time())
    elseif loop.kind == "fish" then
        Fill()
    end
    Redraw()
end

ns.OnWaypointRouteChange(function(_, stop)
    at = stop
    Update()
end)
S.OnChange(function(key)
    if key == "farmMode" or key == "enabled" then Update() end
end)
ns.OnApply(Update)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function() C_Timer.After(LOGIN_SETTLE, SyncSession) end)

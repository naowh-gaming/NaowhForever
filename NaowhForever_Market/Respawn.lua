-- Respawn.lua: how often a node you gathered was up again when you came back, by how long you were away, and how long that keeps it faded (Market.Respawn).
local ns = _G.NaowhForever

local Market = ns.Market
local C = Market.C

local STORE = "marketRespawns"
local HALF = 0.5

local fades = {}

local Respawn = { SPAN = C.RESPAWN_STEP * C.RESPAWN_STEPS }
Market.Respawn = Respawn

local function Step(elapsed)
    return math.floor(elapsed / C.RESPAWN_STEP) + 1
end

local function Note(id, kind, elapsed, up)
    local step = Step(elapsed)
    if step > C.RESPAWN_STEPS then return end
    local account = ns.AccountSettings()
    account[STORE] = account[STORE] or {}
    local node = account[STORE][id] or { kind = kind, up = {}, empty = {} }
    account[STORE][id] = node
    local counts = up and node.up or node.empty
    counts[step] = (counts[step] or 0) + 1
    wipe(fades)
end

local function Add(node, up, visits)
    local total = 0
    for step = 1, C.RESPAWN_STEPS do
        local seen = node.up[step] or 0
        local count = seen + (node.empty[step] or 0)
        up[step], visits[step] = (up[step] or 0) + seen, (visits[step] or 0) + count
        total = total + count
    end
    return total
end

local function Counts(id, kind)
    local all = ns.AccountSettings()[STORE]
    if not all then return end
    local up, visits = {}, {}
    if all[id] and Add(all[id], up, visits) >= C.RESPAWN_MIN then return up, visits end
    local total = 0
    wipe(up)
    wipe(visits)
    for _, node in pairs(all) do
        if node.kind == kind then total = total + Add(node, up, visits) end
    end
    if total >= C.RESPAWN_MIN then return up, visits end
end

local function Work(id, kind)
    local up, visits = Counts(id, kind)
    if not up then return C.PICKED_FADE end
    local usual = C.NODE_OCCUPANCY[id] or C.OCCUPANCY
    local rates, weights, from, n = {}, {}, {}, 0
    local found, longest = 0, 0
    for step = 1, C.RESPAWN_STEPS do
        found = found + up[step]
        if visits[step] > 0 then longest = step end
        n = n + 1
        weights[n] = visits[step] + C.RESPAWN_PRIOR
        rates[n] = (up[step] + usual * C.RESPAWN_PRIOR) / weights[n]
        from[n] = step
        while n > 1 and rates[n - 1] > rates[n] do
            local weight = weights[n - 1] + weights[n]
            rates[n - 1] = (rates[n - 1] * weights[n - 1] + rates[n] * weights[n]) / weight
            weights[n - 1] = weight
            n = n - 1
        end
    end
    if found == 0 then return longest * C.RESPAWN_STEP end
    for i = 1, n do
        if rates[i] >= rates[n] * HALF then return math.max(C.RESPAWN_STEP, (from[i] - 1) * C.RESPAWN_STEP) end
    end
end

function Respawn.Fade(id, kind)
    if kind ~= "herb" and kind ~= "ore" then return C.PICKED_FADE end
    fades[id] = fades[id] or Work(id, kind)
    return fades[id]
end

function Respawn.Learned(id, kind)
    return (kind == "herb" or kind == "ore") and Counts(id, kind) ~= nil
end

function Respawn.Seen(id, elapsed)
    local all = ns.AccountSettings()[STORE]
    local node, step = all and all[id], Step(elapsed)
    if not node or step > C.RESPAWN_STEPS then return end
    local up = node.up[step] or 0
    local visits = up + (node.empty[step] or 0)
    if visits >= C.RESPAWN_SHOWN then return up, visits, (step - 1) * C.RESPAWN_STEP, step * C.RESPAWN_STEP end
end

function Respawn.Watched(spot, now)
    return spot.picked ~= nil and now - spot.picked < Respawn.SPAN
end

function Respawn.Picked(spot, now)
    if spot.left and Respawn.Watched(spot, now) then Note(spot.id, spot.kind, now - spot.picked, true) end
    spot.picked, spot.left, spot.near = now, nil, nil
end

function Respawn.Look(spots, x, y, width, height, now)
    for _, spot in ipairs(spots) do
        if Respawn.Watched(spot, now) then
            local dx, dy = (spot.x - x) * width, (spot.y - y) * height
            local d = dx * dx + dy * dy
            if d > C.RESPAWN_LEAVE * C.RESPAWN_LEAVE then
                if spot.near then Note(spot.id, spot.kind, spot.near - spot.picked, false) end
                spot.left, spot.near = true, nil
            elseif spot.left and not spot.near and d <= C.LOOP_ARRIVE * C.LOOP_ARRIVE then
                spot.near = now
            end
        end
    end
end

function Respawn.Forget(spots)
    for _, spot in ipairs(spots) do spot.near = nil end
end

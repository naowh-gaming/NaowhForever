-- Runs.lua: your gathering runs: each herb and vein you loot, when and where, what each node yields on average, and the fishing pools you fish from (Market.Runs).
local ns = _G.NaowhForever

local GetItemInfoInstant = C_Item.GetItemInfoInstant

local Market = ns.Market
local C = Market.C

local STORE = "marketRuns"
local YIELDS = "marketYields"
local POOLS = "marketPools"
local KIND = 1
local SOURCE_STRIDE = 2
local SECONDS_PER_HOUR = 3600
local LOOT_EVENTS = { "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED" }
local EMPTY = {}

local events, lastGUID
local opened, taken = {}, {}
local bySource = {}

local Runs = {}
Market.Runs = Runs

local function Plain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function Mine()
    local mine = ns.Shared.CharacterData(STORE, true)
    if not mine then return end
    mine.runs = mine.runs or {}
    return mine
end

local function Yields()
    local account = ns.AccountSettings()
    account[YIELDS] = account[YIELDS] or {}
    return account[YIELDS]
end

local function Net(item)
    local scan = ns.AuctionPrice and ns.AuctionPrice(item)
    return scan and Market.AfterCut(scan) or 0
end

local function ObjectID(guid)
    local G = ns.Glimmer
    if not (G and Plain(guid) and type(guid) == "string") then return end
    return tonumber(guid:match(G.C.GUID_OBJECT) or "")
end

function Runs.IsNode(id)
    local G = ns.Glimmer
    local node = G and G.NODES[id]
    local kind = node and node[KIND]
    return (kind == "herb" or kind == "ore") and kind or nil
end

function Runs.Node(guid)
    local id = ObjectID(guid)
    local kind = id and Runs.IsNode(id)
    if kind then return id, kind end
end

local function Skills()
    local Farm = Market.Farm
    return { herb = Farm.Skill("herb"), ore = Farm.Skill("ore") }
end

local function Learn(id, guid, items)
    local yields = Yields()
    local y = yields[id] or { n = 0, items = {} }
    yields[id] = y
    if guid ~= lastGUID then y.n = y.n + 1 end
    for item, qty in pairs(items) do y.items[item] = (y.items[item] or 0) + qty end
end

local function Where()
    local map = C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition(map, "player")
    local same = map and ns.Shared.Places.SameMap(map)
    if not pos then return same end
    local x, y = pos:GetXY()
    return same, x, y
end

local function Pools()
    local account = ns.AccountSettings()
    account[POOLS] = account[POOLS] or {}
    return account[POOLS]
end

local function LearnPool(id)
    local map, x, y = Where()
    if not x then return end
    local pools = Pools()
    local list = pools[map] or {}
    pools[map] = list
    local now = time()
    for _, pool in ipairs(list) do
        local dx, dy = pool.x - x, pool.y - y
        if dx * dx + dy * dy <= C.POOL_MERGE * C.POOL_MERGE then
            pool.id, pool.last = id, now
            return
        end
    end
    list[#list + 1] = { id = id, x = x, y = y, last = now }
    if #list <= C.POOLS_PER_MAP then return end
    local oldest = 1
    for i, pool in ipairs(list) do
        if pool.last < list[oldest].last then oldest = i end
    end
    table.remove(list, oldest)
end

local function FishedPool()
    for slot = 1, GetNumLootItems() do
        local id = ObjectID(GetLootSourceInfo(slot))
        if id and Market.FISH_POOLS[id] then return id end
    end
end

function Runs.Pools(map)
    return Pools()[map] or EMPTY
end

function Runs.Record(id, kind, guid, items)
    local mine = Mine()
    if not mine then return end
    local now = time()
    local map, x, y = Where()
    local run = mine.runs[1]
    if not run or now - run.last > C.RUN_IDLE then
        lastGUID = nil
        run = { start = now, last = now, map = map, nodes = 0, events = {}, items = {}, from = Skills() }
        table.insert(mine.runs, 1, run)
        while #mine.runs > C.RUN_KEEP do table.remove(mine.runs) end
    end
    Learn(id, guid, items)
    run.last, run.to = now, Skills()
    if guid ~= lastGUID then
        run.nodes = run.nodes + 1
        if x and Runs.onNode then Runs.onNode(id, map, x, y) end
    end
    lastGUID = guid
    for item, qty in pairs(items) do run.items[item] = (run.items[item] or 0) + qty end
    if #run.events < C.RUN_EVENTS then
        run.events[#run.events + 1] = { t = now - run.start, id = id, kind = kind, items = items, map = map, x = x, y = y }
    end
    Market.Farm.Changed()
    Market.Farm.Gathered(id)
    if Runs.onChange then Runs.onChange() end
end

local function OpenSlot(slot, ...)
    local count = select("#", ...)
    local item
    for i = 1, count, SOURCE_STRIDE do
        local source, quantity = select(i, ...)
        local node, kind = Runs.Node(source)
        if node then
            if not item then
                local link = GetLootSlotLink(slot)
                item = link and Plain(link) and GetItemInfoInstant(link)
                if not item then return end
            end
            if count <= SOURCE_STRIDE then quantity = select(3, GetLootSlotInfo(slot)) end
            if Plain(quantity) and type(quantity) == "number" and quantity > 0 then
                opened[slot] = { guid = source, id = node, kind = kind, item = item, qty = quantity, next = opened[slot] }
            end
        end
    end
end

local function Opened()
    wipe(opened)
    for slot = 1, GetNumLootItems() do OpenSlot(slot, GetLootSourceInfo(slot)) end
end

local function Take(loot)
    local items = bySource[loot.guid]
    if not items then
        items = {}
        bySource[loot.guid] = items
        taken[#taken + 1] = loot
    end
    items[loot.item] = (items[loot.item] or 0) + loot.qty
end

local function Cleared(slot)
    local loot = opened[slot]
    opened[slot] = nil
    while loot do
        Take(loot)
        loot = loot.next
    end
end

local function Closed()
    wipe(opened)
    for _, loot in ipairs(taken) do
        Runs.Record(loot.id, loot.kind, loot.guid, bySource[loot.guid])
    end
    wipe(bySource)
    wipe(taken)
end

local function OnLoot(_, event, slot)
    if event == "LOOT_OPENED" then
        Opened()
        local pool = IsFishingLoot() and FishedPool()
        if pool then
            LearnPool(pool)
            Market.Farm.Gathered()
            if Runs.onPool then Runs.onPool() end
        end
    elseif event == "LOOT_SLOT_CLEARED" then
        Cleared(slot)
    else
        Closed()
    end
end

function Runs.List()
    local mine = Mine()
    return mine and mine.runs or {}
end

function Runs.Value(run)
    local total = 0
    for item, qty in pairs(run.items) do total = total + Net(item) * qty end
    return total
end

function Runs.Hours(run)
    return math.max(C.GATHER_SECONDS, run.last - run.start) / SECONDS_PER_HOUR
end

function Runs.EventValue(event)
    local total = 0
    for item, qty in pairs(event.items) do total = total + Net(item) * qty end
    return total
end

local function ByWorth(a, b)
    if a.worth ~= b.worth then return a.worth > b.worth end
    return a.item < b.item
end

function Runs.Haul(run, out)
    wipe(out)
    for item, qty in pairs(run.items) do
        local each = Net(item)
        out[#out + 1] = { item = item, qty = qty, each = each, worth = each * qty }
    end
    table.sort(out, ByWorth)
    return out
end

local function Learned(id)
    local y = Yields()[id]
    if y and y.n >= C.YIELD_MIN then return y end
end

function Runs.NodeValue(id)
    local y = Learned(id)
    if y then return Runs.Value(y) / y.n end
end

function Runs.NodeHaul(id, out)
    local y = Learned(id)
    if not y then
        wipe(out)
        return
    end
    Runs.Haul(y, out)
    return y.n
end

function Runs.PerHour(map)
    local value, hours = 0, 0
    for _, run in ipairs(Runs.List()) do
        if run.map == map and run.last - run.start >= C.RUN_MIN then
            value, hours = value + Runs.Value(run), hours + Runs.Hours(run)
        end
    end
    if hours > 0 then return math.floor(value / hours) end
end

local function Apply()
    local on = Market.On()
    if on and not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnLoot)
    end
    if not events then return end
    if not on then
        wipe(opened)
        wipe(taken)
        wipe(bySource)
        return events:UnregisterAllEvents()
    end
    for _, event in ipairs(LOOT_EVENTS) do events:RegisterEvent(event) end
end

Market.Settings.OnChange(function(key)
    if key == "enabled" then Apply() end
end)
ns.OnApply(Apply)

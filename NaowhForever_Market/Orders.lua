-- Orders.lua: the Waylaid Crates and Craftsman's Writs, each with what it still costs to buy and fill from your scans, what you hold, and the gold per Favor or reputation it gives (Market.Orders).
local ns = _G.NaowhForever

local GetItemCount, GetItemNameByID = C_Item.GetItemCount, C_Item.GetItemNameByID

local Market = ns.Market
local S = Market.Settings

local MIN_LETTERS = 2
local FAVOR = 3402
local TEXT_HELD = "%s  x%d"

local costs, goods, have, need, held, rewards, each = {}, {}, {}, {}, {}, {}, {}
local sortBy, sortUp = costs, true

local Orders = { costs = costs, goods = goods, have = have, need = need, rewards = rewards, each = each }
Market.Orders = Orders

function Orders.On()
    return Market.PanelsOn() and S.Get("cratesWrits") == true
end

local function Price(item)
    return ns.AuctionPrice and ns.AuctionPrice(item)
end

local function Fill(order, item, count)
    local owned = GetItemCount(item, true)
    local left = math.max(0, count - owned)
    local price = left == 0 and 0 or Price(item)
    if not price then return end
    local cost = price * left
    if costs[order] and costs[order] <= cost then return end
    costs[order], goods[order], have[order], need[order] = cost, item, math.min(owned, count), count
end

local function ReadCrate(crate, bundles)
    for i = 1, #bundles do Fill(crate, bundles[i][1], bundles[i][2]) end
    if not goods[crate] then goods[crate], need[crate] = bundles[1][1], bundles[1][2] end
end

local function ReadWrit(writ, item)
    Fill(writ, item, 1)
    if not goods[writ] then goods[writ], need[writ] = item, 1 end
end

local function Order(a, b)
    local ha, hb = held[a] or 0, held[b] or 0
    if (ha > 0) ~= (hb > 0) then return ha > 0 end
    local va, vb = sortBy[a], sortBy[b]
    if (va ~= nil) ~= (vb ~= nil) then return va ~= nil end
    if va and va ~= vb then
        if sortUp then return va < vb end
        return va > vb
    end
    return a < b
end

local function Matches(id, want)
    if not want then return true end
    local name = GetItemNameByID(id)
    return name == nil or ns.Lower(name):find(want, 1, true) ~= nil
end

function Orders.Find(kind, found, names, text, key, up)
    wipe(found)
    wipe(costs)
    wipe(goods)
    wipe(have)
    wipe(need)
    wipe(held)
    wipe(rewards)
    wipe(each)
    local writs = kind == "writs"
    local requests = ns.WritRequests
    if writs and not requests then return end
    local crates = ns.WaylaidCrates
    if not writs and not crates then return end
    local source = writs and requests or crates
    local given = writs and Market.WRIT_REP or Market.CRATE_FAVOR
    local read = writs and ReadWrit or ReadCrate
    local want = text and #text >= MIN_LETTERS and ns.Lower(text) or nil
    for id, wanted in pairs(source) do
        if Matches(id, want) then
            found[#found + 1] = id
            read(id, wanted)
            local count = GetItemCount(id)
            held[id] = count
            if count == 0 and costs[id] then
                local price = Price(id)
                costs[id] = price and costs[id] + price or nil
            end
            local reward = given[id]
            rewards[id] = reward
            if reward and costs[id] then each[id] = costs[id] / reward end
            local name = GetItemNameByID(id)
            if name and count > 0 then names[id] = TEXT_HELD:format(name, count) end
        end
    end
    sortBy, sortUp = key == "each" and each or costs, up ~= false
    table.sort(found, Order)
    return found
end

function Orders.Best(found)
    local best
    for _, id in ipairs(found) do
        local value = each[id]
        if value and value > 0 and (not best or value < best) then best = value end
    end
    return best
end

function Orders.Favor()
    local info = C_CurrencyInfo.GetCurrencyInfo(FAVOR)
    return info and info.quantity or 0
end

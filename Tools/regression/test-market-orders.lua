-- Run with Lua 5.1 from the repository root: The Market's Crates & Writs. Each Waylaid Crate costs its cheapest filling
-- once what you hold is taken off, a filling held in full costs nothing, a writ is priced for one of its item; the ones
-- you carry come first, one you do not adds its own price, then the cheapest, or the least gold per Favor or rep, unpriced last; typing filters by name;
-- the goal's rate is the best one above nothing; without QoL's data there is no list.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local settings = { enabled = true, cratesWrits = true }
local prices = { [1] = 0, [2] = 0, [3] = 0, [4] = 0, [5] = 0, [6] = 0,
    [10] = 100, [11] = 30, [12] = 500, [20] = 1000, [21] = 40 }
local counts, bankCounts = {}, {}
local NAMES = { [1] = "Waylaid Crate: Herbs", [2] = "Waylaid Crate: Ore", [3] = "Waylaid Crate: Cloth",
    [4] = "Waylaid Crate: Gems", [5] = "Craftsman's Writ: Elixir", [6] = "Craftsman's Writ: Belt" }

local ns = {
    AuctionPrice = function(id) return prices[id] end,
    Lower = string.lower,
    WaylaidCrates = {
        [1] = { { 10, 20 }, { 11, 10 } },
        [2] = { { 12, 5 } },
        [3] = { { 13, 4 } },
        [4] = { { 14, 2 } },
    },
    WritRequests = { [5] = 20, [6] = 21 },
    Market = {
        CRATE_FAVOR = { [1] = 5, [2] = 20, [3] = 10 },
        WRIT_REP = { [5] = 200, [6] = 75 },
        PanelsOn = function() return settings.enabled end,
        Settings = { Get = function(key) return settings[key] end },
    },
}

local fn = assert(loadfile("NaowhForever_Market/Orders.lua"))
setfenv(fn, setmetatable({
    _G = { NaowhForever = ns },
    C_CurrencyInfo = { GetCurrencyInfo = function(id) return id == 3402 and { quantity = 45 } or nil end },
    C_Item = {
        GetItemCount = function(id, bank) return (counts[id] or 0) + (bank and bankCounts[id] or 0) end,
        GetItemNameByID = function(id) return NAMES[id] end,
    },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
}, { __index = _G }))
fn()
local Orders = ns.Market.Orders

check("on only with The Market and Crates & Writs on", Orders.On())
settings.cratesWrits = false
check("Crates & Writs off is off", not Orders.On())
settings.cratesWrits = true

local found, names = {}, {}
Orders.Find("crates", found, names)
check("a crate costs its cheapest filling", Orders.costs[1] == 300 and Orders.goods[1] == 11 and Orders.need[1] == 10)
check("a crate with no priced filling has no cost", Orders.costs[3] == nil and Orders.goods[3] == 13 and Orders.need[3] == 4)
check("cheapest first, unpriced last", found[1] == 1 and found[2] == 2 and found[3] == 3 and found[4] == 4)
check("each with its Favor and the gold per Favor", Orders.rewards[1] == 5 and Orders.each[1] == 60
    and Orders.each[2] == 125)
check("a crate with no Favor known has no rate", Orders.rewards[4] == nil and Orders.each[4] == nil)
Orders.Find("crates", found, names, nil, "each")
check("by gold per Favor, the least first", found[1] == 1 and found[2] == 2)
Orders.Find("crates", found, names, nil, "each", false)
check("turned round, the most first, unpriced still last", found[1] == 2 and found[2] == 1 and found[4] == 4)
Orders.Find("crates", found, names, nil, "cost", false)
check("by cost turned round, the dearest first", found[1] == 2)
check("the best rate for a goal", Orders.Best(found) == 60)
check("your Favor", Orders.Favor() == 45)

counts[10], bankCounts[10] = 12, 6
Orders.Find("crates", found, names)
check("what you hold, bank too, comes off the cost", Orders.costs[1] == 200 and Orders.goods[1] == 10
    and Orders.have[1] == 18 and Orders.need[1] == 20)

counts[13] = 9
Orders.Find("crates", found, names)
check("a filling held in full costs nothing, unpriced or not", Orders.costs[3] == 0 and Orders.have[3] == 4)
check("and a ready crate does not set the goal's rate", Orders.each[3] == 0 and Orders.Best(found) == 40)
check("and comes first", found[1] == 3)

counts[4] = 2
Orders.Find("crates", found, names)
check("a crate you carry comes first, priced or not", found[1] == 4)
check("named with how many you carry", names[4] == "Waylaid Crate: Gems  x2" and names[1] == nil)

Orders.Find("crates", found, names, "or")
check("typing filters by name", #found == 1 and found[1] == 2)
Orders.Find("crates", found, names, "o")
check("one letter does not filter", #found == 4)

Orders.Find("writs", found, names)
check("a writ is priced for one of its item", Orders.costs[5] == 1000 and Orders.costs[6] == 40 and Orders.need[6] == 1)
check("writs cheapest first", found[1] == 6 and found[2] == 5)
check("each with its reputation", Orders.rewards[5] == 200 and Orders.each[5] == 5 and Orders.each[6] == 40 / 75)

prices[6] = 25
Orders.Find("writs", found, names)
check("a writ you do not carry adds its own price", Orders.costs[6] == 65)
counts[6] = 1
Orders.Find("writs", found, names)
check("one you carry does not", Orders.costs[6] == 40)
prices[5] = nil
Orders.Find("writs", found, names)
check("and one not in your scans has no cost", Orders.costs[5] == nil)

ns.WritRequests = nil
check("without QoL's data there is no list", Orders.Find("writs", found, names) == nil and #found == 0)

print(("test-market-orders: %d checks passed"):format(checks))
